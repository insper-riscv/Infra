#!/bin/bash
# As conferências de smoke.sh. Biblioteca: é lida com `source` por aquele
# script e não roda sozinha. Usa as globais fail e readelf.
declare -g fail readelf

# Conta e imprime a falha, sem interromper as demais conferências.
check() {
  local what="$1"
  shift
  "$@" || {
    echo "FAIL: $what" >&2
    fail=$((fail + 1))
  }
}

# Confere um ELF: classe, máquina RISC-V, ABI de ponto flutuante e
# interpretador (vazio no estático). Argumentos: arquivo, classe (ELF32 ou
# ELF64), interpretador, ABI de ponto flutuante do readelf.
check_elf() {
  local header program want found
  header="$("$readelf" -h "$1")"
  program="$("$readelf" -l "$1")"
  want="${3:+Requesting program interpreter: $3}"
  grep -q "Class: *$2" <<<"$header" \
    && grep -q "Machine: *RISC-V" <<<"$header" \
    && grep -q "Flags:.*$4 ABI" <<<"$header" \
    && {
      found="$(grep -o "Requesting program interpreter: [^]]*" <<<"$program")" \
        || true
      [[ "$found" = "$want" ]]
    }
}

# Confere o kernel mínimo que a libc.so.6 $1 grava (a nota ABI-tag) contra $2.
# Falha, sem chamar o readelf, quando o GCC não achou a biblioteca, caso em que
# -print-file-name devolve só o nome.
check_min_kernel() {
  [[ "$1" = /* && -f "$1" ]] || {
    echo "libc.so.6 not found: '$1'" >&2
    return 1
  }
  grep -q "ABI: $2\$" < <("$readelf" -n "$1")
}
