#!/bin/bash
# Testes de failure-alert.sh com um gh de mentira que anota as chamadas:
#   bash .github/scripts/test-failure-alert.sh
set -euo pipefail

script="$(dirname "${BASH_SOURCE[0]}")/failure-alert.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/bin"
# `gh issue list` imprime $OPEN (o número já aberto, ou nada)
cat >"$tmp/bin/gh" <<'MOCK'
#!/bin/bash
echo "$*" >>"$LOG"
[[ "$2" != list ]] || echo "${OPEN:-}"
MOCK
chmod +x "$tmp/bin/gh"
export PATH="$tmp/bin:$PATH" LOG="$tmp/log" REPO=o/r WORKFLOW="GCC image"
export RUN_ID=1 RUN_URL=https://x/runs/1

fail() {
  echo "FAIL: $1" >&2
  exit 1
}

bash "$script" >/dev/null
grep -q "issue create -R o/r --title Falha agendada: GCC image" "$LOG" \
  || fail "did not open an issue"
: >"$LOG"
OPEN=42 bash "$script" >/dev/null
grep -q "issue comment 42" "$LOG" || fail "did not comment on the open issue"
! grep -q "issue create" "$LOG" || fail "opened a duplicate issue"
echo "ok    failure-alert.sh"
