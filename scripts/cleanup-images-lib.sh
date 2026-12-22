#!/bin/bash
# Funções de scripts/cleanup-images.sh que leem o registro e as versões de um
# pacote: o que o `latest` alcança, o que ele mantém e o que sobra para apagar.
# Biblioteca: é lida com `source` por aquele script e não roda sozinha.

# Imprime todo digest abaixo de um manifesto: os filhos dele, e os dos filhos
# quando um filho também é um índice. Um filho que não está mais no registro
# (algo o apagou) é relatado e mantido na lista: não é uma versão que existe,
# então não há o que apagar. Qualquer outro erro (rede, limite de requisições,
# autenticação) devolve 1, para que nada do pacote seja apagado com uma lista
# incompleta. Argumentos: a imagem e a profundidade.
children() {
  local image="$1" depth="${2:-0}" raw digests sub child digest
  ((depth < 4)) || {
    echo "manifest tree too deep: $image" >&2
    return 1
  }
  raw=$(docker buildx imagetools inspect "$image" --raw) || return 1
  digests=$(jq -r '.manifests[]?.digest' <<<"$raw") || return 1
  while read -r digest; do
    [[ -n "$digest" ]] || continue
    echo "$digest"
    sub="${image%%@*}@$digest"
    # no erro, child recebe a mensagem (stderr)
    if ! child=$(docker buildx imagetools inspect "$sub" --raw 2>&1); then
      grep -qiE ': not found$|manifest unknown' <<<"$child" || {
        echo "  cannot inspect ${digest:0:19}: $child" >&2
        return 1
      }
      echo "  warning: ${digest:0:19} is referenced but is not in the" \
        "registry" >&2
      continue
    fi
    # um índice tem "manifests"; uma imagem não tem, e não há nada abaixo
    if jq -e '.manifests' <<<"$child" >/dev/null 2>&1; then
      children "$sub" $((depth + 1)) || return 1
    fi
  done <<<"$digests"
}

# Imprime o digest da versão com a tag $2 (latest ou previous, a imagem de
# rollback). Argumento: as versões (JSON) e a tag.
tag_digest() {
  jq -r --arg tag "$2" '[.[] | select(.metadata.container.tags
    | index($tag))][0].name // empty' <<<"$1"
}

# Imprime o digest da versão com a tag latest. Argumento: as versões (JSON).
latest_of() {
  tag_digest "$1" latest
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
  local package="$1" id status=0
  while IFS=$'\t' read -r id _; do
    if gh api -X DELETE \
      "orgs/$ORG/packages/container/$package/versions/$id" >/dev/null; then
      echo "  deleted version $id"
    else
      echo "  failed to delete version $id" >&2
      status=1
    fi
  done <<<"$2"
  return "$status"
}
