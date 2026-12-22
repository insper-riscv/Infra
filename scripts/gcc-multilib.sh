#!/bin/bash
# Imprime a lista das variantes de biblioteca RISC-V no formato da opção do
# GCC --with-multilib-generator (<march>-<mabi>--, separadas por ponto e
# vírgula). O trabalho é do gcc_multilib.py, ao lado deste lançador, que
# explica os eixos das variantes.
#
#   scripts/gcc-multilib.sh                  as duas larguras (RV32, RV64)
#   scripts/gcc-multilib.sh --width 32|64    a lista de uma largura
#   scripts/gcc-multilib.sh --count          quantas variantes (com --width)
set -euo pipefail
here="$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")"
exec python3 -B "$here/gcc_multilib.py" "$@"
