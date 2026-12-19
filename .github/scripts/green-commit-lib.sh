#!/bin/bash
# Funções de green-commit.sh. Biblioteca: é lida com `source` por aquele script
# e não roda sozinha. Usa os ajustes que ele define (accept, workflows, events,
# repo e settle_minutes).
declare -g accept workflows events repo settle_minutes

log() { echo "$*" >&2; }

# accepts <sha>: 0 quando ACCEPT_COMMAND aceita o commit (ou não há comando),
# 1 quando o rejeita; qualquer outra resposta do comando encerra o script.
accepts() {
  local rc=0 cmd
  [[ -n "$accept" ]] || return 0
  # o comando e os argumentos são as palavras de ACCEPT_COMMAND
  read -ra cmd <<<"$accept"
  "${cmd[@]}" "$1" >&2 || rc=$?
  case "$rc" in
    0 | 1) return "$rc" ;;
    *)
      log "ACCEPT_COMMAND could not judge ${1:0:7} (exit $rc): $accept"
      exit 1
      ;;
  esac
}

# state_of <sha> <idade em segundos>: green, failed, pending ou none
state_of() {
  local sha="$1" age="$2" failed=0 pending=0 none=0 wf ev runs url
  for wf in $workflows; do
    runs=$(for ev in $events; do
      url="repos/$repo/actions/workflows/$wf/runs"
      gh api "$url?head_sha=$sha&event=$ev&per_page=20" \
        --jq '[.workflow_runs[] | {s: .status, c: .conclusion}]'
    done | jq -s 'add')
    if jq -e 'any(.[]; .c == "success")' <<<"$runs" >/dev/null; then
      continue # uma nova execução que passou conta
    elif jq -e 'any(.[]; .s != "completed")' <<<"$runs" >/dev/null; then
      pending=1
    elif jq -e 'length == 0' <<<"$runs" >/dev/null; then
      none=1
    else
      failed=1
    fi
  done
  if ((failed)); then
    echo failed
  elif ((pending)); then
    echo pending
  elif ((none)); then
    # um commit enviado há pouco pode ainda não ter as execuções
    if ((age < settle_minutes * 60)); then echo pending; else echo none; fi
  else
    echo green
  fi
}
