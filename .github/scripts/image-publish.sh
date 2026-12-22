#!/bin/bash
# Publica o manifesto de uma imagem em duas etapas, para que um `latest` ruim
# nunca chegue aos repositórios que o usam:
#
#   candidate  junta as imagens de cada arquitetura (os arquivos de DIGESTS_DIR,
#              cada um com o nome do digest sem o prefixo sha256:) num manifesto
#              com as tags de TAGS, menos `latest`, e a tag `candidate`; imprime
#              o digest do manifesto em `digest=<sha256:...>`.
#   promote    guarda o `latest` de hoje na tag `previous` (o rollback)
#              e aponta o `latest` para DIGEST. Só roda se TAGS tem `latest`.
#
# Ambiente: IMAGE (sem tag), TAGS (uma por linha), DIGESTS_DIR (candidate) e
# DIGEST (promote). Precisa do docker buildx logado no registro.
set -euo pipefail

# Imprime as tags de TAGS que não são `latest`, uma por linha.
tags_without_latest() {
  local tag
  while read -r tag; do
    [[ -z "$tag" || "$tag" == latest ]] || echo "$tag"
  done <<<"$TAGS"
}

candidate() {
  local args=() refs=() tag file digest
  while read -r tag; do
    args+=(-t "$IMAGE:$tag")
  done < <(tags_without_latest)
  args+=(-t "$IMAGE:candidate")
  for file in "$DIGESTS_DIR"/*; do
    refs+=("$IMAGE@sha256:$(basename "$file")")
  done
  ((${#refs[@]} > 0)) || {
    echo "no digest in $DIGESTS_DIR" >&2
    exit 1
  }
  docker buildx imagetools create "${args[@]}" "${refs[@]}"
  digest=$(docker buildx imagetools inspect "$IMAGE:candidate" \
    --format '{{.Manifest.Digest}}')
  [[ "$digest" =~ ^sha256:[0-9a-f]{64}$ ]] || {
    echo "not a digest: $digest" >&2
    exit 1
  }
  echo "digest=$digest"
}

promote() {
  local previous
  # shellcheck disable=SC2153 # DIGEST vem do ambiente, não de `digest`
  [[ "$DIGEST" =~ ^sha256:[0-9a-f]{64}$ ]] || {
    echo "not a digest: ${DIGEST:-}" >&2
    exit 1
  }
  grep -qxF latest <<<"$TAGS" || {
    echo "TAGS has no latest: nothing to promote"
    return 0
  }
  # a primeira publicação não tem latest anterior
  previous=$(docker buildx imagetools inspect "$IMAGE:latest" \
    --format '{{.Manifest.Digest}}' 2>/dev/null || true)
  [[ "$previous" == "$DIGEST" ]] && previous=""
  if [[ "$previous" =~ ^sha256:[0-9a-f]{64}$ ]]; then
    docker buildx imagetools create --tag "$IMAGE:previous" "$IMAGE@$previous"
    echo "previous -> $previous"
  fi
  docker buildx imagetools create --tag "$IMAGE:latest" "$IMAGE@$DIGEST"
  echo "latest -> $DIGEST"
}

main() {
  : "${IMAGE:?IMAGE is required}" "${TAGS:?TAGS is required}"
  case "${1:-}" in
    candidate) candidate ;;
    promote) promote ;;
    *)
      echo "usage: $0 candidate|promote" >&2
      exit 2
      ;;
  esac
}

main "$@"
