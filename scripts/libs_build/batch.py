"""A construção da libstdc++: configure, make e instalação."""

import shutil
from pathlib import Path

from libs_build.configure import base_options
from libs_build.context import RV32, TUPLE, Context, rooted
from libs_build.debug_flags import debug_flags
from libs_build.process import Runner

# Os alvos do compilador são marcados como atualizados (-o), e o make
# não constrói o GCC.
SKIPPED = (
    "all-gcc",
    "maybe-all-gcc",
    "all-target-libgcc",
    "maybe-all-target-libgcc",
)
GOAL = "all-target-libstdc++-v3"


def _configure(ctx: Context, dbg: str) -> list[str | Path]:
    """Monta o comando do configure das bibliotecas do alvo.

    Parameters
    ----------
    ctx : Context
        O contexto.
    dbg : str
        Os flags de depuração.

    Returns
    -------
    list[str | Path]
        O comando.
    """
    wrap = ctx.work / "wrap"
    model = "--disable-threads"
    if ctx.env.get("LIBS_THREADS", "single") != "single":
        model = "--enable-threads=posix"
    flags = f"-Os -mcmodel={ctx.cmodel} {dbg}"
    return [
        ctx.src / "configure",
        *base_options(ctx, model),
        f"--with-build-time-tools={ctx.work}/btt",
        f"CC_FOR_TARGET={wrap}/wrap-gcc",
        f"CXX_FOR_TARGET={wrap}/wrap-g++",
        f"AR_FOR_TARGET={wrap}/wrap-ar",
        f"RANLIB_FOR_TARGET={wrap}/wrap-ranlib",
        f"CFLAGS_FOR_TARGET={flags}",
        f"CXXFLAGS_FOR_TARGET={flags}",
    ]


def _make(ctx: Context, goal: str) -> list[str | Path]:
    """Monta o comando do make até um alvo.

    Os compiladores vão na linha de comando porque os valores do
    configure não chegam às regras.

    Parameters
    ----------
    ctx : Context
        O contexto.
    goal : str
        O alvo do make.

    Returns
    -------
    list[str | Path]
        O comando.
    """
    wrap = ctx.work / "wrap"
    skipped = [f"-o{name}" for name in SKIPPED]
    return [
        "make",
        f"-j{ctx.threads}",
        *skipped,
        f"CC_FOR_TARGET={wrap}/wrap-gcc",
        f"GCC_FOR_TARGET={wrap}/wrap-gcc",
        f"CXX_FOR_TARGET={wrap}/wrap-g++",
        f"RAW_CXX_FOR_TARGET={wrap}/wrap-g++",
        f"AR_FOR_TARGET={wrap}/wrap-ar",
        f"RANLIB_FOR_TARGET={wrap}/wrap-ranlib",
        goal,
    ]


async def configure_and_make(
    ctx: Context,
    runner: Runner,
    folder: Path,
    lines: str,
    goal: str | None = None,
) -> int:
    """Configura, constrói e instala as bibliotecas de um lote.

    A saída vai para ``folder/log``. Com ``goal`` o make só vai até esse
    alvo e nada é instalado (é o que ``libs-build --check`` usa).

    Parameters
    ----------
    ctx : Context
        O contexto, com o ambiente do lote.
    runner : Runner
        Quem roda os comandos.
    folder : Path
        A pasta do lote, com ``build/``.
    lines : str
        As linhas ``<diretório>;<flags>`` das variantes do lote.
    goal : str or None, optional
        O alvo do make, por padrão a libstdc++.

    Returns
    -------
    int
        O status do primeiro comando que falhou, ou 0.
    """
    build = folder / "build"
    dbg = await debug_flags(ctx, build, lines)
    cmds = [_configure(ctx, dbg), _make(ctx, goal or GOAL)]
    if goal is None:
        # O install-target-libstdc++-v3 depende do install-target-libgcc
        # (não construído aqui).
        install = ["make", "-C", f"{TUPLE}/libstdc++-v3"]
        cmds.append([*install, f"DESTDIR={folder}/inst", "install"])
    return await runner.run_all(cmds, build, ctx.env, folder / "log")


def _drop_root_libraries(inst: Path) -> None:
    """Apaga os ``.a`` da libstdc++ que ficam na raiz de ``lib``.

    Parameters
    ----------
    inst : Path
        O ``<prefixo>/<tuple>`` sob a instalação do lote.
    """
    for path in (inst / "lib").glob("*"):
        if path.is_file() and path.name.startswith(("libstdc++", "libsupc++")):
            path.unlink()


def _drop_default_headers(inst: Path) -> None:
    """Apaga os cabeçalhos do diretório padrão, deixando só os ``rv*``.

    Parameters
    ----------
    inst : Path
        O ``<prefixo>/<tuple>`` sob a instalação do lote.
    """
    for headers in inst.glob(f"include/c++/*/{TUPLE}"):
        for entry in headers.iterdir():
            if not entry.name.startswith("rv"):
                _remove(entry)


def _remove(entry: Path) -> None:
    """Apaga um arquivo, um link ou uma pasta.

    Parameters
    ----------
    entry : Path
        O que apagar.
    """
    if entry.is_dir() and not entry.is_symlink():
        shutil.rmtree(entry)
    else:
        entry.unlink()


def drop_default_variant(
    ctx: Context, folder: Path, lines: str, width: int
) -> None:
    """Tira da instalação o que só a variante da raiz deve manter.

    A instalação trata a primeira variante de um lote como a padrão: ela
    também põe as bibliotecas dela na raiz de lib e o ``c++config.h``
    dela no diretório ``bits`` padrão. Só a variante da raiz (a primeira
    do primeiro lote da largura 32) mantém esses, para nenhum lote
    sobrescrever o que outro instalou.

    Parameters
    ----------
    ctx : Context
        O contexto.
    folder : Path
        A pasta do lote.
    lines : str
        As linhas do lote.
    width : int
        A largura, 32 ou 64.
    """
    if width == RV32 and any(x.startswith(".;") for x in lines.splitlines()):
        return
    inst = rooted(folder / "inst", ctx.prefix) / TUPLE
    _drop_root_libraries(inst)
    _drop_default_headers(inst)
