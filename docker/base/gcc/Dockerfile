# O GCC RISC-V para toda combinação das bases I e E, multiplicação (nenhuma, Zmmul, M), F e D com
# os ABIs que cada uma permite, e sem ou com A, C e B, para RV32 e para RV64 (384 variantes, 192 de cada
# largura, D só com a base I), sozinho:
# binutils, o compilador e a libgcc, sem biblioteca C. A base-picolibc é compilada com este compilador
# e acrescentada ao mesmo prefixo. Veja docs/pt-br/docker/base-gcc.md.
#
#   docker build -f docker/base/gcc/Dockerfile -t base-gcc \
#     --build-arg RISCV_GNU_TOOLCHAIN_COMMIT="$(git ls-remote https://github.com/riscv-collab/riscv-gnu-toolchain HEAD | cut -f1)" .

ARG BASE_IMAGE=ubuntu:26.04

FROM ${BASE_IMAGE} AS build
ARG RISCV_GNU_TOOLCHAIN_COMMIT
# A release a que o commit pertence (uma release com nome de data, 2026.10.29, dá a data da linha 2 do .tag).
ARG RISCV_GNU_TOOLCHAIN_RELEASE=
# A versão do GCC que o commit traz (com -dev quando o gcc dele não é uma release): a primeira palavra da linha 2 do .tag.
# Vazia num build local, que então lê o BASE-VER do gcc que constrói.
ARG RISCV_GNU_TOOLCHAIN_GCC_VERSION=

RUN test -n "${RISCV_GNU_TOOLCHAIN_COMMIT}" \
 || { echo "pass --build-arg RISCV_GNU_TOOLCHAIN_COMMIT=<commit>"; exit 1; }

RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      autoconf automake autotools-dev curl python3 \
      libmpc-dev libmpfr-dev libgmp-dev gawk build-essential bison flex texinfo \
      gperf libtool patchutils bc zlib1g-dev libexpat1-dev git ca-certificates \
 && rm -rf /var/lib/apt/lists/*

RUN git init /src \
 && git -C /src fetch --depth 1 https://github.com/riscv-collab/riscv-gnu-toolchain "${RISCV_GNU_TOOLCHAIN_COMMIT}" \
 && git -C /src checkout FETCH_HEAD \
 && git -C /src submodule update --init --depth 1 binutils gcc

# As rotinas save-restore da libgcc (-msave-restore) salvam de s2 a s11 no ramo de 64 bits até para
# a base E, que não tem esses registradores, então a libgcc de rv64e/lp64e não monta. O patch dá a
# esse ramo o tratamento que o de 32 bits tem (rotinas de 0 a 2, com ra, s0 e s1). Se ele deixar de
# aplicar, o GCC mudou esse arquivo: confira se o defeito foi corrigido e remova o patch.
COPY docker/base/gcc/patches/riscv-rv64e-save-restore.patch /tmp/riscv-rv64e-save-restore.patch
RUN git -C /src/gcc apply --check /tmp/riscv-rv64e-save-restore.patch \
 || { echo "docker/base/gcc/patches/riscv-rv64e-save-restore.patch no longer applies to libgcc/config/riscv/save-restore.S: GCC changed that file, check if it already supports RV64E and remove the patch"; exit 1; } \
 && git -C /src/gcc apply /tmp/riscv-rv64e-save-restore.patch \
 && rm /tmp/riscv-rv64e-save-restore.patch

# binutils do riscv-gnu-toolchain, depois o compilador configurado aqui (a regra de picolibc dele
# desliga o multilib): front ends C e C++, instalados, e a libgcc construída com ele para cada variante.
# Os programas do host têm os símbolos removidos, que são a maior parte do tamanho da instalação. As
# variantes são listadas por scripts/gcc-multilib.sh, sendo rv32i/ilp32 a padrão (modelo de código medlow;
# as variantes RV64, lp64*, recebem medany, o modelo de que precisam acima de 2 GiB); o argumento de build
# MULTILIB substitui essa lista, no formato de --with-multilib-generator.
COPY scripts/gcc-multilib.sh /usr/local/bin/gcc-multilib.sh
ARG MULTILIB=""
RUN multilib="${MULTILIB:-$(bash /usr/local/bin/gcc-multilib.sh)}" \
 && prefix=/opt/riscv-foundation/riscv32-elf \
 && mkdir /build \
 && cd /build \
 && /src/configure --prefix=$prefix --with-arch=rv32i --with-abi=ilp32 --enable-picolibc \
 && make -j"$(nproc)" stamps/build-binutils-picolibc \
 && mkdir gcc \
 && cd gcc \
 && /src/gcc/configure --target=riscv32-unknown-elf --prefix=$prefix \
      --disable-shared --disable-threads --with-system-zlib --enable-tls --with-newlib --with-picolibc \
      --with-sysroot=$prefix/riscv32-unknown-elf \
      --disable-libmudflap --disable-libssp --disable-libquadmath --disable-libgomp --disable-nls \
      --disable-tm-clone-registry --src=/src/gcc \
      --with-multilib-generator="${multilib}" \
      --with-arch=rv32i --with-abi=ilp32 --with-isa-spec=20191213 --enable-languages=c,c++ \
      --with-specs='%{mabi=lp64*:%{!mcmodel=*:-mcmodel=medany}}' \
      CFLAGS_FOR_TARGET="-Os" CXXFLAGS_FOR_TARGET="-Os" \
 && make -j"$(nproc)" all-gcc \
 && make install-gcc \
 && make -j"$(nproc)" all-target-libgcc \
 && make install-target-libgcc \
 && { echo "${RISCV_GNU_TOOLCHAIN_COMMIT}"; echo "${RISCV_GNU_TOOLCHAIN_GCC_VERSION:-$(cat /src/gcc/gcc/BASE-VER)} $(case "${RISCV_GNU_TOOLCHAIN_RELEASE}" in [0-9][0-9][0-9][0-9].[0-9][0-9].[0-9][0-9]) echo "${RISCV_GNU_TOOLCHAIN_RELEASE}" | tr . - ;; *) git -C /src log -1 --format=%cs ;; esac) ($(echo "${RISCV_GNU_TOOLCHAIN_COMMIT}" | cut -c1-7)), $(echo "${multilib}" | tr ';' '\n' | wc -l) variants"; } > $prefix/.tag \
 && find $prefix/bin $prefix/libexec $prefix/riscv32-unknown-elf/bin -type f -perm /111 \
      -exec sh -c 'for f; do [ "$(head -c 4 "$f" | tail -c 3)" = ELF ] && strip --strip-unneeded "$f"; done; true' sh {} + \
 && rm -rf /build /src

# Falha o build, antes de publicar qualquer coisa, se o compilador não roda, não assume rv32i
# com ilp32 como padrão (a raiz do diretório de bibliotecas), ou não tem a libgcc de alguma variante.
RUN export PATH="/opt/riscv-foundation/riscv32-elf/bin:${PATH}" \
 && riscv32-unknown-elf-gcc --version \
 && riscv32-unknown-elf-gcc -print-multi-lib \
 && test "$(riscv32-unknown-elf-gcc -print-multi-directory)" = "." \
 && test "$(riscv32-unknown-elf-gcc -print-multi-lib | head -n 1)" = ".;" \
 && test "$(riscv32-unknown-elf-gcc -print-multi-lib | wc -l)" = "$(tail -n 1 /opt/riscv-foundation/riscv32-elf/.tag | sed 's/.*, \([0-9][0-9]*\) variants$/\1/')" \
 && riscv32-unknown-elf-gcc -print-multi-lib | while read -r line; do \
      v="$(printf '%s' "${line#*;}" | sed 's/@/ -/g')"; \
      test -s "$(riscv32-unknown-elf-gcc $v -print-libgcc-file-name)" || exit 1; \
    done


FROM scratch
ARG RISCV_GNU_TOOLCHAIN_COMMIT
LABEL riscv-gnu-toolchain.commit="${RISCV_GNU_TOOLCHAIN_COMMIT}"
COPY --from=build /opt/riscv-foundation/riscv32-elf /opt/riscv-foundation/riscv32-elf
