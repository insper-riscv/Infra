#!/usr/bin/env bash
# Tests of sail-version.sh against canned files and canned answers of the GitHub API, so reading the
# Sail version ACT4 requires, reading the one a commit of sail-riscv declares, and walking back to the
# newest green commit that declares the required one are checked without the network:
#   bash .github/scripts/test-sail-version.sh
set -euo pipefail

unset GITHUB_STEP_SUMMARY

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
lib="$here/sail-version.sh"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin" "$tmp/raw"

# A stand-in for `curl -fsSL <url>`: https://raw.githubusercontent.com/<path> is served from $tmp/raw/<path>,
# and a file that is not there is a failed download, as curl -f gives for a 404.
cat > "$tmp/bin/curl" <<'CURL'
#!/usr/bin/env bash
for url in "$@"; do :; done
f="$RAW/${url#https://raw.githubusercontent.com/}"
if [ -f "$f" ]; then cat "$f"; else exit 22; fi
CURL
# A stand-in for `gh api`: the commits of every branch are in $tmp/commits and every run of every workflow
# succeeded; it writes the URLs it is asked for in $tmp/gh.log.
cat > "$tmp/bin/gh" <<'GH'
#!/usr/bin/env bash
echo "$2" >> "$LOG"
case "$2" in
  repos/*/commits\?*) cat "$COMMITS" ;;
  repos/*/actions/workflows/*/runs\?*) echo '[{"s":"completed","c":"success"}]' ;;
  *) echo "unexpected $2" >&2; exit 1 ;;
esac
GH
chmod +x "$tmp/bin/curl" "$tmp/bin/gh"
export PATH="$tmp/bin:$PATH" RAW="$tmp/raw" LOG="$tmp/gh.log" COMMITS="$tmp/commits"

fail=0
check() {   # check <name> <wanted> <got>
  if [ "$2" = "$3" ]; then echo "ok    $1"; else echo "WRONG $1: wanted '$2', got '$3'"; fail=1; fi
}
# sail_cmake <repo> <sha> <version>: the cmake/project_version.cmake of a commit of sail-riscv
sail_cmake() {
  mkdir -p "$RAW/$1/$2/cmake"
  printf 'set(sail_riscv_version_major 0)\nset(sail_riscv_release_version "%s")\n' "$3" > "$RAW/$1/$2/cmake/project_version.cmake"
}
# act4_config <sha> <line>: the framework/src/act/config.py of a commit of ACT4
act4_config() {
  mkdir -p "$RAW/riscv/riscv-arch-test/$1/framework/src/act"
  printf 'import os\n%s\nOTHER = "x"\n' "$2" > "$RAW/riscv/riscv-arch-test/$1/framework/src/act/config.py"
}

# shellcheck source=SCRIPTDIR/sail-version.sh
. "$lib"
A=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa; B=bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb; C=cccccccccccccccccccccccccccccccccccccccc

# 1. the Sail version ACT4 requires
act4_config $A 'REQUIRED_SAIL_VERSION = "0.16"'
check "required_sail reads the version" 0.16 "$(required_sail $A)"
act4_config $B 'REQUIRED_SAIL_VERSION="0.17"  # bumped'
check "required_sail without spaces and with a comment" 0.17 "$(required_sail $B)"
act4_config $C 'REQUIRED_SAIL_VERSION = "latest"'
check "required_sail: not a version, nothing" "" "$(required_sail $C)"
check "required_sail: no file, nothing" "" "$(required_sail dddddddddddddddddddddddddddddddddddddddd)"

# 2. the Sail version a commit of sail-riscv declares
sail_cmake o/sail $A 0.17; sail_cmake o/sail $B 0.16; sail_cmake o/sail $C 0.16.1
check "sail_release_of reads the version" 0.17 "$(sail_release_of o/sail $A)"
check "sail_release_of with a patch number" 0.16.1 "$(sail_release_of o/sail $C)"
check "sail_release_of: no file, nothing" "" "$(sail_release_of o/sail dddddddddddddddddddddddddddddddddddddddd)"
rc=0; sail_release_is o/sail 0.16 $B || rc=$?; check "sail_release_is: same version" 0 $rc
rc=0; sail_release_is o/sail 0.16 $A || rc=$?; check "sail_release_is: other version" 1 $rc
rc=0; sail_release_is o/sail 0.16 dddddddddddddddddddddddddddddddddddddddd 2> /dev/null || rc=$?
check "sail_release_is: unreadable" 2 $rc
rc=0; bash "$lib" sail_release_is o/sail 0.16 $B || rc=$?; check "run as a command" 0 $rc
rc=0; bash "$lib" rm -rf / 2> /dev/null || rc=$?; check "run as a command: only its functions" 64 $rc

# 3. act4_green_commit follows the act4 branch of riscv/riscv-arch-test and its regress.yml
now="$(date -u -d '-5 hours' +%Y-%m-%dT%H:%M:%SZ)"
echo "$A $now" > "$COMMITS"; : > "$LOG"
check "act4_green_commit prints the green commit" $A "$(act4_green_commit 2> /dev/null)"
check "act4_green_commit asks for the act4 branch" 1 "$(grep -c '^repos/riscv/riscv-arch-test/commits?sha=act4&' "$LOG")"
check "act4_green_commit asks for regress.yml on push" 1 \
      "$(grep -c "^repos/riscv/riscv-arch-test/actions/workflows/regress.yml/runs?head_sha=$A&event=push&" "$LOG")"

# 4. the walk of the Sail image: the newest green commit that declares the version ACT4 requires
printf '%s %s\n' $A "$now" $B "$now" $C "$now" > "$COMMITS"
walk() {   # walk <version>: what green-commit.sh chooses, or FAIL
  UPSTREAM_REPO=o/sail REQUIRED_WORKFLOWS=ci.yml WAIT_MINUTES=0 POLL_SECONDS=0 \
    ACCEPT_COMMAND="bash $lib sail_release_is o/sail $1" bash "$here/green-commit.sh" 2> /dev/null || echo FAIL
}
check "walk: the newest declares the version" $A "$(walk 0.17)"
check "walk: back to an older commit" $B "$(walk 0.16)"
check "walk: no commit declares it, a failure" FAIL "$(walk 0.15)"
rm "$RAW/o/sail/$A/cmake/project_version.cmake"
check "walk: a commit whose version cannot be read stops it" FAIL "$(walk 0.16)"

if [ "$fail" -ne 0 ]; then echo "FAILED"; exit 1; fi
echo "all cases passed"
