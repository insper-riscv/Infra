#!/bin/bash
# Checagem da ci-vhdl: o que está dentro da imagem é o que o workflow fixou.
# Ambiente: as variáveis EXPECT_* de check-env do build-image.yml.
set -euo pipefail

# shellcheck source=.github/scripts/image-checks/lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

# Imprime a versão de um pacote do ambiente da análise estática.
static_version() {
  /opt/static-analysis/bin/python -c \
    'import sys, importlib.metadata as m; print(m.version(sys.argv[1]))' "$1"
}

main() {
  local pin name
  expect ghdl "$EXPECT_GHDL" "$(head -n 1 /opt/ghdl/.tag)"
  expect yosys "$EXPECT_YOSYS" "$(head -n 1 /opt/yosys/.tag)"
  expect sby "$EXPECT_SBY" "$(head -n 1 /opt/yosys/.sby.tag)"
  expect yices "$EXPECT_YICES" "$(head -n 1 /opt/yices/.tag)"
  expect bitwuzla "$EXPECT_BITWUZLA" "$(head -n 1 /opt/bitwuzla/.tag)"
  expect tools "$EXPECT_TOOLS" "$(head -n 1 /opt/riscv-tools/.tag)"
  expect plugin "$EXPECT_PLUGIN" \
    "$(head -n 1 /opt/yosys/.ghdl-yosys-plugin.tag)"
  expect uv "$EXPECT_UV" "$(uv --version | cut -d' ' -f2)"
  expect guides "$EXPECT_ORG_GUIDES" "$(head -n 1 /opt/org-guides/.tag)"
  expect shellcheck "$EXPECT_SHELLCHECK" \
    "v$(shellcheck --version | sed -n 's/^version: //p')"
  expect shfmt "$EXPECT_SHFMT" "$(shfmt --version)"
  hadolint --version | grep -F "${EXPECT_HADOLINT#v}"
  expect python "$EXPECT_PYTHON" \
    "$(python3 -c 'import platform; print(platform.python_version())')"
  expect cocotb "$EXPECT_COCOTB" \
    "$(python3 -c 'import cocotb; print(cocotb.__version__)')"
  expect click "$EXPECT_CLICK" "$(python3 -c \
    'import importlib.metadata as m; print(m.version("click"))')"
  for pin in $EXPECT_STATIC_ANALYSIS; do
    name=${pin%%[\[=]*}
    expect "$name" "${pin##*==}" "$(static_version "$name")"
  done
  ghdl --version | head -n 1
  yosys -V | head -n 1
  sby --version
  yices-smt2 --version | head -n 1
  bitwuzla --version
  uv --version
  riscv-tools --help >/dev/null
  ruff --version
}

main "$@"
