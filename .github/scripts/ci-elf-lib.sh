#!/bin/bash
# Funções de ci-pins-elf.sh. Biblioteca: é lida com `source` e não roda sozinha.
# Usa EVENT, OWNER e LIBS_SET.

# Escreve missing=true (ou falha numa execução manual) e sai.
not_ready() {
  if [[ "$EVENT" == workflow_dispatch ]]; then
    echo "::error::could not read the latest GCC, picolibc, Spike and Rust" \
      "images, or the picolibc image was not compiled with the latest GCC;" \
      "run the workflows of those images first"
    exit 1
  fi
  echo "::notice::the GCC, picolibc, Spike and Rust images are not all" \
    "published yet (or the picolibc image was not compiled with the latest" \
    "GCC and its number of variants); their runs trigger this workflow" \
    "when they finish."
  echo "missing=true" >>"$GITHUB_OUTPUT"
  exit 0
}

# Imprime a referência da base-glibc pelo digest, ou no-glibc quando ela
# ainda não está publicada (a ci-elf sai então sem o GCC de Linux).
glibc_ref() {
  local digest
  if digest=$(docker buildx imagetools inspect "$OWNER/base-glibc:latest" \
    --format '{{.Manifest.Digest}}' 2>/dev/null); then
    echo "$OWNER/base-glibc@$digest"
  else
    echo no-glibc
  fi
}

# Imprime o sufixo da combinação, depois do digest da ci-vhdl. Argumentos: os
# nomes do GCC, da picolibc e do Spike, o número de variantes, a tag do Rust e
# a referência da glibc. Uma tag tem no máximo 128 caracteres.
suffix_of() {
  local suffix="gcc-$1-picolibc-$2-spike-$3"
  if [[ -n "$4" ]]; then suffix+="-variants-$4"; fi
  suffix+="-rust-$5"
  if [[ "$6" != no-glibc ]]; then suffix+="-g${6: -6}"; fi
  if [[ "$LIBS_SET" != default ]]; then suffix+="-$LIBS_SET"; fi
  echo "$suffix"
}
