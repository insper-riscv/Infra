#!/bin/bash
# Escolhe a imagem de CI em que o gate do próprio repositório roda: a `latest`
# se ela passa na checagem das ferramentas que o gate usa, senão a `previous`
# (a anterior, que o build-image.yml guarda). Imprime `image=<imagem>@<digest>`.
#
# Se nenhuma passa, imprime a `latest` mesmo assim, com um aviso: o job de
# quem a usa falha por si, às claras. Este script nunca reprova, porque um job
# pulado por causa dele contaria como check aprovado no ruleset.
#
#   pick-image.sh ghcr.io/insper-riscv/ci-vhdl
#
# Ambiente: CHECK (o comando de checagem; padrão, as ferramentas do gate).
set -euo pipefail

readonly DEFAULT_CHECK='riscv-tools --version && shellcheck --version \
  && shfmt --version && hadolint --version && uv --version'

# Sai com 0 quando a imagem $1 baixa e passa na checagem.
usable() {
  docker pull --quiet "$1" >/dev/null \
    && docker run --rm "$1" bash -euo pipefail -c "${CHECK:-$DEFAULT_CHECK}" \
      >/dev/null
}

# Imprime a referência por digest de uma imagem já baixada.
by_digest() {
  docker image inspect --format '{{index .RepoDigests 0}}' "$1"
}

main() {
  local name="${1:?usage: $0 <image>}" tag
  for tag in latest previous; do
    if usable "$name:$tag"; then
      [[ "$tag" == latest ]] \
        || echo "::warning::$name:latest is not usable; using :previous" >&2
      echo "image=$(by_digest "$name:$tag")"
      return 0
    fi
  done
  echo "::warning::neither $name:latest nor :previous is usable" >&2
  echo "image=$name:latest"
}

main "$@"
