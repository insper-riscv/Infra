# picolibc e as bibliotecas C++ (libsupc++ e libstdc++) para o GCC RISC-V de
# docker/base/gcc/Dockerfile, para as variantes de biblioteca de uma largura (WIDTH 32 ou 64), sozinhas. A
# imagem publicada contém só os arquivos que a picolibc e a libstdc++ instalam no sysroot desse GCC; a ci-elf
# copia as imagens das duas larguras sobre o prefixo do GCC. Elas são compiladas com o GCC da base-gcc,
# então a imagem leva o commit desse GCC. Veja docs/pt-br/docker/base-picolibc.md.
#
# LIBS_SET escolhe quais variantes são pré-compiladas (default, act4, full, small, tiny ou none, em scripts/libs-set.sh); as demais
# saem sob demanda de scripts/libs-build.sh, a partir da árvore reduzida do GCC e do fonte da picolibc que a
# imagem de 32 bits leva em /opt/riscv-foundation/riscv32-elf/libs-src.
#
#   docker build -f docker/base/picolibc/Dockerfile -t base-picolibc \
#     --build-arg GCC_IMAGE=base-gcc --build-arg WIDTH=32 --build-arg LIBS_SET=default \
#     --build-arg PICOLIBC_COMMIT="$(git ls-remote https://github.com/picolibc/picolibc 'refs/tags/1.8.12^{}' | cut -f1)" \
#     --build-arg GCC_COMMIT=<the riscv-gnu-toolchain.commit label of base-gcc> .
#
# WIDTH=64 constrói a base-picolibc-rv64 a partir da mesma receita.
#
# O resultado é idêntico em toda plataforma (veja scripts/cxx-libs.sh, que torna os arquivos .a
# determinísticos), então um build serve linux/amd64 e linux/arm64: acrescente --platform linux/amd64,linux/arm64.

ARG BASE_IMAGE=ubuntu:26.04
ARG GCC_IMAGE=ghcr.io/insper-riscv/base-gcc:latest

# Os dois estágios rodam na arquitetura do construtor (BUILDPLATFORM), nunca sob emulação: a picolibc
# e a libstdc++ são bibliotecas do alvo RISC-V, então o conteúdo delas não depende da arquitetura do
# host. O estágio final só copia os arquivos, e o buildx o monta para linux/amd64 e
# linux/arm64 sem executar nada.
FROM --platform=$BUILDPLATFORM ${GCC_IMAGE} AS gcc

FROM --platform=$BUILDPLATFORM ${BASE_IMAGE} AS build
ARG PICOLIBC_COMMIT
# O commit do riscv-gnu-toolchain do GCC: o fonte gcc dele constrói as bibliotecas C++.
ARG GCC_COMMIT
# 32 ou 64: quais variantes do GCC esta imagem constrói (rv32 e a raiz do diretório de bibliotecas,
# ou rv64).
ARG WIDTH=32
# O conjunto pré-compilado (scripts/libs-set.sh): act4 (as variantes dos perfis do ACT4, só de RV32, em
# scripts/libs-set-act4.txt), full (toda variante da largura), small (sem A e sem B) ou tiny (small, só a base I
# e só o ABI natural de cada float) ou none (nenhuma biblioteca; ficam os headers, os .specs e os .ld). O
# padrão é o default, só a raiz (rv32i/ilp32).
ARG LIBS_SET=default
# Quantas variantes da libstdc++ são construídas antes de a árvore de construção ser apagada (cerca de 0,65 GB cada).
ARG CXX_BATCH=12
# Quantos lotes são construídos ao mesmo tempo: um número, ou auto para um a cada 7 núcleos do
# construtor (4 núcleos constroem um por vez; 28 núcleos constroem quatro, cada um com make -j7).
ARG CXX_JOBS=auto

# bash com pipefail: um comando que falha no meio de um pipe falha o RUN.
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

RUN test -n "${PICOLIBC_COMMIT}" \
 || { echo "pass --build-arg PICOLIBC_COMMIT=<commit>"; exit 1; }
RUN test -n "${GCC_COMMIT}" \
 || { echo "pass --build-arg GCC_COMMIT=<commit>"; exit 1; }
RUN case "${WIDTH}" in 32|64) ;; *) echo "WIDTH must be 32 or 64"; exit 1 ;; esac
RUN case "${LIBS_SET}" in default|full|small|tiny|act4|none) ;; *) echo "LIBS_SET must be default, full, small, tiny, act4 or none"; exit 1 ;; esac

