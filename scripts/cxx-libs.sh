#!/usr/bin/env bash
# Constrói a libsupc++ e a libstdc++ do GCC RISC-V para as variantes de
# biblioteca de uma largura, contra a picolibc já instalada no prefixo desse
# GCC, e as instala sob DESTDIR. É o estágio C++ de
# docker/base/picolibc/Dockerfile. A libatomic não é construída, porque o GCC
# não a suporta para um alvo ELF bare-metal.
#
#   scripts/cxx-libs.sh <width> <gcc-source> <prefix> <destdir> <batch-size>
#                       [<jobs>]
#
#   width       32 ou 64: quais variantes construir (para 32, a raiz do
#               diretório de bibliotecas e as rv32; para 64, as rv64), as do
#               conjunto LIBS_SET (padrão full, de scripts/libs-set.sh)
#   gcc-source  o diretório gcc do riscv-gnu-toolchain
#   prefix      onde o GCC e a picolibc estão instalados
#   destdir     a raiz sob a qual as bibliotecas e os cabeçalhos são instalados
#   batch-size  quantas variantes são construídas antes de a árvore de
#               construção ser apagada
#   jobs        quantos lotes são construídos ao mesmo tempo (padrão 1), ou
#               auto para um lote a cada 7 núcleos (no mínimo 1)
# Wrappers: cxx-libs-wrappers.sh; um lote: cxx-libs-batch.sh (mesma pasta).
set -euo pipefail
here="$(dirname "${BASH_SOURCE[0]}")"
# shellcheck source=scripts/cxx-libs-wrappers.sh
source "$here/cxx-libs-wrappers.sh"
# shellcheck source=scripts/cxx-libs-batch.sh
source "$here/cxx-libs-batch.sh"
tuple=riscv32-unknown-elf

# Imprime a mensagem no stderr e termina com status 2 (uso errado).
die() {
  echo "$1" >&2
  exit 2
}

# Lê os argumentos e define width, src, prefix, dest, batch, jobs e cmodel.
parse_args() {
  [ "$#" -eq 5 ] || [ "$#" -eq 6 ] || die "usage: $0 <width> <gcc-source> \
<prefix> <destdir> <batch-size> [<jobs>]"
  width="$1" batch="$5" jobs="${6:-1}"
  src="$(realpath -m "$2")" prefix="$(realpath -m "$3")"
  dest="$(realpath -m "$4")" # cada lote muda de pasta
  if [ "$jobs" = auto ]; then
    jobs=$(($(nproc) / 7))
    [ "$jobs" -ge 1 ] || jobs=1
  fi
  case "$jobs" in
    '' | *[!0-9]* | 0) die "jobs must be a positive integer or auto" ;;
  esac
  threads=$(($(nproc) / jobs))
  [ "$threads" -ge 1 ] || threads=1
  tool="$prefix/bin/$tuple"
  case "$width" in
    32) cmodel=medlow ;;
    64) cmodel=medany ;;
    *) die "width must be 32 or 64" ;;
  esac
}

# Divide as variantes da largura em lotes (work/batch.NN) de batch variantes.
split_batches() {
  bash "$here/libs-set.sh" "$width" "${LIBS_SET:-full}" "$tool" >"$work/all.txt"
  split -l "$batch" -d "$work/all.txt" "$work/batch."
  echo "libstdc++ for $(wc -l <"$work/all.txt") variants of width $width," \
    "in batches of $batch"
}

# No máximo <jobs> lotes rodam ao mesmo tempo, cada um num grupo de processos
# próprio (set -m), para que parar um pare também o make e os compiladores
# sob ele. O primeiro lote que falha para os outros e o script.
run_batches() {
  local failed=0 lines pid pids=()
  set -m
  for lines in "$work"/batch.*; do
    while [ "$(jobs -rp | wc -l)" -ge "$jobs" ]; do
      wait -n || failed=1
      [ "$failed" = 0 ] || break 2
    done
    build_batch "$lines" &
    pids+=("$!")
  done
  while [ "$failed" = 0 ] && [ -n "$(jobs -rp)" ]; do
    wait -n || failed=1
  done
  [ "$failed" = 0 ] && return 0
  for pid in "${pids[@]}"; do kill -- "-$pid" 2>/dev/null || true; done
  wait || true
  exit 1
}

main() {
  parse_args "$@"
  work="$(mktemp -d /tmp/cxx-libs.XXXXXX)"
  trap 'rm -rf "$work"' EXIT
  write_wrappers
  split_batches
  run_batches
}

main "$@"
