#!/bin/bash
# Gera o "suporte" da libgcc: os cabeçalhos e o libgcc.mvars que o make do GCC
# cria antes de construir a libgcc, para scripts/libs-build.sh construir a
# libgcc de uma variante sem construir o compilador. Roda no build da imagem,
# que tem o fonte inteiro do GCC (leva alguns minutos). Veja
# docs/pt-br/docker/libs-build.md.
#
#   scripts/gcc-support.sh <gcc-source> <dest> [<jobs>]
#
#   gcc-source  o diretório gcc do riscv-gnu-toolchain, com os patches
#   dest        onde o suporte é escrito (não pode existir)
#   jobs        processos paralelos do make (padrão nproc)
#
# Variável: LIBS_PREFIX (o prefixo do GCC instalado).
set -euo pipefail
here="$(dirname "${BASH_SOURCE[0]}")"
# shellcheck source=scripts/cxx-libs-wrappers.sh
source "$here/cxx-libs-wrappers.sh"
# shellcheck source=scripts/libs-build-libgcc.sh
source "$here/libs-build-libgcc.sh"

prefix="$(realpath -m "${LIBS_PREFIX:-/opt/riscv-foundation/riscv32-elf}")"
tuple=riscv32-unknown-elf
tool="$prefix/bin/$tuple"

# Copia para $2 o que o make da libgcc lê do diretório gcc construído em $1.
copy_support() {
  local build="$1" dest="$2"
  mkdir -p "$dest"
  find "$build" -maxdepth 1 -type f \
    \( -name '*.h' -o -name '*.mvars' -o -name '*.def' \) \
    -exec cp {} "$dest/" \;
  cp -RL "$build/include" "$dest/include"
  [[ -s "$dest/libgcc.mvars" && -s "$dest/tm.h" ]]
}

main() {
  { (($# >= 2 && $# <= 3)) && [[ ! -e "$2" ]]; } || {
    echo "usage: $0 <gcc-source> <new-dest> [<jobs>]" >&2
    exit 2
  }
  local source dest jobs="${3:-$(nproc)}"
  source="$(realpath -m "$1")" dest="$(realpath -m "$2")"
  work="$(mktemp -d /tmp/gcc-support.XXXXXX)"
  trap 'rm -rf "$work"' EXIT
  write_wrappers
  mkdir "$work/build"
  cd "$work/build" || exit 1
  gcc_configure "$source" CFLAGS_FOR_TARGET=-Os
  make -j"$jobs" all-build-libiberty all-build-libcpp all-build-fixincludes \
    all-libiberty all-libcpp all-libdecnumber all-libbacktrace all-libcody \
    maybe-configure-gcc
  make -j"$jobs" -C gcc libgcc-support CFLAGS_FOR_TARGET=-Os
  copy_support "$work/build/gcc" "$dest"
  echo "gcc-support: $(du -sm "$dest" | cut -f1) MB"
}

main "$@"
