#!/usr/bin/env bash
# Reduz o fonte do GCC ao mínimo de que a libstdc++ precisa para ser construída
# contra o compilador instalado (cerca de 260 MB no lugar do fonte inteiro), e
# confere que o fonte é da mesma versão desse compilador. É o que a imagem
# leva para scripts/libs-build.sh gerar uma variante sob demanda. Veja
# docs/pt-br/docker/base-picolibc.md.
#
#   scripts/gcc-min-tree.sh <gcc-source> <dest> [<gcc-version>]
#
#   gcc-source   o diretório gcc do riscv-gnu-toolchain
#   dest         onde a árvore reduzida é escrita (não pode existir)
#   gcc-version  a saída de gcc -dumpfullversion do compilador instalado;
#                quando dada, tem de ser igual ao gcc/BASE-VER do fonte
#
# O que fica: as pastas de MIN_DIRS (sem o testsuite da libstdc++, de
# que sobram só os Makefile.in), os .h e .def de gcc/, os arquivos da raiz (configure, scripts do
# libtool e do autoconf), os arquivos de MIN_FILES e o config-lang.in de cada
# linguagem, que o configure da raiz lê. Se o GCC passar a pedir outro arquivo,
# o configure ou o make da libstdc++ falha por arquivo que falta, e
# scripts/libs-build.sh diz que a árvore reduzida é a causa e que este script é
# que se atualiza.
set -euo pipefail

readonly MIN_DIRS=(libstdc++-v3 libgcc config include libiberty libbacktrace)
readonly MIN_FILES=(gcc/configure gcc/configure.tgt gcc/BASE-VER
  gcc/DATESTAMP gcc/DEV-PHASE contrib/relpath.sh)
readonly PRUNE_DIRS=(libstdc++-v3/testsuite)

# Imprime a mensagem no stderr e termina com status 2.
die() {
  echo "gcc-min-tree: $1" >&2
  exit 2
}

# Confere os argumentos e que o fonte tem tudo o que será copiado.
# Argumentos: o fonte, o destino e a versão esperada (opcional).
check_source() {
  local src="$1" dest="$2" want="${3:-}" have item
  [[ -f "$src/gcc/BASE-VER" ]] || die "$src is not a GCC source"
  have="$(<"$src/gcc/BASE-VER")"
  if [[ -n "$want" && "$have" != "$want" ]]; then
    die "the source is GCC $have and the installed compiler is $want"
  fi
  [[ ! -e "$dest" ]] || die "$dest already exists"
  for item in "${MIN_DIRS[@]}"; do
    [[ -d "$src/$item" ]] || die "$item is gone, update MIN_DIRS"
  done
  for item in "${MIN_FILES[@]}"; do
    [[ -f "$src/$item" ]] || die "$item is gone, update MIN_FILES"
  done
}

# Copia a árvore reduzida. Argumentos: o fonte e o destino.
copy_tree() {
  local src="$1" dest="$2" item cfg
  mkdir -p "$dest/gcc" "$dest/contrib"
  for item in "${MIN_DIRS[@]}"; do
    cp -a "$src/$item" "$dest/$item"
  done
  find "$src" -maxdepth 1 -type f -exec cp -a {} "$dest/" \;
  for item in "${MIN_FILES[@]}"; do
    cp -a "$src/$item" "$dest/$item"
  done
  for item in "${PRUNE_DIRS[@]}"; do
    find "$dest/$item" -mindepth 1 ! -path "$dest/$item/Makefile.in" \
      ! -path "$dest/$item/Makefile.am" -delete
  done
  while IFS= read -r cfg; do
    mkdir -p "$dest/$(dirname "${cfg#"$src/"}")"
    cp -a "$cfg" "$dest/${cfg#"$src/"}"
  done < <(find "$src/gcc" -mindepth 2 -maxdepth 3 -name config-lang.in)
  # Os cabeçalhos do compilador, que a libgcc inclui (tm.h e os de config/).
  (cd "$src" && find gcc -path gcc/testsuite -prune -o -type f \
    \( -name "*.h" -o -name "*.def" \) -print0 | tar -c --null -T -) \
    | tar -C "$dest" -x
}

main() {
  [[ "$#" -ge 2 && "$#" -le 3 ]] \
    || die "usage: $0 <gcc-source> <dest> [<gcc-version>]"
  check_source "$@"
  copy_tree "$1" "$2"
  echo "gcc-min-tree: GCC $(<"$2/gcc/BASE-VER"), $(du -sm "$2" | cut -f1) MB"
}

main "$@"
