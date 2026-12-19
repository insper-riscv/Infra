#!/bin/bash
# Testes de green-commit.sh contra respostas prontas da API do GitHub, para que
# a escolha do commit (esperar um que roda, pular um que falhou, aceitar uma
# nova execução) seja conferida sem rede:
#   bash .github/scripts/test-green-commit.sh
set -euo pipefail

# green-commit.sh escreve um bloco no resumo da execução, e num workflow esse é
# o resumo do job que roda este teste: os cenários prontos o encheriam de
# commits que não existem.
unset GITHUB_STEP_SUMMARY

# O gh de mentira e os auxiliares estão em test-green-commit-lib.sh, e os casos
# em test-green-commit-cases-1.sh (1 a 8) e -2.sh (9 a 12).
main() {
  here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  script="$here/green-commit.sh"
  tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp"' EXIT
  # shellcheck source=.github/scripts/test-green-commit-lib.sh
  source "$here/test-green-commit-lib.sh"
  # shellcheck source=.github/scripts/test-green-commit-cases-1.sh
  source "$here/test-green-commit-cases-1.sh"
  # shellcheck source=.github/scripts/test-green-commit-cases-2.sh
  source "$here/test-green-commit-cases-2.sh"

  if ((fail == 0)); then
    echo "all cases passed"
  else
    echo "FAILED"
    exit 1
  fi
}

main "$@"
