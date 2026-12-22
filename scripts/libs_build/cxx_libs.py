"""``cxx-libs``: a libstdc++ de todas as variantes de uma largura.

Constrói a libsupc++ e a libstdc++ do GCC RISC-V para as variantes de
biblioteca de uma largura, contra a picolibc já instalada no prefixo
desse GCC, e as instala sob um DESTDIR. É o estágio C++ de
``docker/base/picolibc/Dockerfile``. A libatomic não é construída,
porque o GCC não a suporta para um alvo ELF bare-metal.

O GCC da base-gcc é instalado sem o fonte nem a árvore de construção,
então as bibliotecas do alvo são configuradas a partir do fonte ``gcc``
do mesmo commit do riscv-gnu-toolchain, com o compilador instalado no
lugar do que seria construído. Cada lote é configurado, construído,
instalado e tem a árvore de construção apagada, então o disco guarda um
lote por vez para cada lote que roda ao mesmo tempo (cerca de 0,65 GB
por variante). Os lotes são independentes, então ``jobs`` deles rodam
ao mesmo tempo, cada um com ``make -j<núcleos / jobs>``.
"""

import argparse
import asyncio
import os
import shutil
import sys
import tempfile
import time
from collections.abc import Sequence
from dataclasses import replace
from pathlib import Path

from libs_build.batch import configure_and_make, drop_default_variant
from libs_build.context import USAGE_STATUS, Context, LibsError, cmodel_of
from libs_build.process import Runner, run_guarded, tail
from libs_build.wrappers import write_wrappers

CORES_PER_JOB = 7


def parse_args(argv: Sequence[str]) -> argparse.Namespace:
    """Lê os argumentos: largura, fonte, prefixo, destino, lote e jobs.

    Parameters
    ----------
    argv : Sequence[str]
        Os argumentos, sem o nome do programa.

    Returns
    -------
    argparse.Namespace
        Os valores lidos.
    """
    parser = argparse.ArgumentParser(prog="cxx-libs")
    parser.add_argument("width", choices=("32", "64"))
    parser.add_argument("gcc_source", type=Path)
    parser.add_argument("prefix", type=Path)
    parser.add_argument("destdir", type=Path)
    parser.add_argument("batch_size", type=int)
    parser.add_argument("jobs", nargs="?", default="1")
    return parser.parse_args(argv)


