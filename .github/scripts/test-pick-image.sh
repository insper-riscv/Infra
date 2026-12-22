#!/bin/bash
# Testes de pick-image.sh com um docker de mentira:
#   bash .github/scripts/test-pick-image.sh
set -euo pipefail

script="$(dirname "${BASH_SOURCE[0]}")/pick-image.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/bin"
# BAD lista as tags (separadas por espaço) cuja checagem falha; o inspect
# devolve um digest que carrega a tag.
cat >"$tmp/bin/docker" <<'MOCK'
#!/bin/bash
case "$1" in
  pull) exit 0 ;;
  run)
    for bad in $BAD; do [[ "$3" == *":$bad" ]] && exit 1; done
    exit 0
    ;;
  image) echo "${5%%:*}@sha256:${5##*:}" ;;
esac
MOCK
chmod +x "$tmp/bin/docker"
export PATH="$tmp/bin:$PATH"

fail() {
  echo "FAIL: $1" >&2
  exit 1
}

pick() { BAD="$1" bash "$script" ghcr.io/o/img 2>/dev/null; }

[[ "$(pick "")" == "image=ghcr.io/o/img@sha256:latest" ]] || fail "latest"
[[ "$(pick latest)" == "image=ghcr.io/o/img@sha256:previous" ]] \
  || fail "previous when latest is broken"
[[ "$(pick "latest previous")" == "image=ghcr.io/o/img:latest" ]] \
  || fail "latest with a warning when both are broken"
echo "ok    pick-image.sh"
