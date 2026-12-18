#!/usr/bin/env bash
# Teste da depuração na imagem ci-elf: gera as bibliotecas de uma variante,
# compila um programa C++, para no simulador dentro de memcpy e printf (picolibc),
# de uma função da libstdc++ e de uma da libgcc e confere que o GDB lista o
# código fonte de cada uma.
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
work=""
# As funções em que o programa para: picolibc, libstdc++ e libgcc.
readonly FUNCTIONS=(memcpy printf _M_replace_cold __udivdi3)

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
    '  std::printf("%s %llu\n", s.c_str(), num / den);' '  return 0;' '}' \
    >"$work/p.cc"
}

# Para em cada função e confere a listagem do fonte. Argumento: o ELF.
check_listings() {
  local elf="$1" fn out
  for fn in "${FUNCTIONS[@]}"; do
    out="$("$tool-gdb" -batch -ex 'target sim' -ex load -ex "break $fn" \
      -ex run -ex list "$elf" 2>&1)" || fail "gdb failed at $fn: $out"
    grep -qE "^Breakpoint 1, " <<<"$out" || fail "no stop in $fn: $out"
    grep -qE "No such file|Source file is more recent" <<<"$out" \
      && fail "no source for $fn: $out"
    grep -qE "^[0-9]+[[:space:]]" <<<"$out" || fail "no listing for $fn: $out"
    echo "ok    stopped in $fn and listed $(sed -n 's/.* at \(.*\)/\1/p' <<<"$out" \
      | head -n 1)"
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
  check_listings "$work/p.elf"
}

main "$@"
