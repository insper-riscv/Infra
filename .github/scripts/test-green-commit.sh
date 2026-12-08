#!/usr/bin/env bash
# Tests of green-commit.sh against canned answers of the GitHub API, so the choice of the
# commit (wait for a running one, skip a failed one, accept a re-run) is checked without the
# network:  bash .github/scripts/test-green-commit.sh
set -euo pipefail

# green-commit.sh writes a block to the summary of the run, and in a workflow that is the summary of
# the job that runs this test: the canned scenarios would fill it with commits that do not exist.
unset GITHUB_STEP_SUMMARY

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
script="$here/green-commit.sh"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/bin"

# A stand-in for `gh api`: the list of commits comes from <scenario>/iter<N>/commits and the runs of a
# workflow on a commit from <scenario>/iter<N>/<workflow>/<sha>.json. N counts the polls of the commit
# list, and the last iteration is repeated, so a scenario can describe a run that finishes later.
cat > "$tmp/bin/gh" <<'GH'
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
new_iter() { mkdir -p "$1/iter$2"; cat > "$1/iter$2/commits"; }
# runs <scenario> <n> <workflow> <sha> <json>
runs() { mkdir -p "$1/iter$2/$3"; echo "$5" > "$1/iter$2/$3/$4.json"; }
ok='[{"s":"completed","c":"success"}]'
bad='[{"s":"completed","c":"failure"}]'
running='[{"s":"in_progress","c":null}]'

# run_case <name> <scenario> <expected sha or FAIL> [env...]
run_case() {
  local name="$1" scen="$2" want="$3"; shift 3
  local out rc=0
  # Os ajustes do script que o ambiente do job já define (UPSTREAM_EVENTS no Sail image, por exemplo) são
  # tirados, para cada caso valer com os padrões e só com o que ele mesmo passa.
  out=$(env -u UPSTREAM_BRANCH -u UPSTREAM_EVENTS -u WAIT_MINUTES -u DEPTH -u ACCEPT_COMMAND \
        PATH="$tmp/bin:$PATH" SCENARIO="$scen" POLL_SECONDS=0 SETTLE_MINUTES=10 \
        UPSTREAM_REPO="owner/repo" REQUIRED_WORKFLOWS="ci.yml debug.yml" "$@" bash "$script" 2> "$scen/stderr") || rc=$?
  if [ "$want" = FAIL ]; then
    if [ "$rc" -ne 0 ]; then echo "ok    $name"; else echo "WRONG $name: wanted a failure, got $out"; fail=1; fi
  elif [ "$rc" -eq 0 ] && [ "$out" = "$want" ]; then echo "ok    $name"
  else echo "WRONG $name: wanted $want, got '$out' (exit $rc)"; sed 's/^/        /' "$scen/stderr"; fail=1; fi
}

old="$(now '-5 hours')"; older="$(now '-9 hours')"; fresh="$(now '-2 minutes')"
A=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa; B=bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb; C=cccccccccccccccccccccccccccccccccccccccc

# 1. the newest commit is green: it is the one
s="$tmp/s1"; new_iter "$s" 1 <<< "$A $old"$'\n'"$B $older"
runs "$s" 1 ci.yml $A "$ok"; runs "$s" 1 debug.yml $A "$ok"; runs "$s" 1 ci.yml $B "$ok"; runs "$s" 1 debug.yml $B "$ok"
run_case "newest green" "$s" $A

# 2. the newest failed in one workflow: the previous one is taken
s="$tmp/s2"; new_iter "$s" 1 <<< "$A $old"$'\n'"$B $older"
runs "$s" 1 ci.yml $A "$ok"; runs "$s" 1 debug.yml $A "$bad"; runs "$s" 1 ci.yml $B "$ok"; runs "$s" 1 debug.yml $B "$ok"
run_case "newest failed, previous taken" "$s" $B

# 3. the newest is running and finishes green on the next poll: wait for it
s="$tmp/s3"; new_iter "$s" 1 <<< "$A $old"$'\n'"$B $older"; new_iter "$s" 2 <<< "$A $old"$'\n'"$B $older"
runs "$s" 1 ci.yml $A "$ok"; runs "$s" 1 debug.yml $A "$running"; runs "$s" 1 ci.yml $B "$ok"; runs "$s" 1 debug.yml $B "$ok"
runs "$s" 2 ci.yml $A "$ok"; runs "$s" 2 debug.yml $A "$ok"; runs "$s" 2 ci.yml $B "$ok"; runs "$s" 2 debug.yml $B "$ok"
run_case "running, then green: waits" "$s" $A WAIT_MINUTES=5

# 4. the newest is running and finishes failed: the previous one is taken
s="$tmp/s4"; new_iter "$s" 1 <<< "$A $old"$'\n'"$B $older"; new_iter "$s" 2 <<< "$A $old"$'\n'"$B $older"
runs "$s" 1 ci.yml $A "$ok"; runs "$s" 1 debug.yml $A "$running"; runs "$s" 1 ci.yml $B "$ok"; runs "$s" 1 debug.yml $B "$ok"
runs "$s" 2 ci.yml $A "$ok"; runs "$s" 2 debug.yml $A "$bad"; runs "$s" 2 ci.yml $B "$ok"; runs "$s" 2 debug.yml $B "$ok"
run_case "running, then failed: previous" "$s" $B WAIT_MINUTES=5

# 5. the newest never finishes and the wait is over: the previous green one is taken
s="$tmp/s5"; new_iter "$s" 1 <<< "$A $old"$'\n'"$B $older"
runs "$s" 1 ci.yml $A "$ok"; runs "$s" 1 debug.yml $A "$running"; runs "$s" 1 ci.yml $B "$ok"; runs "$s" 1 debug.yml $B "$ok"
run_case "wait over: previous green" "$s" $B WAIT_MINUTES=0

