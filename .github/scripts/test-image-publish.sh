#!/bin/bash
# Testes de image-publish.sh com um docker de mentira, que anota cada chamada:
#   bash .github/scripts/test-image-publish.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
script="$here/image-publish.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
D1="sha256:$(printf 'a%.0s' {1..64})"
D2="sha256:$(printf 'b%.0s' {1..64})"
export PATH="$tmp/bin:$PATH" LOG="$tmp/log" IMAGE=ghcr.io/o/img
mkdir -p "$tmp/bin" "$tmp/digests"
touch "$tmp/digests/${D1#sha256:}"

# O inspect de :candidate devolve D2, o de :latest, $LATEST (vazio: erro).
cat >"$tmp/bin/docker" <<'MOCK'
#!/bin/bash
echo "$*" >>"$LOG"
if [[ "$*" == *"inspect"* ]]; then
  if [[ "$4" == *:candidate ]]; then echo "$D2"; exit 0; fi
  [[ -n "${LATEST:-}" ]] || exit 1
  echo "$LATEST"
fi
MOCK
chmod +x "$tmp/bin/docker"
export D2

fail() {
  echo "FAIL: $1" >&2
  exit 1
}

# O candidato leva as tags menos latest, e a tag candidate.
out=$(TAGS=$'abc\nlatest' DIGESTS_DIR="$tmp/digests" bash "$script" candidate)
grep -qx "digest=$D2" <<<"$out" || fail "candidate does not print the digest"
grep -q -- "-t $IMAGE:abc" "$LOG" || fail "tag abc missing"
grep -q -- "-t $IMAGE:candidate" "$LOG" || fail "tag candidate missing"
! grep -q -- "-t $IMAGE:latest" "$LOG" || fail "candidate must not tag latest"

# A promoção guarda o latest anterior e aponta o latest ao novo digest.
: >"$LOG"
LATEST="$D1" TAGS=$'abc\nlatest' DIGEST="$D2" bash "$script" promote >/dev/null
grep -q -- "--tag $IMAGE:previous $IMAGE@$D1" "$LOG" || fail "no previous"
grep -q -- "--tag $IMAGE:latest $IMAGE@$D2" "$LOG" || fail "no latest"

# Sem latest anterior (primeira publicação) ou igual ao novo: sem previous.
: >"$LOG"
TAGS=$'abc\nlatest' DIGEST="$D2" bash "$script" promote >/dev/null
! grep -q "previous" "$LOG" || fail "previous on a first publication"
: >"$LOG"
LATEST="$D2" TAGS=latest DIGEST="$D2" bash "$script" promote >/dev/null
! grep -q "previous" "$LOG" || fail "previous equal to the new digest"

# Sem latest nas tags, nada é promovido; digest inválido reprova.
: >"$LOG"
TAGS=abc DIGEST="$D2" bash "$script" promote >/dev/null
[[ ! -s "$LOG" ]] || fail "promoted without latest in TAGS"
! TAGS=latest DIGEST=x bash "$script" promote 2>/dev/null || fail "bad digest"
echo "ok    image-publish.sh"
