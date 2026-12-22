#!/bin/bash
# Checagem da ci-act4: o ACT4 e o Sail que o workflow fixou e as ferramentas
# dos níveis de baixo.
# Ambiente: EXPECT_ACT4.
set -euo pipefail

# shellcheck source=.github/scripts/image-checks/lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

main() {
  expect act4 "$EXPECT_ACT4" "$(head -n 1 /opt/riscv-foundation/act4/.tag)"
  echo "act4 $(tail -n 1 /opt/riscv-foundation/act4/.tag)"
  sail_riscv_sim --version
  no_missing_libs /opt/riscv-foundation/sail/bin/sail_riscv_sim
  ghdl --version | head -n 1
  riscv32-unknown-elf-gcc --version | head -n 1
  uv --version
}

main "$@"
