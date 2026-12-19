#!/bin/bash
# Testes de sail-version.sh contra arquivos e respostas prontas da API do
# GitHub, para que ler a versão do Sail que o ACT4 exige, ler a que um commit do
# sail-riscv declara e voltar até o commit verde mais novo que declara a exigida
# sejam conferidos sem rede:
#   bash .github/scripts/test-sail-version.sh
set -euo pipefail

unset GITHUB_STEP_SUMMARY

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
lib="$here/sail-version.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
# Os substitutos de curl e gh e os auxiliares estão em test-sail-version-lib.sh,
# e os casos 3 e 4 em test-sail-version-walk.sh.
# shellcheck source=.github/scripts/test-sail-version-lib.sh
source "$here/test-sail-version-lib.sh"
# shellcheck source=SCRIPTDIR/sail-version.sh
. "$lib"
# shellcheck source=.github/scripts/test-sail-version-walk.sh
source "$here/test-sail-version-walk.sh"

# 1. a versão do Sail que o ACT4 exige
test_required() {
  local none=dddddddddddddddddddddddddddddddddddddddd
  act4_config $A 'REQUIRED_SAIL_VERSION = "0.16"'
  check "required_sail reads the version" 0.16 "$(required_sail $A)"
  act4_config $B 'REQUIRED_SAIL_VERSION="0.17"  # bumped'
  check "required_sail without spaces and with a comment" 0.17 \
    "$(required_sail $B)"
  act4_config $C 'REQUIRED_SAIL_VERSION = "latest"'
  check "required_sail: not a version, nothing" "" "$(required_sail $C)"
  check "required_sail: no file, nothing" "" "$(required_sail $none)"
}

# 2. a versão do Sail que um commit do sail-riscv declara
test_declared() {
  local none=dddddddddddddddddddddddddddddddddddddddd rc
  sail_cmake o/sail $A 0.17
  sail_cmake o/sail $B 0.16
  sail_cmake o/sail $C 0.16.1
  check "sail_release_of reads the version" 0.17 "$(sail_release_of o/sail $A)"
  check "sail_release_of with a patch number" 0.16.1 \
    "$(sail_release_of o/sail $C)"
  check "sail_release_of: no file, nothing" "" \
    "$(sail_release_of o/sail $none)"
  rc=0
  sail_release_is o/sail 0.16 $B || rc=$?
  check "sail_release_is: same version" 0 $rc
  rc=0
  sail_release_is o/sail 0.16 $A || rc=$?
  check "sail_release_is: other version" 1 $rc
  rc=0
  sail_release_is o/sail 0.16 $none 2>/dev/null || rc=$?
  check "sail_release_is: unreadable" 2 $rc
  rc=0
  bash "$lib" sail_release_is o/sail 0.16 $B || rc=$?
  check "run as a command" 0 $rc
  rc=0
  bash "$lib" rm -rf / 2>/dev/null || rc=$?
  check "run as a command: only its functions" 64 $rc
}

main() {
  test_required
  test_declared
  test_choice
  if ((fail != 0)); then
    echo "FAILED"
    exit 1
  fi
  echo "all cases passed"
}

main "$@"
