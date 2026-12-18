#!/usr/bin/env bash
# Teste do libs-build na imagem ci-elf: gera variantes que a imagem traz
# pré-compiladas (a base I, a base E e o perfil completo), e compara o MD5 de cada
# arquivo com o da biblioteca pré-compilada; depois gera a primeira de novo e
# compara as duas gerações entre si, byte a byte (o stamp.json inclusive).
#
#   tests/libs-build-md5.sh [<variante>...]
#
#   variante  o diretório de uma variante da lista do GCC (padrão:
#             rv32im_zmmul/ilp32, rv32e_zmmul/ilp32e e o perfil completo
#             rv32imc_zmmul_zca_zba_zbb_zbs/ilp32); tem de estar
#             no conjunto pré-compilado da imagem
#
# Variáveis: LIBS_BUILD (o comando, padrão libs-build, ou scripts/libs-build.sh
# de uma cópia, com bash na frente) e LIBS_PREFIX. Falha na primeira diferença.
set -euo pipefail

prefix="${LIBS_PREFIX:-/opt/riscv-foundation/riscv32-elf}"
read -ra libs_build <<<"${LIBS_BUILD:-libs-build}"
readonly FILES=(libc.a libm.a libstdc++.a libstdc++exp.a libsupc++.a)
work=""
# Imprime a mensagem no stderr e termina com status 1.
fail() {
  echo "FAIL: $1" >&2
  exit 1
}

# Gera a variante $1 (diretório da lista do GCC) em $2. O -march e o -mabi
# saem da linha do -print-multi-lib, e a largura do -march.
generate() {
  local dir="$1" out="$2" line flags march mabi
  line="$("$prefix/bin/riscv32-unknown-elf-gcc" -print-multi-lib \
    | grep -F "$dir;")" || fail "$dir is not in the GCC multilib list"
  flags="${line#*;}"
  march="${flags#@march=}" march="${march%%@*}"
  mabi="${flags##*@mabi=}"
  "${libs_build[@]}" --march "$march" --mabi "$mabi" \
    --width "$(sed -E 's/^rv([0-9]+).*/\1/' <<<"$march")" --out "$out"
}

# Diz (status 0) se os dois arquivos têm o mesmo MD5.
same_md5() { [[ "$(md5sum <"$1")" = "$(md5sum <"$2")" ]]; }

# Compara o MD5 dos arquivos de $2 com os da variante pré-compilada $1.
compare_prebuilt() {
  local dir="$1" out="$2" lib path files f
  lib="$prefix/riscv32-unknown-elf/lib"
  files=("$lib/picolibc.ld" "$lib/$dir"/crt0*.o)
  for f in "${FILES[@]}"; do files+=("$lib/$dir/$f"); done
  for path in "${files[@]}"; do
    [[ -e "$path" ]] || continue
    same_md5 "$path" "$out/${path##*/}" \
      || fail "${path##*/} of $dir differs from the pre-built"
  done
  same_md5 "$lib"/../include/c++/*/riscv32-unknown-elf/"$dir"/bits/c++config.h \
    "$out/include/bits/c++config.h" || fail "c++config.h of $dir differs"
  echo "ok    $dir: md5 equal to the pre-built (${#files[@]} files)"
}

# Confere que cada variante de libs-set-act4.txt existe no -print-multi-lib do
# GCC e que a ci-elf a traz pré-compilada (libc.a e libstdc++.a).
check_act4_set() {
  local file lib dir list
  file="$(dirname "${BASH_SOURCE[0]}")/../scripts/libs-set-act4.txt"
  lib="$prefix/riscv32-unknown-elf/lib"
  list="$("$prefix/bin/riscv32-unknown-elf-gcc" -print-multi-lib)"
  while read -r dir; do
    grep -q "^$dir;" <<<"$list" \
      || fail "$dir of libs-set-act4.txt is not in the GCC list"
    [[ -s "$lib/$dir/libc.a" && -s "$lib/$dir/libstdc++.a" ]] \
      || fail "$dir of libs-set-act4.txt is not pre-built in the image"
  done < <(grep -v '^#' "$file")
  echo "ok    libs-set-act4.txt: every variant is in the GCC list and pre-built"
}

# O MD5 dos .specs do GCC da imagem, que a geração não pode mexer.
specs_sum() { md5sum "$prefix"/lib/gcc/riscv32-unknown-elf/*/*.specs; }

main() {
  local dirs=("$@") dir specs_before
  [[ "${#dirs[@]}" -gt 0 ]] \
    || dirs=(rv32im_zmmul/ilp32 rv32e_zmmul/ilp32e
      rv32imc_zmmul_zca_zba_zbb_zbs/ilp32)
  work="$(mktemp -d /tmp/libs-build-test.XXXXXX)"
  specs_before="$(specs_sum)"
  check_act4_set
  trap 'rm -rf "$work"' EXIT
  for dir in "${dirs[@]}"; do
    generate "$dir" "$work/${dir%%/*}"
    compare_prebuilt "$dir" "$work/${dir%%/*}"
  done
  generate "${dirs[0]}" "$work/again"
  diff -r "$work/${dirs[0]%%/*}" "$work/again" \
    || fail "two runs of ${dirs[0]} differ"
  echo "ok    ${dirs[0]}: two runs are identical"
  [[ "$(specs_sum)" = "$specs_before" ]] || fail "libs-build changed the image specs"
  echo "ok    the specs of the image are untouched"
}

main "$@"