# 6. a re-run that succeeded after a failure counts
s="$tmp/s6"; new_iter "$s" 1 <<< "$A $old"
runs "$s" 1 ci.yml $A "$ok"; runs "$s" 1 debug.yml $A '[{"s":"completed","c":"failure"},{"s":"completed","c":"success"}]'
run_case "re-run that succeeded" "$s" $A

# 7. a commit with no run of a workflow is skipped when old, and waited for when it is a moment old
s="$tmp/s7"; new_iter "$s" 1 <<< "$A $old"$'\n'"$B $older"
runs "$s" 1 ci.yml $A "$ok"; runs "$s" 1 ci.yml $B "$ok"; runs "$s" 1 debug.yml $B "$ok"
run_case "no run on an old commit: skipped" "$s" $B
s="$tmp/s8"; new_iter "$s" 1 <<< "$A $fresh"$'\n'"$B $older"; new_iter "$s" 2 <<< "$A $fresh"$'\n'"$B $older"
runs "$s" 1 ci.yml $B "$ok"; runs "$s" 1 debug.yml $B "$ok"
runs "$s" 2 ci.yml $A "$ok"; runs "$s" 2 debug.yml $A "$ok"; runs "$s" 2 ci.yml $B "$ok"; runs "$s" 2 debug.yml $B "$ok"
run_case "no run yet on a commit pushed a moment ago: waits" "$s" $A WAIT_MINUTES=5

# 9. nothing green in the window: an error
s="$tmp/s9"; new_iter "$s" 1 <<< "$A $old"$'\n'"$C $older"
runs "$s" 1 ci.yml $A "$bad"; runs "$s" 1 ci.yml $C "$bad"
run_case "nothing green" "$s" FAIL

# 10. a merge queue runs the CI on merge_group: the commit has no push run, and counts only when that
# event is listed (a commit with a failed push run and a green merge_group run is green too)
s="$tmp/s10"; new_iter "$s" 1 <<< "$A $old"$'\n'"$B $older"
mkdir -p "$s/iter1/ci.yml" "$s/iter1/debug.yml"
echo "$ok" > "$s/iter1/ci.yml/$A.merge_group.json"; echo "$ok" > "$s/iter1/debug.yml/$A.merge_group.json"
runs "$s" 1 ci.yml $B "$ok"; runs "$s" 1 debug.yml $B "$ok"
run_case "merge_group not listed: skipped" "$s" $B
run_case "merge_group listed: counts" "$s" $A UPSTREAM_EVENTS="push merge_group"
echo "$bad" > "$s/iter1/ci.yml/$A.json"
run_case "failed push, green merge_group, both listed" "$s" $A UPSTREAM_EVENTS="push merge_group"

# 11. ACCEPT_COMMAND: only the commits it accepts are looked at, the green ones it rejects are passed over
# (the Sail image walks back to a commit that declares the Sail version ACT4 requires), and a command
# that cannot judge a commit (exit 2) is an error, not a rejection. The stand-in accepts the commits
# listed in the file it is given, and answers 2 for those in <file>.err.
cat > "$tmp/bin/accept-listed" <<'ACCEPT'
#!/usr/bin/env bash
list="$1"; sha="$2"
if grep -qx "$sha" "$list.err" 2> /dev/null; then exit 2; fi
grep -qx "$sha" "$list"
ACCEPT
chmod +x "$tmp/bin/accept-listed"
s="$tmp/s11"; new_iter "$s" 1 <<< "$A $old"$'\n'"$B $older"$'\n'"$C $older"
for x in $A $B $C; do runs "$s" 1 ci.yml "$x" "$ok"; runs "$s" 1 debug.yml "$x" "$ok"; done
printf '%s\n' "$B" "$C" > "$s/accept"
run_case "accept: the newest green is rejected, the next accepted is taken" "$s" $B ACCEPT_COMMAND="accept-listed $s/accept"
printf '%s\n' "$C" > "$s/accept"
run_case "accept: walks back over several rejected green commits" "$s" $C ACCEPT_COMMAND="accept-listed $s/accept"
: > "$s/accept"
run_case "accept: no green commit accepted, an error" "$s" FAIL ACCEPT_COMMAND="accept-listed $s/accept"
printf '%s\n' "$B" > "$s/accept"; printf '%s\n' "$A" > "$s/accept.err"
run_case "accept: a command that cannot judge stops the choice" "$s" FAIL ACCEPT_COMMAND="accept-listed $s/accept"
rm "$s/accept.err"

# 12. a rejected commit that is still running is not waited for: it could never be taken
s="$tmp/s12"; new_iter "$s" 1 <<< "$A $old"$'\n'"$B $older"; new_iter "$s" 2 <<< "$A $old"$'\n'"$B $older"
runs "$s" 1 ci.yml $A "$running"; runs "$s" 1 debug.yml $A "$running"; runs "$s" 1 ci.yml $B "$ok"; runs "$s" 1 debug.yml $B "$ok"
runs "$s" 2 ci.yml $A "$ok"; runs "$s" 2 debug.yml $A "$ok"; runs "$s" 2 ci.yml $B "$ok"; runs "$s" 2 debug.yml $B "$ok"
printf '%s\n' "$B" > "$s/accept"
run_case "accept: a rejected running commit is not waited for" "$s" $B WAIT_MINUTES=5 ACCEPT_COMMAND="accept-listed $s/accept"
if [ "$(cat "$s/polls")" != 1 ]; then echo "WRONG accept: polled $(cat "$s/polls") times, wanted 1"; fail=1; fi

if [ "$fail" -eq 0 ]; then
  echo "all cases passed"
else
  echo "FAILED"
  exit 1
fi
