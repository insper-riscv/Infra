# Bitwuzla construído a partir do código-fonte, sozinho: o solver SMT para vetores de bits, ponto
# flutuante e arrays que o SBY roda como `smtbmc bitwuzla`. A imagem publicada contém só o diretório
# de instalação, e a imagem completa (docker/ci/vhdl/Dockerfile) o copia dali.
#
# O commit do bitwuzla/bitwuzla a construir não tem valor padrão:
#
#   docker build -f docker/base/bitwuzla/Dockerfile -t base-bitwuzla \
#     --build-arg BITWUZLA_COMMIT="$(git ls-remote https://github.com/bitwuzla/bitwuzla 'refs/tags/0.9.1^{}' 'refs/tags/0.9.1' | tail -n 1 | cut -f1)" .

ARG BASE_IMAGE=ubuntu:26.04

FROM ${BASE_IMAGE} AS build
ARG BITWUZLA_COMMIT
ARG BITWUZLA_VERSION=

# bash com pipefail: um comando que falha no meio de um pipe falha o RUN.
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

RUN test -n "${BITWUZLA_COMMIT}" \
 || { echo "pass --build-arg BITWUZLA_COMMIT=<commit>"; exit 1; }

# meson e ninja constroem o solver (pelo configure.py do projeto); GMP e MPFR são as bibliotecas de
# precisão arbitrária com que ele liga; cmake constrói as dependências que ele baixa (CaDiCaL, SymFPU).
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      build-essential cmake git ca-certificates python3 pkg-config meson ninja-build \
      libgmp-dev libmpfr-dev \
 && rm -rf /var/lib/apt/lists/*

RUN git init /src \
 && git -C /src fetch --depth 1 https://github.com/bitwuzla/bitwuzla "${BITWUZLA_COMMIT}" \
 && git -C /src checkout FETCH_HEAD

# Só o executável vai para o diretório de instalação: as bibliotecas e os cabeçalhos servem a quem
# liga o Bitwuzla a um programa, e o sby roda o executável.
WORKDIR /src
RUN python3 configure.py --prefix /opt/bitwuzla \
 && ninja -C build \
 && ninja -C build install \
 && find /opt/bitwuzla -mindepth 1 -maxdepth 1 ! -name bin -exec rm -rf {} + \
 && strip /opt/bitwuzla/bin/bitwuzla \
 && { echo "${BITWUZLA_COMMIT}"; echo "${BITWUZLA_VERSION:-unknown} $(git -C /src log -1 --format=%cs) ($(echo "${BITWUZLA_COMMIT}" | cut -c1-7))"; } > /opt/bitwuzla/.tag \
 && rm -rf /src
WORKDIR /

# Falha o build, antes de publicar qualquer coisa, se o executável não roda ou não resolve:
# uma consulta pequena sobre vetores de bits, no SMT-LIB que o sby envia (com a geração de modelos
# ligada, para o get-value responder).
RUN set -e; export PATH="/opt/bitwuzla/bin:${PATH}"; \
    bitwuzla --version; \
    printf '%s\n' \
      '(set-option :produce-models true)' \
      '(set-logic QF_BV)' \
      '(declare-const x (_ BitVec 8))' \
      '(assert (= (bvadd x #x01) #x00))' \
      '(check-sat)' \
      '(get-value (x))' | bitwuzla --lang smt2 | tee /tmp/out.txt; \
    head -n 1 /tmp/out.txt | grep -qx sat; \
    rm /tmp/out.txt


FROM scratch
ARG BITWUZLA_COMMIT
LABEL bitwuzla.commit="${BITWUZLA_COMMIT}"
COPY --from=build /opt/bitwuzla /opt/bitwuzla
