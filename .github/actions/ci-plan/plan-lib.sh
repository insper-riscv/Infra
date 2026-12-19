#!/bin/bash
# Funções de plan.sh. Biblioteca: é lida com `source` por aquele script e não
# roda sozinha. Usa a global owner.
declare -g owner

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

# Imprime quantos artefatos com o nome $1 valem: não expirados e enviados por
# uma execução de um ramo deste mesmo repositório (nunca um fork). Um erro da
# API imprime 0.
count_passes() {
  local found
  found=$(gh api \
    "repos/$GITHUB_REPOSITORY/actions/artifacts?name=$1&per_page=30" \
    --jq '[.artifacts[] | select(.expired == false and
      .workflow_run.repository_id == .workflow_run.head_repository_id)]
      | length' 2>/dev/null) || found=0
  [[ "$found" =~ ^[0-9]+$ ]] || found=0
  echo "$found"
}
