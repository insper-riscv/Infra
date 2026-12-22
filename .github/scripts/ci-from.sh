#!/bin/bash
# Escreve em $GITHUB_OUTPUT o `from` (o primeiro nível do CI images que se
# reconstrói à força; 5 é nenhum) e os `levels` (os níveis que o pull request ou
# o push altera). Só uma execução manual e um push na main que altera uma
# receita forçam: a manual pelo from_level, e o push a partir do nível mais
# baixo que a receita alterada tem. O pull request só constrói os níveis dos
# arquivos que altera, sem publicar.
#
# Ambiente: EVENT, GH_TOKEN, REPO e, conforme o evento, FROM_LEVEL (manual), PR
# (pull request) ou BEFORE e AFTER (push).
set -euo pipefail

# shellcheck source=.github/scripts/ci-levels.sh
source "$(dirname "${BASH_SOURCE[0]}")/ci-levels.sh"

from=5
levels=""
case "$EVENT" in
  workflow_dispatch)
    case "${FROM_LEVEL:-}" in
      vhdl) from=1 ;;
      elf) from=2 ;;
      act4) from=3 ;;
      devtools) from=4 ;;
      *)
        echo "::error::not a level: ${FROM_LEVEL:-}"
        exit 1
        ;;
    esac
    ;;
  pull_request)
    levels=$(gh api --paginate "repos/$REPO/pulls/$PR/files" \
      --jq '.[].filename' | levels_of)
    ;;
  push)
    if [[ "$BEFORE" =~ ^0+$ ]]; then
      files=""
    else
      files=$(gh api "repos/$REPO/compare/$BEFORE...$AFTER" \
        --jq '.files[].filename')
    fi
    levels=$(RECIPES_ONLY=1 levels_of <<<"$files")
    from=${levels%% *}
    from=${from:-5}
    ;;
esac
echo "from=$from levels=${levels:-none}"
{
  echo "from=$from"
  echo "levels=$levels"
} >>"$GITHUB_OUTPUT"
