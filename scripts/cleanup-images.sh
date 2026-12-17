#!/usr/bin/env bash
# Apaga as versões antigas dos pacotes de contêiner, mantendo só o que a tag
# `latest` alcança: o manifesto com a tag `latest` e todo manifesto abaixo
# dele (a imagem de cada arquitetura e a sua atestação). Esses filhos não têm
# tag própria e são o que mantém o `latest` baixável, então ficam; todo o
# resto, com tag ou sem, é apagado.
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

ORG="${ORG:-insper-riscv}"
MIN_AGE_MINUTES="${MIN_AGE_MINUTES:-120}"
CUTOFF=$(date -u -d "-${MIN_AGE_MINUTES} minutes" +%Y-%m-%dT%H:%M:%SZ)
ALL_PACKAGES=(base-ghdl base-gcc base-picolibc base-picolibc-rv64 base-glibc base-spike
  base-rust base-yosys base-yices base-bitwuzla base-gtkwave base-sail
  ci-vhdl ci-elf ci-act4 dev_tools ci-flutter)
DELETE=false
packages=()
# shellcheck source=scripts/cleanup-images-lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/cleanup-images-lib.sh"

# Lê as opções: --delete, --help e a lista de pacotes (padrão: todos).
parse_args() {
  local arg
  for arg in "$@"; do
    case "$arg" in
      --delete) DELETE=true ;;
      -h | --help)
        sed -n '2,18p' "$0"
        exit 0
        ;;
      *) packages+=("$arg") ;;
    esac
  done
  [ "${#packages[@]}" -gt 0 ] || packages=("${ALL_PACKAGES[@]}")
}

# Apaga (ou só lista) as versões de um pacote que o latest não alcança.
# Devolve 1 quando o pacote não pôde ser lido.
clean_package() {
  local package="$1" image="ghcr.io/$ORG/$1"
  local versions latest below keep kept doomed
  versions=$(gh api --paginate \
    "orgs/$ORG/packages/container/$package/versions?per_page=100") || {
      echo "  cannot list the versions"
      return 1
    }
  # --paginate imprime um array JSON por página; junta-os
  versions=$(jq -s 'add' <<<"$versions")
  latest=$(latest_of "$versions")
  if [ -z "$latest" ]; then
    echo "  no version has the tag latest:" \
      "nothing is deleted from this package"
    return 1
  fi
  if ! below=$(children "$image@$latest"); then
    echo "  cannot read what latest reaches:" \
      "nothing is deleted from this package"
    return 1
  fi
  keep=$(printf '%s\n%s\n' "$latest" "$below" | sort -u)
  kept=$(kept_count "$versions" "$keep")
  echo "  keeps $kept versions (latest = ${latest:0:19}, and what is below it)"
  doomed=$(doomed_of "$versions" "$keep")
  if [ -z "$doomed" ]; then
    echo "  nothing to delete"
    return 0
  fi
  echo "$doomed" | awk -F'\t' \
    '{printf "  %s  %s  %s  tags=[%s]\n", ($0 ? "delete" : ""), $4, $2, $3}'
  if [ "$DELETE" != true ]; then
    echo "  (only listing: run with --delete to delete)"
    return 0
  fi
  delete_versions "$package" "$doomed"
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
