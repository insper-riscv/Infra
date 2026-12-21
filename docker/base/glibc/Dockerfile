# O GCC de Linux do riscv-gnu-toolchain (`make linux`) com a glibc, os cabeçalhos do kernel Linux (o último
# release, não os do toolchain) e a libstdc++ ligada a ela, para as quatro variantes de biblioteca do conjunto
# padrão dele (rv32imac/ilp32, rv32gc/ilp32d, rv64imac/lp64 e rv64gc/lp64d), sozinho, num prefixo à parte do
# GCC bare-metal: não toca a base-gcc nem a base-picolibc. Veja docs/pt-br/docker/base-glibc.md.
#
#   docker build -f docker/base/glibc/Dockerfile -t base-glibc \
#     --build-arg RISCV_GNU_TOOLCHAIN_COMMIT=<o rótulo riscv-gnu-toolchain.commit da base-gcc> \
#     --build-arg KERNEL_TAG=<a tag vX.Y mais alta do kernel> .
#
# Diferente da picolibc, o resultado inclui o compilador (binários do host), então a imagem é construída
# uma vez para cada arquitetura (linux/amd64 e linux/arm64), cada uma no runner nativo dela.

ARG BASE_IMAGE=ubuntu:26.04

FROM ${BASE_IMAGE} AS build
ARG RISCV_GNU_TOOLCHAIN_COMMIT
# A tag de release do kernel (vX.Y, sem -rc nem ponto estável) de que saem os cabeçalhos. O workflow passa a
# mais alta; o commit dela, quando dado, é conferido contra o do tarball.
ARG KERNEL_TAG
ARG KERNEL_COMMIT=
# A impressão da chave do kernel.org que assina o sha256sums.asc.
ARG KERNEL_KEY=B8868C80BA62A1FFFAF5FDA9632D3A06589DA6B1
# O prefixo da imagem, separado do GCC bare-metal (/opt/riscv-foundation/riscv32-elf). O sysroot grava este
# caminho, então ele não pode mudar entre o build e o uso.
ARG PREFIX=/opt/riscv-foundation/riscv-linux
# As versões que o commit e a tag trazem (o workflow as lê); quando dadas, o build falha se a que ele
# constrói é outra. Vazias num build local.
ARG GCC_VERSION=
ARG GLIBC_VERSION=
ARG LINUX_HEADERS_VERSION=

# bash com pipefail: um comando que falha no meio de um pipe falha o RUN.
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

RUN test -n "${RISCV_GNU_TOOLCHAIN_COMMIT}" \
 || { echo "pass --build-arg RISCV_GNU_TOOLCHAIN_COMMIT=<commit>"; exit 1; }
RUN printf '%s' "${KERNEL_TAG}" | grep -Eq '^v[0-9]+\.[0-9]+$' \
 || { echo "pass --build-arg KERNEL_TAG=<a release tag vX.Y of the Linux kernel>"; exit 1; }

