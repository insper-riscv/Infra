"""Ponto de entrada de ``python3 -m libs_build <ferramenta>``."""

import sys

from libs_build import cli, cxx_libs, gcc_support

TOOLS = {
    "libs-build": cli.run,
    "cxx-libs": cxx_libs.run,
    "gcc-support": gcc_support.run,
}


def main() -> int:
    """Roda a ferramenta pedida e devolve o status de saída.

    Returns
    -------
    int
        O status da ferramenta, ou 2 se o nome é desconhecido.
    """
    name = sys.argv[1] if len(sys.argv) > 1 else ""
    if name not in TOOLS:
        print(f"usage: libs_build {'|'.join(TOOLS)} ...", file=sys.stderr)
        return 2
    return TOOLS[name](sys.argv[2:])


if __name__ == "__main__":
    sys.exit(main())
