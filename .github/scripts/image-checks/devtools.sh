#!/bin/bash
# Checagem da dev_tools: o usuário, o diretório de trabalho e as ferramentas
# de todos os níveis, mais o GTKWave.
set -euo pipefail

# shellcheck source=.github/scripts/image-checks/lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

main() {
  [[ "$(id -un)" == dev ]]
  [[ "$PWD" == /work ]]
  ghdl --version | head -n 1
  sail_riscv_sim --version
  riscv32-unknown-elf-gcc --version | head -n 1
  uv --version
  python3 -c "import cocotb; print(cocotb.__version__)"
  no_missing_libs /opt/gtkwave/bin/gtkwave
  [[ -x /opt/gtkwave/bin/gtkwave ]]
  echo "int main(void){return 0;}" >/tmp/t.c
  gcc /tmp/t.c -o /tmp/t
  /tmp/t
}

main "$@"
