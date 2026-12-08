#!/usr/bin/env bash
# Functions of green-commit.sh, to be sourced by it. They read the settings that
# script defines: accept, workflows, events, repo and settle_minutes.
declare -g accept workflows events repo settle_minutes

log() { echo "$*" >&2; }

# accepts <sha>: 0 when ACCEPT_COMMAND accepts the commit (or there is none), 1 when it rejects it;
# any other answer of the command ends the script
accepts() {
  local rc=0 cmd
  [ -n "$accept" ] || return 0
  # the command and its arguments are the words of ACCEPT_COMMAND
  read -ra cmd <<<"$accept"
  "${cmd[@]}" "$1" >&2 || rc=$?
  case "$rc" in
    0 | 1) return "$rc" ;;
    *)
      log "ACCEPT_COMMAND could not judge ${1:0:7} (exit $rc): $accept"; exit 1
      ;;
  esac
}

# state_of <sha> <age in seconds>: green, failed, pending or none
state_of() {
  local sha="$1" age="$2" failed=0 pending=0 none=0 wf ev runs
  for wf in $workflows; do
    runs=$(for ev in $events; do
      gh api "repos/$repo/actions/workflows/$wf/runs?head_sha=$sha&event=$ev&per_page=20" \
        --jq '[.workflow_runs[] | {s: .status, c: .conclusion}]'
    done | jq -s 'add')
    if jq -e 'any(.[]; .c == "success")' <<<"$runs" >/dev/null; then
      continue # a re-run that succeeded counts
    elif jq -e 'any(.[]; .s != "completed")' <<<"$runs" >/dev/null; then
      pending=1
    elif jq -e 'length == 0' <<<"$runs" >/dev/null; then
      none=1
    else
      failed=1
    fi
  done
  if [ "$failed" = 1 ]; then
    echo failed
  elif [ "$pending" = 1 ]; then
    echo pending
  elif [ "$none" = 1 ]; then
    # a commit pushed a moment ago may not have its runs yet
    if [ "$age" -lt $((settle_minutes * 60)) ]; then echo pending; else echo none; fi
  else
    echo green
  fi
}
