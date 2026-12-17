# O GCC de Linux do riscv-gnu-toolchain (`make linux`) com a glibc, os cabeçalhos do kernel e a libstdc++
# ligada a ela, para as quatro variantes de biblioteca do conjunto padrão dele (rv32imac/ilp32,
# rv32gc/ilp32d, rv64imac/lp64 e rv64gc/lp64d), sozinho, num prefixo à parte do GCC bare-metal: não toca a
# base-gcc nem a base-picolibc. Veja docs/pt-br/docker/base-glibc.md.
#
#   docker build -f docker/base/glibc/Dockerfile -t base-glibc \
#     --build-arg RISCV_GNU_TOOLCHAIN_COMMIT=<o rótulo riscv-gnu-toolchain.commit da base-gcc> .
#
# Diferente da picolibc, o resultado inclui o compilador (binários do host), então a imagem é construída
# uma vez para cada arquitetura (linux/amd64 e linux/arm64), cada uma no runner nativo dela.

ARG BASE_IMAGE=ubuntu:26.04

FROM ${BASE_IMAGE} AS build
ARG RISCV_GNU_TOOLCHAIN_COMMIT
# O prefixo da imagem, separado do GCC bare-metal (/opt/riscv-foundation/riscv32-elf). O sysroot grava este
# caminho, então ele não pode mudar entre o build e o uso.
ARG PREFIX=/opt/riscv-foundation/riscv-linux
# As versões que o commit traz (o workflow as lê do commit); quando dadas, o build falha se a que ele
# constrói é outra. Vazias num build local.
ARG GCC_VERSION=
ARG GLIBC_VERSION=
ARG LINUX_HEADERS_VERSION=

RUN test -n "${RISCV_GNU_TOOLCHAIN_COMMIT}" \
 || { echo "pass --build-arg RISCV_GNU_TOOLCHAIN_COMMIT=<commit>"; exit 1; }

RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      autoconf automake autotools-dev curl python3 \
      libmpc-dev libmpfr-dev libgmp-dev gawk build-essential bison flex texinfo \
      gperf libtool patchutils bc zlib1g-dev libexpat1-dev git ca-certificates \
 && rm -rf /var/lib/apt/lists/*

# Só os submódulos que o alvo linux usa: binutils, gcc e glibc. Os cabeçalhos do kernel já vêm no próprio
# repositório (linux-headers/include).
RUN git init /src \
 && git -C /src fetch --depth 1 https://github.com/riscv-collab/riscv-gnu-toolchain "${RISCV_GNU_TOOLCHAIN_COMMIT}" \
 && git -C /src checkout FETCH_HEAD \
 && git -C /src submodule update --init --depth 1 binutils gcc glibc

# bash com pipefail daqui em diante: um comando que falha no meio de um pipe falha o RUN.
SHELL ["/bin/bash", "-o", "pipefail", "-c"]
WORKDIR /build

# O compilador de Linux é um só, multilib, com o triplo riscv64-unknown-linux-gnu (a largura do --with-arch
# padrão); as variantes RV32 se escolhem por -march=rv32gc -mabi=ilp32d (ou rv32imac e ilp32), e a glibc
# delas fica em lib32/<abi> do sysroot. O GCC de Linux não aceita --with-multilib-generator (só o de ELF),
# então o conjunto de variantes é o do próprio GCC e da glibc do riscv-gnu-toolchain. O alvo stage2
# constrói o estágio 1 do GCC, a glibc de cada variante e o GCC completo (C e C++, sem Fortran).
# Os programas do host têm os símbolos removidos, que são a maior parte do tamanho da instalação.
RUN /src/configure --prefix="${PREFIX}" --with-arch=rv64gc --with-abi=lp64d --enable-multilib \
 && make -j"$(nproc)" ENABLED_LANGUAGES=c,c++ stamps/build-gcc-linux-stage2 \
 && gcc_version="$(cat /src/gcc/gcc/BASE-VER)" \
 && glibc_version="$(sed -n 's/^#define VERSION "\(.*\)"/\1/p' /src/glibc/version.h)" \
 && headers_version="$(awk '/LINUX_VERSION_MAJOR/{a=$3} /LINUX_VERSION_PATCHLEVEL/{b=$3} END{print a"."b}' /src/linux-headers/include/linux/version.h)" \
 && { test -z "${GCC_VERSION}" || test "${GCC_VERSION}" = "${gcc_version}"; } \
 && { test -z "${GLIBC_VERSION}" || test "${GLIBC_VERSION}" = "${glibc_version}"; } \
 && { test -z "${LINUX_HEADERS_VERSION}" || test "${LINUX_HEADERS_VERSION}" = "${headers_version}"; } \
 && variants="$("${PREFIX}/bin/riscv64-unknown-linux-gnu-gcc" -print-multi-lib | grep -c '@')" \
 && { echo "${RISCV_GNU_TOOLCHAIN_COMMIT}"; echo "gcc ${gcc_version}, glibc ${glibc_version}, linux-headers ${headers_version}, ${variants} variants"; } > "${PREFIX}/.glibc.tag" \
 && find "${PREFIX}/bin" "${PREFIX}/libexec" -type f -perm /111 \
      -exec sh -c 'for f; do [ "$(head -c 4 "$f" | tail -c 3)" = ELF ] && strip --strip-unneeded "$f"; done; true' sh {} + \
 && rm -rf /build /src
WORKDIR /

# Falha o build, antes de publicar qualquer coisa, se o compilador não roda, não lista as quatro variantes,
# ou se um programa C e um C++ (com contêiner e exceção) não compilam e ligam, estático e dinâmico, para
# cada uma. Nada é executado: a execução se valida no Linux em RV32 e RV64 do Roadmap.
COPY docker/base/glibc/smoke.sh docker/base/glibc/hello.c docker/base/glibc/hello.cpp /usr/local/share/glibc-smoke/
RUN PATH="${PREFIX}/bin:${PATH}" bash /usr/local/share/glibc-smoke/smoke.sh /usr/local/share/glibc-smoke \
 && rm -r /usr/local/share/glibc-smoke

FROM scratch
ARG RISCV_GNU_TOOLCHAIN_COMMIT
ARG PREFIX=/opt/riscv-foundation/riscv-linux
ARG GCC_VERSION=
ARG GLIBC_VERSION=
ARG LINUX_HEADERS_VERSION=
LABEL riscv-gnu-toolchain.commit="${RISCV_GNU_TOOLCHAIN_COMMIT}" \
      glibc.gcc="${GCC_VERSION}" \
      glibc.version="${GLIBC_VERSION}" \
      glibc.linux-headers="${LINUX_HEADERS_VERSION}"
COPY --from=build ${PREFIX} ${PREFIX}
