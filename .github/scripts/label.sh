#!/bin/bash
# Biblioteca: é lida com `source` e não roda sozinha.
#
# label <imagem:tag> <rótulo> imprime o valor de um rótulo da imagem
# linux/amd64 (as imagens dos componentes são manifestos de duas arquiteturas
# que levam os mesmos commits), ou nada quando a imagem ou o rótulo não existe.
label() {
  docker buildx imagetools inspect "$1" --format '{{json .Image}}' \
    2>/dev/null \
    | jq -r --arg key "$2" '."linux/amd64".config.Labels[$key] // empty' \
      2>/dev/null || true
}