# rsync e xz-utils são do make headers_install e do tarball do kernel.
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      autoconf automake autotools-dev curl python3 \
      libmpc-dev libmpfr-dev libgmp-dev gawk build-essential bison flex texinfo \
      gperf libtool patchutils bc zlib1g-dev libexpat1-dev git ca-certificates rsync xz-utils gpg gpg-agent dirmngr \
 && rm -rf /var/lib/apt/lists/*

# Os cabeçalhos do kernel da tag KERNEL_TAG, instalados para RISC-V em /kernel-headers/include. O tarball
# vem do cdn.kernel.org e é conferido pelo sha256 do sha256sums.asc do mesmo diretório, cuja assinatura PGP
# tem de ser da chave KERNEL_KEY, e pelo commit que o git archive grava nele (o da tag). O configure do riscv-gnu-toolchain os usa no lugar dos linux-headers dele.
WORKDIR /tmp
RUN version="${KERNEL_TAG#v}" \
 && base="https://cdn.kernel.org/pub/linux/kernel/v${version%%.*}.x" \
 && curl -fsSLO "${base}/linux-${version}.tar.xz" \
 && curl -fsSLO "${base}/sha256sums.asc" \
 && GNUPGHOME="$(mktemp -d)" && export GNUPGHOME \
 && gpg --batch --auto-key-locate clear,wkd --locate-keys autosigner@kernel.org \
 && gpg --batch --status-file gpg.status --output sha256sums --decrypt sha256sums.asc \
 && grep -q "^\[GNUPG:\] VALIDSIG ${KERNEL_KEY} " gpg.status \
 && grep " linux-${version}.tar.xz\$" sha256sums | sha256sum -c - \
 && rm -rf "$GNUPGHOME" gpg.status sha256sums sha256sums.asc \
 && commit="$(git get-tar-commit-id < <(xz -dc "linux-${version}.tar.xz"))" \
 && { test -z "${KERNEL_COMMIT}" || test "${KERNEL_COMMIT}" = "${commit}"; } \
 && tar -xJf "linux-${version}.tar.xz" \
 && make -C "linux-${version}" headers_install ARCH=riscv INSTALL_HDR_PATH=/kernel-headers \
 && echo "${commit}" > /kernel-headers/commit \
 && rm -rf "linux-${version}" "linux-${version}.tar.xz"

# Só os submódulos que o alvo linux usa: binutils, gcc e glibc.
RUN git init /src \
 && git -C /src fetch --depth 1 https://github.com/riscv-collab/riscv-gnu-toolchain "${RISCV_GNU_TOOLCHAIN_COMMIT}" \
 && git -C /src checkout FETCH_HEAD \
 && git -C /src submodule update --init --depth 1 binutils gcc glibc
WORKDIR /build

# O compilador de Linux é um só, multilib, com o triplo riscv64-unknown-linux-gnu (a largura do --with-arch
# padrão); as variantes RV32 se escolhem por -march=rv32gc -mabi=ilp32d (ou rv32imac e ilp32), e a glibc
# delas fica em lib32/<abi> do sysroot. O GCC de Linux não aceita --with-multilib-generator (só o de ELF),
# então o conjunto de variantes é o do próprio GCC e da glibc do riscv-gnu-toolchain. O alvo stage2
# constrói o estágio 1 do GCC, a glibc de cada variante e o GCC completo (C e C++, sem Fortran), todos com
# os cabeçalhos do kernel de --with-linux-headers-src.
# Os programas do host têm os símbolos removidos, que são a maior parte do tamanho da instalação.
RUN /src/configure --prefix="${PREFIX}" --with-arch=rv64gc --with-abi=lp64d --enable-multilib \
      --with-linux-headers-src=/kernel-headers/include \
 && make -j"$(nproc)" ENABLED_LANGUAGES=c,c++ stamps/build-gcc-linux-stage2 \
 && gcc_version="$(cat /src/gcc/gcc/BASE-VER)" \
 && glibc_version="$(sed -n 's/^#define VERSION "\(.*\)"/\1/p' /src/glibc/version.h)" \
 && headers_version="$(awk '/LINUX_VERSION_MAJOR/{a=$3} /LINUX_VERSION_PATCHLEVEL/{b=$3} END{print a"."b}' "${PREFIX}/sysroot/usr/include/linux/version.h")" \
 && test "v${headers_version}" = "${KERNEL_TAG}" \
 && { test -z "${GCC_VERSION}" || test "${GCC_VERSION}" = "${gcc_version}"; } \
 && { test -z "${GLIBC_VERSION}" || test "${GLIBC_VERSION}" = "${glibc_version}"; } \
 && { test -z "${LINUX_HEADERS_VERSION}" || test "${LINUX_HEADERS_VERSION}" = "${headers_version}"; } \
 && variants="$("${PREFIX}/bin/riscv64-unknown-linux-gnu-gcc" -print-multi-lib | grep -c '@')" \
 && { echo "${RISCV_GNU_TOOLCHAIN_COMMIT}"; cat /kernel-headers/commit; echo "gcc ${gcc_version}, glibc ${glibc_version}, linux-headers ${headers_version}, ${variants} variants"; } > "${PREFIX}/.glibc.tag" \
 && find "${PREFIX}/bin" "${PREFIX}/libexec" -type f -perm /111 \
      -exec bash -c 'for f; do [ "$(head -c 4 "$f" | tail -c 3)" = ELF ] && strip --strip-unneeded "$f"; done; true' bash {} + \
 && rm -rf /build /src /kernel-headers
WORKDIR /

# Falha o build, antes de publicar qualquer coisa, se o compilador não roda, não lista as quatro variantes,
# ou se um programa C e um C++ (com contêiner e exceção) não compilam e ligam, estático e dinâmico, para
# cada uma. Nada é executado: a execução se valida no Linux em RV32 e RV64 do Roadmap.
COPY docker/base/glibc/smoke.sh docker/base/glibc/smoke-lib.sh docker/base/glibc/programs.sh /usr/local/share/glibc-smoke/
RUN KERNEL_VERSION="${KERNEL_TAG#v}" PATH="${PREFIX}/bin:${PATH}" bash /usr/local/share/glibc-smoke/smoke.sh \
 && rm -r /usr/local/share/glibc-smoke

FROM scratch
ARG RISCV_GNU_TOOLCHAIN_COMMIT
ARG KERNEL_TAG
ARG KERNEL_COMMIT=
ARG PREFIX=/opt/riscv-foundation/riscv-linux
ARG GCC_VERSION=
ARG GLIBC_VERSION=
ARG LINUX_HEADERS_VERSION=
LABEL riscv-gnu-toolchain.commit="${RISCV_GNU_TOOLCHAIN_COMMIT}" \
      kernel.tag="${KERNEL_TAG}" \
      kernel.commit="${KERNEL_COMMIT}" \
      glibc.gcc="${GCC_VERSION}" \
      glibc.version="${GLIBC_VERSION}" \
      glibc.linux-headers="${LINUX_HEADERS_VERSION}"
COPY --from=build ${PREFIX} ${PREFIX}
