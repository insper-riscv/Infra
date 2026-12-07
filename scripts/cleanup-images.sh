#!/usr/bin/env bash
# Apaga as versões antigas dos pacotes de contêiner, mantendo só o que a tag `latest` alcança:
# o manifesto com a tag `latest` e todo manifesto abaixo dele (a imagem de cada arquitetura e a sua
# atestação). Esses filhos não têm tag própria e são o que mantém o `latest` baixável, então
# ficam; todo o resto, com tag ou sem, é apagado.
#
# Só imprime o que apagaria, a menos que seja chamado com --delete. Uma versão mais nova que
# MIN_AGE_MINUTES (padrão 120) nunca é apagada: uma publicação envia a imagem de cada
# arquitetura sem tag e só no fim põe a tag no manifesto acima delas, então uma versão nova
# pode ser uma que uma publicação em andamento está prestes a usar. Precisa do GitHub CLI, do jq e do
# docker (buildx), e de um token que apague pacotes (o escopo delete:packages, ou a
# permissão packages: write de um workflow neste repositório).
#
#   scripts/cleanup-images.sh                          todos os pacotes, só listando
#   scripts/cleanup-images.sh base-gcc dev_tools      só estes, só listando
#   scripts/cleanup-images.sh --delete base-gcc       apaga de verdade
set -euo pipefail

ORG="${ORG:-insper-riscv}"
MIN_AGE_MINUTES="${MIN_AGE_MINUTES:-120}"
CUTOFF=$(date -u -d "-${MIN_AGE_MINUTES} minutes" +%Y-%m-%dT%H:%M:%SZ)
ALL_PACKAGES=(base-ghdl base-gcc base-picolibc base-picolibc-rv64 base-spike base-rust base-yosys base-yices base-bitwuzla base-gtkwave base-sail ci-vhdl ci-elf ci-act4 dev_tools ci-flutter)
DELETE=false
packages=()
for arg in "$@"; do
  case "$arg" in
    --delete) DELETE=true ;;
    -h|--help) sed -n '2,15p' "$0"; exit 0 ;;
    *) packages+=("$arg") ;;
  esac
done
[ "${#packages[@]}" -gt 0 ] || packages=("${ALL_PACKAGES[@]}")

# todo digest abaixo de um manifesto: os filhos dele, e os dos filhos quando um filho também é um índice. Um filho que
# não está mais no registro (algo o apagou) é relatado e mantido na lista: não é
# uma versão que existe, então não há o que apagar.
children() {
  local image="$1" depth="${2:-0}" raw sub child
  [ "$depth" -lt 4 ] || { echo "manifest tree too deep: $image" >&2; return 1; }
  raw=$(docker buildx imagetools inspect "$image" --raw) || return 1
  jq -r '.manifests[]?.digest' <<< "$raw" | while read -r digest; do
    [ -n "$digest" ] || continue
    echo "$digest"
    sub="${image%%@*}@$digest"
    if ! child=$(docker buildx imagetools inspect "$sub" --raw 2>/dev/null); then
      echo "  warning: ${digest:0:19} is referenced but is not in the registry" >&2
      continue
    fi
    # um índice tem "manifests"; uma imagem não tem, e não há nada abaixo dela a seguir
    if jq -e '.manifests' <<< "$child" > /dev/null 2>&1; then
      children "$sub" $((depth + 1))
    fi
  done
}

status=0
for package in "${packages[@]}"; do
  echo "== $package"
  image="ghcr.io/$ORG/$package"
  versions=$(gh api --paginate "orgs/$ORG/packages/container/$package/versions?per_page=100") || { echo "  cannot list the versions"; status=1; continue; }
  # --paginate imprime um array JSON por página; junta-os
  versions=$(jq -s 'add' <<< "$versions")

  latest=$(jq -r '[.[] | select(.metadata.container.tags | index("latest"))][0].name // empty' <<< "$versions")
  if [ -z "$latest" ]; then
    echo "  no version has the tag latest: nothing is deleted from this package"
    status=1
    continue
  fi
  if ! below=$(children "$image@$latest"); then
    echo "  cannot read what latest reaches: nothing is deleted from this package"
    status=1
    continue
  fi
  keep=$( { echo "$latest"; echo "$below"; } | sort -u)
  kept=$(jq -r --arg keep "$keep" '($keep | split("\n")) as $k | [.[] | select([.name] | inside($k))] | length' <<< "$versions")
  echo "  keeps $kept versions (latest = ${latest:0:19}, and what is below it)"

  # versões que não são mantidas: "id<TAB>digest<TAB>tags<TAB>created"
  doomed=$(jq -r --arg keep "$keep" --arg cutoff "$CUTOFF" '
      ($keep | split("\n")) as $k
      | .[] | select([.name] | inside($k) | not) | select(.created_at < $cutoff)
      | [.id, .name[0:19], (.metadata.container.tags | join(",")), .created_at[0:16]] | @tsv' <<< "$versions")
  if [ -z "$doomed" ]; then
    echo "  nothing to delete"
    continue
  fi
  echo "$doomed" | awk -F'\t' '{printf "  %s  %s  %s  tags=[%s]\n", ($0 ? "delete" : ""), $4, $2, $3}'
  if [ "$DELETE" = true ]; then
    while IFS=$'\t' read -r id _; do
      gh api -X DELETE "orgs/$ORG/packages/container/$package/versions/$id" > /dev/null && echo "  deleted version $id"
    done <<< "$doomed"
  else
    echo "  (only listing: run with --delete to delete)"
  fi
done
exit "$status"
