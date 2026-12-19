#!/usr/bin/env bash
# Teste do libs-build na imagem ci-elf: para variantes fora do conjunto
# pré-compilado, gera as bibliotecas e compila e liga um programa C e um C++
# (contêiner e exceção) só com elas, com os flags que o Tools passa:
# -isystem <out>/include, -B <out>/ e -L <out>. Numa imagem sem
# libs-src/gcc-support a libgcc é a do GCC instalado, e não a de <out>.
#
#   tests/libs-build-link.sh [<march>:<mabi>...]
#
#   march:mabi  variantes a testar (padrão rv32imc_zmmul_zca:ilp32 e
#               rv64imc_zmmul_zca:lp64, fora dos conjuntos act4)
#
# Variáveis: LIBS_BUILD (o comando, padrão libs-build, ou bash
# scripts/libs-build.sh) e LIBS_PREFIX (o prefixo do GCC).
set -euo pipefail

prefix="${LIBS_PREFIX:-/opt/riscv-foundation/riscv32-elf}"
read -ra libs_build <<<"${LIBS_BUILD:-libs-build}"
tool="$prefix/bin/riscv32-unknown-elf"
work=""

# Imprime a mensagem no stderr e termina com status 1.
fail() {
  echo "FAIL: $1" >&2
  exit 1
}

# Compila e liga $2 (C ou C++) para march $3 e mabi $4 só com as bibliotecas e
# cabeçalhos de $1, e confere no .map que a libc (e a libstdc++) são as de $1.
link_program() {
  local out="$1" src="$2" march="$3" mabi="$4" cc="$tool-gcc"
  local libs=(libc.a libsemihost.a)
  [[ ! -d "${LIBS_SRC:-$prefix/libs-src}/gcc-support" ]] || libs+=(libgcc.a)
  local specs=picolibc.specs lib script=()
  if [[ "$src" == *.cc ]]; then
    # O picolibc.ld descarta o .eh_frame, então C++ pede o picolibcpp.ld.
    cc="$tool-g++" specs=picolibcpp.specs libs+=(libstdc++.a)
    script=("-T$prefix/riscv32-unknown-elf/lib/picolibcpp.ld")
  fi
  "$cc" "-march=$march" "-mabi=$mabi" "--specs=$specs" --oslib=semihost \
    "${script[@]}" \
    -isystem "$out/include" "-B$out/" "-L$out" -Wl,--defsym=__flash_size=16M \
    -Wl,--defsym=__ram_size=4M "-Wl,-Map=$work/link.map" "$src" \
    -o "$work/a.elf" || fail "$march/$mabi: ${src##*/} does not link"
  for lib in "${libs[@]}"; do
    grep -qF "$out/$lib" "$work/link.map" \
      || fail "$march/$mabi: ${src##*/} did not use the generated $lib"
  done
}

main() {
  local variants=("$@") v march mabi out
  [[ "${#variants[@]}" -gt 0 ]] \
    || variants=(rv32imc_zmmul_zca:ilp32 rv64imc_zmmul_zca:lp64)
  work="$(mktemp -d /tmp/libs-build-link.XXXXXX)"
  trap 'rm -rf "$work"' EXIT
  # O popcount de 64 bits chama a libgcc nas variantes sem Zbb.
  printf '%s\n' 'volatile long long n = 1;' \
    'int main(void) { return __builtin_popcountll(n) != 1; }' >"$work/m.c"
  printf '%s\n' '#include <string>' '#include <vector>' \
    'extern "C" int getentropy(void *, unsigned long) { return -1; }' \
    'int main() { std::vector<std::string> v{"a"};' \
    '  try { throw 1; } catch (int) {} return (int)v.size(); }' >"$work/m.cc"
  for v in "${variants[@]}"; do
    march="${v%%:*}" mabi="${v##*:}" out="$work/${v/:/-}"
    "${libs_build[@]}" --march "$march" --mabi "$mabi" \
      --width "$(sed -E 's/^rv([0-9]+).*/\1/' <<<"$march")" --out "$out"
    link_program "$out" "$work/m.c" "$march" "$mabi"
    link_program "$out" "$work/m.cc" "$march" "$mabi"
    echo "ok    $march/$mabi: C and C++ link with the generated libraries"
  done
}

main "$@"
