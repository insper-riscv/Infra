#!/bin/bash
# Resolve a versão do uv que a ci-vhdl leva e escreve `version` (e `show`, a
# versão com a data) em $GITHUB_OUTPUT. Toda execução usa a versão dada (a
# manual) ou a release estável mais recente da série UV_SERIES. A versão vai na
# tag da combinação, então uma execução para uma versão já publicada não monta
# nada, e um uv novo entra na primeira execução depois de lançado.
#
# Ambiente: UV_SERIES e, opcional, INPUT_UV.
set -euo pipefail

# shellcheck source=.github/scripts/name-of.sh
source "$(dirname "${BASH_SOURCE[0]}")/name-of.sh"

main() {
  local version="${INPUT_UV:-}" show
  if [[ -z "$version" ]]; then
    version=$(git ls-remote --tags --refs https://github.com/astral-sh/uv \
      "${UV_SERIES}.*" | sed 's|.*refs/tags/||' \
      | grep -E "^${UV_SERIES}\.[0-9]+\.[0-9]+$" | sort -V | tail -n 1) \
      || true
  fi
  if [[ -z "$version" ]]; then
    echo "::error::no release of the uv series ${UV_SERIES}"
    exit 1
  fi
  if ! grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$' <<<"$version"; then
    echo "::error::not a uv version: $version"
    exit 1
  fi
  if ! docker buildx imagetools inspect "ghcr.io/astral-sh/uv:$version" \
    >/dev/null; then
    echo "::error::the image of uv $version is not published"
    exit 1
  fi
  echo "uv $version"
  echo "version=$version" >>"$GITHUB_OUTPUT"
  show=$(tag_show_of https://github.com/astral-sh/uv "$version")
  if [[ -n "$show" ]]; then echo "show=$show" >>"$GITHUB_OUTPUT"; fi
}

main "$@"
