#!/bin/bash
# Imprime as linhas do -print-multi-lib do GCC instalado (<diretório>;<flags>)
# que pertencem ao conjunto pré-compilado de uma largura. É o que
# docker/base/picolibc/Dockerfile constrói (a picolibc e a libstdc++) e o que
# docker/ci/elf/Dockerfile confere; as demais variantes saem sob demanda de
# scripts/libs-build.sh. A lista de variantes do GCC vem de
# scripts/gcc-multilib.sh e, com o argumento MULTILIB da base-gcc, só as que o
# GCC tem entram. Veja docs/pt-br/docker/base-picolibc.md.
#
#   scripts/libs-set.sh <width> <set> [<tool-prefix>]
#
#   width        32 ou 64 (para 32, a raiz do diretório de bibliotecas e toda
#                variante rv32; para 64, toda variante rv64)
#   set          default (só a raiz, rv32i/ilp32, o que a imagem sempre
#                traz), act4 (as variantes de RV32 de libs-set-act4.txt e
#                nenhuma de RV64), full (toda variante da largura), small (sem
#                A e sem B) ou tiny (small, só a base I e só o ABI natural de
#                cada float), none (nada: todas saem do libs-build) ou headers
#                (só a raiz, de onde a receita tira os cabeçalhos do conjunto
#                none)
#   tool-prefix  o prefixo das ferramentas (padrão
#                /opt/riscv-foundation/riscv32-elf/bin/riscv32-unknown-elf)
set -euo pipefail

# O arquivo com as variantes do conjunto act4, ao lado deste script.
ACT4_FILE="$(dirname "${BASH_SOURCE[0]}")/libs-set-act4.txt"
readonly ACT4_FILE
# Letras do -march (a base, as extensões de uma letra) e o ABI de um diretório
# do GCC, como rv32imafdc_zicsr_zca/ilp32d, que o filtro lê.
DIR_RE='^(\.|rv(32|64)([ie])(m?)(a?)(f?)(d?)(c?)'
DIR_RE+='[a-z0-9_]*/([a-z0-9]+))$'
readonly DIR_RE

# Imprime a mensagem no stderr e termina com status 2 (uso errado).
die() {
  echo "$1" >&2
  exit 2
}

# Diz (status 0) se o diretório de variante $1 está no conjunto $2. Para tiny,
# o ABI natural é o que usa os registradores de ponto flutuante que o -march
# tem (f: ilp32f ou lp64f; fd: ilp32d ou lp64d; sem float: o ABI simples).
in_set() {
  local dir="$1" set="$2" abi
  [[ "$set" = none ]] && return 1
  if [[ "$set" = default || "$set" = headers ]]; then
    [[ "$dir" = . ]]
    return
  fi
  if [[ "$set" = act4 ]]; then
    grep -qxF -e "$dir" <(grep -v "^#" "$ACT4_FILE")
    return
  fi
  [[ "$set" = full || "$dir" = . ]] && return 0
  [[ "$dir" =~ $DIR_RE ]] || return 1
  [[ -z "${BASH_REMATCH[5]}" && "$dir" != *_zba_zbb_zbs* ]] || return 1
  [[ "$set" = small ]] && return 0
  [[ "${BASH_REMATCH[3]}" = i ]] || return 1
  abi="${BASH_REMATCH[9]}"
  case "${BASH_REMATCH[6]}${BASH_REMATCH[7]}" in
    "") [[ "$abi" =~ ^(ilp32|lp64)$ ]] ;;
    f) [[ "$abi" =~ ^(ilp32f|lp64f)$ ]] ;;
    fd) [[ "$abi" =~ ^(ilp32d|lp64d)$ ]] ;;
    *) return 1 ;;
  esac
}

main() {
  local width="${1:-}" set="${2:-}" tool pick line
  tool="${3:-/opt/riscv-foundation/riscv32-elf/bin/riscv32-unknown-elf}"
  (($# >= 2)) || die "usage: $0 <width> <set> [<tool-prefix>]"
  case "$width" in
    32) pick='^(\.|rv32)' ;;
    64) pick='^rv64' ;;
    *) die "width must be 32 or 64" ;;
  esac
  [[ "$set" =~ ^(default|full|small|tiny|act4|none|headers)$ ]] \
    || die "set must be default, full, small, tiny, act4, none or headers"
  "$tool-gcc" -print-multi-lib | { grep -E "$pick" || true; } \
    | while read -r line; do
      if in_set "${line%%;*}" "$set"; then echo "$line"; fi
    done
}

main "$@"
