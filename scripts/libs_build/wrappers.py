"""Os wrappers de compilador e de ferramentas do configure e do make.

O GCC da imagem é instalado sem a árvore de construção, então o
configure e o make das bibliotecas do alvo recebem estes wrappers no
lugar do compilador e do ``ar``.
"""

from pathlib import Path

from libs_build.context import TUPLE, Context

# O configure e o build perguntam ao compilador quais são as variantes
# (-print-multi-lib). O wrapper responde só com as linhas do lote em
# construção, ou com a linha sintética CXX_SYNTH_LINE (uma variante que
# o GCC não lista). LIBS_GCC_B é a libgcc gerada pelo libs-build, na
# frente da do GCC. Com LIBS_THREADS=posix o GCC, construído sem
# threads, se diz posix e acha o pthread.h.
COMPILER = """#!/bin/bash
for arg in "$@"; do
  case "$arg" in
    -print-multi-lib|--print-multi-lib)
      if [[ -n "${CXX_SYNTH_LINE:-}" ]]; then
        echo "$CXX_SYNTH_LINE"
      else
        @TOOL@-@LANG@ "$@" | grep -Fx -f "$CXX_BATCH_LINES"
      fi
      exit ;;
  esac
done
# LIBS_GCC_B é a libgcc gerada por scripts/libs-build.sh, na frente da do
# GCC. Com LIBS_THREADS=posix (libs-build --threads posix) o GCC, construído
# sem threads, se diz posix (o configure da libstdc++ lê o -v) e acha o
# pthread.h. O _GLIBCXX_USE_SCHED_YIELD faz o yield() da biblioteca chamar o
# sched_yield.
if [[ "${LIBS_THREADS:-single}" = posix ]]; then
  for arg in "$@"; do
    if [[ "$arg" = -v ]]; then
      @TOOL@-@LANG@ "$@" 2>&1 \\
      | sed "s/^Thread model: single/Thread model: posix/" >&2
      exit "${PIPESTATUS[0]}"
    fi
  done
  exec @TOOL@-@LANG@ ${LIBS_GCC_B:+"-B$LIBS_GCC_B/"} \\
    -isystem "$LIBS_PTHREAD_INCLUDE" \\
    ${LIBS_GTHR_DIR:+-isystem "$LIBS_GTHR_DIR"} \\
    -D_GLIBCXX_GTHREAD_USE_WEAK=0 -D_GLIBCXX_USE_SCHED_YIELD=1 "$@"
fi
exec @TOOL@-@LANG@ ${LIBS_GCC_B:+"-B$LIBS_GCC_B/"} "$@"
"""

# Os .a ficam determinísticos: ar e ranlib rodam no modo D (sem data,
# dono nem modo), então os mesmos objetos dão o mesmo arquivo em
# qualquer máquina. O libtool chama o ar com flags próprias (cru), e o D
# vai nas letras de operação.
AR = """#!/bin/bash
# o libtool chama: ar --plugin <plugin lto> cru <arquivo> <objetos>; o D vai
# nas letras de operação.
args=()
done=0
for arg in "$@"; do
  if [[ "$done" = 0 && "$arg" =~ ^-?[a-zA-Z]+$ && "$arg" != -[Vh] ]]; then
    arg="${arg}D"; done=1
  fi
  args+=("$arg")
done
exec @TOOL@-ar "${args[@]}"
"""

RANLIB = """#!/bin/bash
exec @TOOL@-ranlib -D "$@"
"""


def _write_executable(path: Path, text: str, tool: str) -> None:
    """Escreve um wrapper executável com o prefixo das ferramentas.

    Parameters
    ----------
    path : Path
        O arquivo.
    text : str
        O modelo, com ``@TOOL@``.
    tool : str
        O prefixo das ferramentas do alvo.
    """
    path.write_text(text.replace("@TOOL@", tool), encoding="utf-8")
    path.chmod(0o755)


def _link_build_tools(ctx: Context) -> None:
    """Cria ``work/btt``, as ferramentas de build com ar e ranlib novos.

    O configure pega o ar e o ranlib desse diretório e os grava no
    libtool, então a variável AR_FOR_TARGET sozinha não chega aos .a.

    Parameters
    ----------
    ctx : Context
        O contexto.
    """
    btt = ctx.work / "btt"
    btt.mkdir()
    for tool in sorted((ctx.prefix / TUPLE / "bin").iterdir()):
        (btt / tool.name).symlink_to(tool)
    for name in ("ar", "ranlib"):
        (btt / name).unlink(missing_ok=True)
        (btt / name).symlink_to(ctx.work / "wrap" / f"wrap-{name}")


def write_wrappers(ctx: Context) -> None:
    """Escreve os wrappers em ``work/wrap`` e a pasta ``work/btt``.

    Parameters
    ----------
    ctx : Context
        O contexto.
    """
    wrap = ctx.work / "wrap"
    wrap.mkdir()
    for lang in ("gcc", "g++"):
        text = COMPILER.replace("@LANG@", lang)
        _write_executable(wrap / f"wrap-{lang}", text, ctx.tool)
    _write_executable(wrap / "wrap-ar", AR, ctx.tool)
    _write_executable(wrap / "wrap-ranlib", RANLIB, ctx.tool)
    _link_build_tools(ctx)
