#!/usr/bin/env bash
# Gera, para uma variante, a libc e a libm da picolibc, a libstdc++, a
# libsupc++ e a libgcc do GCC, os crt, o picolibc.ld e os cabeçalhos de C++
# (em <out>/include), no formato que o Tools espera. Roda dentro da ci-elf, a
# partir dos fontes que a imagem leva em <prefixo>/libs-src (veja
# docs/pt-br/docker/libs-build.md). A saída é idêntica à pré-compilada da
# docs/pt-br/docker/libs-build.md). A saída é idêntica à da imagem.
#   libs-build --march <string> --mabi <abi> --width 32|64 --out <dir>
#   libs-build --check
#
#   --march   o -march da variante (rv32imc_zmmul_zca, por exemplo)
#   --mabi    o -mabi (ilp32, ilp32f, ilp32d, ilp32e, lp64, lp64f, lp64d, lp64e)
#   --width   32 ou 64; tem de ser o de --march e de --mabi
#   --out     a pasta onde a saída é gravada (criada se faltar)
#   --check   só configura a libstdc++ para provar que a árvore reduzida
#             serve ao GCC instalado, e não grava nada
#
# Variáveis: LIBS_PREFIX (o prefixo do GCC, padrão
# /opt/riscv-foundation/riscv32-elf), LIBS_SRC (o fonte, padrão
# <prefixo>/libs-src), LIBS_JOBS (processos paralelos, padrão nproc) e
# LIBS_KEEP_WORK (não apaga a pasta temporária, para depurar).
# Termina com status diferente de zero em qualquer falha, com a causa no stderr.
set -euo pipefail
here="$(dirname "${BASH_SOURCE[0]}")"
# shellcheck source=scripts/cxx-libs-wrappers.sh
source "$here/cxx-libs-wrappers.sh"
# shellcheck source=scripts/cxx-libs-batch.sh
source "$here/cxx-libs-batch.sh"
# shellcheck source=scripts/libs-build-picolibc.sh
source "$here/libs-build-picolibc.sh"
# shellcheck source=scripts/libs-build-cxx.sh
source "$here/libs-build-cxx.sh"
# shellcheck source=scripts/libs-build-libgcc.sh
source "$here/libs-build-libgcc.sh"
# shellcheck source=scripts/libs-build-stamp.sh
source "$here/libs-build-stamp.sh"

prefix="${LIBS_PREFIX:-/opt/riscv-foundation/riscv32-elf}"
tuple=riscv32-unknown-elf
tool="$prefix/bin/$tuple"
libs_src="${LIBS_SRC:-$prefix/libs-src}"
threads="${LIBS_JOBS:-$(nproc)}"
march=rv32i mabi=ilp32 width=32 out="" check=false

# Imprime a mensagem no stderr e termina com status 2 (uso errado).
die() {
  echo "libs-build: $1" >&2
  exit 2
}

# Lê os argumentos nas globais march, mabi, width, out e check.
parse_args() {
  while [[ "$#" -gt 0 ]]; do
    [[ "$1" = --check ]] && check=true && shift && continue
    [[ "$#" -ge 2 ]] || die "usage: libs-build --march M --mabi A --width W"
    case "$1" in
      --march) march="$2" ;;
      --mabi) mabi="$2" ;;
      --width) width="$2" ;;
      --out) out="$2" ;;
      *) die "unknown option $1" ;;
    esac
    shift 2
  done
}

# Confere as globais, só com listas de valores permitidos, e define cmodel.
validate_args() {
  [[ "$width" =~ ^(32|64)$ ]] || die "--width must be 32 or 64"
  [[ "$march" =~ ^rv${width}[a-z][a-z0-9_]*$ ]] \
    || die "--march must be an rv${width} string such as rv${width}imc_zca"
  [[ "$mabi" =~ ^(ilp32|ilp32[fde]|lp64|lp64[fde])$ ]] || die "bad --mabi"
  [[ "$mabi" == *"$width" || "$mabi" == *"$width"[fde] ]] \
    || die "--mabi $mabi does not match --width $width"
  [[ "$check" = true || -n "$out" ]] || die "--out is required"
  [[ -d "$libs_src/gcc" && -d "$libs_src/picolibc" ]] \
    || die "no reduced GCC tree or picolibc source in $libs_src"
  cmodel=medlow
  [[ "$width" = 64 ]] && cmodel=medany
  return 0
}

main() {
  parse_args "$@"
  validate_args
  work="$(mktemp -d /tmp/libs-build.XXXXXX)"
  [[ -n "${LIBS_KEEP_WORK:-}" ]] || trap 'rm -rf "$work"' EXIT
  src="$libs_src/gcc"
  if [[ "$check" = true ]]; then
    check_cxx_source
  else
    mkdir -p "$out"
    build_libgcc
    build_picolibc
    build_cxx
    write_stamp
  fi
}

main "$@"
