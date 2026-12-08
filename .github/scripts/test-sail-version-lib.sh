#!/usr/bin/env bash
# The stand-ins of curl and gh, and the helpers, of test-sail-version.sh, to be
# sourced by it. They use the tmp directory that script creates.

declare -g tmp
mkdir -p "$tmp/bin" "$tmp/raw"

# A stand-in for `curl -fsSL <url>`: https://raw.githubusercontent.com/<path> is served from $tmp/raw/<path>,
# and a file that is not there is a failed download, as curl -f gives for a 404.
cat >"$tmp/bin/curl" <<'CURL'
#!/usr/bin/env bash
for url in "$@"; do :; done
f="$RAW/${url#https://raw.githubusercontent.com/}"
if [ -f "$f" ]; then cat "$f"; else exit 22; fi
CURL
# A stand-in for `gh api`: the commits of every branch are in $tmp/commits and every run of every workflow
# succeeded; it writes the URLs it is asked for in $tmp/gh.log.
cat >"$tmp/bin/gh" <<'GH'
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
export fail
check() { # check <name> <wanted> <got>
  if [ "$2" = "$3" ]; then echo "ok    $1"; else
    echo "WRONG $1: wanted '$2', got '$3'"
    fail=1
  fi
}
# sail_cmake <repo> <sha> <version>: the cmake/project_version.cmake of a commit of sail-riscv
sail_cmake() {
  mkdir -p "$RAW/$1/$2/cmake"
  printf 'set(sail_riscv_version_major 0)\nset(sail_riscv_release_version "%s")\n' "$3" >"$RAW/$1/$2/cmake/project_version.cmake"
}
# act4_config <sha> <line>: the framework/src/act/config.py of a commit of ACT4
act4_config() {
  mkdir -p "$RAW/riscv/riscv-arch-test/$1/framework/src/act"
  printf 'import os\n%s\nOTHER = "x"\n' "$2" >"$RAW/riscv/riscv-arch-test/$1/framework/src/act/config.py"
}
