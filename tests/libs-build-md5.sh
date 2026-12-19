#!/bin/bash
# Teste do libs-build na imagem ci-elf: gera variantes que a imagem traz
# pré-compiladas e compara o MD5 de cada arquivo com o da biblioteca
# pré-compilada; depois gera a primeira de novo e compara as duas gerações
# entre si, byte a byte (o stamp.json inclusive). Sem libs-src/gcc-support na
# imagem, a libgcc não é gerada nem comparada.
#
#   tests/libs-build-md5.sh [<variante>...]
#
#   variante  o diretório de uma variante da lista do GCC (padrão: até três
#             das pré-compiladas da imagem); tem de estar nesse conjunto
#
# Variáveis: LIBS_BUILD (o comando, padrão libs-build, ou scripts/libs-build.sh
# de uma cópia, com bash na frente) e LIBS_PREFIX. Falha na primeira diferença.
set -euo pipefail

prefix="${LIBS_PREFIX:-/opt/riscv-foundation/riscv32-elf}"
read -ra libs_build <<<"${LIBS_BUILD:-libs-build}"
readonly SUPPORT="${LIBS_SRC:-$prefix/libs-src}/gcc-support"
readonly FILES=(libc.a libm.a libstdc++.a libstdc++exp.a libsupc++.a)
work=""
# digest, compare_prebuilt e specs_sum estão em libs-build-md5-lib.sh.
# shellcheck source=tests/libs-build-md5-lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/libs-build-md5-lib.sh"

# Imprime a mensagem no stderr e termina com status 1.
fail() { echo "FAIL: $1" >&2 && exit 1; }

# Gera a variante $1 (diretório da lista do GCC) em $2. O -march e o -mabi
# saem da linha do -print-multi-lib, e a largura do -march.
generate() {
  local dir="$1" out="$2" line flags march mabi
  line="$("$prefix/bin/riscv32-unknown-elf-gcc" -print-multi-lib \
    | grep -F "$dir;")" || fail "$dir is not in the GCC multilib list"
  flags="${line#*;}"
  march="${flags#@march=}" march="${march%%@*}"
  # A raiz (.) não tem flags, é o padrão do compilador.
  [[ -n "$flags" ]] || march=rv32i flags="@mabi=ilp32"
  mabi="${flags##*@mabi=}"
  "${libs_build[@]}" --march "$march" --mabi "$mabi" \
    --width "$(sed -E 's/^rv([0-9]+).*/\1/' <<<"$march")" --out "$out"
}

# Sem argumento: até três das pré-compiladas (.libs-set) ou, numa imagem sem
# esse arquivo, que traz todas, três variantes fixas.
default_variants() {
  if [[ -s "$prefix/.libs-set" ]]; then
    cat "$prefix/.libs-set" "$prefix/.libs-set-rv64" | head -n 3 | cut -d';' -f1
  else
    printf '%s\n' rv32im_zmmul/ilp32 rv32e_zmmul/ilp32e rv64imc_zmmul_zca/lp64
  fi
}

main() {
  local dirs=("$@") dir specs_before out
  ((${#dirs[@]} > 0)) || mapfile -t dirs < <(default_variants)
  work="$(mktemp -d /tmp/libs-build-test.XXXXXX)"
  specs_before="$(specs_sum)"
  trap 'rm -rf "$work"' EXIT
  for dir in "${dirs[@]}"; do
    out="$work/v${dir//[\/.]/_}"
    generate "$dir" "$out"
    compare_prebuilt "$dir" "$out"
  done
  generate "${dirs[0]}" "$work/again"
  diff -r "$work/v${dirs[0]//[\/.]/_}" "$work/again" \
    || fail "two runs of ${dirs[0]} differ"
  echo "ok    ${dirs[0]}: two runs are identical"
  [[ "$(specs_sum)" = "$specs_before" ]] \
    || fail "libs-build changed the image specs"
  echo "ok    the specs of the image are untouched"
}

main "$@"