# meson e ninja constroem a picolibc, com um compilador C do host que o meson procura até num build cruzado;
# libmpc3 e libmpfr6 são o que o cc1 do GCC RISC-V liga; o resto é o que a configuração
# das bibliotecas do alvo no fonte do GCC pede ao host.
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      ca-certificates git python3 meson ninja-build build-essential libmpc-dev libmpfr-dev libgmp-dev \
      zlib1g-dev gawk bison flex texinfo \
 && rm -rf /var/lib/apt/lists/*

COPY --from=gcc /opt/riscv-foundation/riscv32-elf /opt/riscv-foundation/riscv32-elf

RUN git init /src \
 && git -C /src fetch --depth 1 https://github.com/picolibc/picolibc "${PICOLIBC_COMMIT}" \
 && git -C /src checkout FETCH_HEAD

# A picolibc testa o macro da base RV32E (__riscv_32e) onde também precisa testar o da RV64E
# (__riscv_64e): o crt0 do build semihost salva 32 registradores, e rv64e não monta. O
# patch acrescenta o macro da RV64E a esses testes. Se ele deixar de aplicar, a picolibc mudou essas linhas:
# confira se ela já trata a RV64E e remova o patch.
COPY docker/base/picolibc/patches/riscv-rv64e-macros.patch /tmp/riscv-rv64e-macros.patch
RUN git -C /src apply --check /tmp/riscv-rv64e-macros.patch \
 || { echo "docker/base/picolibc/patches/riscv-rv64e-macros.patch no longer applies to picolibc: check if it already handles RV64E and remove the patch"; exit 1; } \
 && git -C /src apply /tmp/riscv-rv64e-macros.patch \
 && rm /tmp/riscv-rv64e-macros.patch

# O arquivo cross e as opções da regra de picolibc do riscv-gnu-toolchain: o modelo de código do GCC
# (medlow), o -msave-restore e o -fno-common da própria picolibc, tamanho mínimo, e uma instalação no sysroot
# de riscv32-unknown-elf. DESTDIR mantém o resultado separado dos arquivos do GCC. A picolibc não tem
# opção que selecione uma largura, então multilib-list nomeia as variantes do GCC que pertencem a ela e ao
# conjunto LIBS_SET (scripts/libs-set.sh): a raiz e rv32 para a largura 32, rv64 para a largura 64. Os
# cabeçalhos são instalados uma vez, pela primeira variante que ela constrói.
COPY scripts/libs-set.sh scripts/libs-set-act4.txt /usr/local/bin/
RUN set -e; \
    prefix=/opt/riscv-foundation/riscv32-elf; tuple=riscv32-unknown-elf; tool=$prefix/bin/$tuple; \
    list="$(bash /usr/local/bin/libs-set.sh "${WIDTH}" "$(if [ "${LIBS_SET}" = none ]; then echo headers; else echo "${LIBS_SET}"; fi)" | cut -d';' -f1 | paste -sd,)"; \
    mkdir -p /out$prefix; echo "${PICOLIBC_COMMIT}" > /out$prefix/.picolibc.tag; \
    if [ -n "$list" ]; then \
    mkdir /build; \
    { \
      echo "[binaries]"; \
      echo "c = ['$tool-gcc', '-nostdlib']"; \
      echo "cpp = ['$tool-g++', '-nostdlib']"; \
      echo "ar = '$tool-ar'"; \
      echo "as = '$tool-as'"; \
      echo "nm = '$tool-nm'"; \
      echo "strip = '$tool-strip'"; \
      echo "[host_machine]"; \
      echo "system = 'unknown'"; \
      echo "cpu_family = 'riscv${WIDTH}'"; \
      echo "cpu = 'riscv${WIDTH}'"; \
      echo "endian = 'little'"; \
      echo "[properties]"; \
      echo "c_args = ['-msave-restore', '-fno-common', '-mcmodel=medlow']"; \
      echo "cpp_args = ['-msave-restore', '-fno-common', '-mcmodel=medlow']"; \
      echo "skip_sanity_check = true"; \
    } > /build/cross.txt; \
    meson setup /build/out /src \
      --cross-file /build/cross.txt \
      --buildtype=minsize \
      --prefix=$prefix/$tuple \
      -Dincludedir=include \
      -Dlibdir=lib \
      -Dsysroot-install=true \
      -Dsystem-libc=true \
      -Dtests=false \
      "-Dmultilib-list=$list"; \
    DESTDIR=/out ninja -C /build/out install; \
    fi

# Falha o build, antes de publicar qualquer coisa, se o GCC não consegue usar o que foi construído: para cada
# variante da largura, um programa compila contra ela com picolibc.specs e existe o libc.a. O resultado
# é copiado para o prefixo do GCC, onde as bibliotecas C++ são construídas contra ele. O diretório
# do teste é apagado no fim.
WORKDIR /tmp/picolibc-check
RUN set -e; \
    cp -R /out/opt/riscv-foundation/riscv32-elf/. /opt/riscv-foundation/riscv32-elf/; \
    export PATH="/opt/riscv-foundation/riscv32-elf/bin:${PATH}"; \
    printf '%s\n' '#include <picolibc.h>' '#include <stdio.h>' \
      'int main(void) { printf("%s\n", __PICOLIBC_VERSION__); return 0; }' > t.c; \
    bash /usr/local/bin/libs-set.sh "${WIDTH}" "$(if [ "${LIBS_SET}" = none ]; then echo headers; else echo "${LIBS_SET}"; fi)" | while read -r line; do \
      read -ra v <<< "$(printf '%s' "${line#*;}" | sed 's/@/ -/g')"; \
      riscv32-unknown-elf-gcc "${v[@]}" --specs=picolibc.specs -T/dev/null -c t.c -o t.o; \
      test -s "$(riscv32-unknown-elf-gcc "${v[@]}" --specs=picolibc.specs -print-file-name=libc.a)" || exit 1; \
    done; \
    { grep -h "__PICOLIBC_VERSION__" /opt/riscv-foundation/riscv32-elf/riscv32-unknown-elf/include/picolibc.h | head -n 1; } 2>/dev/null || true; \
    rm -rf /tmp/picolibc-check
WORKDIR /

# As bibliotecas C++: o fonte gcc do commit do GCC (um clone raso só desse submódulo),
# que tem de ser a versão do compilador instalado, depois libsupc++ e libstdc++ para cada variante
# da largura, em lotes (scripts/cxx-libs.sh). Os cabeçalhos vão para o sysroot, e uma variante
# sem a biblioteca não compila C++.
#
# A imagem de 32 bits leva também o que scripts/libs-build.sh precisa para gerar as outras variantes sob
# demanda: a árvore reduzida desse fonte do GCC (scripts/gcc-min-tree.sh, que confere a versão) e o fonte da
# picolibc, já com o patch, sem o .git. O --check configura a libstdc++ contra a árvore reduzida e falha, antes
# de publicar, se o GCC passou a pedir um arquivo que ela não tem.
COPY scripts/cxx-libs.sh scripts/cxx-libs-wrappers.sh scripts/cxx-libs-batch.sh scripts/libs-debug-flags.sh scripts/libs-set.sh scripts/libs-set-act4.txt \
     scripts/gcc-min-tree.sh scripts/libs-build.sh scripts/libs-build-picolibc.sh scripts/libs-build-cxx.sh \
     scripts/libs-build-stamp.sh scripts/libs-build-libgcc.sh scripts/libs-build-threads.sh scripts/gcc-support.sh \
     /usr/local/bin/
# O patch da libgcc da base-gcc, que o fonte clonado aqui também precisa: a libgcc sob demanda sai dele.
COPY docker/base/gcc/patches/riscv-rv64e-save-restore.patch /tmp/riscv-rv64e-save-restore.patch
RUN set -e; \
    prefix=/opt/riscv-foundation/riscv32-elf; \
    if [ "$(bash /usr/local/bin/libs-set.sh "${WIDTH}" "$(if [ "${LIBS_SET}" = none ]; then echo headers; else echo "${LIBS_SET}"; fi)" | wc -l)" -gt 0 ]; then \
    git init /gcc-src; \
    git -C /gcc-src fetch --depth 1 https://github.com/riscv-collab/riscv-gnu-toolchain "${GCC_COMMIT}"; \
    git -C /gcc-src checkout FETCH_HEAD; \
    git -C /gcc-src submodule update --init --depth 1 gcc; \
    export PATH="$prefix/bin:${PATH}"; \
    test "$(cat /gcc-src/gcc/gcc/BASE-VER)" = "$(riscv32-unknown-elf-gcc -dumpfullversion)"; \
    LIBS_SET="$(if [ "${LIBS_SET}" = none ]; then echo headers; else echo "${LIBS_SET}"; fi)" bash /usr/local/bin/cxx-libs.sh "${WIDTH}" /gcc-src/gcc "$prefix" /out "${CXX_BATCH}" "${CXX_JOBS}"; \
    if [ "${WIDTH}" = 32 ]; then \
      mkdir -p /out$prefix/libs-src/picolibc; \
      git -C /gcc-src/gcc apply /tmp/riscv-rv64e-save-restore.patch; \
      bash /usr/local/bin/gcc-min-tree.sh /gcc-src/gcc /out$prefix/libs-src/gcc "$(riscv32-unknown-elf-gcc -dumpfullversion)"; \
      bash /usr/local/bin/gcc-support.sh /gcc-src/gcc /out$prefix/libs-src/gcc-support > /tmp/gcc-support.log 2>&1 || { tail -n 40 /tmp/gcc-support.log; exit 1; }; \
      tar -C /src --exclude=.git -cf - . | tar -C /out$prefix/libs-src/picolibc -xf -; \
      LIBS_SRC=/out$prefix/libs-src bash /usr/local/bin/libs-build.sh --check; \
    fi; \
    rm -rf /gcc-src; \
    fi

# Falha o build se uma variante da largura não tem libstdc++, libsupc++ ou um conjunto de cabeçalhos C++, ou se um
# programa C++ com um contêiner, uma exceção e um construtor global não compila para ela; depois
# escreve a tag, com a versão da picolibc e o número de variantes. O diretório do teste é apagado no fim.
WORKDIR /tmp/cxx-check
RUN set -e; \
    cp -R /out/opt/riscv-foundation/riscv32-elf/. /opt/riscv-foundation/riscv32-elf/; \
    export PATH="/opt/riscv-foundation/riscv32-elf/bin:${PATH}"; \
    if [ "${WIDTH}" = 32 ]; then tag=.picolibc.tag; setfile=.libs-set; else tag=.picolibc-rv64.tag; setfile=.libs-set-rv64; fi; \
    bash /usr/local/bin/libs-set.sh "${WIDTH}" "$(if [ "${LIBS_SET}" = none ]; then echo headers; else echo "${LIBS_SET}"; fi)" > "/out/opt/riscv-foundation/riscv32-elf/$setfile"; \
    printf '%s\n' '#include <vector>' '#include <string>' '#include <new>' \
      'struct G { G() { v.push_back(1); } std::vector<int> v; } g;' \
      'int f(int x) { try { if (x) throw x; } catch (int e) { return e; } return new int(x) != nullptr; }' > t.cc; \
    while read -r line; do \
      read -ra v <<< "$(printf '%s' "${line#*;}" | sed 's/@/ -/g')"; \
      riscv32-unknown-elf-g++ "${v[@]}" --specs=picolibc.specs -c t.cc -o t.o; \
      for lib in libstdc++.a libsupc++.a; do \
        test -s "$(riscv32-unknown-elf-g++ "${v[@]}" --specs=picolibc.specs -print-file-name="$lib")" || exit 1; \
      done; \
    done < "/out/opt/riscv-foundation/riscv32-elf/$setfile"; \
    ver="$(sed -n 's/.*__PICOLIBC_VERSION__ "\(.*\)".*/\1/p' /opt/riscv-foundation/riscv32-elf/riscv32-unknown-elf/include/picolibc.h 2>/dev/null | head -n 1)" || ver=; \
    test -n "$ver" || ver="$(sed -n "s/^\tversion: *'\\([^']*\\)'.*/\\1/p" /src/meson.build | head -n 1)"; \
    if [ "${LIBS_SET}" = none ]; then \
      lib=/out/opt/riscv-foundation/riscv32-elf/riscv32-unknown-elf/lib; if [ -d "$lib" ]; then find "$lib" -type f \( -name "*.a" -o -name "*.o" \) -delete; fi; \
      : > "/out/opt/riscv-foundation/riscv32-elf/$setfile"; \
    fi; \
    n="$(wc -l < "/out/opt/riscv-foundation/riscv32-elf/$setfile")"; \
    if [ "${LIBS_SET}" != full ]; then n="$n variants (${LIBS_SET} set)"; else n="$n variants"; fi; \
    printf '%s %s (%.7s), %s, libstdc++ %s\n' "$ver" "$(git -C /src log -1 --format=%cs)" "${PICOLIBC_COMMIT}" "$n" \
      "$(riscv32-unknown-elf-gcc -dumpfullversion)" >> /out/opt/riscv-foundation/riscv32-elf/.picolibc.tag; \
    if [ "$tag" != .picolibc.tag ]; then mv /out/opt/riscv-foundation/riscv32-elf/.picolibc.tag "/out/opt/riscv-foundation/riscv32-elf/$tag"; fi; \
    rm -rf /tmp/cxx-check
WORKDIR /


FROM scratch
ARG PICOLIBC_COMMIT
ARG GCC_COMMIT
ARG LIBS_SET=default
LABEL picolibc.commit="${PICOLIBC_COMMIT}"
LABEL riscv-gnu-toolchain.commit="${GCC_COMMIT}"
LABEL libs.set="${LIBS_SET}"
COPY --from=build /out/opt/riscv-foundation/riscv32-elf /opt/riscv-foundation/riscv32-elf
