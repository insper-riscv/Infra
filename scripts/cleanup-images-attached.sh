#!/bin/bash
# Funções de scripts/cleanup-images.sh que poupam o que a assinatura (cosign),
# o SBOM e as atestações de uma imagem mantida deixam no pacote.
# Biblioteca: é lida com `source` por aquele script e não roda sozinha.

# Sai com 0 quando a versão é um objeto que a assinatura, o SBOM ou a atestação
# de uma imagem mantida deixou no pacote: a tag é sha256-<hex do digest mantido>
# (com .sig, .att ou .sbom, o esquema de tags do cosign), ou o manifesto tem um
# "subject" mantido (o esquema de referrers). Um erro de leitura que não seja
# "não encontrado" também sai com 0, para não apagar na dúvida. Argumentos: a
# imagem, o digest e as tags da versão (separadas por vírgula) e os digests
# mantidos.
is_attached() {
  local image="$1" digest="$2" tags="$3" keep="$4" tag raw subject
  local -a list
  IFS=, read -ra list <<<"$tags"
  for tag in "${list[@]}"; do
    if [[ "$tag" =~ ^sha256-([0-9a-f]{64})(\.[a-z]+)?$ ]]; then
      ! grep -qxF "sha256:${BASH_REMATCH[1]}" <<<"$keep" || return 0
    fi
  done
  if ! raw=$(docker buildx imagetools inspect "$image@$digest" --raw 2>&1); then
    ! grep -qiE ': not found$|manifest unknown' <<<"$raw" || return 1
    return 0
  fi
  subject=$(jq -r '.subject.digest // empty' <<<"$raw" 2>/dev/null) || return 0
  [[ -n "$subject" ]] && grep -qxF "$subject" <<<"$keep"
}

# Tira das linhas de doomed_of as versões que is_attached mantém. Argumentos: a
# imagem, as linhas e os digests mantidos.
without_attached() {
  local image="$1" id digest tags created
  while IFS=$'\t' read -r id digest tags created; do
    [[ -n "$id" ]] || continue
    if is_attached "$image" "$digest" "$tags" "$3"; then
      echo "  keeps ${digest:0:19} (signature, SBOM or attestation)" >&2
    else
      printf '%s\t%s\t%s\t%s\n' "$id" "$digest" "$tags" "$created"
    fi
  done <<<"$2"
}
