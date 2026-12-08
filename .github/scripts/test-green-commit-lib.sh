#!/usr/bin/env bash
# The stand-in of gh and the helpers of the cases, to be sourced by test-green-commit.sh, which creates the tmp directory
# and the fail counter they use.

declare -g tmp script
mkdir "$tmp/bin"

# A stand-in for `gh api`: the list of commits comes from <scenario>/iter<N>/commits and the runs of a
# workflow on a commit from <scenario>/iter<N>/<workflow>/<sha>.json. N counts the polls of the commit
# list, and the last iteration is repeated, so a scenario can describe a run that finishes later.
cat >"$tmp/bin/gh" <<'GH'
#!/usr/bin/env bash
url="$2"
n=$(cat "$SCENARIO/polls" 2> /dev/null || echo 0)
case "$url" in
  repos/*/commits\?*)
    n=$((n + 1)); echo "$n" > "$SCENARIO/polls"
    d="$SCENARIO/iter$n"; [ -d "$d" ] || d="$SCENARIO/iter$(ls "$SCENARIO" | grep -c '^iter')"
    echo "$d" > "$SCENARIO/dir"; cat "$d/commits" ;;
  repos/*/actions/workflows/*/runs\?*)
    wf="${url#*workflows/}"; wf="${wf%%/*}"; sha="${url#*head_sha=}"; sha="${sha%%&*}"
    ev="${url#*event=}"; ev="${ev%%&*}"; ext=json; [ "$ev" = push ] || ext="$ev.json"
    f="$(cat "$SCENARIO/dir")/$wf/$sha.$ext"; if [ -f "$f" ]; then cat "$f"; else echo '[]'; fi ;;
  *) echo "unexpected $url" >&2; exit 1 ;;
esac
GH
chmod +x "$tmp/bin/gh"

now() { date -u -d "$1" +%Y-%m-%dT%H:%M:%SZ; }
fail=0

# new_iter <scenario> <n>: the commits (newest first) are given as "sha date" lines on stdin
new_iter() {
  mkdir -p "$1/iter$2"
  cat >"$1/iter$2/commits"
}
# runs <scenario> <n> <workflow> <sha> <json>
runs() {
  mkdir -p "$1/iter$2/$3"
  echo "$5" >"$1/iter$2/$3/$4.json"
}
export fail
# Marks the run as failed, for the cases that are not in this file.
mark_failed() { fail=1; }

# run_case <name> <scenario> <expected sha or FAIL> [env...]
run_case() {
  local name="$1" scen="$2" want="$3"; shift 3
  local out rc=0
  # Os ajustes do script que o ambiente do job já define (UPSTREAM_EVENTS no Sail image, por exemplo) são
  # tirados, para cada caso valer com os padrões e só com o que ele mesmo passa.
  out=$(env -u UPSTREAM_BRANCH -u UPSTREAM_EVENTS -u WAIT_MINUTES -u DEPTH -u ACCEPT_COMMAND \
    PATH="$tmp/bin:$PATH" SCENARIO="$scen" POLL_SECONDS=0 SETTLE_MINUTES=10 \
    UPSTREAM_REPO="owner/repo" REQUIRED_WORKFLOWS="ci.yml debug.yml" "$@" bash "$script" 2>"$scen/stderr") || rc=$?
  if [ "$want" = FAIL ]; then
    if [ "$rc" -ne 0 ]; then echo "ok    $name"; else
      echo "WRONG $name: wanted a failure, got $out"
      fail=1
    fi
  elif [ "$rc" -eq 0 ] && [ "$out" = "$want" ]; then
    echo "ok    $name"
  else
    echo "WRONG $name: wanted $want, got '$out' (exit $rc)"
    sed 's/^/        /' "$scen/stderr"
    fail=1
  fi
}
