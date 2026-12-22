"""O estágio da libgcc e a configuração do GCC que ele compartilha."""

import fnmatch
import os
import shutil
from pathlib import Path

from libs_build.configure import base_options
from libs_build.context import Context, LibsError, Variant
from libs_build.process import Runner, failure
from libs_build.wrappers import write_wrappers

MAX_DEPTH = 5
KEPT = ("libgcc.a", "libgcov.a", "crt*.o")


def gcc_configure(
    ctx: Context, source: Path, extra: list[str]
) -> list[str | Path]:
    """Monta o configure do fonte do GCC com as opções da base-gcc.

    Parameters
    ----------
    ctx : Context
        O contexto.
    source : Path
        O fonte do GCC.
    extra : list[str]
        Argumentos a mais, como ``CFLAGS_FOR_TARGET=...``.

    Returns
    -------
    list[str | Path]
        O comando.
    """
    spec = "--with-specs=%{mabi=lp64*:%{!mcmodel=*:-mcmodel=medany}}"
    return [
        source / "configure",
        *base_options(ctx, "--disable-threads"),
        "--with-multilib-generator=rv32i-ilp32--",
        spec,
        f"--with-build-time-tools={ctx.work}/btt",
        *extra,
    ]


def _make_libgcc(ctx: Context) -> list[str | Path]:
    """Monta o make da libgcc, sem construir o compilador.

    Parameters
    ----------
    ctx : Context
        O contexto.

    Returns
    -------
    list[str | Path]
        O comando.
    """
    wrap = ctx.work / "wrap"
    skipped = ("all-gcc", "maybe-all-gcc", "configure-gcc")
    skipped += ("maybe-configure-gcc",)
    return [
        "make",
        f"-j{ctx.threads}",
        *[f"-o{name}" for name in skipped],
        f"CC_FOR_TARGET={wrap}/wrap-gcc",
        f"GCC_FOR_TARGET={wrap}/wrap-gcc",
        f"AR_FOR_TARGET={wrap}/wrap-ar",
        f"RANLIB_FOR_TARGET={wrap}/wrap-ranlib",
        f"NM_FOR_TARGET={ctx.tool}-nm",
        f"COMPILER_NM_FOR_TARGET={ctx.tool}-nm",
        "all-target-libgcc",
    ]


def _collect(build: Path, mabi: str, dest: Path) -> None:
    """Copia a libgcc, a libgcov e os crt construídos para ``dest``.

    Parameters
    ----------
    build : Path
        A pasta de construção.
    mabi : str
        O ABI da variante.
    dest : Path
        A pasta que recebe os arquivos.
    """
    where = f"*/ondemand/{mabi}/libgcc/*"
    for folder, dirs, files in os.walk(build):
        depth = len(Path(folder).relative_to(build).parts)
        if depth >= MAX_DEPTH - 1:
            dirs.clear()
        for name in files:
            path = Path(folder) / name
            if fnmatch.fnmatch(str(path), where) and any(
                fnmatch.fnmatch(name, kept) for kept in KEPT
            ):
                shutil.copy2(path, dest / name)


async def build_libgcc(ctx: Context, runner: Runner, variant: Variant) -> None:
    """Constrói a libgcc e os crt da variante em ``work/gccb``.

    Eles ficam na frente dos do GCC instalado (``LIBS_GCC_B``) para a
    picolibc e a libstdc++. Sem o suporte na imagem, fica a libgcc do
    GCC instalado.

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
        Se o build falha ou não deixa a ``libgcc.a``.
    """
    gccb = ctx.work / "gccb"
    gccb.mkdir()
    support = variant.libs_src / "gcc-support"
    if not support.is_dir():
        return
    build = ctx.work / "libgcc" / "build"
    build.mkdir(parents=True)
    if not (ctx.work / "wrap").is_dir():
        write_wrappers(ctx)
    ctx.env["CXX_SYNTH_LINE"] = (
        f"ondemand/{variant.mabi};@march={variant.march}@mabi={variant.mabi}"
    )
    # Os caminhos do DWARF saem iguais aos da libgcc da imagem.
    flags = f"-Os -ffile-prefix-map={ctx.src}=/src/gcc"
    flags += f" -ffile-prefix-map={build}=/build/gcc"
    log = ctx.work / "libgcc.log"
    env = {**ctx.env, "LIBS_THREADS": "single"}
    status = await runner.run(
        gcc_configure(ctx, ctx.src, [f"CFLAGS_FOR_TARGET={flags}"]),
        build,
        env,
        log,
    )
    if not status:
        (build / "gcc").mkdir(exist_ok=True)
        shutil.copytree(
            support, build / "gcc", symlinks=True, dirs_exist_ok=True
        )
        status = await runner.run(_make_libgcc(ctx), build, env, log)
    name = f"{variant.march}/{variant.mabi}"
    if status:
        raise failure(log, 40, f"the libgcc build failed for {name}")
    _collect(build, variant.mabi, gccb)
    if not (gccb / "libgcc.a").exists():
        raise LibsError(f"no libgcc.a for {name} after the build")
    ctx.env["LIBS_GCC_B"] = str(gccb)
