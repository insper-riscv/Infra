# Yices 2 construído a partir do código-fonte, sozinho: o solver SMT que o SBY roda como `smtbmc yices`
# (o executável `yices-smt2`). A imagem publicada contém só o diretório de instalação, e a
# imagem completa (docker/ci/vhdl/Dockerfile) o copia dali.
#
# O commit do SRI-CSL/yices2 a construir não tem valor padrão:
#
#   docker build -f docker/base/yices/Dockerfile -t base-yices \
#     --build-arg YICES_COMMIT="$(git ls-remote https://github.com/SRI-CSL/yices2 'refs/tags/yices-2.7.0^{}' 'refs/tags/yices-2.7.0' | tail -n 1 | cut -f1)" .

ARG BASE_IMAGE=ubuntu:26.04

FROM ${BASE_IMAGE} AS build
ARG YICES_COMMIT
ARG YICES_VERSION=

# bash com pipefail: um comando que falha no meio de um pipe falha o RUN.
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

RUN test -n "${YICES_COMMIT}" \
 || { echo "pass --build-arg YICES_COMMIT=<commit>"; exit 1; }

# autoconf gera o script configure, gperf as tabelas de palavras-chave e GMP é a biblioteca de
# precisão arbitrária com que o Yices liga.
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      build-essential autoconf gperf git ca-certificates libgmp-dev \
 && rm -rf /var/lib/apt/lists/*

RUN git init /src \
 && git -C /src fetch --depth 1 https://github.com/SRI-CSL/yices2 "${YICES_COMMIT}" \
 && git -C /src checkout FETCH_HEAD

# Só os executáveis vão para o diretório de instalação: os cabeçalhos e as bibliotecas servem a quem
# liga o Yices a um programa, e o sby roda o `yices-smt2`.
WORKDIR /src
RUN autoconf \
 && ./configure --prefix=/opt/yices \
 && make -j"$(nproc)" \
 && make install \
 && find /opt/yices -mindepth 1 -maxdepth 1 ! -name bin -exec rm -rf {} + \
 && strip /opt/yices/bin/* \
 && { echo "${YICES_COMMIT}"; echo "${YICES_VERSION:-unknown} $(git -C /src log -1 --format=%cs) ($(echo "${YICES_COMMIT}" | cut -c1-7))"; } > /opt/yices/.tag \
 && rm -rf /src
WORKDIR /

# Falha o build, antes de publicar qualquer coisa, se o executável não roda ou não resolve:
# uma consulta pequena sobre vetores de bits, no SMT-LIB que o sby envia.
RUN set -e; export PATH="/opt/yices/bin:${PATH}"; \
    yices-smt2 --version | head -n 1; \
    printf '%s\n' \
      '(set-logic QF_BV)' \
      '(declare-const x (_ BitVec 8))' \
      '(assert (= (bvadd x #x01) #x00))' \
      '(check-sat)' | yices-smt2 | tee /tmp/out.txt; \
    head -n 1 /tmp/out.txt | grep -qx sat; \
    rm /tmp/out.txt


FROM scratch
ARG YICES_COMMIT
LABEL yices.commit="${YICES_COMMIT}"
COPY --from=build /opt/yices /opt/yices
