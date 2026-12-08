#!/usr/bin/env bash
# Cases 1 to 8 of test-green-commit.sh, to be sourced by test-green-commit.sh, which creates the tmp directory
# and the fail counter they use.

declare -g tmp
ok='[{"s":"completed","c":"success"}]'
bad='[{"s":"completed","c":"failure"}]'
running='[{"s":"in_progress","c":null}]'
old="$(now '-5 hours')"
older="$(now '-9 hours')"
fresh="$(now '-2 minutes')"
A=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
B=bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb

# 1. the newest commit is green: it is the one
s="$tmp/s1"
new_iter "$s" 1 <<<"$A $old"$'\n'"$B $older"
runs "$s" 1 ci.yml $A "$ok"
runs "$s" 1 debug.yml $A "$ok"
runs "$s" 1 ci.yml $B "$ok"
runs "$s" 1 debug.yml $B "$ok"
run_case "newest green" "$s" $A

# 2. the newest failed in one workflow: the previous one is taken
s="$tmp/s2"
new_iter "$s" 1 <<<"$A $old"$'\n'"$B $older"
runs "$s" 1 ci.yml $A "$ok"
runs "$s" 1 debug.yml $A "$bad"
runs "$s" 1 ci.yml $B "$ok"
runs "$s" 1 debug.yml $B "$ok"
run_case "newest failed, previous taken" "$s" $B

# 3. the newest is running and finishes green on the next poll: wait for it
s="$tmp/s3"
new_iter "$s" 1 <<<"$A $old"$'\n'"$B $older"
new_iter "$s" 2 <<<"$A $old"$'\n'"$B $older"
runs "$s" 1 ci.yml $A "$ok"
runs "$s" 1 debug.yml $A "$running"
runs "$s" 1 ci.yml $B "$ok"
runs "$s" 1 debug.yml $B "$ok"
runs "$s" 2 ci.yml $A "$ok"
runs "$s" 2 debug.yml $A "$ok"
runs "$s" 2 ci.yml $B "$ok"
runs "$s" 2 debug.yml $B "$ok"
run_case "running, then green: waits" "$s" $A WAIT_MINUTES=5

# 4. the newest is running and finishes failed: the previous one is taken
s="$tmp/s4"
new_iter "$s" 1 <<<"$A $old"$'\n'"$B $older"
new_iter "$s" 2 <<<"$A $old"$'\n'"$B $older"
runs "$s" 1 ci.yml $A "$ok"
runs "$s" 1 debug.yml $A "$running"
runs "$s" 1 ci.yml $B "$ok"
runs "$s" 1 debug.yml $B "$ok"
runs "$s" 2 ci.yml $A "$ok"
runs "$s" 2 debug.yml $A "$bad"
runs "$s" 2 ci.yml $B "$ok"
runs "$s" 2 debug.yml $B "$ok"
run_case "running, then failed: previous" "$s" $B WAIT_MINUTES=5

# 5. the newest never finishes and the wait is over: the previous green one is taken
s="$tmp/s5"
new_iter "$s" 1 <<<"$A $old"$'\n'"$B $older"
runs "$s" 1 ci.yml $A "$ok"
runs "$s" 1 debug.yml $A "$running"
runs "$s" 1 ci.yml $B "$ok"
runs "$s" 1 debug.yml $B "$ok"
run_case "wait over: previous green" "$s" $B WAIT_MINUTES=0

# 6. a re-run that succeeded after a failure counts
s="$tmp/s6"
new_iter "$s" 1 <<<"$A $old"
runs "$s" 1 ci.yml $A "$ok"
runs "$s" 1 debug.yml $A '[{"s":"completed","c":"failure"},{"s":"completed","c":"success"}]'
run_case "re-run that succeeded" "$s" $A

# 7. a commit with no run of a workflow is skipped when old, and waited for when it is a moment old
s="$tmp/s7"
new_iter "$s" 1 <<<"$A $old"$'\n'"$B $older"
runs "$s" 1 ci.yml $A "$ok"
runs "$s" 1 ci.yml $B "$ok"
runs "$s" 1 debug.yml $B "$ok"
run_case "no run on an old commit: skipped" "$s" $B
s="$tmp/s8"
new_iter "$s" 1 <<<"$A $fresh"$'\n'"$B $older"
new_iter "$s" 2 <<<"$A $fresh"$'\n'"$B $older"
runs "$s" 1 ci.yml $B "$ok"
runs "$s" 1 debug.yml $B "$ok"
runs "$s" 2 ci.yml $A "$ok"
runs "$s" 2 debug.yml $A "$ok"
runs "$s" 2 ci.yml $B "$ok"
runs "$s" 2 debug.yml $B "$ok"
run_case "no run yet on a commit pushed a moment ago: waits" "$s" $A WAIT_MINUTES=5
