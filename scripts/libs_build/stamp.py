"""A saída de ``libs-build``: os arquivos e o ``stamp.json``."""

import asyncio
import hashlib
import json
import shutil
from pathlib import Path

from libs_build.context import TUPLE, Context, LibsError, Variant
from libs_build.cxx import CxxOutput

CXX_ARCHIVES = ("libstdc++.a", "libsupc++.a", "libstdc++exp.a")


def _copy_files(folder: Path, patterns: tuple[str, ...], out: Path) -> None:
    """Copia para ``out`` os arquivos de ``folder`` pelos padrões.

    Parameters
    ----------
    folder : Path
        A pasta de origem.
    patterns : tuple[str, ...]
        Os padrões de nome.
    out : Path
        O destino.
    """
    for pattern in patterns:
        for path in sorted(folder.glob(pattern)):
            if path.exists():
                shutil.copy(path, out / path.name)


def copy_outputs(ctx: Context, cxx: CxxOutput, out: Path) -> None:
    """Copia para ``out`` os arquivos que o Tools usa.

    São todas as ``.a``, os crt0 e os ``.ld`` da picolibc (para
    ``--oslib=semihost`` também), a libgcc e, em ``out/include``, os
    cabeçalhos de C++ da variante (``bits/c++config.h`` e os demais),
    que o g++ só tem no sysroot para as variantes pré-compiladas.

    Parameters
    ----------
    ctx : Context
        O contexto.
    cxx : CxxOutput
        Onde ficam os ``.a`` e os cabeçalhos da libstdc++.
    out : Path
        A pasta de saída.

    Raises
    ------
    LibsError
        Se a picolibc não deixou o ``libc.a`` e o ``picolibc.ld``.
    """
    _copy_files(
        ctx.work / "pico" / "inst" / TUPLE / "lib", ("*.a", "*.o", "*.ld"), out
    )
    _copy_files(ctx.work / "gccb", ("*",), out)
    (out / "include").mkdir(exist_ok=True)
    shutil.copytree(
        cxx.include / "bits", out / "include" / "bits", symlinks=True
    )
    if (cxx.include / "ext").is_dir():
        shutil.copytree(
            cxx.include / "ext", out / "include" / "ext", symlinks=True
        )
    _copy_files(cxx.lib, CXX_ARCHIVES, out)
    for name in ("libc.a", "picolibc.ld"):
        if not (out / name).is_file() or not (out / name).stat().st_size:
            raise LibsError("the picolibc build left no libc.a or picolibc.ld")


def sha256_object(out: Path) -> dict[str, str]:
    """Calcula o sha256 de cada ``.a`` de ``out``.

    Parameters
    ----------
    out : Path
        A pasta de saída.

    Returns
    -------
    dict[str, str]
        O nome de cada ``.a`` e o sha256 dele.
    """
    return {
        path.name: hashlib.sha256(path.read_bytes()).hexdigest()
        for path in sorted(out.glob("*.a"))
    }


def _first_line(path: Path) -> str:
    """Lê a primeira linha de um arquivo, sem a quebra de linha.

    Parameters
    ----------
    path : Path
        O arquivo.

    Returns
    -------
    str
        A primeira linha, vazia se o arquivo está vazio.
    """
    lines = path.read_text(encoding="utf-8").splitlines()
    return lines[0] if lines else ""


async def write_stamp(
    ctx: Context, variant: Variant, cxx: CxxOutput, out: Path
) -> None:
    """Copia a saída e escreve o ``stamp.json``.

    O stamp tem a chave de cache do Tools (march, mabi, width e os
    commits da picolibc e do GCC, que vêm dos ``.tag`` do prefixo) e o
    sha256 de cada ``.a``.

    Parameters
    ----------
    ctx : Context
        O contexto.
    variant : Variant
        A variante.
    cxx : CxxOutput
        Onde ficam os ``.a`` e os cabeçalhos da libstdc++.
    out : Path
        A pasta de saída.
    """
    copy_outputs(ctx, cxx, out)
    proc = await asyncio.create_subprocess_exec(
        f"{ctx.tool}-gcc",
        "-dumpfullversion",
        stdout=asyncio.subprocess.PIPE,
    )
    version, _ = await proc.communicate()
    prefix = ctx.prefix
    stamp = {
        "picolibc_commit": _first_line(prefix / ".picolibc.tag"),
        "gcc_commit": _first_line(prefix / ".tag"),
        "gcc_version": version.decode().strip(),
        "march": variant.march,
        "mabi": variant.mabi,
        "width": variant.width,
        "threads": ctx.env.get("LIBS_THREADS", "single"),
        "flags": f"-Os -g -mcmodel={variant.cmodel}"
        " -msave-restore -fno-common",
        "sources": {
            "../../src": f"{prefix}/libs-src/picolibc",
            "/gcc-src/gcc": f"{prefix}/libs-src/gcc",
            "/src/gcc": f"{prefix}/libs-src/gcc",
        },
        "sha256": sha256_object(out),
    }
    text = json.dumps(stamp, indent=2, ensure_ascii=False)
    (out / "stamp.json").write_text(text + "\n", encoding="utf-8")
