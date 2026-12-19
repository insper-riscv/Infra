#!/bin/bash
# Prova que o GCC de Linux compila e liga, para rv32imac/ilp32, rv32gc/ilp32d,
# rv64imac/lp64 e rv64gc/lp64d, um programa C e um C++ (com contêiner e
# exceção), estático e dinâmico, e confere o ELF de cada um (classe, máquina,
# ABI de ponto flutuante e interpretador do dinâmico), o kernel mínimo da glibc
# de cada variante e, com KERNEL_VERSION, a versão dos cabeçalhos do kernel.
# Nada é executado.
#
#   KERNEL_VERSION=7.3 PATH=<prefixo>/bin:$PATH docker/base/glibc/smoke.sh
set -euo pipefail

# Globais: tmp (a pasta dos programas e das saídas), fail (conferências que
# falharam) e as ferramentas do compilador.
tmp=""
fail=0
readonly cc=riscv64-unknown-linux-gnu-gcc
readonly cxx=riscv64-unknown-linux-gnu-g++
readonly readelf=riscv64-unknown-linux-gnu-readelf
# check, check_elf e check_min_kernel estão em smoke-lib.sh.
# shellcheck source=docker/base/glibc/smoke-lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/smoke-lib.sh"

# Uma variante: classe, -march, -mabi, interpretador do dinâmico, ABI de ponto
# flutuante do ELF e o kernel mínimo que a glibc dela grava.
variant() {
  local class="$1" march="$2" mabi="$3" interp="$4" float="$5" kernel="$6"
  local mode out link libc want
  libc="$("$cc" "-march=$march" "-mabi=$mabi" -print-file-name=libc.so.6)"
  check "$march minimum kernel $kernel" check_min_kernel "$libc" "$kernel"
  for mode in static dynamic; do
    link=() want="$interp"
    if [[ "$mode" = static ]]; then link=(-static) want=""; fi
    out="$tmp/$march-$mode-c"
    check "$march $mode C" "$cc" "-march=$march" "-mabi=$mabi" "${link[@]}" \
      -O2 -o "$out" "$tmp/hello.c" -lm
    check "$march $mode C ELF" check_elf "$out" "$class" "$want" "$float"
    out="$tmp/$march-$mode-cpp"
    check "$march $mode C++" "$cxx" "-march=$march" "-mabi=$mabi" \
      "${link[@]}" -O2 -o "$out" "$tmp/hello.cpp"
    check "$march $mode C++ ELF" check_elf "$out" "$class" "$want" "$float"
  done
}

# Os cabeçalhos do kernel do sysroot são os da versão pedida (KERNEL_VERSION,
# por exemplo 7.3), se dada.
check_headers() {
  local header
  [[ -n "${KERNEL_VERSION:-}" ]] || return 0
  header="$("$cc" -print-sysroot)/usr/include/linux/version.h"
  check "kernel headers $KERNEL_VERSION" grep -q \
    "LINUX_VERSION_MAJOR ${KERNEL_VERSION%%.*}\$" "$header"
  check "kernel headers $KERNEL_VERSION" grep -q \
    "LINUX_VERSION_PATCHLEVEL ${KERNEL_VERSION#*.}\$" "$header"
}

main() {
  local listed
  tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp"' EXIT
  bash "$(dirname "${BASH_SOURCE[0]}")/programs.sh" "$tmp"
  "$cc" --version | head -n 1
  # O compilador lista as quatro variantes de biblioteca, e só elas.
  listed="$("$cc" -print-multi-lib | grep -c '@')" || true
  check "multilib list" grep -qx 4 <<<"$listed"
  check_headers
  variant ELF32 rv32imac ilp32 /lib/ld-linux-riscv32-ilp32.so.1 \
    soft-float 5.4.0
  variant ELF32 rv32gc ilp32d /lib/ld-linux-riscv32-ilp32d.so.1 \
    double-float 5.4.0
  variant ELF64 rv64imac lp64 /lib/ld-linux-riscv64-lp64.so.1 \
    soft-float 4.15.0
  variant ELF64 rv64gc lp64d /lib/ld-linux-riscv64-lp64d.so.1 \
    double-float 4.15.0

  ((fail == 0)) || {
    echo "$fail check(s) failed" >&2
    exit 1
  }
  echo "ok: C and C++, static and dynamic, link for the four variants"
}

main "$@"
