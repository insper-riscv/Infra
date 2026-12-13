# GHDL com o backend LLVM, construído a partir do código-fonte, sozinho. A mesma receita constrói
# linux/amd64 e linux/arm64 (o backend mcode das imagens ghdl/ghdl é só x86), então a imagem completa
# roda o mesmo GHDL em qualquer máquina. A imagem publicada contém só o diretório de instalação, e a
# imagem completa (docker/ci/vhdl/Dockerfile) o copia dali.
#
# O commit do ghdl/ghdl a construir não tem valor padrão (o workflow usa o da release 6.x.y mais recente):
#
#   docker build -f docker/base/ghdl/Dockerfile -t base-ghdl \
#     --build-arg GHDL_COMMIT="$(git ls-remote https://github.com/ghdl/ghdl 'refs/tags/v6.1.0^{}' 'refs/tags/v6.1.0' | tail -n 1 | cut -f1)" .

ARG BASE_IMAGE=ubuntu:26.04

FROM ${BASE_IMAGE} AS build
ARG GHDL_COMMIT
ARG GHDL_VERSION=

# bash com pipefail: um comando que falha no meio de um pipe falha o RUN.
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

RUN test -n "${GHDL_COMMIT}" \
 || { echo "pass --build-arg GHDL_COMMIT=<commit>"; exit 1; }

# clang é o compilador C++ com que o backend LLVM do GHDL é construído.
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      ca-certificates git make gcc g++ clang gnat llvm-dev zlib1g-dev libedit-dev \
 && rm -rf /var/lib/apt/lists/*

RUN git init /src \
 && git -C /src fetch --depth 1 https://github.com/ghdl/ghdl "${GHDL_COMMIT}" \
 && git -C /src checkout FETCH_HEAD

# A versão do .tag é GHDL_VERSION (a release cuja tag aponta para o commit) ou, para um commit que
# não é release, a que o commit declara no configure. A construção é fora da árvore, em /build.
WORKDIR /build
RUN version="${GHDL_VERSION:-$(sed -n 's/^ghdl_version="\(.*\)"/\1/p' /src/configure)}" \
 && test -n "${version}" \
 && /src/configure --with-llvm-config --prefix=/opt/ghdl \
 && make -j"$(nproc)" \
 && make install \
 && { echo "${GHDL_COMMIT}"; echo "${version} $(git -C /src log -1 --format=%cs) ($(echo "${GHDL_COMMIT}" | cut -c1-7))"; } > /opt/ghdl/.tag \
 && rm -rf /build /src

# Falha o build, antes de publicar qualquer coisa, se o GHDL não consegue analisar, elaborar e rodar
# um projeto VHDL-2008 (que os projetos usam) com os pacotes com que foi instalado. O diretório do
# teste é apagado no fim.
WORKDIR /tmp/ghdl-check
RUN set -e; \
    printf '%s\n' \
      'library ieee; use ieee.std_logic_1164.all;' \
      'entity t is end;' \
      'architecture a of t is signal s : std_logic_vector(3 downto 0) := (others => '"'"'1'"'"'); begin' \
      '  process begin assert s = "1111" report "bad" severity failure; report "ghdl ok"; wait; end process;' \
      'end;' > t.vhd; \
    /opt/ghdl/bin/ghdl --version; \
    /opt/ghdl/bin/ghdl -a --std=08 t.vhd; \
    /opt/ghdl/bin/ghdl --elab-run --std=08 t; \
    rm -rf /tmp/ghdl-check
WORKDIR /


FROM scratch
ARG GHDL_COMMIT
LABEL ghdl.commit="${GHDL_COMMIT}"
COPY --from=build /opt/ghdl /opt/ghdl
