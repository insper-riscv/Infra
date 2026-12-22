#!/bin/bash
# Gera o "suporte" da libgcc: os cabeçalhos e o libgcc.mvars que o make do GCC
# cria antes de construir a libgcc, para scripts/libs-build.sh construir a
# libgcc de uma variante sem construir o compilador. Roda no build da imagem,
# que tem o fonte inteiro do GCC (leva alguns minutos). Veja
# docs/pt-br/docker/libs-build.md. O trabalho é do módulo Python
# libs_build.gcc_support, que fica ao lado deste lançador.
#
#   scripts/gcc-support.sh <gcc-source> <dest> [<jobs>]
#
#   gcc-source  o diretório gcc do riscv-gnu-toolchain, com os patches
#   dest        onde o suporte é escrito (não pode existir)
#   jobs        processos paralelos do make (padrão nproc)
#
# Variável: LIBS_PREFIX (o prefixo do GCC instalado).
set -euo pipefail
here="$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")"
export LIBS_SCRIPTS_DIR="$here" PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
export PYTHONPATH="$here${PYTHONPATH:+:$PYTHONPATH}"
exec python3 -m libs_build gcc-support "$@"
