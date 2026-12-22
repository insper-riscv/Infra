#!/bin/bash
# Escolhe o commit do Tools que a ci-vhdl instala. Uma execução manual usa o
# commit dado. As outras usam o commit da release estável mais recente do Tools
# (a maior tag vX.Y.Z). O workflow de release do Tools só a publica depois que o
# ci dele passou no commit que ela marca, então a imagem nunca leva um Tools que
# o CI dele rejeitou. O Tools watch percebe uma release nova em minutos e
# dispara o CI images; a execução agendada é a rede de segurança. Escreve
# `commit` em $GITHUB_OUTPUT.
#
# Ambiente: TOOLS_REPO e, opcional, INPUT_TOOLS.
set -euo pipefail

full_hash() { grep -Eq '^[0-9a-f]{40}$' <<<"$1"; }

main() {
  local commit tag upstream="https://github.com/$TOOLS_REPO"
  if [[ -n "${INPUT_TOOLS:-}" ]]; then
    full_hash "$INPUT_TOOLS" || {
      echo "::error::not a full commit hash: $INPUT_TOOLS"
      exit 1
    }
    commit="$INPUT_TOOLS"
  else
    tag=$(git ls-remote --tags --refs "$upstream" 'v*' \
      | sed 's|.*refs/tags/||' | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' \
      | sort -V | tail -n 1) || true
    [[ -n "$tag" ]] || {
      echo "::error::no release tag (vX.Y.Z) in $upstream"
      exit 1
    }
    # o commit para onde a tag aponta: uma tag anotada tem uma segunda linha,
    # resolvida para o commit (^{}); uma leve já é o commit
    commit=$(git ls-remote "$upstream" "refs/tags/$tag" \
      "refs/tags/$tag^{}" | tail -n 1 | cut -f1)
    full_hash "$commit" || {
      echo "::error::could not resolve the commit of $tag: '$commit'"
      exit 1
    }
    echo "release $tag"
  fi
  echo "Tools $commit"
  echo "commit=$commit" >>"$GITHUB_OUTPUT"
}

main "$@"
