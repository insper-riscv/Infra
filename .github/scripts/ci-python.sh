#!/bin/bash
# Resolve o patch do Python da ci-vhdl e lê as versões fixas de docker/ci/vhdl/
# Dockerfile (o cocotb e o click). O Python é o patch mais novo da série do
# Dockerfile que o uv da imagem conhece, então um uv novo traz um patch novo. As
# versões vão nas tags e nos rótulos da imagem, e não na combinação que decide
# se se constrói. O binário da imagem oficial do uv, a que a imagem usa, lista
# os Pythons no runner. Escreve python, cocotb, click e os `*_show` em
# $GITHUB_OUTPUT.
#
# Ambiente: UV (a versão do uv) e RUNNER_TEMP.
set -euo pipefail

# shellcheck source=.github/scripts/name-of.sh
source "$(dirname "${BASH_SOURCE[0]}")/name-of.sh"
recipe=docker/ci/vhdl/Dockerfile

# Imprime o valor de um ARG do Dockerfile. Argumento: o nome do ARG.
arg_of() {
  sed -n "s/^ARG $1=//p" "$recipe"
}

main() {
  local series cocotb click version container python
  series=$(arg_of PYTHON_VERSION)
  cocotb=$(arg_of COCOTB_VERSION)
  click=$(arg_of CLICK_VERSION)
  grep -Eq '^[0-9]+\.[0-9]+$' <<<"$series" || {
    echo "::error::no Python series in $recipe: '$series'"
    exit 1
  }
  for version in "$cocotb" "$click"; do
    grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$' <<<"$version" || {
      echo "::error::not a version in $recipe: '$version'"
      exit 1
    }
  done
  mkdir -p "$RUNNER_TEMP/uv-bin"
  container=$(docker create "ghcr.io/astral-sh/uv:$UV")
  docker cp "$container:/uv" "$RUNNER_TEMP/uv-bin/uv"
  docker rm "$container" >/dev/null
  python=$("$RUNNER_TEMP/uv-bin/uv" python list "$series" --only-downloads \
    --output-format json | jq -r '[.[].version
      | select(test("^[0-9]+\\.[0-9]+\\.[0-9]+$"))]
      | sort_by(split(".") | map(tonumber)) | last // empty')
  if [[ -z "$python" ]]; then
    echo "::error::uv $UV knows no Python $series"
    exit 1
  fi
  echo "python $python, cocotb $cocotb, click $click"
  {
    echo "python=$python"
    echo "cocotb=$cocotb"
    echo "click=$click"
    echo "python_show=$(tag_show_of https://github.com/python/cpython \
      "$python")"
    echo "cocotb_show=$(tag_show_of https://github.com/cocotb/cocotb \
      "$cocotb")"
    echo "click_show=$(tag_show_of https://github.com/pallets/click \
      "$click")"
  } >>"$GITHUB_OUTPUT"
}

main "$@"
