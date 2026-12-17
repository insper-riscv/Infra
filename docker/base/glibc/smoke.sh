#!/usr/bin/env bash
# Prova que o GCC de Linux compila e liga, para rv32imac/ilp32, rv32gc/ilp32d, rv64imac/lp64 e rv64gc/lp64d,
# um programa C e um C++ (com contêiner e exceção), estático e dinâmico, e confere o ELF de cada um (classe,
# máquina, ABI de ponto flutuante e interpretador do dinâmico). Nada é executado.
#
#   PATH=<prefixo>/bin:$PATH docker/base/glibc/smoke.sh [<pasta de hello.c e hello.cpp>]
set -euo pipefail

# Globais: src (a pasta dos programas), tmp (a pasta de saída), fail (conferências que falharam) e as
# ferramentas do compilador.
src="${1:-$(dirname "${BASH_SOURCE[0]}")}"
tmp="$(mktemp -d)"
fail=0
cc=riscv64-unknown-linux-gnu-gcc
cxx=riscv64-unknown-linux-gnu-g++
readelf=riscv64-unknown-linux-gnu-readelf
trap 'rm -rf "$tmp"' EXIT

# Conta e imprime a falha, sem interromper as demais conferências.
check() {
  local what="$1"
  shift
  "$@" || {
    echo "FAIL: $what" >&2
    fail=$((fail + 1))
  }
}

# Confere um ELF: classe, máquina RISC-V, ABI de ponto flutuante e interpretador (vazio no estático).
# Argumentos: arquivo, classe (ELF32 ou ELF64), interpretador, ABI de ponto flutuante do readelf.
check_elf() {
  local header program
  header="$("$readelf" -h "$1")"
  program="$("$readelf" -l "$1")"
  grep -q "Class: *$2" <<<"$header" \
    && grep -q "Machine: *RISC-V" <<<"$header" \
    && grep -q "Flags:.*$4 ABI" <<<"$header" \
    && [ "$(grep -o "Requesting program interpreter: [^]]*" <<<"$program")" = "${3:+Requesting program interpreter: $3}" ]
}

# Uma variante: classe, -march, -mabi, interpretador do dinâmico e ABI de ponto flutuante do ELF.
variant() {
  local class="$1" march="$2" mabi="$3" interp="$4" float="$5" mode out link
  for mode in static dynamic; do
    link=()
    [ "$mode" = static ] && link=(-static)
    out="$tmp/$march-$mode-c"
    check "$march $mode C" "$cc" "-march=$march" "-mabi=$mabi" "${link[@]}" -O2 -o "$out" "$src/hello.c" -lm
    check "$march $mode C ELF" check_elf "$out" "$class" "$([ "$mode" = static ] || echo "$interp")" "$float"
    out="$tmp/$march-$mode-cpp"
    check "$march $mode C++" "$cxx" "-march=$march" "-mabi=$mabi" "${link[@]}" -O2 -o "$out" "$src/hello.cpp"
    check "$march $mode C++ ELF" check_elf "$out" "$class" "$([ "$mode" = static ] || echo "$interp")" "$float"
  done
}

"$cc" --version | head -n 1
# O compilador lista as quatro variantes de biblioteca, e só elas.
check "multilib list" test "$("$cc" -print-multi-lib | grep -c '@')" = 4
variant ELF32 rv32imac ilp32 /lib/ld-linux-riscv32-ilp32.so.1 soft-float
variant ELF32 rv32gc ilp32d /lib/ld-linux-riscv32-ilp32d.so.1 double-float
variant ELF64 rv64imac lp64 /lib/ld-linux-riscv64-lp64.so.1 soft-float
variant ELF64 rv64gc lp64d /lib/ld-linux-riscv64-lp64d.so.1 double-float

[ "$fail" -eq 0 ] || {
  echo "$fail check(s) failed" >&2
  exit 1
}
echo "ok: C and C++, static and dynamic, link for the four variants"
