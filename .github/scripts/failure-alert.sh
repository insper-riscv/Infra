#!/bin/bash
# Avisa que um workflow agendado falhou: abre um Issue "Falha agendada: <nome>"
# ou, se já há um aberto com esse título, comenta nele (uma falha repetida não
# abre um Issue por noite).
#
# Ambiente: GH_TOKEN, REPO (dono/nome), WORKFLOW (nome no Actions), RUN_ID e
# RUN_URL do run que falhou.
set -euo pipefail

main() {
  local title body number
  : "${REPO:?}" "${WORKFLOW:?}" "${RUN_ID:?}" "${RUN_URL:?}"
  title="Falha agendada: $WORKFLOW"
  body="O run agendado do workflow \`$WORKFLOW\` falhou: $RUN_URL"
  number=$(gh issue list -R "$REPO" --state open \
    --search "\"$title\" in:title" --json number,title \
    --jq "[.[] | select(.title == \"$title\")][0].number // empty")
  if [[ -n "$number" ]]; then
    gh issue comment "$number" -R "$REPO" --body "Falhou de novo: $RUN_URL"
    echo "commented on #$number"
  else
    gh issue create -R "$REPO" --title "$title" --body "$body"
  fi
}

main "$@"
