#!/bin/bash
# Lê dos rótulos das últimas imagens dos componentes (GCC, picolibc de RV32 e de
# RV64, Spike, Rust e a base-glibc) o que entra na ci-elf, os nomeia e escreve
# em $GITHUB_OUTPUT o que os estágios seguintes usam, e `suffix`, a parte da
# combinação que vem depois do digest da ci-vhdl. A picolibc tem de ter sido
# compilada com o GCC mais recente e com o mesmo número de variantes dele
# (ambos vazios nas imagens publicadas antes de o número ser gravado); senão
# a compilação dela ainda está por vir. Com algo ainda não publicado escreve
# `missing=true` (um erro numa execução manual).
#
# Ambiente: EVENT, OWNER, LIBS_SET e GH_TOKEN.
set -euo pipefail

here="$(dirname "${BASH_SOURCE[0]}")"
# shellcheck source=.github/scripts/label.sh
source "$here/label.sh"
# shellcheck source=.github/scripts/name-of.sh
source "$here/name-of.sh"
# shellcheck source=.github/scripts/rust-tag.sh
source "$here/rust-tag.sh"
# shellcheck source=.github/scripts/ci-elf-lib.sh
source "$here/ci-elf-lib.sh"

main() {
  local g=https://github.com gcc picolibc spike variants rust audit deny bin
  local pico_gcc pico_variants rv64_gcc rv64_variants tag glibc
  local base="$OWNER/base-picolibc"
  gcc=$(label "$OWNER/base-gcc:latest" riscv-gnu-toolchain.commit)
  picolibc=$(label "$base:latest" picolibc.commit)
  pico_gcc=$(label "$base:latest" riscv-gnu-toolchain.commit)
  pico_variants=$(label "$base:latest" riscv-gnu-toolchain.variants)
  rv64_gcc=$(label "$base-rv64:latest" riscv-gnu-toolchain.commit)
  rv64_variants=$(label "$base-rv64:latest" riscv-gnu-toolchain.variants)
  spike=$(label "$OWNER/base-spike:latest" riscv-isa-sim.commit)
  variants=$(label "$OWNER/base-gcc:latest" riscv-gnu-toolchain.variants)
  rust=$(label "$OWNER/base-rust:latest" rust.version)
  audit=$(label "$OWNER/base-rust:latest" cargo-audit.version)
  deny=$(label "$OWNER/base-rust:latest" cargo-deny.version)
  bin=$(label "$OWNER/base-rust:latest" cargo-binutils.version)
  if [[ -z "$gcc" || -z "$picolibc" || -z "$spike" || -z "$rust"
    || -z "$audit" || -z "$deny" || -z "$bin"
    || "$pico_gcc" != "$gcc" || "$pico_variants" != "$variants"
    || "$rv64_gcc" != "$gcc" || "$rv64_variants" != "$variants" ]]; then
    not_ready
  fi
  tag=$(rust_tag "$rust" "$audit" "$deny" "$bin")
  glibc=$(glibc_ref)
  {
    echo "gcc=$gcc"
    echo "picolibc=$picolibc"
    echo "spike=$spike"
    echo "rust=$rust"
    echo "cargo_audit=$audit"
    echo "cargo_deny=$deny"
    echo "cargo_binutils=$bin"
    echo "rust_tag=$tag"
    echo "variants=$variants"
    echo "glibc=$glibc"
    echo "picolibc_show=$(describe_of $g/picolibc/picolibc "$picolibc")"
    echo "gcc_version=$(gcc_version_of "$gcc")"
    echo "gcc_date=$(release_date_of $g/riscv-collab/riscv-gnu-toolchain \
      "$gcc")"
    echo "spike_release=$(release_of $g/riscv-software-src/riscv-isa-sim \
      "$spike")"
    echo "spike_date=$(commit_date $g/riscv-software-src/riscv-isa-sim \
      "$spike")"
    echo "suffix=$(suffix_of \
      "$(name_of $g/riscv-collab/riscv-gnu-toolchain "$gcc")" \
      "$(name_of $g/picolibc/picolibc "$picolibc")" \
      "$(name_of $g/riscv-software-src/riscv-isa-sim "$spike")" \
      "$variants" "$tag" "$glibc")"
  } >>"$GITHUB_OUTPUT"
}

main "$@"
