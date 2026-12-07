# Nível 2 das imagens: a imagem VHDL mais o GCC RISC-V, a picolibc (com libstdc++) e o Spike, para
# linux/amd64 e linux/arm64. O GCC, a picolibc e o Spike são copiados de base-gcc, base-picolibc e
# base-spike, e as variantes de 64 bits da picolibc de base-picolibc-rv64. Ver docs/pt-br/docker/ci-elf.md.
#   docker buildx build --platform linux/amd64,linux/arm64 -f docker/ci/elf/Dockerfile -t ci-elf \
#     --build-arg VHDL_IMAGE=ci-vhdl --build-arg GCC_IMAGE=base-gcc \
#     --build-arg PICOLIBC_IMAGE=base-picolibc --build-arg PICOLIBC_RV64_IMAGE=base-picolibc-rv64 \
#     --build-arg SPIKE_IMAGE=base-spike .

ARG VHDL_IMAGE=ghcr.io/insper-riscv/ci-vhdl:latest
ARG GCC_IMAGE=ghcr.io/insper-riscv/base-gcc:latest
ARG PICOLIBC_IMAGE=ghcr.io/insper-riscv/base-picolibc:latest
ARG PICOLIBC_RV64_IMAGE=ghcr.io/insper-riscv/base-picolibc-rv64:latest
ARG SPIKE_IMAGE=ghcr.io/insper-riscv/base-spike:latest

FROM ${GCC_IMAGE} AS gcc
FROM ${PICOLIBC_IMAGE} AS picolibc
FROM ${PICOLIBC_RV64_IMAGE} AS picolibc-rv64
FROM ${SPIKE_IMAGE} AS spike

FROM ${VHDL_IMAGE}

# O GCC RISC-V e o Spike, copiados abaixo, no PATH.
ENV PATH=/opt/riscv-foundation/riscv32-elf/bin:/opt/riscv-foundation/spike/bin:$PATH

# bash com pipefail: um comando que falha no meio de um pipe falha o RUN.
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# libmpc3 e libmpfr6 são o que o cc1 do GCC RISC-V liga; o Spike não precisa de nada além da
# imagem base.
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      libmpc3 libmpfr6 \
 && rm -rf /var/lib/apt/lists/*

COPY --from=gcc /opt/riscv-foundation/riscv32-elf /opt/riscv-foundation/riscv32-elf
# As duas imagens da picolibc instalam no mesmo prefixo: os diretórios de biblioteca delas não se sobrepõem, e
# todo arquivo que as duas têm (os cabeçalhos, as specs, os scripts de ligação, os cabeçalhos de C++) deve ser
# igual, senão o copiado por último substituiria o outro.
RUN --mount=type=bind,from=picolibc,source=/opt/riscv-foundation/riscv32-elf,target=/p32 \
    --mount=type=bind,from=picolibc-rv64,source=/opt/riscv-foundation/riscv32-elf,target=/p64 \
    set -e; \
    find /p64 -type f | while read -r f; do \
      f="${f#/p64/}"; \
      if [ -e "/p32/$f" ] && ! cmp -s "/p64/$f" "/p32/$f"; then echo "the picolibc images differ in $f"; exit 1; fi; \
    done
COPY --from=picolibc /opt/riscv-foundation/riscv32-elf /opt/riscv-foundation/riscv32-elf
COPY --from=picolibc-rv64 /opt/riscv-foundation/riscv32-elf /opt/riscv-foundation/riscv32-elf
COPY --from=spike /opt/riscv-foundation/spike /opt/riscv-foundation/spike

# Falha o build aqui, não no CI de quem usa: o GCC compila com a picolibc e tem libgcc, tem
# libgcc, libc e libstdc++ para cada variante de biblioteca que lista, e o Spike roda.
RUN set -e; \
    echo "gcc       $(riscv32-unknown-elf-gcc --version | head -n 1) (riscv-gnu-toolchain $(tail -n 1 /opt/riscv-foundation/riscv32-elf/.tag))"; \
    riscv32-unknown-elf-gcc --specs=picolibc.specs -E -x c /dev/null -o /dev/null; \
    test -s "$(riscv32-unknown-elf-gcc -print-libgcc-file-name)"; \
    echo "picolibc  $(tail -n 1 /opt/riscv-foundation/riscv32-elf/.picolibc.tag)"; \
    echo "picolibc  $(tail -n 1 /opt/riscv-foundation/riscv32-elf/.picolibc-rv64.tag) (64 bits)"; \
    riscv32-unknown-elf-gcc -print-multi-lib | while read -r line; do \
      read -ra v <<< "$(printf '%s' "${line#*;}" | sed 's/@/ -/g')"; \
      test -s "$(riscv32-unknown-elf-gcc "${v[@]}" -print-libgcc-file-name)" || exit 1; \
      test -s "$(riscv32-unknown-elf-gcc "${v[@]}" --specs=picolibc.specs -print-file-name=libc.a)" || exit 1; \
      test -s "$(riscv32-unknown-elf-g++ "${v[@]}" --specs=picolibc.specs -print-file-name=libstdc++.a)" || exit 1; \
    done; \
    test -s /opt/riscv-foundation/spike/.tag; \
    echo "spike     $(spike --help 2>&1 | head -n 1) (commit $(tail -n 1 /opt/riscv-foundation/spike/.tag))"

WORKDIR /workspace
