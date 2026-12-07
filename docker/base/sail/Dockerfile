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
#
# SAIL_COMPILER_SHA256_AMD64 e SAIL_COMPILER_SHA256_ARM64 são opcionais (veja a etapa do compilador Sail).

ARG BASE_IMAGE=ubuntu:26.04

FROM ${BASE_IMAGE} AS build
ARG TARGETARCH
ARG SAIL_COMMIT
ARG SAIL_VERSION
# O SHA-256 do binário do compilador Sail que o commit exige, um por arquitetura (o asset
# sail-Linux-x86_64.tar.gz ou sail-Linux-aarch64.tar.gz da release <versão>-binary do rems-project/sail).
# Vazio, o build usa o digest SHA-256 que o GitHub publica para esse asset na API de releases.
ARG SAIL_COMPILER_SHA256_AMD64=
ARG SAIL_COMPILER_SHA256_ARM64=

# bash com pipefail: um comando que falha no meio de um pipe falha o RUN.
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

RUN printf '%s' "${SAIL_COMMIT}" | grep -Eq '^[0-9a-f]{40}$' && test -n "${SAIL_VERSION}" \
 || { echo "pass --build-arg SAIL_COMMIT=<40 hex digits> and SAIL_VERSION"; exit 1; }

# cmake, ninja e g++ constroem o modelo; libgmp-dev traz a libgmp estática de que a ligação estática precisa;
# git busca o commit; curl e ca-certificates baixam o compilador Sail, e jq lê o checksum dele na API do GitHub.
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      ca-certificates curl git jq cmake ninja-build g++ pkg-config libgmp-dev \
 && rm -rf /var/lib/apt/lists/*

# Exatamente o commit pedido, obtido pelo hash.
RUN git init /src \
 && git -C /src fetch --depth 1 https://github.com/riscv/sail-riscv "${SAIL_COMMIT}" \
 && git -C /src checkout --quiet FETCH_HEAD \
 && test "$(git -C /src rev-parse HEAD)" = "${SAIL_COMMIT}"

# O compilador Sail que esse commit exige (cmake/sail_required_version.txt), como o binário da release do
# rems-project/sail, nomeado pela arquitetura da máquina (x86_64, aarch64). O pacote é conferido com
# sha256sum antes de ser extraído. A versão vem do commit, então o checksum não cabe num valor fixo da
# receita: vale o argumento de build da arquitetura, ou, vazio, o digest que o GitHub calcula e publica
# para o asset na API de releases (o rems-project/sail não publica um arquivo de checksum próprio). Esse
# digest confere que os bytes baixados são os que a release registrou; um asset substituído na release
# muda o digest junto, o que só o argumento de build fixado detecta.
RUN case "${TARGETARCH}" in \
      amd64) arch=x86_64; sha="${SAIL_COMPILER_SHA256_AMD64}" ;; \
      arm64) arch=aarch64; sha="${SAIL_COMPILER_SHA256_ARM64}" ;; \
      *) echo "no Sail binary for ${TARGETARCH}"; exit 1 ;; \
    esac \
 && compiler="$(tr -d '[:space:]' < /src/cmake/sail_required_version.txt)" \
 && asset="sail-Linux-${arch}.tar.gz" \
 && if [ -z "${sha}" ]; then \
      sha="$(curl -fsSL -H "Accept: application/vnd.github+json" \
               "https://api.github.com/repos/rems-project/sail/releases/tags/${compiler}-binary" \
             | jq -er --arg n "${asset}" ".assets[] | select(.name == \$n) | .digest" \
             | sed -n 's/^sha256://p')"; \
    fi \
 && { printf '%s' "${sha}" | grep -Eq '^[0-9a-f]{64}$' \
      || { echo "no SHA-256 for ${asset} of the Sail release ${compiler}-binary"; exit 1; }; } \
 && curl -fsSL "https://github.com/rems-project/sail/releases/download/${compiler}-binary/${asset}" -o "/tmp/${asset}" \
 && echo "${sha}  /tmp/${asset}" | sha256sum -c - \
 && tar -xzf "/tmp/${asset}" -C /usr/local --strip-components=1 \
 && rm "/tmp/${asset}" \
 && sail --version

# Estático, como o upstream constrói a release, para o executável rodar em imagens sem libgmp.
# A versão que o executável imprime vem de `git describe --tags --match "[0-9]*.[0-9]*"`, que o cmake roda no seu
# diretório de trabalho; fora de um repositório ele cai em "<release>-unknown". Por isso o cmake roda dentro de /src,
# e o commit leva o número de release que declara como tag (leve), o que faz `--version` imprimir exatamente esse número.
WORKDIR /src
RUN git -C /src tag "${SAIL_VERSION}" \
 && cmake -S . -B /build -G Ninja -DCMAKE_BUILD_TYPE=Release -DSTATIC=TRUE -DENABLE_LTO=TRUE \
      -DENABLE_RISCV_TESTS=FALSE \
 && cmake --build /build
WORKDIR /

# Só o executável é instalado. O `cmake --install` também instala arquivos das dependências que um
# dado commit pode não ter onde as regras de instalação os procuram, e o ACT4 precisa só do executável.
RUN install -D /build/c_emulator/sail_riscv_sim /opt/riscv-foundation/sail/bin/sail_riscv_sim \
 && { echo "${SAIL_COMMIT}"; echo "${SAIL_VERSION} $(git -C /src log -1 --format=%cs) ($(echo "${SAIL_COMMIT}" | cut -c1-7))"; } > /opt/riscv-foundation/sail/.tag

# Falha o build, antes de publicar qualquer coisa, se o executável não roda, imprime uma versão diferente
# da declarada, ou precisa de uma biblioteca que esta imagem não instala. Só o grep decide: o ldd
# termina com erro num executável estático, e o status dele fica fora do pipe.
RUN test "$(/opt/riscv-foundation/sail/bin/sail_riscv_sim --version)" = "${SAIL_VERSION}" \
 && ! { ldd /opt/riscv-foundation/sail/bin/sail_riscv_sim || true; } | grep "not found"


FROM scratch
ARG SAIL_VERSION
ARG SAIL_COMMIT
LABEL sail-riscv.version="${SAIL_VERSION}" \
      sail-riscv.commit="${SAIL_COMMIT}"
COPY --from=build /opt/riscv-foundation/sail /opt/riscv-foundation/sail
