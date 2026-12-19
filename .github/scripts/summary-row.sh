#!/bin/bash
# Função dos resumos de ci-images.yml. Biblioteca: é lida com `source`.

# summary_row <componente> <"[versão ]data (commit)"> imprime a linha de uma
# tabela de resumo com a versão, a data e o commit em colunas próprias, a partir
# do texto que describe_of (name-of.sh) e os resumos montam
# ("0.71 2026-11-12 (b4c586f)", ou "2026-11-22 (ae12eee)" sem versão). Um texto
# de outro formato vai inteiro na coluna da versão.
summary_row() {
  local version date commit shape
  shape='^(.*[^[:space:]])?[[:space:]]*'
  shape+='([0-9]{4}-[0-9]{2}-[0-9]{2}) \(([0-9a-f]+)\)$'
  if [[ $2 =~ $shape ]]; then
    version=${BASH_REMATCH[1]}
    date=${BASH_REMATCH[2]}
    commit=${BASH_REMATCH[3]}
  else
    version=$2
    date=""
    commit=""
  fi
  printf '| %s | %s | %s | %s |\n' "$1" "$version" "$date" \
    "${commit:+\`$commit\`}"
}
