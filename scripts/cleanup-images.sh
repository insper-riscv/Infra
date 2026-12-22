#!/bin/bash
# Apaga as versões antigas dos pacotes de contêiner, mantendo só o que as tags
# `latest` e `previous` (a imagem anterior, para o rollback) alcançam: o
# manifesto com a tag e todo manifesto abaixo dele (a imagem de cada
# arquitetura e a sua atestação). Esses filhos não têm tag própria e são o que
# mantém a tag baixável, então ficam; todo o resto, com tag ou sem, é apagado,
# menos a assinatura, o SBOM e as atestações de uma imagem mantida (tag
# sha256-<digest>.sig ou manifesto com `subject`).
#
# Só imprime o que apagaria, a menos que seja chamado com --delete. Uma versão
# mais nova que MIN_AGE_MINUTES (padrão 120) nunca é apagada: uma publicação
# envia a imagem de cada arquitetura sem tag e só no fim põe a tag no
# manifesto acima delas, então uma versão nova pode ser uma que uma
# publicação em andamento está prestes a usar. Precisa do GitHub CLI, do jq e
# do docker (buildx), e de um token que apague pacotes (o escopo
# delete:packages, ou a permissão packages: write de um workflow).
#
#   scripts/cleanup-images.sh                     todos os pacotes, só listando
#   scripts/cleanup-images.sh base-gcc dev_tools  só estes, só listando
#   scripts/cleanup-images.sh --delete base-gcc   apaga de verdade
set -euo pipefail

readonly ORG="${ORG:-insper-riscv}"
readonly MIN_AGE_MINUTES="${MIN_AGE_MINUTES:-120}"
[[ "$MIN_AGE_MINUTES" =~ ^[0-9]+$ ]] || {
  echo "MIN_AGE_MINUTES must be a non-negative integer" >&2
  exit 2
}
CUTOFF=$(date -u -d "-${MIN_AGE_MINUTES} minutes" +%Y-%m-%dT%H:%M:%SZ)
readonly CUTOFF
readonly ALL_PACKAGES=(base-ghdl base-gcc base-picolibc base-picolibc-rv64
  base-glibc base-spike base-rust base-yosys base-yices base-bitwuzla
  base-gtkwave base-sail
  ci-vhdl ci-elf ci-act4 dev_tools ci-flutter)
DELETE=false
packages=()
# shellcheck source=scripts/cleanup-images-lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/cleanup-images-lib.sh"
# shellcheck source=scripts/cleanup-images-attached.sh
source "$(dirname "${BASH_SOURCE[0]}")/cleanup-images-attached.sh"
# shellcheck source=scripts/cleanup-images-package.sh
source "$(dirname "${BASH_SOURCE[0]}")/cleanup-images-package.sh"

# Lê as opções: --delete, --help, -- (fim das opções) e a lista de pacotes
# (padrão: todos). Qualquer outra opção, ou um nome fora de ALL_PACKAGES, sai
# com status 2. Escreve em DELETE e packages e usa ALL_PACKAGES.
parse_args() {
  local options=true name
  while (($# > 0)); do
    if [[ "$options" == true && "$1" == -* ]]; then
      case "$1" in
        --) options=false ;;
        --delete) DELETE=true ;;
        -h | --help)
          sed -n '2,19p' "$0"
          exit 0
          ;;
        *)
          echo "unknown option: $1" >&2
          exit 2
          ;;
      esac
    else
      packages+=("$1")
    fi
    shift
  done
  for name in "${packages[@]}"; do
    [[ " ${ALL_PACKAGES[*]} " == *" $name "* ]] || {
      echo "not a known package: $name" >&2
      exit 2
    }
  done
  ((${#packages[@]} > 0)) || packages=("${ALL_PACKAGES[@]}")
}

main() {
  local package status=0
  parse_args "$@"
  for package in "${packages[@]}"; do
    echo "== $package"
    clean_package "$package" || status=1
  done
  exit "$status"
}

main "$@"
