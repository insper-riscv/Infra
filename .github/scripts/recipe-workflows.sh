#!/bin/bash
# Diz que workflows de imagem um conjunto de arquivos deixa defasado.
#
#   recipe-workflows.sh names <arquivo>...   o nome de cada workflow
#   recipe-workflows.sh keys <arquivo>...    a chave de cada um (recipes.yml)
#
# Imprime um por linha, sem repetição. O recipe-pr-warning.yml e o recipes.yml
# olham a mesma tabela.
set -euo pipefail
set -f # os globs da tabela são para comparar, não para expandir

# O build-image.yml e o host-dns servem a todo workflow de imagem.
table="$(dirname "${BASH_SOURCE[0]}")/recipe-workflows.table"
SHARED=".github/workflows/build-image.yml .github/actions/host-dns/*"
SHARED+=" .github/actions/sign-image/* .github/scripts/image-publish.sh"

# Imprime o campo $2 (1 chave, 2 nome) de cada linha da tabela que o arquivo $1
# afeta.
matches() {
  local file="$1" field="$2" key name globs glob shared=false
  for glob in $SHARED; do
    # shellcheck disable=SC2053 # o glob da tabela é de propósito sem aspas
    [[ "$file" == $glob ]] && shared=true
  done
  while IFS='|' read -r key name globs; do
    if [[ "$shared" == true ]]; then
      [[ "$field" == 1 ]] && echo "$key" || echo "$name"
      continue
    fi
    for glob in $globs; do
      # shellcheck disable=SC2053
      if [[ "$file" == $glob ]]; then
        [[ "$field" == 1 ]] && echo "$key" || echo "$name"
        break
      fi
    done
  done < <(grep -v '^#' "$table")
}

main() {
  local mode="${1:-}" field file
  case "$mode" in
    names) field=2 ;;
    keys) field=1 ;;
    *)
      echo "usage: $0 names|keys <file>..." >&2
      exit 2
      ;;
  esac
  shift
  for file in "$@"; do
    matches "$file" "$field"
  done | awk '!seen[$0]++'
}

main "$@"
