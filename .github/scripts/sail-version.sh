#!/bin/bash
# A versão do Sail que o ACT4 exige e a que um commit do sail-riscv declara,
# para a imagem do Sail (sail-image.yml) e o plano da imagem do ACT4
# (ci-images.yml), que têm de concordar nas duas. Lido com `source`, define as
# funções abaixo; rodado como `bash sail-version.sh <função> <argumentos>`,
# executa uma delas (green-commit.sh chama sail_release_is assim, pelo
# ACCEPT_COMMAND).
#
# act4_green_commit imprime o commit do ACT4 a seguir: o mais novo do ramo act4
# em que o workflow de regressão do upstream passou (green-commit.sh, esperando
# até 5 minutos por um mais novo ainda rodando). Precisa de GH_TOKEN.
#
# required_sail <commit do ACT4> imprime a versão do Sail que o commit exige
# (REQUIRED_SAIL_VERSION em framework/src/act/config.py), e nada se ilegível.
#
# sail_release_of <repositório sail-riscv> <commit> imprime o número de release
# que o commit declara (sail_riscv_release_version em
# cmake/project_version.cmake, o que sail_riscv_sim --version imprime), e nada
# se ilegível.
#
# sail_release_is <repositório sail-riscv> <versão> <commit> sai com 0 quando o
# commit declara esse número, 1 quando declara outro e 2 quando é ilegível.

# o ramo e o workflow do upstream cujo sucesso garante um commit do ACT4
readonly ACT4_REPO=riscv/riscv-arch-test
readonly ACT4_BRANCH=act4
readonly ACT4_WORKFLOWS=regress.yml

sail_version_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# uma versão como os dois arquivos a escrevem: 0.16 ou 0.16.1
is_version() { [[ "$1" =~ ^[0-9]+\.[0-9]+(\.[0-9]+)?$ ]]; }

act4_green_commit() {
  UPSTREAM_REPO="$ACT4_REPO" UPSTREAM_BRANCH="$ACT4_BRANCH" \
    UPSTREAM_EVENTS=push REQUIRED_WORKFLOWS="$ACT4_WORKFLOWS" \
    WAIT_MINUTES=5 DEPTH=30 bash "$sail_version_dir/green-commit.sh"
}

required_sail() {
  local v url
  url="https://raw.githubusercontent.com/$ACT4_REPO/$1"
  v=$(curl -fsSL "$url/framework/src/act/config.py" 2>/dev/null \
    | sed -n 's/^REQUIRED_SAIL_VERSION *= *"\([^"]*\)".*/\1/p' \
    | head -n 1) || true
  if is_version "$v"; then printf '%s' "$v"; fi
}

sail_release_of() {
  local v url
  url="https://raw.githubusercontent.com/$1/$2/cmake/project_version.cmake"
  v=$(curl -fsSL "$url" 2>/dev/null \
    | sed -n 's/^set(sail_riscv_release_version *"\([0-9.]*\)").*/\1/p' \
    | head -n 1) || true
  if is_version "$v"; then printf '%s' "$v"; fi
}

sail_release_is() {
  local v
  v=$(sail_release_of "$1" "$3")
  if [[ -z "$v" ]]; then
    echo "could not read the release number declared by $1@$3" >&2
    return 2
  fi
  [[ "$v" = "$2" ]]
}

# Executa a função pedida na linha de comando; sai com 64 se não for uma delas.
main() {
  case "${1:-}" in
    act4_green_commit | required_sail | sail_release_of | sail_release_is)
      "$@"
      ;;
    *)
      echo "usage: $0 act4_green_commit | required_sail <commit> |" \
        "sail_release_of <repo> <commit> |" \
        "sail_release_is <repo> <version> <commit>" >&2
      exit 64
      ;;
  esac
}

if [[ "${BASH_SOURCE[0]}" = "$0" ]]; then
  set -euo pipefail
  main "$@"
fi
