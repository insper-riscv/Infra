#!/bin/bash
# Teste da imagem ci-elf com o conjunto act4: cada variante de
# scripts/libs-set-act4.txt existe no -print-multi-lib do GCC e a imagem a traz
# pré-compilada (libc.a e libstdc++.a). Só vale para uma imagem construída com
# LIBS_SET=act4. Com LIBS_SET_PREBUILT=0 só confere que cada variante está no
# -print-multi-lib do GCC, o que vale para qualquer imagem ci-elf.
set -euo pipefail

prefix="${LIBS_PREFIX:-/opt/riscv-foundation/riscv32-elf}"
prebuilt="${LIBS_SET_PREBUILT:-1}"

# Imprime a mensagem no stderr e termina com status 1.
fail() {
  echo "FAIL: $1" >&2
  exit 1
}

# Confere que cada variante de libs-set-act4.txt existe no -print-multi-lib do
# GCC e que a ci-elf a traz pré-compilada (libc.a e libstdc++.a).
check_act4_set() {
  local file lib dir list
  file="$(dirname "${BASH_SOURCE[0]}")/../scripts/libs-set-act4.txt"
  lib="$prefix/riscv32-unknown-elf/lib"
  list="$("$prefix/bin/riscv32-unknown-elf-gcc" -print-multi-lib)"
  while read -r dir; do
    grep -qxF "$dir" <(cut -d';' -f1 <<<"$list") \
      || fail "$dir of libs-set-act4.txt is not in the GCC list"
    [[ "$prebuilt" == 0 ]] && continue
    [[ -s "$lib/$dir/libc.a" && -s "$lib/$dir/libstdc++.a" ]] \
      || fail "$dir of libs-set-act4.txt is not pre-built in the image"
  done < <(grep -v '^#' "$file")
  echo "ok    libs-set-act4.txt: every variant is in the GCC list" \
    "(pre-built check: $prebuilt)"
}

main() {
  check_act4_set
}

main "$@"
