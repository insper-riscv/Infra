#!/bin/bash
# gcc_version_of, para os estágios de planejamento de ci-images.yml e
# gcc-image.yml. Biblioteca: é lida com `source` por name-of.sh (que os
# workflows leem) e não roda sozinha.

# gcc_version_of <commit do riscv-gnu-toolchain> imprime a versão do GCC que o
# commit traz: o BASE-VER do commit para o qual o submódulo gcc aponta
# (16.1.0), com -dev quando esse commit não é o da tag
# releases/gcc-<versão>, como num retrato do ramo de desenvolvimento. Precisa
# de GH_TOKEN e não imprime nada quando a consulta falha.
gcc_version_of() {
  local info sub url repo ver released ref
  info=$(gh api "repos/riscv-collab/riscv-gnu-toolchain/contents/gcc?ref=$1" \
    --jq '"\(.sha) \(.submodule_git_url)"' 2>/dev/null) || return 0
  sub=${info%% *}
  url=${info#* }
  repo=${url#https://github.com/}
  repo=${repo%.git}
  [[ -n "$sub" && -n "$repo" ]] || return 0
  url="https://raw.githubusercontent.com/$repo/$sub/gcc/BASE-VER"
  ver=$(curl -fsSL "$url" 2>/dev/null | head -n 1) || true
  [[ -n "$ver" ]] || return 0
  ref="refs/tags/releases/gcc-$ver"
  released=$(git ls-remote --tags "https://github.com/$repo" "$ref" \
    "$ref^{}" 2>/dev/null \
    | awk -v c="$sub" '$1 == c { print $1 }' | head -n 1) || true
  if [[ -n "$released" ]]; then
    printf '%s' "$ver"
  else
    printf '%s-dev' "$ver"
  fi
}
