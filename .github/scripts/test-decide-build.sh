#!/bin/bash
# Testes de decide-build.sh com um docker de mentira (a tag existe ou não):
#   bash .github/scripts/test-decide-build.sh
set -euo pipefail

script="$(dirname "${BASH_SOURCE[0]}")/decide-build.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/bin"
cat >"$tmp/bin/docker" <<'MOCK'
#!/bin/bash
[[ "${EXISTS:-0}" == 1 ]]
MOCK
chmod +x "$tmp/bin/docker"
export PATH="$tmp/bin:$PATH" GITHUB_OUTPUT="$tmp/out"

fail() {
  echo "FAIL: $1" >&2
  exit 1
}

# Roda com EXISTS=$1 e force=$2 e confere o build escrito.
case_of() {
  : >"$GITHUB_OUTPUT"
  EXISTS="$1" bash "$script" img:tag "$2" "Building." >/dev/null
  grep -qx "build=$3" "$GITHUB_OUTPUT" || fail "exists=$1 force=$2: want $3"
}

case_of 0 "" true
case_of 1 "" false
case_of 1 false false
case_of 1 true true
case_of 0 true true
echo "ok    decide-build.sh"
