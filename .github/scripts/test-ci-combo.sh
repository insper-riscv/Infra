#!/bin/bash
# Testes de ci-combo.sh (o nome da combinação de um nível e a decisão de
# construí-lo) com um docker de mentira, sem rede:
#   bash .github/scripts/test-ci-combo.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
failures=0

# O docker de mentira: `inspect --format` imprime o digest de FAKE_DIGEST (que
# guarda a tag pedida em $tmp/asked), e um inspect sem --format diz se a tag
# da combinação existe (FAKE_EXISTS=1).
mkdir "$tmp/bin"
cat >"$tmp/bin/docker" <<'FAKE'
#!/bin/bash
if [[ "$*" == *--format* ]]; then
  echo "$4" >>"$FAKE_ASKED"
  echo "sha256:${FAKE_DIGEST}"
else
  [[ "${FAKE_EXISTS:-0}" == 1 ]]
fi
FAKE
chmod +x "$tmp/bin/docker"

# Roda ci-combo.sh e imprime a saída em $GITHUB_OUTPUT. Argumentos: as
# variáveis de ambiente a mais (NOME=valor) e depois os argumentos do script.
combo() {
  local out="$tmp/out"
  : >"$out"
  env PATH="$tmp/bin:$PATH" OWNER=ghcr.io/o FROM=5 LEVELS="" \
    EVENT=schedule BUILT="" FAKE_ASKED="$tmp/asked" \
    FAKE_DIGEST=abcdef0123456789abcdef GITHUB_OUTPUT="$out" "$@" \
    >/dev/null 2>&1 || echo "status=$?" >>"$out"
  cat "$out"
}

# Confere que a saída tem a linha. Argumentos: o nome do caso, a saída e a
# linha esperada.
expect_line() {
  if grep -qxF "$3" <<<"$2"; then
    echo "ok    $1"
  else
    echo "FAIL  $1: no '$3' in: $(tr '\n' ' ' <<<"$2")"
    failures=$((failures + 1))
  fi
}

main() {
  local got script="$here/ci-combo.sh"
  got=$(combo FAKE_EXISTS=1 bash "$script" 2 ci-vhdl tagbelow vhdl gcc-x \
    ci-elf vhdl)
  expect_line "short com o digest do nível de baixo" "$got" \
    "short=vhdl-abcdef012345-gcc-x"
  expect_line "chave do digest" "$got" "vhdl=sha256:abcdef0123456789abcdef"
  if grep -qxF "build=true" <<<"$got"; then
    echo "FAIL  combinação publicada não deveria construir"
    failures=$((failures + 1))
  else
    echo "ok    combinação publicada não constrói"
  fi
  got=$(combo FAKE_EXISTS=0 bash "$script" 2 ci-vhdl tagbelow vhdl gcc-x \
    ci-elf vhdl)
  expect_line "combinação nova constrói" "$got" "build=true"
  got=$(combo BUILT=sha256:1111111111112222 bash "$script" 2 ci-vhdl t vhdl \
    s ci-elf vhdl)
  expect_line "usa o digest do run" "$got" "short=vhdl-111111111111-s"
  got=$(combo EVENT=pull_request LEVELS="2" bash "$script" 2 ci-vhdl t vhdl \
    s ci-elf vhdl)
  expect_line "pull request constrói o nível alterado" "$got" "build=true"
  if grep -q "ci-vhdl:latest" "$tmp/asked"; then
    echo "ok    pull request lê a latest"
  else
    echo "FAIL  pull request deveria ler a latest"
    failures=$((failures + 1))
  fi
  got=$(combo bash "$script" 2 ci-vhdl t vhdl "$(printf 'x%.0s' {1..140})" \
    ci-elf vhdl)
  expect_line "tag longa demais falha" "$got" "status=1"
  ((failures == 0)) || exit 1
}

main "$@"
