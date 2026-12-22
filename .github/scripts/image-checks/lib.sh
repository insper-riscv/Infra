#!/bin/bash
# Biblioteca dos scripts de checagem de imagem, que o build-image.yml roda
# dentro da imagem recém-construída, antes de publicá-la. É lida com `source` e
# não roda sozinha.

# expect <nome> <esperado> <encontrado> confere que o que está dentro da
# imagem é o que o workflow fixou: o commit que cada componente deixou no
# diretório de instalação contra o commit que os rótulos e as tags da imagem
# dizem.
expect() {
  if [[ "$2" == "$3" ]]; then
    echo "ok    $1 $3"
  else
    echo "WRONG $1: expected $2, found $3"
    exit 1
  fi
}

# no_missing_libs <executável> falha quando o ldd aponta uma biblioteca que
# falta. O ldd sai com erro num executável estático, então a saída vai para
# uma variável e só o grep decide (um `!` seria ignorado pelo `set -e`).
no_missing_libs() {
  local libs
  libs=$(ldd "$1" 2>&1 || true)
  if grep -q "not found" <<<"$libs"; then
    echo "$libs"
    exit 1
  fi
}
