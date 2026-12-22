#!/bin/bash
# Testes de ci-levels.sh (que níveis do CI images uma lista de arquivos altera)
# e de ci-decide.sh (se um nível se constrói), sem rede:
#   bash .github/scripts/test-ci-levels.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=.github/scripts/ci-levels.sh
source "$here/ci-levels.sh"
failures=0

# Confere o que levels_of imprime. Argumentos: o esperado e os arquivos.
expect_levels() {
  local want="$1" got
  shift
  got=$(printf '%s\n' "$@" | levels_of)
  if [[ "$got" == "$want" ]]; then
    echo "ok    levels '$want'"
  else
    echo "FAIL  levels: want '$want', got '$got' for $*"
    failures=$((failures + 1))
  fi
}

# Confere se ci-decide.sh escreve build=true. Argumentos: sim ou não, o
# evento, o FROM, os LEVELS e o nível.
expect_build() {
  local want="$1" out got=no
  out=$(mktemp)
  EVENT="$2" FROM="$3" LEVELS="$4" GITHUB_OUTPUT="$out" \
    bash "$here/ci-decide.sh" "$5" ghcr.io/x/none tag >/dev/null 2>&1 || true
  if grep -q '^build=true$' "$out"; then got=yes; fi
  rm -f "$out"
  if [[ "$got" == "$want" ]]; then
    echo "ok    build $want ($2, from $3, levels '$4', level $5)"
  else
    echo "FAIL  build: want $want, got $got ($2, from $3, level $5)"
    failures=$((failures + 1))
  fi
}

main() {
  expect_levels "" README.md docs/pt-br/REPOSITORY.md
  expect_levels "1" docker/ci/vhdl/Dockerfile
  expect_levels "2" docker/ci/elf/Dockerfile scripts/libs-build.sh
  expect_levels "2" scripts/libs_build/cli.py
  expect_levels "1 3 4" docker/dev-tools/x docker/ci/act4/x docker/ci/vhdl/x
  expect_levels "1 2 3 4" .github/workflows/ci-images.yml
  RECIPES_ONLY=1 expect_levels "" .github/workflows/ci-images.yml
  expect_levels "3" .github/scripts/image-checks/act4.sh
  expect_levels "1 2 3 4" .github/scripts/ci-combo.sh
  # num pull request só o nível alterado constrói
  expect_build yes pull_request 5 "1 3" 3
  expect_build no pull_request 5 "1 3" 2
  # um nível forçado constrói; um não forçado, sem a tag publicada (docker
  # indisponível ou sem a imagem), também constrói
  expect_build yes workflow_dispatch 2 "" 3
  expect_build yes schedule 5 "" 1
  ((failures == 0)) || exit 1
}

main "$@"
