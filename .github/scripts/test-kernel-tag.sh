#!/bin/bash
# Testes de kernel-tag.sh com uma lista assinada de mentira (arquivo local):
#   bash .github/scripts/test-kernel-tag.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/v7.x" "$tmp/v6.x"
printf '%s\n' "aaa  linux-7.0.tar.xz" "bbb  linux-7.0.tar.gz" \
  "ccc  linux-7.1.tar.xz" >"$tmp/v7.x/sha256sums.asc"
printf '%s\n' "ddd  linux-6.19.tar.xz" >"$tmp/v6.x/sha256sums.asc"
export KERNEL_CDN="file://$tmp"

fail() {
  echo "FAIL: $1" >&2
  exit 1
}

pick() { printf '%s\n' "$@" | bash "$here/kernel-tag.sh" 2>/dev/null; }

# A mais nova que consta (a v7.2 ainda não tem tarball); 7.10 > 7.9 por versão.
[[ "$(pick v6.19 v7.0 v7.1 v7.2)" == v7.1 ]] || fail "newest listed"
[[ "$(pick v7.0 v7.2)" == v7.0 ]] || fail "falls back to the previous"
[[ "$(pick v6.19 v7.2)" == v6.19 ]] || fail "falls back across series"
! pick v7.2 v8.0 >/dev/null || fail "accepted a tag with no tarball"
# o ponto da versão não é curinga: 7.1 não casa com linux-7x1
printf '%s\n' "eee  linux-7x1.tar.xz" >"$tmp/v7.x/sha256sums.asc"
! pick v7.1 >/dev/null || fail "dot matched any character"
echo "ok    kernel-tag.sh"
