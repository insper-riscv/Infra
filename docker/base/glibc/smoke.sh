#!/usr/bin/env bash
# Prova que o GCC de Linux compila e liga, para rv32imac/ilp32, rv32gc/ilp32d, rv64imac/lp64 e rv64gc/lp64d,
# um programa C e um C++ (com contêiner e exceção), estático e dinâmico, e confere o ELF de cada um (classe,
# máquina, ABI de ponto flutuante e interpretador do dinâmico), o kernel mínimo da glibc de cada variante e,
# com KERNEL_VERSION, a versão dos cabeçalhos do kernel. Nada é executado.
#
#   KERNEL_VERSION=7.3 PATH=<prefixo>/bin:$PATH docker/base/glibc/smoke.sh
set -euo pipefail

# Globais: tmp (a pasta dos programas e das saídas), fail (conferências que falharam) e as ferramentas do
# compilador.
tmp="$(mktemp -d)"
bash "$(dirname "${BASH_SOURCE[0]}")/programs.sh" "$tmp"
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

# Uma variante: classe, -march, -mabi, interpretador do dinâmico, ABI de ponto flutuante do ELF e o kernel
# mínimo que a glibc dela grava (a nota ABI-tag do libc.so.6).
variant() {
  local class="$1" march="$2" mabi="$3" interp="$4" float="$5" kernel="$6" mode out link libc
  libc="$("$cc" "-march=$march" "-mabi=$mabi" -print-file-name=libc.so.6)"
  check "$march minimum kernel $kernel" grep -q "ABI: $kernel\$" < <("$readelf" -n "$libc")
  for mode in static dynamic; do
    link=()
    [ "$mode" = static ] && link=(-static)
    out="$tmp/$march-$mode-c"
    check "$march $mode C" "$cc" "-march=$march" "-mabi=$mabi" "${link[@]}" -O2 -o "$out" "$tmp/hello.c" -lm
    check "$march $mode C ELF" check_elf "$out" "$class" "$([ "$mode" = static ] || echo "$interp")" "$float"
    out="$tmp/$march-$mode-cpp"
    check "$march $mode C++" "$cxx" "-march=$march" "-mabi=$mabi" "${link[@]}" -O2 -o "$out" "$tmp/hello.cpp"
    check "$march $mode C++ ELF" check_elf "$out" "$class" "$([ "$mode" = static ] || echo "$interp")" "$float"
  done
}

"$cc" --version | head -n 1
# O compilador lista as quatro variantes de biblioteca, e só elas.
check "multilib list" test "$("$cc" -print-multi-lib | grep -c '@')" = 4
# Os cabeçalhos do kernel do sysroot são os da versão pedida (KERNEL_VERSION, por exemplo 7.3), se dada.
if [ -n "${KERNEL_VERSION:-}" ]; then
  version_h="$("$cc" -print-sysroot)/usr/include/linux/version.h"
  check "kernel headers $KERNEL_VERSION" grep -q "LINUX_VERSION_MAJOR ${KERNEL_VERSION%%.*}\$" "$version_h"
  check "kernel headers $KERNEL_VERSION" grep -q "LINUX_VERSION_PATCHLEVEL ${KERNEL_VERSION#*.}\$" "$version_h"
fi
variant ELF32 rv32imac ilp32 /lib/ld-linux-riscv32-ilp32.so.1 soft-float 5.4.0
variant ELF32 rv32gc ilp32d /lib/ld-linux-riscv32-ilp32d.so.1 double-float 5.4.0
variant ELF64 rv64imac lp64 /lib/ld-linux-riscv64-lp64.so.1 soft-float 4.15.0
variant ELF64 rv64gc lp64d /lib/ld-linux-riscv64-lp64d.so.1 double-float 4.15.0

[ "$fail" -eq 0 ] || {
  echo "$fail check(s) failed" >&2
  exit 1
}
echo "ok: C and C++, static and dynamic, link for the four variants"
