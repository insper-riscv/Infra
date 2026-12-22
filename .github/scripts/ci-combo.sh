#!/bin/bash
# Nomeia a combinação de um nível do CI images e decide se ele se constrói.
# A combinação é o prefixo, os 12 primeiros caracteres do digest da imagem do
# nível de baixo (que leva todos os níveis abaixo dela, então qualquer um deles
# mudar é uma combinação nova) e o sufixo com os componentes do nível. O digest
# é o que o job de baixo acabou de construir (BUILT) ou o da imagem publicada
# para a combinação dele; num pull request, nada foi publicado, e é o da
# `latest`. Escreve em $GITHUB_OUTPUT o digest (com o nome da chave dada), o
# `short` e, pelo ci-decide.sh, `build=true`.
#
#   ci-combo.sh <nível> <imagem abaixo> <tag abaixo> <prefixo> <sufixo> \
#     <imagem do nível> <chave do digest>
#
# Ambiente: OWNER, EVENT, FROM, LEVELS e BUILT (pode ser vazio).
set -euo pipefail

level="$1" below="$2" below_tag="$3" prefix="$4" suffix="$5" image="$6"
key="$7"
[[ "$EVENT" != pull_request ]] || below_tag=latest
digest="${BUILT:-$(docker buildx imagetools inspect \
  "$OWNER/$below:$below_tag" --format '{{.Manifest.Digest}}')}"
[[ -n "$digest" ]] || {
  echo "::error::no $below image for $below_tag"
  exit 1
}
short="$prefix-$(cut -c8-19 <<<"$digest")-$suffix"
# uma tag tem no máximo 128 caracteres: passar disso falha o plano em vez do
# push da imagem
if ((${#short} > 128)); then
  echo "::error::the tag of the $image combination has ${#short}" \
    "characters, the limit is 128: $short"
  exit 1
fi
{
  echo "$key=$digest"
  echo "short=$short"
} >>"$GITHUB_OUTPUT"
"$(dirname "${BASH_SOURCE[0]}")/ci-decide.sh" "$level" "$OWNER/$image" \
  "$short"
