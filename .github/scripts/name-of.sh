#!/bin/bash
# Funções dos estágios de planejamento de ci-images.yml e dos workflows de
# imagem. Biblioteca: é lida com `source` e não roda sozinha.
#
# version_of <url do repositório> <commit> imprime a versão da release cuja tag
# aponta para o commit (a mais alta, sem o prefixo v ou Yices-/yices-: o
# upstream do Yices nomeia as tags com Y maiúsculo até a 2.6.5 e minúsculo a
# partir da 2.7.0), e nada quando nenhuma tag de release aponta.
#
# name_of <url do repositório> <commit> imprime como um componente é nomeado
# numa tag: essa versão, ou os 7 primeiros caracteres do commit quando não há
# (Spike, Sail, GTKWave e ACT4 seguem um ramo, e um commit do GCC que não é uma
# release datada também não tem versão).
#
# gcc_version_of está em gcc-version-of.sh, e commit_date, release_of,
# release_date_of, describe_of e tag_show_of estão em release-of.sh; os dois são
# lidos aqui, então ler este arquivo os define também.
# shellcheck source=.github/scripts/gcc-version-of.sh
source "$(dirname "${BASH_SOURCE[0]}")/gcc-version-of.sh"
# shellcheck source=.github/scripts/release-of.sh
source "$(dirname "${BASH_SOURCE[0]}")/release-of.sh"

version_of() {
  local tag
  tag=$(git ls-remote --tags "$1" 2>/dev/null \
    | awk -v c="$2" '$1 == c {
        sub("refs/tags/", "", $2); sub(/\^\{\}$/, "", $2); print $2 }' \
    | grep -E '^(v|[Yy]ices-)?[0-9]+(\.[0-9]+)+$' | sort -V | tail -n 1) \
    || true
  if [[ -n "$tag" ]]; then
    printf '%s' "${tag#v}" | sed 's/^[Yy]ices-//'
  fi
}

name_of() {
  local version
  version=$(version_of "$1" "$2")
  if [[ -n "$version" ]]; then
    printf '%s' "$version"
  else
    printf '%s' "${2:0:7}"
  fi
}
