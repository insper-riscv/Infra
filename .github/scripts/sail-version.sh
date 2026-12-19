#!/usr/bin/env bash
# The Sail version ACT4 requires and the Sail version a commit of sail-riscv declares, for the Sail image
# (sail-image.yml) and the plan of the ACT4 image (ci-images.yml), which must agree on both. Sourced, it
# defines the functions below; run as `bash sail-version.sh <function> <arguments>`, it runs one of them
# (green-commit.sh calls sail_release_is that way, through ACCEPT_COMMAND).
#
# act4_green_commit prints the commit of ACT4 to follow: the latest commit of its act4 branch on which the
# upstream regression workflow succeeded (green-commit.sh, waiting up to 5 minutes for a newer one that is
# still running). It needs GH_TOKEN.
#
# required_sail <ACT4 commit> prints the Sail version that commit of ACT4 requires (REQUIRED_SAIL_VERSION
# in framework/src/act/config.py), and nothing when it cannot be read.
#
# sail_release_of <sail-riscv repository> <commit> prints the release number the commit declares
# (sail_riscv_release_version in cmake/project_version.cmake, what sail_riscv_sim --version prints), and
# nothing when it cannot be read.
#
# sail_release_is <sail-riscv repository> <version> <commit> exits with 0 when the commit declares that
# release number, 1 when it declares another one and 2 when it cannot be read.

# the upstream branch and workflow whose success vouches for a commit of ACT4
ACT4_REPO=riscv/riscv-arch-test
ACT4_BRANCH=act4
ACT4_WORKFLOWS=regress.yml

sail_version_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# a version as both files write it: 0.16, or 0.16.1
is_version() { [[ "$1" =~ ^[0-9]+\.[0-9]+(\.[0-9]+)?$ ]]; }

act4_green_commit() {
  UPSTREAM_REPO="$ACT4_REPO" UPSTREAM_BRANCH="$ACT4_BRANCH" UPSTREAM_EVENTS=push \
    REQUIRED_WORKFLOWS="$ACT4_WORKFLOWS" WAIT_MINUTES=5 DEPTH=30 \
    bash "$sail_version_dir/green-commit.sh"
}

required_sail() {
  local v
  v=$(curl -fsSL "https://raw.githubusercontent.com/$ACT4_REPO/$1/framework/src/act/config.py" 2>/dev/null \
    | sed -n 's/^REQUIRED_SAIL_VERSION *= *"\([^"]*\)".*/\1/p' | head -n 1) || true
  if is_version "$v"; then printf '%s' "$v"; fi
}

sail_release_of() {
  local v
  v=$(curl -fsSL "https://raw.githubusercontent.com/$1/$2/cmake/project_version.cmake" 2>/dev/null \
    | sed -n 's/^set(sail_riscv_release_version *"\([0-9.]*\)").*/\1/p' | head -n 1) || true
  if is_version "$v"; then printf '%s' "$v"; fi
}

sail_release_is() {
  local v
  v=$(sail_release_of "$1" "$3")
  if [ -z "$v" ]; then
    echo "could not read the release number declared by $1@$3" >&2
    return 2
  fi
  [ "$v" = "$2" ]
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  set -euo pipefail
  case "${1:-}" in
    act4_green_commit | required_sail | sail_release_of | sail_release_is) "$@" ;;
    *)
      echo "usage: $0 act4_green_commit | required_sail <commit> | sail_release_of <repo> <commit> | sail_release_is <repo> <version> <commit>" >&2; exit 64
      ;;
  esac
fi
