#!/bin/bash
# Define rust_tag, que nomeia uma imagem base-rust pelo que ela contém: a versão
# do rustc seguida dos 7 primeiros caracteres do sha256 das versões de
# cargo-audit, cargo-deny e cargo-binutils, por exemplo 1.92.0-3f9a1c2. O
# workflow da imagem do Rust a usa como tag, e o plan-elf de CI images a calcula
# de novo pelos rótulos de base-rust:latest para nomear a combinação ELF e
# construir a partir dessa imagem exata. Biblioteca: é lida com `source`.

# rust_tag <rustc> <cargo-audit> <cargo-deny> <cargo-binutils>
rust_tag() {
  local tools
  tools="cargo-audit $2 cargo-deny $3 cargo-binutils $4"
  printf '%s-%s' "$1" \
    "$(printf '%s' "$tools" | sha256sum | cut -c1-7)"
}
