#!/bin/bash
# Decide se um nível do CI images se constrói e escreve `build=true` em
# $GITHUB_OUTPUT quando sim. Num pull request só constrói o nível cujos arquivos
# mudaram (e sem publicar); nos outros eventos, o nível se constrói quando o
# número dele é pelo menos FROM ou quando a tag da combinação ainda não existe.
#
#   ci-decide.sh <nível> <imagem> <tag da combinação>
#
# Ambiente: EVENT, FROM e LEVELS (saídas do estágio vhdl).
set -euo pipefail

level="$1" image="$2" tag="$3"
if [[ "$EVENT" == pull_request ]]; then
  [[ " $LEVELS " != *" $level "* ]] || echo "build=true" >>"$GITHUB_OUTPUT"
elif ((FROM <= level)) \
  || ! docker buildx imagetools inspect "$image:$tag" >/dev/null 2>&1; then
  echo "build=true" >>"$GITHUB_OUTPUT"
else
  echo "::notice::$image:$tag already exists."
fi
