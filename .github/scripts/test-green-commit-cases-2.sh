#!/usr/bin/env bash
# Cases 9 to 12 of test-green-commit.sh, to be sourced by test-green-commit.sh, which creates the tmp directory
# and the fail counter they use.

declare -g tmp old older
ok='[{"s":"completed","c":"success"}]'
bad='[{"s":"completed","c":"failure"}]'
running='[{"s":"in_progress","c":null}]'
A=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
B=bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
C=cccccccccccccccccccccccccccccccccccccccc
# 9. nothing green in the window: an error
s="$tmp/s9"
new_iter "$s" 1 <<<"$A $old"$'\n'"$C $older"
runs "$s" 1 ci.yml $A "$bad"
runs "$s" 1 ci.yml $C "$bad"
run_case "nothing green" "$s" FAIL

# 10. a merge queue runs the CI on merge_group: the commit has no push run, and counts only when that
# event is listed (a commit with a failed push run and a green merge_group run is green too)
s="$tmp/s10"
new_iter "$s" 1 <<<"$A $old"$'\n'"$B $older"
mkdir -p "$s/iter1/ci.yml" "$s/iter1/debug.yml"
echo "$ok" >"$s/iter1/ci.yml/$A.merge_group.json"
echo "$ok" >"$s/iter1/debug.yml/$A.merge_group.json"
runs "$s" 1 ci.yml $B "$ok"
runs "$s" 1 debug.yml $B "$ok"
run_case "merge_group not listed: skipped" "$s" $B
run_case "merge_group listed: counts" "$s" $A UPSTREAM_EVENTS="push merge_group"
echo "$bad" >"$s/iter1/ci.yml/$A.json"
run_case "failed push, green merge_group, both listed" "$s" $A UPSTREAM_EVENTS="push merge_group"

# 11. ACCEPT_COMMAND: only the commits it accepts are looked at, the green ones it rejects are passed over
# (the Sail image walks back to a commit that declares the Sail version ACT4 requires), and a command
# that cannot judge a commit (exit 2) is an error, not a rejection. The stand-in accepts the commits
# listed in the file it is given, and answers 2 for those in <file>.err.
cat >"$tmp/bin/accept-listed" <<'ACCEPT'
#!/usr/bin/env bash
list="$1"; sha="$2"
if grep -qx "$sha" "$list.err" 2> /dev/null; then exit 2; fi
grep -qx "$sha" "$list"
ACCEPT
chmod +x "$tmp/bin/accept-listed"
s="$tmp/s11"
new_iter "$s" 1 <<<"$A $old"$'\n'"$B $older"$'\n'"$C $older"
for x in $A $B $C; do
  runs "$s" 1 ci.yml "$x" "$ok"
  runs "$s" 1 debug.yml "$x" "$ok"
done
printf '%s\n' "$B" "$C" >"$s/accept"
run_case "accept: the newest green is rejected, the next accepted is taken" "$s" $B ACCEPT_COMMAND="accept-listed $s/accept"
printf '%s\n' "$C" >"$s/accept"
run_case "accept: walks back over several rejected green commits" "$s" $C ACCEPT_COMMAND="accept-listed $s/accept"
: >"$s/accept"
run_case "accept: no green commit accepted, an error" "$s" FAIL ACCEPT_COMMAND="accept-listed $s/accept"
printf '%s\n' "$B" >"$s/accept"
printf '%s\n' "$A" >"$s/accept.err"
run_case "accept: a command that cannot judge stops the choice" "$s" FAIL ACCEPT_COMMAND="accept-listed $s/accept"
rm "$s/accept.err"

# 12. a rejected commit that is still running is not waited for: it could never be taken
s="$tmp/s12"
new_iter "$s" 1 <<<"$A $old"$'\n'"$B $older"
new_iter "$s" 2 <<<"$A $old"$'\n'"$B $older"
runs "$s" 1 ci.yml $A "$running"
runs "$s" 1 debug.yml $A "$running"
runs "$s" 1 ci.yml $B "$ok"
runs "$s" 1 debug.yml $B "$ok"
runs "$s" 2 ci.yml $A "$ok"
runs "$s" 2 debug.yml $A "$ok"
runs "$s" 2 ci.yml $B "$ok"
runs "$s" 2 debug.yml $B "$ok"
printf '%s\n' "$B" >"$s/accept"
run_case "accept: a rejected running commit is not waited for" "$s" $B WAIT_MINUTES=5 ACCEPT_COMMAND="accept-listed $s/accept"
if [ "$(cat "$s/polls")" != 1 ]; then
  echo "WRONG accept: polled $(cat "$s/polls") times, wanted 1"
  mark_failed
fi
