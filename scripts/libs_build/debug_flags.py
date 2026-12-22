"""Os flags de depuração da libstdc++, com caminhos estáveis."""

import asyncio
from pathlib import Path

from libs_build.context import TUPLE, Context


async def gcc_version(ctx: Context) -> str:
    """Pergunta ao GCC instalado a versão completa.

    Parameters
    ----------
    ctx : Context
        O contexto.

    Returns
    -------
    str
        A saída de ``gcc -dumpfullversion``.
    """
    proc = await asyncio.create_subprocess_exec(
        f"{ctx.tool}-gcc",
        "-dumpfullversion",
        stdout=asyncio.subprocess.PIPE,
    )
    out, _ = await proc.communicate()
    return out.decode().strip()


async def debug_flags(ctx: Context, build: Path, lines: str) -> str:
    """Devolve os flags de depuração para uma pasta de construção.

    Fica igual à construção pré-compilada: o fonte vira
    ``/gcc-src/gcc`` (o GDB da ci-elf o leva ao fonte instalado), a
    pasta de construção, que é aleatória, vira ``/gcc-src/build`` e os
    cabeçalhos da árvore de construção viram os instalados no sysroot.
    O GCC usa o último ``-ffile-prefix-map`` que casa, então os mais
    específicos vêm depois.

    Parameters
    ----------
    ctx : Context
        O contexto.
    build : Path
        A pasta de construção.
    lines : str
        As linhas ``<diretório>;<flags>`` das variantes construídas.

    Returns
    -------
    str
        Os flags, separados por espaço.
    """
    headers = f"{ctx.prefix}/{TUPLE}/include/c++/{await gcc_version(ctx)}"
    flags = [
        "-g",
        f"-ffile-prefix-map={ctx.src}=/gcc-src/gcc",
        f"-ffile-prefix-map={build}=/gcc-src/build",
        f"-ffile-prefix-map={build}/{TUPLE}/libstdc++-v3/include={headers}",
    ]
    for line in lines.splitlines():
        name = line.split(";", 1)[0]
        if name and name != ".":
            where = f"{build}/{TUPLE}/{name}/libstdc++-v3/include"
            flags.append(f"-ffile-prefix-map={where}={headers}")
    return " ".join(flags)
