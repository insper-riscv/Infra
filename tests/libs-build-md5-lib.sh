#!/bin/bash
# As comparações de libs-build-md5.sh. Biblioteca: é lida com `source` por
# aquele script e não roda sozinha. Usa as globais work, prefix, SUPPORT e
# FILES e a função fail.
declare -g work prefix SUPPORT FILES

# MD5 de um arquivo, das .a e .o sem as seções de depuração (os caminhos da
# construção mudam entre as duas).
digest() {
  [[ "$1" != *.[ao] ]] || set -- "$work/strip" "$1"
  [[ "$#" = 1 ]] || "$prefix/bin/riscv32-unknown-elf-objcopy" -D -g "$2" "$1"
  if [[ "${2:-}" == *.a ]]; then
    "$prefix/bin/riscv32-unknown-elf-ar" p "$1"
  else
    cat "$1"
  fi | md5sum
}
same_md5() { [[ "$(digest "$1")" = "$(digest "$2")" ]]; }

# Compara o MD5 dos arquivos de $2 com os da variante pré-compilada $1.
compare_prebuilt() {
  local dir="$1" out="$2" lib path files f
  lib="$prefix/riscv32-unknown-elf/lib"
  files=("$lib/picolibc.ld" "$lib/$dir"/crt0*.o)
  for f in "${FILES[@]}"; do files+=("$lib/$dir/$f"); done
  [[ ! -d "$SUPPORT" ]] \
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
