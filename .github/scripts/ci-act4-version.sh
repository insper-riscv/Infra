#!/bin/bash
# Lê a versão do ACT4: a release sobre a qual o commit está e quantos commits
# ele tem depois dela, no formato do git describe (4.1.0+596). A release é a
# primeira versão do CHANGELOG daquele commit, e a tag dela tem o mesmo nome. A
# imagem escreve isso no .tag. É só informativo: um commit cujo formato mudou
# mostra "unknown" e não para a execução. Escreve `version` e `date` em
# $GITHUB_OUTPUT.
#
# Ambiente: ACT4 (o commit) e GH_TOKEN.
set -euo pipefail

here="$(dirname "${BASH_SOURCE[0]}")"
# shellcheck source=.github/scripts/name-of.sh
source "$here/name-of.sh"
# shellcheck source=.github/scripts/sail-version.sh
source "$here/sail-version.sh"

main() {
  local release ahead="" version
  release=$(curl -fsSL \
    "https://raw.githubusercontent.com/$ACT4_REPO/$ACT4/CHANGELOG.md" \
    2>/dev/null | sed -n 's/^## \[\([0-9][0-9.]*\)\].*/\1/p' | head -n 1) \
    || true
  if [[ -n "$release" ]]; then
    ahead=$(gh api "repos/$ACT4_REPO/compare/$release...$ACT4" \
      --jq .ahead_by 2>/dev/null) || true
  fi
  if [[ -z "$release" ]]; then
    version=unknown
  elif [[ -n "$ahead" ]] && ((ahead > 0)); then
    version="$release+$ahead"
  else
    version="$release"
  fi
  {
    echo "version=$version"
    echo "short=${ACT4:0:7}"
    echo "date=$(commit_date "https://github.com/$ACT4_REPO" "$ACT4")"
  } >>"$GITHUB_OUTPUT"
}

main "$@"
