"""O estágio da libstdc++ de ``libs-build``: libsupc++ e libstdc++.

O GCC não lista a variante, então o wrapper do compilador responde ao
``-print-multi-lib`` com uma linha sintética (``CXX_SYNTH_LINE``) no
lugar de filtrar a lista real. O GCC instala o resultado no diretório
mais próximo da variante, que o estágio acha de novo para copiar.
"""

import asyncio
import sys
from dataclasses import dataclass
from pathlib import Path

from libs_build.batch import configure_and_make
from libs_build.context import TUPLE, Context, LibsError, Variant, rooted
from libs_build.process import Runner, failure
from libs_build.threads import define_sched_yield
from libs_build.wrappers import write_wrappers

CONFIGURE_GOAL = "configure-target-libstdc++-v3"
MISSING = ("No such file or directory", "cannot find input file")


@dataclass(frozen=True)
class CxxOutput:
    """Onde ficam os ``.a`` e os cabeçalhos da libstdc++ construída."""

    lib: Path
    include: Path


def prepare_cxx(ctx: Context, variant: Variant) -> Path:
    """Prepara os wrappers, a linha sintética e a pasta de construção.

    Parameters
    ----------
    ctx : Context
        O contexto.
    variant : Variant
        A variante.

    Returns
    -------
    Path
        A pasta do estágio, ``work/cxx``.
    """
    folder = ctx.work / "cxx"
    (folder / "build").mkdir(parents=True)
    if not (ctx.work / "wrap").is_dir():
        write_wrappers(ctx)
    ctx.env["CXX_SYNTH_LINE"] = synth_line(variant)
    # O gthr.h da libgcc inclui o gthr-default.h, que só o build da
    # libgcc cria.
    if ctx.env.get("LIBS_THREADS", "single") == "posix":
        gthr = ctx.work / "gthr"
        gthr.mkdir()
        header = variant.libs_src / "gcc" / "libgcc" / "gthr-posix.h"
        (gthr / "gthr-default.h").write_bytes(header.read_bytes())
        ctx.env["LIBS_GTHR_DIR"] = str(gthr)
    return folder


def synth_line(variant: Variant) -> str:
    """Devolve a linha do ``-print-multi-lib`` da variante.

    Parameters
    ----------
    variant : Variant
        A variante.

    Returns
    -------
    str
        A linha ``ondemand/<mabi>;@march=...@mabi=...``.
    """
    return (
        f"ondemand/{variant.mabi};@march={variant.march}@mabi={variant.mabi}"
    )


def explain_failure(log: Path, variant: Variant) -> LibsError:
    """Mostra o fim do log e diz se a árvore reduzida é a causa.

    Parameters
    ----------
    log : Path
        O log do build.
    variant : Variant
        A variante.

    Returns
    -------
    LibsError
        O erro, para quem chamou levantar.
    """
    text = log.read_text(encoding="utf-8", errors="replace")
    if any(mark in text for mark in MISSING):
        print(
            "libs-build: the reduced GCC tree lacks a file the GCC now asks"
            " for: update scripts/gcc-min-tree.sh",
            file=sys.stderr,
        )
    name = f"{variant.march}/{variant.mabi}"
    return failure(log, 40, f"the libstdc++ build failed for {name}")


async def check_cxx_source(
    ctx: Context, runner: Runner, variant: Variant
) -> None:
    """Configura só a libstdc++, provando que a árvore reduzida serve.

    Parameters
    ----------
    ctx : Context
        O contexto.
    runner : Runner
        Quem roda os comandos.
    variant : Variant
        A variante.

    Raises
    ------
    LibsError
        Se o configure falha.
    """
    folder = prepare_cxx(ctx, variant)
    lines = synth_line(variant)
    status = await configure_and_make(
        ctx, runner, folder, lines, CONFIGURE_GOAL
    )
    if status:
        raise explain_failure(folder / "log", variant)
    print("libs-build: the reduced GCC tree configures the libstdc++")


def find_headers(ctx: Context, folder: Path) -> Path | None:
    """Acha o diretório que tem o ``bits/c++config.h`` da variante.

    É o da linha sintética (``ondemand/<mabi>``) e, se o GCC não criou
    esse, o da raiz, que é o da variante quando o par ``-march`` e
    ``-mabi`` é o padrão do compilador.

    Parameters
    ----------
    ctx : Context
        O contexto.
    folder : Path
        A pasta do estágio.

    Returns
    -------
    Path or None
        O diretório com ``bits/``, ou None se não há.
    """
    root = rooted(folder / "inst", ctx.prefix) / TUPLE / "include" / "c++"
    for pattern in (
        "*/ondemand/*/bits/c++config.h",
        f"*/{TUPLE}/bits/c++config.h",
    ):
        found = sorted(root.rglob(pattern))
        if found:
            return found[0].parent.parent
    return None


async def multi_directory(ctx: Context, variant: Variant) -> str:
    """Pergunta ao GCC o diretório de variante do par march e mabi.

    Parameters
    ----------
    ctx : Context
        O contexto.
    variant : Variant
        A variante.

    Returns
    -------
    str
        A saída de ``-print-multi-directory``.
    """
    proc = await asyncio.create_subprocess_exec(
        f"{ctx.tool}-gcc",
        f"-march={variant.march}",
        f"-mabi={variant.mabi}",
        "-print-multi-directory",
        stdout=asyncio.subprocess.PIPE,
    )
    out, _ = await proc.communicate()
    return out.decode().strip()


async def build_cxx(
    ctx: Context, runner: Runner, variant: Variant
) -> CxxOutput:
    """Constrói a libstdc++ da variante.

    A variante dos ``.a`` é a que o GCC escolheria para o par
    ``-march``/``-mabi``, pois é nela que ele procura a biblioteca.

    Parameters
    ----------
    ctx : Context
        O contexto.
    runner : Runner
        Quem roda os comandos.
    variant : Variant
        A variante.

    Returns
    -------
    CxxOutput
        O diretório dos ``.a`` e o dos cabeçalhos da variante.

    Raises
    ------
    LibsError
        Se o build falha ou não deixa as bibliotecas e o cabeçalho.
    """
    folder = prepare_cxx(ctx, variant)
    status = await configure_and_make(ctx, runner, folder, synth_line(variant))
    if status:
        raise explain_failure(folder / "log", variant)
    multidir = await multi_directory(ctx, variant)
    lib = rooted(folder / "inst", ctx.prefix) / TUPLE / "lib" / multidir
    for name in ("libstdc++.a", "libsupc++.a"):
        if not (lib / name).is_file() or not (lib / name).stat().st_size:
            raise LibsError(f"no libstdc++ in {multidir} after the build")
    include = find_headers(ctx, folder)
    if (
        include is None
        or not (include / "bits" / "c++config.h").stat().st_size
    ):
        raise LibsError("no c++config.h for the variant after the build")
    if ctx.env.get("LIBS_THREADS", "single") == "posix":
        define_sched_yield(include / "bits" / "c++config.h")
    return CxxOutput(lib, include)
