#!/bin/bash
# Decide se uma imagem precisa ser construída: não precisa quando a tag da
# versão já está publicada, a menos que force seja "true". Escreve
# `build=true` ou `build=false` em $GITHUB_OUTPUT.
#
#   decide-build.sh <imagem:tag> <force> <mensagem de construção>
set -euo pipefail

main() {
  local ref="${1:?image:tag}" force="${2:-}" message="${3:?message}"
  if [[ "$force" != true ]] \
    && docker buildx imagetools inspect "$ref" >/dev/null 2>&1; then
    echo "::notice::$ref already exists; nothing to build" \
      "(run again with force to rebuild)."
    echo "build=false" >>"$GITHUB_OUTPUT"
  else
    echo "$message"
    echo "build=true" >>"$GITHUB_OUTPUT"
  fi
}

main "$@"