def job_count(text: str) -> int:
    """Calcula os lotes simultâneos (``auto`` é um por 7 núcleos).

    Parameters
    ----------
    text : str
        Um inteiro positivo ou ``auto``.

    Returns
    -------
    int
        Quantos lotes rodam ao mesmo tempo.

    Raises
    ------
    LibsError
        Com status 2, se não é um inteiro positivo nem ``auto``.
    """
    cores = os.process_cpu_count() or 1
    if text == "auto":
        return max(cores // CORES_PER_JOB, 1)
    if not text.isdigit() or int(text) < 1:
        message = "jobs must be a positive integer or auto"
        raise LibsError(message, USAGE_STATUS)
    return int(text)


async def split_batches(
    ctx: Context, width: str, size: int, scripts: Path
) -> list[Path]:
    """Divide as variantes da largura em lotes de ``size`` variantes.

    Parameters
    ----------
    ctx : Context
        O contexto.
    width : str
        A largura, 32 ou 64.
    size : int
        Quantas variantes por lote.
    scripts : Path
        A pasta do ``libs-set.sh``.

    Returns
    -------
    list[Path]
        Os arquivos ``work/batch.NN``, cada um com as linhas do lote.
    """
    wanted = ctx.env.get("LIBS_SET", "full")
    proc = await asyncio.create_subprocess_exec(
        "bash",
        str(scripts / "libs-set.sh"),
        width,
        wanted,
        ctx.tool,
        stdout=asyncio.subprocess.PIPE,
    )
    out, _ = await proc.communicate()
    lines = out.decode().splitlines()
    (ctx.work / "all.txt").write_text("".join(f"{x}\n" for x in lines))
    files: list[Path] = []
    for number, start in enumerate(range(0, len(lines), size)):
        path = ctx.work / f"batch.{number:02d}"
        chunk = lines[start : start + size]
        path.write_text("".join(f"{x}\n" for x in chunk), encoding="utf-8")
        files.append(path)
    print(
        f"libstdc++ for {len(lines)} variants of width {width},"
        f" in batches of {size}"
    )
    return files


async def build_batch(
    ctx: Context,
    runner: Runner,
    lines_file: Path,
    destination: tuple[Path, asyncio.Lock],
    width: int,
) -> None:
    """Constrói e instala um lote, depois o copia para o destino.

    Parameters
    ----------
    ctx : Context
        O contexto.
    runner : Runner
        Quem roda os comandos.
    lines_file : Path
        O arquivo com as linhas do lote.
    destination : tuple[Path, asyncio.Lock]
        O destdir e a trava que deixa um lote por vez escrever nele
        (os lotes compartilham diretórios pai e os cabeçalhos que todo
        lote instala com o mesmo conteúdo).
    width : int
        A largura, 32 ou 64.

    Raises
    ------
    LibsError
        Se o lote falha.
    """
    dest, lock = destination
    name = lines_file.name
    lines = lines_file.read_text(encoding="utf-8")
    start = time.monotonic()
    folder = ctx.work / f"run.{name}"
    (folder / "build").mkdir(parents=True)
    env = {**ctx.env, "CXX_BATCH_LINES": str(lines_file)}
    if await configure_and_make(replace(ctx, env=env), runner, folder, lines):
        print(tail(folder / "log", 120))
        raise LibsError(f"batch {name} failed")
    drop_default_variant(ctx, folder, lines, width)
    async with lock:
        await merge(folder / "inst", dest)
    shutil.rmtree(folder)
    seconds = int(time.monotonic() - start)
    count = len(lines.splitlines())
    print(f"batch {name}: {count} variants in {seconds} s")


async def merge(inst: Path, dest: Path) -> None:
    """Copia a instalação de um lote para o destino, preservando tudo.

    Parameters
    ----------
    inst : Path
        A pasta de instalação do lote.
    dest : Path
        O destdir.

    Raises
    ------
    LibsError
        Se a cópia falha.
    """
    copy = await asyncio.create_subprocess_exec(
        "cp", "-a", f"{inst}/.", f"{dest}/"
    )
    if await copy.wait():
        raise LibsError(f"could not copy {inst} to {dest}")


async def run_batches(
    ctx: Context, files: list[Path], jobs: int, dest: Path, width: int
) -> None:
    """Roda no máximo ``jobs`` lotes ao mesmo tempo.

    O primeiro lote que falha para os outros e o programa.

    Parameters
    ----------
    ctx : Context
        O contexto.
    files : list[Path]
        Os arquivos dos lotes.
    jobs : int
        Quantos lotes ao mesmo tempo.
    dest : Path
        O destdir.
    width : int
        A largura, 32 ou 64.
    """
    runner = Runner()
    limit = asyncio.Semaphore(jobs)
    destination = (dest, asyncio.Lock())

    async def one(path: Path) -> None:
        async with limit:
            await build_batch(ctx, runner, path, destination, width)

    tasks = [asyncio.create_task(one(path)) for path in files]
    try:
        await asyncio.gather(*tasks)
    finally:
        runner.stop()
        for task in tasks:
            task.cancel()


async def execute(args: argparse.Namespace, work: Path) -> None:
    """Prepara o contexto, os wrappers e os lotes, e os roda.

    Parameters
    ----------
    args : argparse.Namespace
        Os argumentos lidos.
    work : Path
        A pasta temporária.
    """
    jobs = job_count(args.jobs)
    threads = max((os.process_cpu_count() or 1) // jobs, 1)
    width = int(args.width)
    prefix = args.prefix.resolve()
    cmodel = cmodel_of(width)
    ctx = Context(prefix, args.gcc_source.resolve(), work, threads, cmodel)
    write_wrappers(ctx)
    scripts = Path(
        os.environ.get("LIBS_SCRIPTS_DIR", Path(__file__).parent.parent)
    )
    files = await split_batches(ctx, args.width, args.batch_size, scripts)
    dest = args.destdir.resolve()
    await run_batches(ctx, files, jobs, dest, width)


def run(argv: Sequence[str]) -> int:
    """Roda o ``cxx-libs`` e devolve o status de saída.

    Parameters
    ----------
    argv : Sequence[str]
        Os argumentos, sem o nome do programa.

    Returns
    -------
    int
        O status: 0, 1 para falha de um lote e 2 para uso errado.
    """
    args = parse_args(argv)
    if args.batch_size < 1:
        print("batch-size must be positive", file=sys.stderr)
        return USAGE_STATUS
    work = Path(tempfile.mkdtemp(prefix="cxx-libs."))
    return run_guarded(execute(args, work), work)
