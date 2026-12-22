#!/bin/bash
# A limpeza de um pacote para scripts/cleanup-images.sh: decide o que o
# `latest` mantém e lista ou apaga o resto. Usa as funções de
# cleanup-images-lib.sh e as variáveis ORG e DELETE.
# Biblioteca: é lida com `source` por aquele script e não roda sozinha.

# Apaga (ou só lista) as versões de um pacote que o latest não alcança.
# Devolve 1 quando o pacote não pôde ser lido.
clean_package() {
  local package="$1" image="ghcr.io/$ORG/$1"
  local versions latest previous below keep kept doomed
  versions=$(gh api --paginate \
    "orgs/$ORG/packages/container/$package/versions?per_page=100") || {
      echo "  cannot list the versions"
      return 1
    }
  # --paginate imprime um array JSON por página; junta-os
  versions=$(jq -s 'add' <<<"$versions")
  latest=$(latest_of "$versions")
  if [[ -z "$latest" ]]; then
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
  # a imagem de rollback (tag previous) e o que há abaixo dela também ficam
  previous=$(tag_digest "$versions" previous)
  if [[ -n "$previous" ]]; then
    if ! below=$(children "$image@$previous"); then
      echo "  cannot read what previous reaches:" \
        "nothing is deleted from this package"
      return 1
    fi
    keep=$(printf '%s\n%s\n%s\n' "$keep" "$previous" "$below" | sort -u)
  fi
  kept=$(kept_count "$versions" "$keep")
  echo "  keeps $kept versions (latest = ${latest:0:19}, and what is below it)"
  doomed=$(doomed_of "$versions" "$keep") || return 1
  doomed=$(without_attached "$image" "$doomed" "$keep")
  if [[ -z "$doomed" ]]; then
    echo "  nothing to delete"
    return 0
  fi
  echo "$doomed" | awk -F'\t' \
    '{printf "  delete  %s  %s  tags=[%s]\n", $4, substr($2, 1, 19), $3}'
  if [[ "$DELETE" != true ]]; then
    echo "  (only listing: run with --delete to delete)"
    return 0
  fi
  delete_versions "$package" "$doomed"
}
