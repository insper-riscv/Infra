#!/bin/bash
# Imprime o commit de um upstream a construir: o mais recente do ramo em que os
# workflows de que dependemos passaram. Os projetos que o usam (Spike, o GCC
# RISC-V, Sail e ACT4) não têm release recente e o ramo anda todo dia, então a
# imagem pega um commit que o CI deles garante.
#
# Para cada commit recente, do mais novo ao mais antigo, todo workflow de
# REQUIRED_WORKFLOWS é consultado naquele commit (as execuções dos eventos de
# UPSTREAM_EVENTS, push por padrão; um repositório que usa fila de merge tem o
# CI em merge_group):
#
#   green    todos passaram                    -> é este o commit
#   failed   um deles falhou                   -> pula e olha o anterior
#   pending  um está na fila ou rodando        -> um mais novo ainda pode
#                                                 passar: espera
#   none     um nunca rodou, num commit mais   -> pula (nada o garante)
#            velho que SETTLE_MINUTES
#
# Com ACCEPT_COMMAND, um commit só é olhado quando o comando, chamado com o
# commit como último argumento, o aceita (saída 0); um commit rejeitado (saída
# 1) é pulado sem consultar os workflows (estado "rejected"), e outra saída
# encerra o script com erro. A imagem do Sail o usa para pegar só um commit que
# declara a versão do Sail que o ACT4 exige.
#
# Enquanto um commit mais novo que o achado está pendente, o script espera (a
# cada POLL_SECONDS) por até WAIT_MINUTES, e então fica com o mais novo que
# passou. O commit é a única coisa escrita no stdout; o raciocínio vai para o
# stderr (e para o resumo do passo).
#
# Ambiente: GH_TOKEN (o gh), UPSTREAM_REPO (dono/nome) e REQUIRED_WORKFLOWS (os
# nomes dos arquivos, separados por espaço), obrigatórios, e, opcionais,
# UPSTREAM_BRANCH (master), UPSTREAM_EVENTS (push; os eventos, separados por
# espaço, cujas execuções contam), WAIT_MINUTES (60), POLL_SECONDS (60),
# SETTLE_MINUTES (10), DEPTH (30, no máximo 100) e ACCEPT_COMMAND (nenhum; é
# dividido nos espaços, então as palavras não podem ter espaço).
set -euo pipefail

repo="${UPSTREAM_REPO:?UPSTREAM_REPO is required}"
branch="${UPSTREAM_BRANCH:-master}"
events="${UPSTREAM_EVENTS:-push}"
workflows="${REQUIRED_WORKFLOWS:?REQUIRED_WORKFLOWS is required}"
wait_minutes="${WAIT_MINUTES:-60}"
poll_seconds="${POLL_SECONDS:-60}"
settle_minutes="${SETTLE_MINUTES:-10}"
depth="${DEPTH:-30}"
accept="${ACCEPT_COMMAND:-}"
chosen="" waiting="" report=""

# log, accepts e state_of estão em green-commit-lib.sh, e scan_commits,
# report_choice e publish_summary em green-commit-report.sh.
# shellcheck source=.github/scripts/green-commit-lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/green-commit-lib.sh"
# shellcheck source=.github/scripts/green-commit-report.sh
source "$(dirname "${BASH_SOURCE[0]}")/green-commit-report.sh"

main() {
  local deadline commits
  deadline=$(($(date +%s) + wait_minutes * 60))
  while true; do
    commits=$(gh api "repos/$repo/commits?sha=$branch&per_page=$depth" \
      --jq '.[] | "\(.sha) \(.commit.committer.date)"')
    scan_commits "$commits"
    if [[ -n "$waiting" ]] && (($(date +%s) < deadline)); then
      log "commit $waiting is still running its workflows; checking again" \
        "in ${poll_seconds}s"
      sleep "$poll_seconds"
      continue
    fi
    break
  done

  if [[ -z "$chosen" ]]; then
    log "no commit among the last $depth of $repo@$branch has all of:" \
      "$workflows${accept:+ (looking only at the commits accepted by: $accept)}"
    log "$report"
    exit 1
  fi

  report_choice
  if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then publish_summary; fi
  echo "$chosen"
}

main "$@"
