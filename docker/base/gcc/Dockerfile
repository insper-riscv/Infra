# O GCC RISC-V para toda combinação das bases I e E, multiplicação (nenhuma, Zmmul, M), F e D com
# os ABIs que cada uma permite, e sem ou com A, C e B, para RV32 e para RV64 (384 variantes, 192 de cada
# largura, D só com a base I), sozinho:
# binutils, o compilador, a libgcc e o GDB, sem biblioteca C. A base-picolibc é compilada com este compilador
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
# A versão do GDB que o commit traz (o version.in do submódulo gdb), a mesma que o .tag grava; vai no rótulo
# riscv-gnu-toolchain.gdb. Vazia num build local, que então deixa o rótulo vazio.
ARG RISCV_GNU_TOOLCHAIN_GDB_VERSION=

RUN test -n "${RISCV_GNU_TOOLCHAIN_COMMIT}" \
 || { echo "pass --build-arg RISCV_GNU_TOOLCHAIN_COMMIT=<commit>"; exit 1; }

# libncurses-dev é só do GDB (a biblioteca de terminal da linha de comando e da interface de texto).
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      autoconf automake autotools-dev curl python3 \
      libmpc-dev libmpfr-dev libgmp-dev gawk build-essential bison flex texinfo \
      gperf libtool patchutils bc zlib1g-dev libexpat1-dev git ca-certificates \
      libncurses-dev \
 && rm -rf /var/lib/apt/lists/*

RUN git init /src \
 && git -C /src fetch --depth 1 https://github.com/riscv-collab/riscv-gnu-toolchain "${RISCV_GNU_TOOLCHAIN_COMMIT}" \
 && git -C /src checkout FETCH_HEAD \
 && git -C /src submodule update --init --depth 1 binutils gcc gdb

# As rotinas save-restore da libgcc (-msave-restore) salvam de s2 a s11 no ramo de 64 bits até para
# a base E, que não tem esses registradores, então a libgcc de rv64e/lp64e não monta. O patch dá a
# esse ramo o tratamento que o de 32 bits tem (rotinas de 0 a 2, com ra, s0 e s1). Se ele deixar de
# aplicar, o GCC mudou esse arquivo: confira se o defeito foi corrigido e remova o patch.
COPY docker/base/gcc/patches/riscv-rv64e-save-restore.patch /tmp/riscv-rv64e-save-restore.patch
RUN git -C /src/gcc apply --check /tmp/riscv-rv64e-save-restore.patch \
 || { echo "docker/base/gcc/patches/riscv-rv64e-save-restore.patch no longer applies to libgcc/config/riscv/save-restore.S: GCC changed that file, check if it already supports RV64E and remove the patch"; exit 1; } \
 && git -C /src/gcc apply /tmp/riscv-rv64e-save-restore.patch \
 && rm /tmp/riscv-rv64e-save-restore.patch

# binutils e GDB do riscv-gnu-toolchain, depois o compilador configurado aqui (a regra de picolibc dele
# desliga o multilib): front ends C e C++, instalados, e a libgcc construída com ele para cada variante.
# O GDB é construído sem Python e sem Guile, com a libexpat estática (as descrições de alvo em XML),
# e instala também o simulador RISC-V (riscv32-unknown-elf-run), o gdb-add-index e o gstack.
# Os programas do host têm os símbolos removidos, que são a maior parte do tamanho da instalação. As
# variantes são listadas por scripts/gcc-multilib.sh, sendo rv32i/ilp32 a padrão (modelo de código medlow;
# as variantes RV64, lp64*, recebem medany, o modelo de que precisam acima de 2 GiB); o argumento de build
# MULTILIB substitui essa lista, no formato de --with-multilib-generator. O riscv-gnu-toolchain é
# configurado em /build e o compilador em /build/gcc.
COPY scripts/gcc-multilib.sh /usr/local/bin/gcc-multilib.sh
ARG MULTILIB=""
# bash com pipefail daqui em diante: um comando que falha no meio de um pipe falha o RUN.
SHELL ["/bin/bash", "-o", "pipefail", "-c"]
WORKDIR /build
RUN multilib="${MULTILIB:-$(bash /usr/local/bin/gcc-multilib.sh)}" \
 && prefix=/opt/riscv-foundation/riscv32-elf \
 && /src/configure --prefix="$prefix" --with-arch=rv32i --with-abi=ilp32 --enable-picolibc \
 && make -j"$(nproc)" stamps/build-binutils-picolibc \
 && make -j"$(nproc)" stamps/build-gdb-picolibc \
      GDB_TARGET_FLAGS_EXTRA="--with-python=no --with-guile=no --with-libexpat-type=static" \
 && mkdir /build/gcc \
 && env -C /build/gcc /src/gcc/configure --target=riscv32-unknown-elf --prefix="$prefix" \
      --disable-shared --disable-threads --with-system-zlib --enable-tls --with-newlib --with-picolibc \
      --with-sysroot="$prefix/riscv32-unknown-elf" \
      --disable-libmudflap --disable-libssp --disable-libquadmath --disable-libgomp --disable-nls \
      --disable-tm-clone-registry --src=/src/gcc \
      --with-multilib-generator="${multilib}" \
      --with-arch=rv32i --with-abi=ilp32 --with-isa-spec=20191213 --enable-languages=c,c++ \
      --with-specs='%{mabi=lp64*:%{!mcmodel=*:-mcmodel=medany}}' \
      CFLAGS_FOR_TARGET="-Os" CXXFLAGS_FOR_TARGET="-Os" \
 && make -C /build/gcc -j"$(nproc)" all-gcc \
 && make -C /build/gcc install-gcc \
 && make -C /build/gcc -j"$(nproc)" all-target-libgcc \
 && make -C /build/gcc install-target-libgcc \
 && { echo "${RISCV_GNU_TOOLCHAIN_COMMIT}"; echo "${RISCV_GNU_TOOLCHAIN_GCC_VERSION:-$(cat /src/gcc/gcc/BASE-VER)} $(case "${RISCV_GNU_TOOLCHAIN_RELEASE}" in [0-9][0-9][0-9][0-9].[0-9][0-9].[0-9][0-9]) echo "${RISCV_GNU_TOOLCHAIN_RELEASE}" | tr . - ;; *) git -C /src log -1 --format=%cs ;; esac) ($(echo "${RISCV_GNU_TOOLCHAIN_COMMIT}" | cut -c1-7)), gdb $(cat /src/gdb/gdb/version.in), $(echo "${multilib}" | tr ';' '\n' | wc -l) variants"; } > "$prefix/.tag" \
 && find "$prefix/bin" "$prefix/libexec" "$prefix/riscv32-unknown-elf/bin" -type f -perm /111 \
      -exec sh -c 'for f; do [ "$(head -c 4 "$f" | tail -c 3)" = ELF ] && strip --strip-unneeded "$f"; done; true' sh {} + \
 && rm -rf /build /src
WORKDIR /

# Falha o build, antes de publicar qualquer coisa, se o compilador não roda, não assume rv32i
# com ilp32 como padrão (a raiz do diretório de bibliotecas), ou não tem a libgcc de alguma variante;
# ou se o GDB não roda, não tem o alvo riscv32-unknown-elf com a arquitetura riscv:rv32, não lê um ELF
# rv32im desse compilador, ou não é a versão do .tag e do argumento RISCV_GNU_TOOLCHAIN_GDB_VERSION.
RUN export PATH="/opt/riscv-foundation/riscv32-elf/bin:${PATH}" \
 && riscv32-unknown-elf-gcc --version \
 && riscv32-unknown-elf-gcc -print-multi-lib \
 && test "$(riscv32-unknown-elf-gcc -print-multi-directory)" = "." \
 && test "$(riscv32-unknown-elf-gcc -print-multi-lib | head -n 1)" = ".;" \
 && test "$(riscv32-unknown-elf-gcc -print-multi-lib | wc -l)" = "$(tail -n 1 /opt/riscv-foundation/riscv32-elf/.tag | sed 's/.*, \([0-9][0-9]*\) variants$/\1/')" \
 && riscv32-unknown-elf-gcc -print-multi-lib | while read -r line; do \
      read -ra v <<< "$(printf '%s' "${line#*;}" | sed 's/@/ -/g')"; \
      test -s "$(riscv32-unknown-elf-gcc "${v[@]}" -print-libgcc-file-name)" || exit 1; \
    done \
 && riscv32-unknown-elf-gdb --version \
 && riscv32-unknown-elf-gdb -batch -ex "show configuration" | grep -F -- "--target=riscv32-unknown-elf" > /dev/null \
 && riscv32-unknown-elf-gdb -batch -ex "set architecture riscv:rv32" | grep -F "\"riscv:rv32\"" > /dev/null \
 && gdb_version="$(riscv32-unknown-elf-gdb --version | sed -n '1s/^GNU gdb ([^)]*) //p')" \
 && tail -n 1 /opt/riscv-foundation/riscv32-elf/.tag | grep -F ", gdb ${gdb_version}, " > /dev/null \
 && { test -z "${RISCV_GNU_TOOLCHAIN_GDB_VERSION}" || test "${RISCV_GNU_TOOLCHAIN_GDB_VERSION}" = "${gdb_version}"; } \
 && printf 'void _start(void) { for (;;) ; }\n' > /tmp/t.c \
 && riscv32-unknown-elf-gcc -march=rv32im -mabi=ilp32 -nostdlib -g -o /tmp/t.elf /tmp/t.c \
 && riscv32-unknown-elf-gdb -batch -ex "info files" /tmp/t.elf | grep -F "file type elf32-littleriscv" > /dev/null \
 && rm /tmp/t.c /tmp/t.elf


FROM scratch
ARG RISCV_GNU_TOOLCHAIN_COMMIT
ARG RISCV_GNU_TOOLCHAIN_GDB_VERSION=
LABEL riscv-gnu-toolchain.commit="${RISCV_GNU_TOOLCHAIN_COMMIT}"
LABEL riscv-gnu-toolchain.gdb="${RISCV_GNU_TOOLCHAIN_GDB_VERSION}"
COPY --from=build /opt/riscv-foundation/riscv32-elf /opt/riscv-foundation/riscv32-elf
