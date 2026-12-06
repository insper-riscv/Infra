# Sail RISC-V, o modelo formal da ISA RISC-V, sozinho: o executável `sail_riscv_sim`, construído
# de um commit do riscv/sail-riscv. O gerador de testes do ACT4 o roda para calcular o resultado
# esperado de cada teste. A imagem publicada contém só o diretório de instalação, e a imagem do ACT4
# (docker/ci/act4/Dockerfile) o copia dali.
#
# O commit não tem valor padrão (o workflow da imagem Sail passa o mais recente cujo CI upstream
# passou). SAIL_VERSION é o número de release que esse commit declara (cmake/project_version.cmake),
# que é o que `sail_riscv_sim --version` imprime e o que o ACT4 compara com o seu requisito;
# o build falha se os dois diferem.
#
#   docker build -f docker/base/sail/Dockerfile -t base-sail \
#     --build-arg SAIL_COMMIT=<40 hex digits> --build-arg SAIL_VERSION=0.16 .

ARG BASE_IMAGE=ubuntu:26.04

FROM ${BASE_IMAGE} AS build
ARG TARGETARCH
ARG SAIL_COMMIT
ARG SAIL_VERSION

RUN printf '%s' "${SAIL_COMMIT}" | grep -Eq '^[0-9a-f]{40}$' && test -n "${SAIL_VERSION}" \
 || { echo "pass --build-arg SAIL_COMMIT=<40 hex digits> and SAIL_VERSION"; exit 1; }

# cmake, ninja e g++ constroem o modelo; libgmp-dev traz a libgmp estática de que a ligação estática precisa;
# git busca o commit; curl e ca-certificates baixam o compilador Sail.
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      ca-certificates curl git cmake ninja-build g++ pkg-config libgmp-dev \
 && rm -rf /var/lib/apt/lists/*

# Exatamente o commit pedido, obtido pelo hash.
RUN git init /src \
 && git -C /src fetch --depth 1 https://github.com/riscv/sail-riscv "${SAIL_COMMIT}" \
 && git -C /src checkout --quiet FETCH_HEAD \
 && test "$(git -C /src rev-parse HEAD)" = "${SAIL_COMMIT}"

# O compilador Sail que esse commit exige (cmake/sail_required_version.txt), como o binário da release do
# rems-project/sail, nomeado pela arquitetura da máquina (x86_64, aarch64).
RUN case "${TARGETARCH}" in amd64) arch=x86_64 ;; arm64) arch=aarch64 ;; *) echo "no Sail binary for ${TARGETARCH}"; exit 1 ;; esac \
 && compiler="$(tr -d '[:space:]' < /src/cmake/sail_required_version.txt)" \
 && curl -fsSL "https://github.com/rems-project/sail/releases/download/${compiler}-binary/sail-Linux-${arch}.tar.gz" \
    | tar -xz -C /usr/local --strip-components=1 \
 && sail --version

# Estático, como o upstream constrói a release, para o executável rodar em imagens sem libgmp.
# A versão que o executável imprime vem de `git describe --tags --match "[0-9]*.[0-9]*"`, que o cmake roda no seu
# diretório de trabalho; fora de um repositório ele cai em "<release>-unknown". Por isso o cmake roda dentro de /src,
# e o commit leva o número de release que declara como tag (leve), o que faz `--version` imprimir exatamente esse número.
RUN git -C /src tag "${SAIL_VERSION}" \
 && cd /src \
 && cmake -S . -B /build -G Ninja -DCMAKE_BUILD_TYPE=Release -DSTATIC=TRUE -DENABLE_LTO=TRUE \
      -DENABLE_RISCV_TESTS=FALSE \
 && cmake --build /build

# Só o executável é instalado. O `cmake --install` também instala arquivos das dependências que um
# dado commit pode não ter onde as regras de instalação os procuram, e o ACT4 precisa só do executável.
RUN install -D /build/c_emulator/sail_riscv_sim /opt/riscv-foundation/sail/bin/sail_riscv_sim \
 && { echo "${SAIL_COMMIT}"; echo "${SAIL_VERSION} $(git -C /src log -1 --format=%cs) ($(echo "${SAIL_COMMIT}" | cut -c1-7))"; } > /opt/riscv-foundation/sail/.tag

# Falha o build, antes de publicar qualquer coisa, se o executável não roda, imprime uma versão diferente
# da declarada, ou precisa de uma biblioteca que esta imagem não instala.
RUN test "$(/opt/riscv-foundation/sail/bin/sail_riscv_sim --version)" = "${SAIL_VERSION}" \
 && ! ldd /opt/riscv-foundation/sail/bin/sail_riscv_sim | grep "not found"


FROM scratch
ARG SAIL_VERSION
ARG SAIL_COMMIT
LABEL sail-riscv.version="${SAIL_VERSION}" \
      sail-riscv.commit="${SAIL_COMMIT}"
COPY --from=build /opt/riscv-foundation/sail /opt/riscv-foundation/sail
