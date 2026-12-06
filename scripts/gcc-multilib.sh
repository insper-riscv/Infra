#!/usr/bin/env bash
# Imprime a lista das variantes de biblioteca RISC-V no formato da opção do GCC
# --with-multilib-generator: <march>-<mabi>--, separadas por ponto e vírgula. O GCC de docker/base/gcc
# é construído com esta lista, e a picolibc segue as variantes que esse GCC informa.
#
# Uma variante é uma escolha em cada eixo abaixo, com os ABIs que a escolha permite:
#   largura        32 bits (RV32) ou 64 bits (RV64)
#   base           I (32 registradores) ou E (16 registradores)
#   multiplicação  nenhuma, Zmmul (só multiplicação) ou M (multiplicação e divisão)
#   float          nenhum, F, ou F e D
#   A              sem ou com a extensão atômica
#   C              sem ou com as instruções compactas
#   B              sem ou com o grupo Zba, Zbb e Zbs
# Para RV32 os ABIs são ilp32, ilp32f, ilp32d e ilp32e, e para RV64 são lp64, lp64f, lp64d
# e lp64e. O ABI simples é permitido para I com qualquer escolha de float, o ABI f exige F e o ABI d
# exige D, e a base E permite só o ABI e, sem D.
#
#   scripts/gcc-multilib.sh                  imprime a lista das duas larguras (RV32 primeiro, depois RV64)
#   scripts/gcc-multilib.sh --width 32|64    imprime a lista de uma largura
#   scripts/gcc-multilib.sh --count          imprime quantas variantes a lista tem
#   scripts/gcc-multilib.sh --width 64 --count
set -euo pipefail

widths="32 64"
count=false
while [ "$#" -gt 0 ]; do
  case "$1" in
    --count) count=true; shift ;;
    --width)
      [ "$#" -ge 2 ] || { echo "--width needs 32 or 64" >&2; exit 2; }
      case "$2" in
        32|64) widths="$2" ;;
        *) echo "--width needs 32 or 64, not '$2'" >&2; exit 2 ;;
      esac
      shift 2 ;;
    *) echo "usage: $0 [--width 32|64] [--count]" >&2; exit 2 ;;
  esac
done

variants=()
for width in $widths; do
  for base in i e; do
    for mul in "" _zmmul m; do
      for fp in "" f fd; do
        if [ "$width" = 32 ]; then p=ilp32; else p=lp64; fi
        if [ "$base" = e ]; then
          [ "$fp" = fd ] && continue
          abis="${p}e"
        else
          case "$fp" in
            "") abis="$p" ;;
            f) abis="$p ${p}f" ;;
            fd) abis="$p ${p}f ${p}d" ;;
          esac
        fi
        for a in "" a; do
          for c in "" c; do
            for b in "" _zba_zbb_zbs; do
              letter_m=""
              suffix_mul=""
              [ "$mul" = m ] && letter_m="m"
              [ "$mul" = _zmmul ] && suffix_mul="_zmmul"
              arch="rv${width}${base}${letter_m}${a}${fp}${c}${b}${suffix_mul}"
              for abi in $abis; do
                variants+=("${arch}-${abi}--")
              done
            done
          done
        done
      done
    done
  done
done

if [ "$count" = true ]; then
  echo "${#variants[@]}"
else
  (IFS=';'; echo "${variants[*]}")
fi
