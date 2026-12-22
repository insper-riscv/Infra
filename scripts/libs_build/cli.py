"""``libs-build``: gera as bibliotecas C e C++ de uma variante.

Gera, para uma variante, a libc e a libm da picolibc, a libstdc++, a
libsupc++ e a libgcc do GCC, os crt, o ``picolibc.ld`` e os cabeçalhos
de C++ (em ``<out>/include``), no formato que o Tools espera. Roda na
ci-elf, a partir de ``<prefixo>/libs-src``; a saída é idêntica à da
imagem (``docs/pt-br/docker``).
"""

import argparse
import asyncio
import hashlib
import os
import re
import shutil
import sys
import tempfile
from collections.abc import Sequence
from pathlib import Path

from libs_build.context import (
    DEFAULT_PREFIX,
    USAGE_STATUS,
    Context,
    LibsError,
    Variant,
)
from libs_build.cxx import build_cxx, check_cxx_source
from libs_build.libgcc import build_libgcc
from libs_build.picolibc import build_picolibc
from libs_build.process import Runner
from libs_build.stamp import write_stamp
from libs_build.threads import check_threads

MABIS = re.compile(r"^(ilp32|ilp32[fde]|lp64|lp64[fde])$")


def digest() -> str:
    """Calcula o sha256 dos módulos que o ``libs-build`` lê.

    É a chave de cache do Tools: muda quando o gerador muda.

    Returns
    -------
    str
        O sha256 em hexadecimal.
    """
    package = Path(__file__).resolve().parent
    total = hashlib.sha256()
    for path in sorted(package.glob("*.py")):
        total.update(path.read_bytes())
    return total.hexdigest()


def parse_args(argv: Sequence[str]) -> argparse.Namespace:
    """Lê os argumentos da linha de comando.

    Parameters
    ----------
    argv : Sequence[str]
        Os argumentos, sem o nome do programa.

    Returns
    -------
    argparse.Namespace
        Os valores lidos.
    """
    parser = argparse.ArgumentParser(prog="libs-build")
    parser.add_argument("--march", default="rv32i")
    parser.add_argument("--mabi", default="ilp32")
    parser.add_argument("--width", default="32")
    parser.add_argument("--out", default="")
    parser.add_argument("--threads", default=None)
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--digest", action="store_true")
    return parser.parse_args(argv)


def validate(args: argparse.Namespace, libs_src: Path) -> Variant:
    """Confere os argumentos, só com listas de valores permitidos.

    Parameters
    ----------
    args : argparse.Namespace
        Os argumentos lidos.
    libs_src : Path
        A pasta dos fontes (GCC reduzido e picolibc).

    Returns
    -------
    Variant
        A variante pedida.

    Raises
    ------
    LibsError
        Com status 2, se algo está fora do permitido.
    """
    width = str(args.width)
    if width not in ("32", "64"):
        raise LibsError("--width must be 32 or 64", USAGE_STATUS)
    if not re.fullmatch(rf"rv{width}[a-z][a-z0-9_]*", args.march):
        message = (
            f"--march must be an rv{width} string such as rv{width}imc_zca"
        )
        raise LibsError(message, USAGE_STATUS)
    if not MABIS.match(args.mabi):
        raise LibsError("bad --mabi", USAGE_STATUS)
    if not re.search(rf"{width}[fde]?$", args.mabi):
        message = f"--mabi {args.mabi} does not match --width {width}"
        raise LibsError(message, USAGE_STATUS)
    if not (args.check or args.out):
        raise LibsError("--out is required", USAGE_STATUS)
    return Variant(args.march, args.mabi, int(width), libs_src)


async def generate(
    ctx: Context, variant: Variant, check: bool, out: Path
) -> None:
    """Roda os estágios: libgcc, picolibc, libstdc++ e a saída.

    Parameters
    ----------
    ctx : Context
        O contexto.
    variant : Variant
        A variante.
    check : bool
        Só conferir que a árvore reduzida configura a libstdc++.
    out : Path
        A pasta de saída.
    """
    runner = Runner()
    try:
        if check:
            await check_cxx_source(ctx, runner, variant)
            return
        out.mkdir(parents=True, exist_ok=True)
        out = out.resolve()
        await build_libgcc(ctx, runner, variant)
        await build_picolibc(ctx, runner, variant)
        cxx = await build_cxx(ctx, runner, variant)
        await write_stamp(ctx, variant, cxx, out)
    finally:
        runner.stop()


def check_sources(libs_src: Path) -> None:
    """Confere que há a árvore reduzida do GCC e o fonte da picolibc.

    Parameters
    ----------
    libs_src : Path
        A pasta dos fontes.

    Raises
    ------
    LibsError
        Com status 2, se falta alguma das duas pastas.
    """
    if not ((libs_src / "gcc").is_dir() and (libs_src / "picolibc").is_dir()):
        message = f"no reduced GCC tree or picolibc source in {libs_src}"
        raise LibsError(message, USAGE_STATUS)


def make_context(args: argparse.Namespace, variant: Variant) -> Context:
    """Cria o contexto, com a pasta temporária e o ambiente.

    Parameters
    ----------
    args : argparse.Namespace
        Os argumentos lidos.
    variant : Variant
        A variante.

    Returns
    -------
    Context
        O contexto, com o modelo de threads já conferido.
    """
    prefix = Path(os.environ.get("LIBS_PREFIX", DEFAULT_PREFIX)).resolve()
    jobs = int(os.environ.get("LIBS_JOBS") or os.process_cpu_count() or 1)
    work = Path(tempfile.mkdtemp(prefix="libs-build."))
    ctx = Context(prefix, variant.libs_src / "gcc", work, jobs, variant.cmodel)
    if args.threads is not None:
        ctx.env["LIBS_THREADS"] = args.threads
    return ctx


def run(argv: Sequence[str]) -> int:
    """Roda o ``libs-build`` e devolve o status de saída.

    Parameters
    ----------
    argv : Sequence[str]
        Os argumentos, sem o nome do programa.

    Returns
    -------
    int
        O status: 0, 1 para falha do build e 2 para uso errado.
    """
    args = parse_args(argv)
    if args.digest:
        print(digest())
        return 0
    prefix = Path(os.environ.get("LIBS_PREFIX", DEFAULT_PREFIX)).resolve()
    libs_src = Path(os.environ.get("LIBS_SRC", prefix / "libs-src")).resolve()
    work: Path | None = None
    try:
        variant = validate(args, libs_src)
        ctx = make_context(args, variant)
        work = ctx.work
        check_threads(ctx.env)
        check_sources(libs_src)
        asyncio.run(generate(ctx, variant, args.check, Path(args.out)))
    except LibsError as error:
        print(f"libs-build: {error}", file=sys.stderr)
        return error.status
    finally:
        if work and not os.environ.get("LIBS_KEEP_WORK"):
            shutil.rmtree(work, ignore_errors=True)
    return 0
