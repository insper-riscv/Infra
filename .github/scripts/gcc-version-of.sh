#!/usr/bin/env bash
# gcc_version_of, for the plan stages of ci-images.yml and gcc-image.yml, to be
# sourced by name-of.sh (which the workflows source).

# gcc_version_of <riscv-gnu-toolchain commit> prints the version of the GCC the commit bundles: the BASE-VER of the
# commit the gcc submodule points to (16.1.0), with -dev when that commit is not the one of the releases/gcc-<version>
# tag, as it is for a snapshot of the development branch. It needs GH_TOKEN, and prints nothing when the lookup fails.
gcc_version_of() {
  local info sub url repo ver released
  info=$(gh api "repos/riscv-collab/riscv-gnu-toolchain/contents/gcc?ref=$1" \
    --jq '"\(.sha) \(.submodule_git_url)"' 2>/dev/null) || return 0
  sub=${info%% *}
  url=${info#* }
  repo=${url#https://github.com/}
  repo=${repo%.git}
  [ -n "$sub" ] && [ -n "$repo" ] || return 0
  ver=$(curl -fsSL "https://raw.githubusercontent.com/$repo/$sub/gcc/BASE-VER" 2>/dev/null | head -n 1) || true
  [ -n "$ver" ] || return 0
  released=$(git ls-remote --tags "https://github.com/$repo" "refs/tags/releases/gcc-$ver" "refs/tags/releases/gcc-$ver^{}" 2>/dev/null \
    | awk -v c="$sub" '$1 == c { print $1 }' | head -n 1) || true
  if [ -n "$released" ]; then printf '%s' "$ver"; else printf '%s-dev' "$ver"; fi
}
