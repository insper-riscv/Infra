# /// script
# requires-python = ">=3.14"
# dependencies = []
# ///
"""Imprime a lista das variantes de biblioteca RISC-V do GCC.

O formato é o da opção ``--with-multilib-generator`` do GCC,
``<march>-<mabi>--``, com as variantes separadas por ponto e vírgula.
O GCC de ``docker/base/gcc`` é construído com esta lista, e a picolibc
segue as variantes que esse GCC informa.

Uma variante é uma escolha em cada eixo, com os ABIs que a escolha
permite:

- largura: 32 bits (RV32) ou 64 bits (RV64);
- base: I (32 registradores) ou E (16 registradores);
- multiplicação: nenhuma, Zmmul (só multiplicar) ou M (com dividir);
- float: nenhum, F, ou F e D;
- A, C e B: sem ou com a atômica, a compacta e o grupo Zba, Zbb e Zbs.

Para RV32 os ABIs são ilp32, ilp32f, ilp32d e ilp32e, e para RV64 são
lp64, lp64f, lp64d e lp64e. O ABI simples vale para a base I com
qualquer float, o ABI f exige F e o ABI d exige D, e a base E permite só
o ABI e, sem D.

    gcc-multilib.sh                  as duas larguras (RV32, RV64)
    gcc-multilib.sh --width 32|64    a lista de uma largura
    gcc-multilib.sh --count          quantas variantes (com --width)
"""

import argparse
import itertools
from collections.abc import Iterator, Sequence

RV32 = 32
B_GROUP = "_zba_zbb_zbs"


def abis_of(width: int, base: str, fp: str) -> list[str]:
    """Devolve os ABIs de uma base e de um float.

    Parameters
    ----------
    width : int
        A largura, 32 ou 64.
    base : str
        ``i`` ou ``e``.
    fp : str
        ``""``, ``f`` ou ``fd``.

    Returns
    -------
    list[str]
        Os ABIs, vazio para a base E com D.
    """
    prefix = "ilp32" if width == RV32 else "lp64"
    if base == "e":
        return [] if fp == "fd" else [f"{prefix}e"]
    letters = {"": "", "f": "f", "fd": "fd"}[fp]
    return [prefix, *(f"{prefix}{x}" for x in letters)]


def variants_of(width: int) -> Iterator[str]:
    """Gera as variantes de uma largura, na ordem do GCC.

    A, C e B variam nessa ordem, A mais devagar.

    Parameters
    ----------
    width : int
        A largura, 32 ou 64.

    Yields
    ------
    str
        Cada variante, no formato ``<march>-<mabi>--``.
    """
    mults = (("", ""), ("_zmmul", ""), ("m", "m"))
    for base, (mul, m), fp in itertools.product("ie", mults, ("", "f", "fd")):
        z = "_zmmul" if mul == "_zmmul" else ""
        abis = abis_of(width, base, fp)
        for a, c, b in itertools.product(("", "a"), ("", "c"), ("", B_GROUP)):
            arch = f"rv{width}{base}{m}{a}{fp}{c}{b}{z}"
            for abi in abis:
                yield f"{arch}-{abi}--"


def main(argv: Sequence[str] | None = None) -> None:
    """Lê os argumentos e imprime a lista ou a contagem.

    Parameters
    ----------
    argv : Sequence[str] or None, optional
        Os argumentos, por padrão os da linha de comando.
    """
    parser = argparse.ArgumentParser(prog="gcc-multilib.sh")
    parser.add_argument("--width", type=int, choices=(32, 64))
    parser.add_argument("--count", action="store_true")
    args = parser.parse_args(argv)
    widths = [args.width] if args.width else [32, 64]
    variants = [v for width in widths for v in variants_of(width)]
    print(len(variants) if args.count else ";".join(variants))


if __name__ == "__main__":
    main()
