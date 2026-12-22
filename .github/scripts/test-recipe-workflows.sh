#!/bin/bash
# Testes de recipe-workflows.sh: que workflows cada arquivo deixa defasado.
#   bash .github/scripts/test-recipe-workflows.sh
set -euo pipefail

script="$(dirname "${BASH_SOURCE[0]}")/recipe-workflows.sh"

fail() {
  echo "FAIL: $1" >&2
  exit 1
}

# Confere as chaves de um arquivo: o primeiro argumento é o arquivo, e os
# outros, as chaves esperadas na ordem da tabela.
expect() {
  local file="$1" got
  shift
  got=$(bash "$script" keys "$file" | tr '\n' ' ')
  [[ "${got% }" == "$*" ]] || fail "$file: got '$got', want '$*'"
}

expect docker/base/spike/Dockerfile spike
expect docker/ci/flutter/Dockerfile flutter
expect docker/ci/elf/Dockerfile ci-images
expect docker/dev-tools/Dockerfile ci-images
expect scripts/libs-build.sh ci-images picolibc
expect scripts/libs_build/cli.py ci-images picolibc
expect scripts/gcc_multilib.py gcc
expect README.md
all=$(bash "$script" keys .github/workflows/build-image.yml | wc -l)
((all == 13)) || fail "build-image.yml affects $all workflows, want 13"
names=$(bash "$script" names docker/base/gcc/Dockerfile)
[[ "$names" == "GCC image" ]] || fail "name of the GCC workflow: $names"
bash "$script" bogus 2>/dev/null && fail "bad mode accepted"
echo "ok    recipe-workflows.sh"
