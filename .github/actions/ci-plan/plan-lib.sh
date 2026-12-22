#!/bin/bash
# Funções de plan.sh. Biblioteca: é lida com `source` por aquele script e não
# roda sozinha. Usa as globais owner, workflows e default_branch.
declare -g owner workflows default_branch

# Imprime o digest que a tag latest de ghcr.io/<owner>/$1 tem agora (leitura
# anônima de uma imagem pública); falha quando não dá para ler.
resolve_digest() {
  local name="$1" token digest url accept
  url="https://ghcr.io/token?scope=repository:$owner/$name:pull"
  token=$(curl -fsS --max-time 20 "$url" | jq -r '.token // empty') || return 1
  [[ -n "$token" ]] || return 1
  accept='Accept: application/vnd.oci.image.index.v1+json'
  accept+=', application/vnd.docker.distribution.manifest.list.v2+json'
  accept+=', application/vnd.oci.image.manifest.v1+json'
  accept+=', application/vnd.docker.distribution.manifest.v2+json'
  digest=$(curl -fsSI --max-time 20 -H "Authorization: Bearer $token" \
    -H "$accept" "https://ghcr.io/v2/$owner/$name/manifests/latest" \
    | tr -d '\r' \
    | awk -F': ' 'tolower($1) == "docker-content-digest" { print $2 }') \
    || return 1
  [[ "$digest" =~ ^sha256:[0-9a-f]{64}$ ]] || return 1
  echo "$digest"
}

# Imprime a chave de um gate: o hash do nome, da imagem e das entradas do índice
# ("modo objeto estágio<TAB>caminho"; um submódulo é modo 160000 e o commit)
# que os tokens escolhem. Um token com "!" é um glob que exclui. Argumentos: o
# gate, a imagem, o digest (pode ser vazio) e os tokens.
gate_key() {
  local gate="$1" image="$2" digest="$3" token specs=() includes=0
  for token in $4; do
    case "$token" in
      '!'*) specs+=(":(exclude,glob)${token#!}") ;;
      *)
        specs+=("$token")
        includes=$((includes + 1))
        ;;
    esac
  done
  ((includes > 0)) || specs=(. "${specs[@]}")
  {
    echo "gate=$gate"
    echo "image=ghcr.io/$owner/$image:latest@${digest:-unresolved}"
    git ls-files -s -- "${specs[@]}"
  } | sha256sum | cut -c1-40
}

# Sai com 0 quando o run $1 vale como prova: é de um workflow da lista
# $workflows (nomes separados por vírgula), terminou com success e o arquivo
# desse workflow no commit do run é o mesmo do ramo padrão. Assim um ramo que
# altera o workflow (ou outro workflow qualquer) não produz uma prova aceita.
# Um erro da API reprova o run.
run_is_trusted() {
  local name conclusion path sha want have
  IFS=$'\t' read -r name conclusion path sha < <(gh api \
    "repos/$GITHUB_REPOSITORY/actions/runs/$1" \
    --jq '[.name, .conclusion, .path, .head_sha] | @tsv' 2>/dev/null) \
    || return 1
  [[ ",${workflows:-ci}," == *",$name,"* && "$conclusion" == success ]] \
    || return 1
  path=${path%%@*}
  have=$(gh api "repos/$GITHUB_REPOSITORY/contents/$path?ref=$sha" \
    --jq .sha 2>/dev/null) || return 1
  want=$(gh api "repos/$GITHUB_REPOSITORY/contents/$path?ref=$default_branch" \
    --jq .sha 2>/dev/null) || return 1
  [[ -n "$have" && "$have" == "$want" ]]
}

# Imprime quantos artefatos com o nome $1 valem: não expirados, enviados por um
# run de um ramo deste mesmo repositório (nunca um fork) e cujo run passa em
# run_is_trusted. Um erro da API imprime 0.
count_passes() {
  local ids id found=0
  ids=$(gh api \
    "repos/$GITHUB_REPOSITORY/actions/artifacts?name=$1&per_page=30" \
    --jq '[.artifacts[] | select(.expired == false and
      .workflow_run.repository_id == .workflow_run.head_repository_id)
      | .workflow_run.id] | unique | .[]' 2>/dev/null) || ids=""
  default_branch=$(gh api "repos/$GITHUB_REPOSITORY" --jq .default_branch \
    2>/dev/null) || default_branch=main
  for id in $ids; do
    [[ "$id" =~ ^[0-9]+$ ]] || continue
    if run_is_trusted "$id"; then found=$((found + 1)); fi
  done
  echo "$found"
}
