#!/bin/bash
# Escolhe a tag do kernel Linux de que a Glibc image extrai os cabeçalhos.
#
# Lê as tags vX.Y em stdin e imprime a mais nova cujo tarball (linux-X.Y.tar.xz)
# consta na lista assinada sha256sums.asc do cdn.kernel.org. Uma tag que o
# Linus já criou mas cujo tarball ainda não foi publicado (ou nunca será) é
# pulada, e a imagem fica na versão anterior. Sai com 1 quando nenhuma consta.
#
# Ambiente: KERNEL_CDN (padrão https://cdn.kernel.org/pub/linux/kernel).
set -euo pipefail

cdn="${KERNEL_CDN:-https://cdn.kernel.org/pub/linux/kernel}"
declare -A lists=()

# Sai com 0 quando o tarball da tag $1 consta na lista assinada da série dela.
listed() {
  local version="${1#v}" major
  major="${version%%.*}"
  if [[ -z "${lists[$major]+x}" ]]; then
    lists[$major]=$(curl -fsSL "$cdn/v$major.x/sha256sums.asc" || true)
  fi
  grep -qE " linux-${version//./\\.}\\.tar\\.xz\$" <<<"${lists[$major]}"
}

main() {
  local tag
  while read -r tag; do
    [[ "$tag" =~ ^v[0-9]+\.[0-9]+$ ]] || continue
    if listed "$tag"; then
      echo "$tag"
      return 0
    fi
    echo "kernel $tag is not in the signed list: skipped" >&2
  done < <(sort -rV)
  echo "no kernel tag has its tarball in the signed list" >&2
  return 1
}

main "$@"
