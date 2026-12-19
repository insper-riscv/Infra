#!/bin/bash
# Datas e releases de um commit de um upstream. Biblioteca: é lida com `source`
# por name-of.sh, que dá a version_of usada aqui, e não roda sozinha.

# commit_date <url do repositório> <commit> imprime a data do committer do
# commit (AAAA-MM-DD, no fuso que o commit registra), a mesma que
# `git log -1 --format=%cs` dá na imagem que constrói o commit. Busca só o
# commit, sem o conteúdo dos arquivos.
commit_date() {
  local dir
  dir=$(mktemp -d)
  git -C "$dir" init -q
  git -C "$dir" fetch -q --depth 1 --filter=blob:none "$1" "$2" 2>/dev/null \
    && git -C "$dir" log -1 --format=%cs FETCH_HEAD
  rm -rf "$dir"
}

# release_of <url do repositório> <commit> imprime a release a que o commit
# pertence: a versão da release cuja tag aponta para ele (como version_of) ou,
# num commit entre releases, a tag de release anterior mais próxima com -dev
# (v1.1.0 vira 1.1.0-dev), e nada quando o repositório não tem tag de release.
# Busca só os commits e as tags, sem o conteúdo dos arquivos.
release_of() {
  local v dir
  v=$(version_of "$1" "$2")
  if [[ -n "$v" ]]; then
    printf '%s' "$v"
    return 0
  fi
  dir=$(mktemp -d)
  git -C "$dir" init -q
  v=$(git -C "$dir" fetch -q --filter=tree:0 --tags "$1" "$2" 2>/dev/null \
    && git -C "$dir" describe --tags --abbrev=0 --match 'v[0-9]*' \
      --match '[0-9]*' FETCH_HEAD 2>/dev/null) || true
  rm -rf "$dir"
  if [[ -n "$v" ]]; then printf '%s-dev' "${v#v}"; fi
}

# release_date_of <url do repositório> <commit> imprime a data da release que o
# commit é, que numa release nomeada pela data (riscv-gnu-toolchain:
# 2026.10.29) vem da tag (2026-10-29), e senão a data do commit (commit_date).
# A data da tag é o dia em que a release saiu, e pode ser depois do commit.
release_date_of() {
  local v
  v=$(version_of "$1" "$2")
  case "$v" in
    [0-9][0-9][0-9][0-9].[0-9][0-9].[0-9][0-9]) printf '%s' "${v//./-}" ;;
    *) commit_date "$1" "$2" ;;
  esac
}

# describe_of <url do repositório> <commit> imprime como os resumos mostram um
# componente: "<versão> <data> (<commit>)", a versão da release cuja tag aponta
# para o commit (omitida quando não há), a data do commit e os seus 7 primeiros
# caracteres, como a segunda linha do .tag da imagem dele.
describe_of() {
  local v d
  v=$(version_of "$1" "$2")
  d=$(commit_date "$1" "$2")
  printf '%s%s (%s)' "${v:+$v }" "$d" "${2:0:7}"
}

# tag_show_of <url do repositório> <versão> imprime como os resumos mostram uma
# release achada pela versão, "<versão> <data> (<commit>)" como describe_of,
# para o commit da tag dela (a tag é a versão, com ou sem v, e uma tag anotada
# é seguida até o commit). Não imprime nada quando não há essa tag.
tag_show_of() {
  local commit
  commit=$(git ls-remote "$1" "refs/tags/$2" "refs/tags/$2^{}" \
    "refs/tags/v$2" "refs/tags/v$2^{}" 2>/dev/null \
    | awk '{ c = $1 } END { print c }') || true
  if [[ -n "$commit" ]]; then describe_of "$1" "$commit"; fi
}
