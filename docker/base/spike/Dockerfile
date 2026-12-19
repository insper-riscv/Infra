# Spike com o módulo de depuração movido do endereço 0 (docs/pt-br/manual/SPIKE_SETUP.md,
# seções 1 a 3), mais o spike-debug sem essa mudança, para depurar com o OpenOCD, sozinhos. A imagem publicada contém só o diretório de instalação, e a imagem
# completa (docker/ci/elf/Dockerfile) o copia dali.
#
# O commit do riscv-software-src/riscv-isa-sim a construir não tem valor padrão:
#
#   docker build -f docker/base/spike/Dockerfile -t base-spike \
#     --build-arg RISCV_ISA_SIM_COMMIT="$(git ls-remote https://github.com/riscv-software-src/riscv-isa-sim HEAD | cut -f1)" .

ARG BASE_IMAGE=ubuntu:26.04

FROM ${BASE_IMAGE} AS build
ARG RISCV_ISA_SIM_COMMIT
# A release a que o commit pertence (a tag de release mais próxima com -dev), escrita no .tag antes da data.
ARG RISCV_ISA_SIM_RELEASE=

# bash com pipefail: um comando que falha no meio de um pipe falha o RUN.
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

RUN test -n "${RISCV_ISA_SIM_COMMIT}" \
 || { echo "pass --build-arg RISCV_ISA_SIM_COMMIT=<commit>"; exit 1; }

RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      build-essential git ca-certificates device-tree-compiler \
      libboost-regex-dev libboost-system-dev \
 && rm -rf /var/lib/apt/lists/*

RUN git init /src \
 && git -C /src fetch --depth 1 https://github.com/riscv-software-src/riscv-isa-sim "${RISCV_ISA_SIM_COMMIT}" \
 && git -C /src checkout FETCH_HEAD \
 && git -C /src submodule update --init --depth 1 berkeley-softfloat-3

# Construção fora da árvore, em /build, duas vezes. A primeira, sem mudança, é o spike-debug: a ROM do módulo
# de depuração do Spike acessa os registradores dele a partir do registrador x0, então ela só funciona com o
# módulo no endereço 0, e o OpenOCD não para o hart no Spike movido. A segunda move o módulo.
WORKDIR /build
RUN /src/configure --prefix=/opt/riscv-foundation/spike \
 && make -j"$(nproc)" \
 && cp spike /tmp/spike-debug \
 && sed -i "s/^#define DEBUG_START .*/#define DEBUG_START        0x70000000/" /src/riscv/platform.h \
 && make -j"$(nproc)" \
 && make install \
 && install -m 0755 /tmp/spike-debug /opt/riscv-foundation/spike/bin/spike-debug \
 && { echo "${RISCV_ISA_SIM_COMMIT}-debug-start"; echo "${RISCV_ISA_SIM_RELEASE:+${RISCV_ISA_SIM_RELEASE} }$(git -C /src log -1 --format=%cs) ($(echo "${RISCV_ISA_SIM_COMMIT}" | cut -c1-7))"; } > /opt/riscv-foundation/spike/.tag \
 && rm -rf /build /src
WORKDIR /

# Falha o build, antes de publicar qualquer coisa, se o módulo de depuração ainda
# se sobrepõe a uma memória de instruções no endereço 0.
RUN out=$(/opt/riscv-foundation/spike/bin/spike --isa=rv32i -m0x0:0x10000 --pc=0 --disable-dtb /dev/null 2>&1 || true) \
 && if grep -q overlap <<< "$out"; then echo "Spike still places its debug module at address 0"; exit 1; fi \
 && out=$(/opt/riscv-foundation/spike/bin/spike-debug --isa=rv32i -m0x0:0x10000 --pc=0 --disable-dtb /dev/null 2>&1 || true) \
 && if ! grep -q overlap <<< "$out"; then echo "spike-debug moved its debug module from address 0"; exit 1; fi


FROM scratch
ARG RISCV_ISA_SIM_COMMIT
LABEL riscv-isa-sim.commit="${RISCV_ISA_SIM_COMMIT}"
COPY --from=build /opt/riscv-foundation/spike /opt/riscv-foundation/spike
