#!/usr/bin/env bash
# Funções de scripts/cleanup-images.sh que leem o registro e as versões de um
# pacote: o que o `latest` alcança, o que ele mantém e o que sobra para apagar.
# Biblioteca: é lida com `source` por aquele script e não roda sozinha.

# Imprime todo digest abaixo de um manifesto: os filhos dele, e os dos filhos
# quando um filho também é um índice. Um filho que não está mais no registro
# (algo o apagou) é relatado e mantido na lista: não é uma versão que existe,
# então não há o que apagar. Argumentos: a imagem e a profundidade.
children() {
  local image="$1" depth="${2:-0}" raw sub child digest
  [ "$depth" -lt 4 ] || {
    echo "manifest tree too deep: $image" >&2
    return 1
  }
  raw=$(docker buildx imagetools inspect "$image" --raw) || return 1
  jq -r '.manifests[]?.digest' <<<"$raw" | while read -r digest; do
    [ -n "$digest" ] || continue
    echo "$digest"
    sub="${image%%@*}@$digest"
    if ! child=$(docker buildx imagetools inspect "$sub" --raw 2>/dev/null); then
      echo "  warning: ${digest:0:19} is referenced but is not in the registry" >&2
      continue
    fi
    # um índice tem "manifests"; uma imagem não tem, e não há nada abaixo
    if jq -e '.manifests' <<<"$child" >/dev/null 2>&1; then
      children "$sub" $((depth + 1))
    fi
  done
}

# Imprime o digest da versão com a tag latest. Argumento: as versões (JSON).
latest_of() {
  jq -r '[.[] | select(.metadata.container.tags | index("latest"))][0].name
    // empty' <<<"$1"
}

# Imprime quantas versões estão na lista de digests mantidos.
# Argumentos: as versões (JSON) e a lista de digests mantidos.
kept_count() {
  jq -r --arg keep "$2" '($keep | split("\n")) as $k
    | [.[] | select([.name] | inside($k))] | length' <<<"$1"
}

# Imprime as versões que não são mantidas, com mais de MIN_AGE_MINUTES:
# "id<TAB>digest<TAB>tags<TAB>created". Argumentos: as versões (JSON) e a
# lista de digests mantidos; usa CUTOFF, o limite de idade.
doomed_of() {
  jq -r --arg keep "$2" --arg cutoff "$CUTOFF" '
    ($keep | split("\n")) as $k
    | .[] | select([.name] | inside($k) | not)
    | select(.created_at < $cutoff)
    | [.id, .name[0:19], (.metadata.container.tags | join(",")),
       .created_at[0:16]] | @tsv' <<<"$1"
}

# Apaga as versões de um pacote. Argumentos: o pacote e as linhas de
# doomed_of (o id é o primeiro campo de cada uma); usa ORG.
delete_versions() {
  local package="$1" id
  while IFS=$'\t' read -r id _; do
    gh api -X DELETE \
      "orgs/$ORG/packages/container/$package/versions/$id" >/dev/null \
      && echo "  deleted version $id"
  done <<<"$2"
}
