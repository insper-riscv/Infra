"""O estágio da picolibc: a libc e a libm de uma variante, com o meson.

A informação de depuração da picolibc guarda o diretório de construção
e o caminho do fonte relativo a ele, então a saída só é idêntica à da
imagem se os dois forem os mesmos: a construção pré-compilada roda em
``/build/out`` com o fonte em ``/src`` (``../../src``). Aqui o fonte é
uma cópia em ``work/src`` e a pasta de construção é ``work/build/out``,
o que dá o mesmo caminho relativo, e o ``-fdebug-prefix-map`` troca o
diretório de construção por ``/build/out``.
"""

import shutil

from libs_build.context import RV64, TUPLE, Context, Variant
from libs_build.process import Runner, failure

CROSS = """[binaries]
c = ['@TOOL@-gcc', '-nostdlib'@B@]
cpp = ['@TOOL@-g++', '-nostdlib'@B@]
ar = '@TOOL@-ar'
as = '@TOOL@-as'
nm = '@TOOL@-nm'
strip = '@TOOL@-strip'
[host_machine]
system = 'unknown'
cpu_family = 'riscv@WIDTH@'
cpu = 'riscv@WIDTH@'
endian = 'little'
[properties]
c_args = [@ARGS@]
cpp_args = [@ARGS@]
skip_sanity_check = true
[built-in options]
c_link_args = ['-march=@MARCH@', '-mabi=@MABI@'@B@]
"""


def cross_file(ctx: Context, variant: Variant) -> str:
    """Monta o arquivo cross do meson.

    Os ``c_args`` são os da regra de picolibc do riscv-gnu-toolchain e
    os que ``docker/base/picolibc`` passa na construção pré-compilada
    (modelo medlow em toda largura), seguidos do ``-march`` e do
    ``-mabi`` da variante e, em RV64, do ``-mcmodel=medany``. Sem
    multilib a picolibc não passa o ``-march`` e o ``-mabi`` à ligação
    dos crt0, e o ld escolheria a emulação de 32 bits para uma variante
    rv64, então eles vão também em ``c_link_args``.

    Parameters
    ----------
    ctx : Context
        O contexto.
    variant : Variant
        A variante.

    Returns
    -------
    str
        O conteúdo do arquivo.
    """
    gccb = ctx.env.get("LIBS_GCC_B")
    flag = f", '-B{gccb}/'" if gccb else ""
    args = ["'-msave-restore'", "'-fno-common'", "'-mcmodel=medlow'"]
    args += [f"'-march={variant.march}'", f"'-mabi={variant.mabi}'"]
    if variant.width == RV64:
        args.append("'-mcmodel=medany'")
    args.append(f"'-fdebug-prefix-map={ctx.work}/build/out=/build/out'")
    values = {
        "@TOOL@": ctx.tool,
        "@B@": flag,
        "@WIDTH@": str(variant.width),
        "@ARGS@": ", ".join(args),
        "@MARCH@": variant.march,
        "@MABI@": variant.mabi,
    }
    text = CROSS
    for key, value in values.items():
        text = text.replace(key, value)
    return text


async def build_picolibc(
    ctx: Context, runner: Runner, variant: Variant
) -> None:
    """Configura, compila e instala a picolibc em ``work/pico/inst``.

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
        Se o build falha.
    """
    work = ctx.work
    (work / "cross.txt").write_text(cross_file(ctx, variant), encoding="utf-8")
    (work / "build" / "out").mkdir(parents=True)
    (work / "pico").mkdir()
    shutil.copytree(variant.libs_src / "picolibc", work / "src", symlinks=True)
    log = work / "pico.log"
    setup = [
        "meson",
        "setup",
        work / "build" / "out",
        work / "src",
        "--cross-file",
        work / "cross.txt",
        "--buildtype=minsize",
        f"--prefix={work}/pico/inst/{TUPLE}",
        "-Dincludedir=include",
        "-Dlibdir=lib",
        "-Dtests=false",
        "-Dmultilib=false",
        "-Dsystem-libc=false",
        f"-Dspecsdir={work}/pico/specs",
    ]
    ninja = ["ninja", "-C", work / "build" / "out", "-j", str(ctx.threads)]
    status = await runner.run_all(
        [setup, [*ninja, "install"]], work, ctx.env, log
    )
    if status:
        name = f"{variant.march}/{variant.mabi}"
        raise failure(log, 40, f"the picolibc build failed for {name}")
