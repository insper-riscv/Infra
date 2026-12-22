#!/bin/bash
# Checagem da ci-elf: os commits e as versões que o workflow fixou, o GCC com
# a picolibc, a libgcc, a libc e a libstdc++ de cada variante que a imagem
# traz, o Spike sem o módulo de depuração no endereço 0 e o Rust.
# Ambiente: as variáveis EXPECT_* de check-env do build-image.yml.
set -euo pipefail

# shellcheck source=.github/scripts/image-checks/lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
elf=/opt/riscv-foundation/riscv32-elf
gcc=riscv32-unknown-elf-gcc

# Imprime as flags de uma linha do -print-multi-lib (a parte depois do `;`,
# com `@` no lugar de ` -`).
flags_of() {
  sed 's/^[^;]*;//; s/@/ -/g' <<<"$1"
}

# Imprime as variantes cuja libc e libstdc++ a imagem traz pré-compiladas:
# as de .libs-set (RV32) e .libs-set-rv64 (vazio nos conjuntos default e
# act4); sem esses arquivos (uma picolibc antiga), todas.
prebuilt_variants() {
  cat "$elf/.libs-set" "$elf/.libs-set-rv64" 2>/dev/null \
    || "$gcc" -print-multi-lib
}

# Confere a libgcc de toda variante (só quando a imagem as guarda todas) e a
# libc e a libstdc++ das pré-compiladas.
check_libraries() {
  local line v
  if [[ ! -e $elf/.libgcc-root-only ]]; then
    while read -r line; do
      read -ra v <<<"$(flags_of "$line")"
      [[ -s "$("$gcc" "${v[@]}" -print-libgcc-file-name)" ]] || exit 1
    done < <("$gcc" -print-multi-lib)
  fi
  while read -r line; do
    read -ra v <<<"$(flags_of "$line")"
    [[ -s "$("$gcc" "${v[@]}" --specs=picolibc.specs \
      -print-file-name=libc.a)" ]] || exit 1
    [[ -s "$(riscv32-unknown-elf-g++ "${v[@]}" --specs=picolibc.specs \
      -print-file-name=libstdc++.a)" ]] || exit 1
  done < <(prebuilt_variants)
  echo "pre-built library variants: $(prebuilt_variants | wc -l)"
}

main() {
  local out
  expect gcc "$EXPECT_GCC" "$(head -n 1 $elf/.tag)"
  expect picolibc "$EXPECT_PICOLIBC" "$(head -n 1 $elf/.picolibc.tag)"
  expect picolibc-rv64 "$EXPECT_PICOLIBC" \
    "$(head -n 1 $elf/.picolibc-rv64.tag)"
  expect spike "$EXPECT_SPIKE-debug-start" \
    "$(head -n 1 /opt/riscv-foundation/spike/.tag)"
  expect rust "$EXPECT_RUST" "$(sed -n 1p /opt/rust/.tag)"
  expect cargo-audit "$EXPECT_CARGO_AUDIT" "$(sed -n 2p /opt/rust/.tag)"
  expect cargo-deny "$EXPECT_CARGO_DENY" "$(sed -n 3p /opt/rust/.tag)"
  expect cargo-binutils "$EXPECT_CARGO_BINUTILS" \
    "$(sed -n 4p /opt/rust/.tag)"
  cargo fmt --version
  cargo clippy --version
  cargo audit --version
  cargo deny --version
  rustup target list --installed
  clang-format --version
  clang-tidy --version | head -n 2
  ghdl --version | head -n 1
  "$gcc" --version | head -n 1
  "$gcc" --specs=picolibc.specs -E -x c /dev/null -o /dev/null
  echo "library variants: $("$gcc" -print-multi-lib | wc -l)"
  if [[ -n "$EXPECT_VARIANTS" ]]; then
    expect variants "$EXPECT_VARIANTS" "$("$gcc" -print-multi-lib | wc -l)"
  fi
  check_libraries
  out=$(spike --isa=rv32i -m0x0:0x10000 --pc=0 --disable-dtb /dev/null 2>&1 \
    || true)
  if grep -q overlap <<<"$out"; then
    echo "Spike still places its debug module at address 0"
    exit 1
  fi
  python3 -c "import cocotb; print(cocotb.__version__)"
}

main "$@"
