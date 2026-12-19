#!/bin/bash
# A busca e o relatório de green-commit.sh. Biblioteca: é lida com `source` por
# aquele script e não roda sozinha. Usa as funções de green-commit-lib.sh.
declare -g accept workflows repo wait_minutes chosen waiting report

# Olha os commits de $1 ("sha data" por linha) e define chosen (o primeiro que
# passou), waiting (o último pendente visto) e report.
scan_commits() {
  local sha date age st
  chosen="" waiting="" report=""
  while read -r sha date; do
    [[ -n "$sha" ]] || continue
    age=$(($(date +%s) - $(date -d "$date" +%s)))
    if accepts "$sha"; then st=$(state_of "$sha" "$age"); else st=rejected; fi
    report+="${sha:0:7} ${date:0:16} $st"$'\n'
    if [[ "$st" = green ]]; then
      chosen="$sha"
      break
    fi
    if [[ "$st" = pending ]]; then waiting="${sha:0:7}"; fi
  done <<<"$1"
}

# report_choice: escreve no stderr os workflows, o filtro, o relatório e o
# commit escolhido. Usa workflows, accept, report, chosen, waiting e
# wait_minutes.
report_choice() {
  local unfinished
  log "workflows required: $workflows"
  if [[ -n "$accept" ]]; then log "commits accepted by: $accept"; fi
  log "$report"
  unfinished="the newer commit $waiting did not finish in"
  unfinished+=" ${wait_minutes} minutes"
  log "chosen: ${chosen:0:7}${waiting:+ ($unfinished)}"
}

# publish_summary: escreve no resumo do passo (GITHUB_STEP_SUMMARY) o que foi
# escolhido. Usa repo, workflows, accept, report e chosen.
publish_summary() {
  {
    echo "### Commit of $repo"
    echo "Required upstream workflows: \`$workflows\`"
    if [[ -n "$accept" ]]; then
      echo
      echo "Only the commits accepted by \`$accept\` (the others are" \
        "\`rejected\`)"
    fi
    echo
    echo '```'
    echo "$report"
    echo '```'
    echo "Chosen: \`$chosen\`"
  } >>"$GITHUB_STEP_SUMMARY"
}
