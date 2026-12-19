#!/bin/bash
# Imprime a lista das variantes de biblioteca RISC-V no formato da opção do
# GCC --with-multilib-generator: <march>-<mabi>--, separadas por ponto e
# vírgula. O GCC de docker/base/gcc é construído com esta lista, e a picolibc
# segue as variantes que esse GCC informa.
#
# Uma variante é uma escolha em cada eixo abaixo, com os ABIs que a escolha
# permite:
#   largura        32 bits (RV32) ou 64 bits (RV64)
#   base           I (32 registradores) ou E (16 registradores)
#   multiplicação  nenhuma, Zmmul (só multiplicar) ou M (multiplicar e dividir)
#   float          nenhum, F, ou F e D
#   A, C, B        sem ou com a atômica, a compacta e o grupo Zba, Zbb e Zbs
# Para RV32 os ABIs são ilp32, ilp32f, ilp32d e ilp32e, e para RV64 são lp64,
# lp64f, lp64d e lp64e. O ABI simples é permitido para I com qualquer escolha
# de float, o ABI f exige F e o ABI d exige D, e a base E permite só o ABI e,
# sem D.
#
#   scripts/gcc-multilib.sh                  as duas larguras (RV32, RV64)
#   scripts/gcc-multilib.sh --width 32|64    a lista de uma largura
#   scripts/gcc-multilib.sh --count          quantas variantes (com --width)
set -euo pipefail

# Globais: widths (larguras pedidas), count (só contar) e variants.
widths="32 64"
count=false
variants=()

# Imprime a mensagem no stderr e termina com status 2 (uso errado).
die() {
  echo "$1" >&2
  exit 2
}

parse_args() {
  while (($# > 0)); do
    case "$1" in
      --count) count=true ;;
      --width)
        (($# >= 2)) || die "--width needs 32 or 64"
        [[ "$2" =~ ^(32|64)$ ]] || die "--width needs 32 or 64, not '$2'"
        widths="$2"
        shift
        ;;
      *) die "usage: $0 [--width 32|64] [--count]" ;;
    esac
    shift
  done
}

# Imprime os ABIs de uma base e de um float (vazio, f ou fd); nada para E com D.
abis_of() {
  local width="$1" base="$2" fp="$3" p=lp64
  [[ "$width" = 32 ]] && p=ilp32
  if [[ "$base" = e ]]; then
    [[ "$fp" != fd ]] && echo "${p}e"
    return 0
  fi
  case "$fp" in
    "") echo "$p" ;;
    f) echo "$p ${p}f" ;;
    fd) echo "$p ${p}f ${p}d" ;;
  esac
}

# Acrescenta ao array variants todas as variantes de uma largura. As
# escolhas de A, C e B vêm de uma expansão de chaves (A varia mais devagar).
add_width() {
  local width="$1" base mul fp ext a c b abis abi arch m z
  for base in i e; do
    for mul in "" _zmmul m; do
      m=""
      z=""
      [[ "$mul" = m ]] && m="m"
      [[ "$mul" = _zmmul ]] && z="_zmmul"
      for fp in "" f fd; do
        [[ "$base" = e ]] && [[ "$fp" = fd ]] && continue
        abis=$(abis_of "$width" "$base" "$fp")
        for ext in {,a}:{,c}:{,_zba_zbb_zbs}; do
          IFS=: read -r a c b <<<"$ext"
          arch="rv${width}${base}${m}${a}${fp}${c}${b}${z}"
          for abi in $abis; do variants+=("${arch}-${abi}--"); done
        done
      done
    done
  done
}

main() {
  local width
  parse_args "$@"
  for width in $widths; do add_width "$width"; done
  if [[ "$count" = true ]]; then
    echo "${#variants[@]}"
  else
    (IFS=';' && echo "${variants[*]}")
  fi
}

main "$@"
