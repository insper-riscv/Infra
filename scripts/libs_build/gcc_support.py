"""``gcc-support``: o suporte da libgcc, gerado no build da imagem.

Gera os cabeçalhos e o ``libgcc.mvars`` que o make do GCC cria antes de
construir a libgcc, para o ``libs-build`` construir a libgcc de uma
variante sem construir o compilador. Roda no build da imagem, que tem o
fonte inteiro do GCC (leva alguns minutos).
"""

import argparse
import os
import shutil
import sys
import tempfile
from collections.abc import Sequence
from pathlib import Path

from libs_build.context import DEFAULT_PREFIX, Context, LibsError
from libs_build.libgcc import gcc_configure
from libs_build.process import Runner, run_guarded
from libs_build.wrappers import write_wrappers

KEPT_SUFFIXES = (".h", ".mvars", ".def")
REQUIRED = ("libgcc.mvars", "tm.h")


def copy_support(build: Path, dest: Path) -> None:
    """Copia para ``dest`` o que o make da libgcc lê do ``gcc``.

    Parameters
    ----------
    build : Path
        O diretório ``gcc`` da árvore de construção.
    dest : Path
        O destino, criado se falta.

    Raises
    ------
    LibsError
        Se faltam o ``libgcc.mvars`` ou o ``tm.h``.
    """
    dest.mkdir(parents=True, exist_ok=True)
    for path in sorted(build.iterdir()):
        if path.is_file() and path.suffix in KEPT_SUFFIXES:
            shutil.copy2(path, dest / path.name)
    shutil.copytree(build / "include", dest / "include")
    for name in REQUIRED:
        if not (dest / name).is_file() or not (dest / name).stat().st_size:
            raise LibsError(f"gcc-support: {name} was not generated")


async def generate(ctx: Context, source: Path, dest: Path, jobs: int) -> None:
    """Configura o GCC e roda os alvos que geram o suporte.

    Parameters
    ----------
    ctx : Context
        O contexto.
    source : Path
        O diretório ``gcc`` do riscv-gnu-toolchain, com os patches.
    dest : Path
        Onde o suporte é escrito.
    jobs : int
        Processos paralelos do make.

    Raises
    ------
    LibsError
        Se algum comando falha.
    """
    runner = Runner()
    write_wrappers(ctx)
    build = ctx.work / "build"
    build.mkdir()
    first = [
        "all-build-libiberty",
        "all-build-libcpp",
        "all-build-fixincludes",
        "all-libiberty",
        "all-libcpp",
        "all-libdecnumber",
        "all-libbacktrace",
        "all-libcody",
        "maybe-configure-gcc",
    ]
    last = ["libgcc-support", "CFLAGS_FOR_TARGET=-Os"]
    cmds = [
        gcc_configure(ctx, source, ["CFLAGS_FOR_TARGET=-Os"]),
        ["make", f"-j{jobs}", *first],
        ["make", f"-j{jobs}", "-C", "gcc", *last],
    ]
    if await runner.run_all(cmds, build, ctx.env):
        raise LibsError("gcc-support: the GCC support build failed")
    copy_support(build / "gcc", dest)
    megabytes = sum(p.stat().st_size for p in dest.rglob("*") if p.is_file())
    print(f"gcc-support: {megabytes // 2**20} MB")


def run(argv: Sequence[str]) -> int:
    """Roda o ``gcc-support`` e devolve o status de saída.

    Parameters
    ----------
    argv : Sequence[str]
        Os argumentos, sem o nome do programa.

    Returns
    -------
    int
        O status: 0, 1 para falha e 2 para uso errado.
    """
    parser = argparse.ArgumentParser(prog="gcc-support")
    parser.add_argument("gcc_source", type=Path)
    parser.add_argument("dest", type=Path)
    parser.add_argument("jobs", nargs="?", type=int)
    args = parser.parse_args(argv)
    if args.dest.exists():
        print(f"usage: {args.dest} already exists", file=sys.stderr)
        return 2
    jobs = args.jobs or os.process_cpu_count() or 1
    prefix = Path(os.environ.get("LIBS_PREFIX", DEFAULT_PREFIX)).resolve()
    work = Path(tempfile.mkdtemp(prefix="gcc-support."))
    ctx = Context(prefix, args.gcc_source.resolve(), work, jobs)
    job = generate(ctx, ctx.src, args.dest.resolve(), jobs)
    return run_guarded(job, work)
