#!/bin/bash
# Escolhe o commit do ACT4 que a ci-act4 prepara e escreve `commit` em
# $GITHUB_OUTPUT. Uma execução manual usa o commit dado e falha se o Sail da
# imagem não é a versão que esse commit exige. As outras usam o commit verde
# mais novo do ramo; se a versão do Sail dele não é a da imagem (o ACT4 passou
# para um Sail ainda não publicado), ficam com o commit da ci-act4 publicada,
# com um aviso, para a imagem nunca levar um ACT4 que o Sail dela não roda. O
# ramo e o workflow do ACT4 que atestam um commit, e a versão do Sail que um
# commit exige, são lidos como o Sail image os lê (sail-version.sh).
#
# Ambiente: OWNER, SAIL_VERSION, GH_TOKEN e, opcional, INPUT_ACT4.
set -euo pipefail

# shellcheck source=.github/scripts/sail-version.sh
source "$(dirname "${BASH_SOURCE[0]}")/sail-version.sh"

full_hash() { grep -Eq '^[0-9a-f]{40}$' <<<"$1"; }

# Falha quando o ACT4 $1 exige um Sail que não é o da imagem.
require_matching_sail() {
  local required
  required=$(required_sail "$1")
  if [[ "$required" != "$SAIL_VERSION" ]]; then
    echo "::error::ACT4 $1 requires Sail '$required' and the image has" \
      "Sail $SAIL_VERSION"
    exit 1
  fi
}

# Imprime o commit do ACT4 da ci-act4 publicada, ou nada.
published_commit() {
  docker buildx imagetools inspect "$OWNER/ci-act4:latest" \
    --format '{{json .Image}}' 2>/dev/null \
    | jq -r '."linux/amd64".config.Labels["act4.commit"] // empty' \
      2>/dev/null || true
}

main() {
  local green required published
  if [[ -n "${INPUT_ACT4:-}" ]]; then
    full_hash "$INPUT_ACT4" || {
      echo "::error::not a full commit hash: $INPUT_ACT4"
      exit 1
    }
    require_matching_sail "$INPUT_ACT4"
    echo "commit=$INPUT_ACT4" >>"$GITHUB_OUTPUT"
    exit 0
  fi
  green=$(act4_green_commit)
  full_hash "$green" || {
    echo "::error::green-commit.sh did not print a commit: '$green'"
    exit 1
  }
  required=$(required_sail "$green")
  published=$(published_commit)
  if [[ "$required" == "$SAIL_VERSION" ]]; then
    echo "ACT4 $green (Sail $SAIL_VERSION)"
    echo "commit=$green" >>"$GITHUB_OUTPUT"
  elif full_hash "$published" \
    && [[ "$(required_sail "$published")" == "$SAIL_VERSION" ]]; then
    echo "::warning::ACT4 $green requires Sail '$required' and the image" \
      "has Sail $SAIL_VERSION; keeping ACT4 $published, the one of the" \
      "published ci-act4."
    echo "commit=$published" >>"$GITHUB_OUTPUT"
  else
    echo "::error::ACT4 $green requires Sail '$required', the image has" \
      "Sail $SAIL_VERSION, and the published ci-act4 has no ACT4 commit" \
      "that matches it"
    exit 1
  fi
}

main "$@"
