"""As opções do ``configure`` do GCC que todos os estágios repetem."""

from libs_build.context import TUPLE, Context


def base_options(ctx: Context, threads_option: str) -> list[str]:
    """Devolve as opções da base-gcc, sem o que cada estágio acrescenta.

    Parameters
    ----------
    ctx : Context
        O contexto.
    threads_option : str
        ``--disable-threads`` ou ``--enable-threads=posix``.

    Returns
    -------
    list[str]
        As opções, que terminam em ``--enable-languages=c,c++``.
    """
    return [
        f"--target={TUPLE}",
        f"--prefix={ctx.prefix}",
        "--disable-shared",
        threads_option,
        "--with-system-zlib",
        "--enable-tls",
        "--with-newlib",
        "--with-picolibc",
        f"--with-sysroot={ctx.prefix}/{TUPLE}",
        "--disable-libmudflap",
        "--disable-libssp",
        "--disable-libquadmath",
        "--disable-libgomp",
        "--disable-nls",
        "--disable-tm-clone-registry",
        "--with-arch=rv32i",
        "--with-abi=ilp32",
        "--with-isa-spec=20191213",
        "--enable-languages=c,c++",
    ]
