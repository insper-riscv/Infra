#!/bin/bash
# Teste da depuração na imagem ci-elf: gera as bibliotecas de uma variante,
# compila um programa C++, para no simulador dentro de memcpy e printf
# (picolibc), de funções da libstdc++ e da libsupc++ e de uma da libgcc e
# confere que o GDB lista o código fonte de cada uma.
#
#   tests/libs-gdb.sh [<march>:<mabi>]
#
#   march:mabi  a variante (padrão rv32imc_zmmul_zca:ilp32)
#
# Variáveis: LIBS_BUILD (o comando, padrão libs-build, ou bash
# scripts/libs-build.sh) e LIBS_PREFIX (o prefixo do GCC).
set -euo pipefail

prefix="${LIBS_PREFIX:-/opt/riscv-foundation/riscv32-elf}"
read -ra libs_build <<<"${LIBS_BUILD:-libs-build}"
tool="$prefix/bin/riscv32-unknown-elf"
# Onde o picolibc.ld põe a flash e a RAM, que o simulador só tem se pedir.
SIM_MEMORY="--memory-region 0x10000000,0x1000000"
SIM_MEMORY+=" --memory-region 0x20000000,0x1000000"
readonly SIM_MEMORY
work=""
# As funções em que o programa para: picolibc, libstdc++ e libgcc.
readonly FUNCTIONS=(memcpy _M_replace __cxa_throw __udivdi3 printf)

# Imprime a mensagem no stderr e termina com status 1.
fail() {
  echo "FAIL: $1" >&2
  exit 1
}

# Escreve o programa que chama cada função de FUNCTIONS.
write_program() {
  printf '%s\n' '#include <cstdio>' '#include <cstring>' '#include <string>' \
    'extern "C" int getentropy(void *, unsigned long) { return -1; }' \
    'volatile unsigned long long num = 1000ull, den = 7ull;' \
    'volatile unsigned len = 24;' \
    'int main() {' '  char a[64] = "source-level debugging", b[64];' \
    '  std::memcpy(b, a, len);' \
    '  std::string s(b);' '  s.replace(1, 2, s.c_str() + 3, 9);' \
    '  try { throw len; } catch (unsigned) {}' \
    '  std::printf("%s %llu\n", s.c_str(), num / den);' '  return 0;' '}' \
    >"$work/p.cc"
}

# O modelo do simulador para o -march $1 de RV32: sem ele o simulador é um
# RV32I e instruções de M ou C dão SIGILL.
sim_model() {
  local march="$1" model
  [[ "$march" =~ ^rv32([ie])([a-z]*) ]] || fail "the simulator is RV32 only"
  model="RV32${BASH_REMATCH[1]^^}"
  [[ "${BASH_REMATCH[2]}" != *m* && "$march" != *_zmmul* ]] || model+=M
  [[ "${BASH_REMATCH[2]}" != *c* && "$march" != *_zca* ]] || model+=C
  echo "$model"
}

# Para em cada função e confere a listagem do fonte. Argumentos: o ELF e o
# -march.
check_listings() {
  local model
  local elf="$1" fn out
  model="$(sim_model "$2")"
  for fn in "${FUNCTIONS[@]}"; do
    out="$("$tool-gdb" -batch -ex "target sim --model $model $SIM_MEMORY" \
      -ex load -ex "break $fn" \
      -ex run -ex list "$elf" 2>&1)" || fail "gdb failed at $fn: $out"
    grep -qE "^Breakpoint 1, " <<<"$out" || fail "no stop in $fn: $out"
    grep -qE "No such file|Source file is more recent" <<<"$out" \
      && fail "no source for $fn: $out"
    grep -qE "^[0-9]+[[:space:]]" <<<"$out" || fail "no listing for $fn: $out"
    echo "ok    stopped in $fn and listed $(
      sed -n 's/.* at \(.*\)/\1/p' <<<"$out" | head -n 1
    )"
  done
}

main() {
  local variant="${1:-rv32imc_zmmul_zca:ilp32}" march mabi out
  march="${variant%%:*}" mabi="${variant##*:}"
  work="$(mktemp -d /tmp/libs-gdb.XXXXXX)"
  trap 'rm -rf "$work"' EXIT
  out="$work/lib"
  "${libs_build[@]}" --march "$march" --mabi "$mabi" \
    --width "$(sed -E 's/^rv([0-9]+).*/\1/' <<<"$march")" --out "$out"
  write_program
  "$tool-g++" "-march=$march" "-mabi=$mabi" -g -O0 --specs=picolibcpp.specs \
    --oslib=semihost -isystem "$out/include" "-B$out/" "-L$out" \
    "-T$prefix/riscv32-unknown-elf/lib/picolibcpp.ld" \
    -Wl,--defsym=__flash_size=16M -Wl,--defsym=__ram_size=4M "$work/p.cc" \
    -o "$work/p.elf"
  check_listings "$work/p.elf" "$march"
}

main "$@"
