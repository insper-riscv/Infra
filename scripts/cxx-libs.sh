#!/bin/bash
# Constrói a libsupc++ e a libstdc++ do GCC RISC-V para as variantes de
# biblioteca de uma largura, contra a picolibc já instalada no prefixo desse
# GCC, e as instala sob DESTDIR. É o estágio C++ de
# docker/base/picolibc/Dockerfile. A libatomic não é construída, porque o GCC
# não a suporta para um alvo ELF bare-metal. O trabalho é do módulo Python
# libs_build.cxx_libs, que fica ao lado deste lançador.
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
set -euo pipefail
here="$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")"
export LIBS_SCRIPTS_DIR="$here" PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
export PYTHONPATH="$here${PYTHONPATH:+:$PYTHONPATH}"
exec python3 -m libs_build cxx-libs "$@"
