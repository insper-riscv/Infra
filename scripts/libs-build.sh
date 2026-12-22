#!/bin/bash
# Gera, para uma variante, a libc e a libm da picolibc, a libstdc++, a
# libsupc++ e a libgcc do GCC, os crt, o picolibc.ld e os cabeçalhos de C++
# (em <out>/include), no formato que o Tools espera. Roda na ci-elf, a partir
# de <prefixo>/libs-src; a saída é idêntica à da imagem (docs/pt-br/docker).
# O trabalho é do pacote Python libs_build (libs_build.cli), que fica
# ao lado deste lançador.
#
#   libs-build --march <string> --mabi <abi> --width 32|64 --out <dir>
#   libs-build --check | --digest
#   --march   o -march da variante (rv32imc_zmmul_zca, por exemplo)
#   --mabi    o -mabi (ilp32, ilp32f, ilp32d, ilp32e, lp64, lp64f, lp64d, lp64e)
#   --width   32 ou 64; tem de ser o de --march e de --mabi
#   --out     a pasta onde a saída é gravada (criada se faltar)
#   --threads single (padrão) ou posix, o modelo de threads da libstdc++; posix
#             pede LIBS_PTHREAD_INCLUDE, a pasta do pthread.h
#   --check   só confere que a árvore reduzida configura a libstdc++
#   --digest  só imprime o sha256 do gerador (chave de cache do Tools)
#
# Variáveis: LIBS_PREFIX (GCC), LIBS_SRC (fontes), LIBS_JOBS (processos) e
# LIBS_KEEP_WORK (não apaga a temporária). Toda falha sai com status não zero.
set -euo pipefail
here="$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")"
export LIBS_SCRIPTS_DIR="$here" PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
export PYTHONPATH="$here${PYTHONPATH:+:$PYTHONPATH}"
exec python3 -m libs_build libs-build "$@"
