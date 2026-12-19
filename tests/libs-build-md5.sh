#!/usr/bin/env bash
# Teste do libs-build na imagem ci-elf: gera variantes que a imagem traz
# pré-compiladas e compara o MD5 de cada arquivo com o da biblioteca
# pré-compilada; depois gera a primeira de novo e
# compara as duas gerações entre si, byte a byte (o stamp.json inclusive). Numa
# imagem sem libs-src/gcc-support o libs-build não gera a libgcc, e ela não é
# comparada.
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
readonly support="${LIBS_SRC:-$prefix/libs-src}/gcc-support"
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
  # A raiz (.) não tem flags, é o padrão do compilador.
  [[ -n "$flags" ]] || march=rv32i flags="@mabi=ilp32"
  mabi="${flags##*@mabi=}"
  "${libs_build[@]}" --march "$march" --mabi "$mabi" \
    --width "$(sed -E 's/^rv([0-9]+).*/\1/' <<<"$march")" --out "$out"
}

# MD5 de um arquivo, das .a e .o sem as seções de depuração (os caminhos da
# construção mudam entre as duas).
digest() {
  [[ "$1" != *.[ao] ]] || set -- "$work/strip" "$1"
  [[ "$#" = 1 ]] || "$prefix/bin/riscv32-unknown-elf-objcopy" -D -g "$2" "$1"
  if [[ "${2:-}" == *.a ]]; then "$prefix/bin/riscv32-unknown-elf-ar" p "$1"; else cat "$1"; fi | md5sum
}
same_md5() { [[ "$(digest "$1")" = "$(digest "$2")" ]]; }

# Compara o MD5 dos arquivos de $2 com os da variante pré-compilada $1.
compare_prebuilt() {
  local dir="$1" out="$2" lib path files f
  lib="$prefix/riscv32-unknown-elf/lib"
  files=("$lib/picolibc.ld" "$lib/$dir"/crt0*.o)
  for f in "${FILES[@]}"; do files+=("$lib/$dir/$f"); done
  [[ ! -d "$support" ]] \
    || files+=("$prefix"/lib/gcc/riscv32-unknown-elf/*/"$dir"/{libgcc.a,crt*.o})
  for path in "${files[@]}"; do
    [[ -e "$path" ]] || continue
    same_md5 "$path" "$out/${path##*/}" \
      || fail "${path##*/} of $dir differs from the pre-built"
  done
  same_md5 "$lib"/../include/c++/*/riscv32-unknown-elf/"$dir"/bits/c++config.h \
    "$out/include/bits/c++config.h" || fail "c++config.h of $dir differs"
  echo "ok    $dir: md5 equal to the pre-built (${#files[@]} files)"
}

# O MD5 dos .specs do GCC da imagem, que a geração não pode mexer.
specs_sum() { md5sum "$prefix"/lib/gcc/riscv32-unknown-elf/*/*.specs; }

# As variantes a testar sem argumento: até três das que a imagem traz
# pré-compiladas (.libs-set); numa imagem sem esse arquivo, que traz todas,
# três variantes fixas.
default_variants() {
  if [[ -s "$prefix/.libs-set" ]]; then
    cat "$prefix/.libs-set" "$prefix/.libs-set-rv64" | head -n 3 | cut -d';' -f1
  else
    printf '%s\n' rv32im_zmmul/ilp32 rv32e_zmmul/ilp32e rv64imc_zmmul_zca/lp64
  fi
}

main() {
  local dirs=("$@") dir specs_before out
  [[ "${#dirs[@]}" -gt 0 ]] || mapfile -t dirs < <(default_variants)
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
  [[ "$(specs_sum)" = "$specs_before" ]] || fail "libs-build changed the image specs"
  echo "ok    the specs of the image are untouched"
}

main "$@"
