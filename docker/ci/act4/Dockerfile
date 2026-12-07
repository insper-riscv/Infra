# Nível 3 das imagens: o que a suíte de certificação ACT4 (riscv-arch-test) precisa. A imagem ELF
# (docker/ci/elf/Dockerfile, cujo GCC RISC-V gera os ELFs) mais o Sail (o
# modelo que o ACT4 roda para calcular o resultado esperado de cada teste), Ruby e Bundler (o ACT4 lê a
# configuração pelas gems Ruby do UDB) e um commit do próprio ACT4: o checkout dele, com os testes, em
# /opt/riscv-foundation/act4/riscv-arch-test, e as gems Ruby e os pacotes Python desse mesmo commit,
# instalados de antemão para que rodar a suíte não precise de rede nem de outra cópia dos testes.
#
# O commit do riscv/riscv-arch-test cujas dependências são instaladas não tem padrão; o workflow
# CI images passa o commit mais recente da branch act4 cujo CI upstream está verde:
#
#   docker build -f docker/ci/act4/Dockerfile -t ci-act4 \
#     --build-arg ACT4_COMMIT="$(git ls-remote https://github.com/riscv/riscv-arch-test refs/heads/act4 | cut -f1)" .

ARG ELF_IMAGE=ghcr.io/insper-riscv/ci-elf:latest
ARG SAIL_IMAGE=ghcr.io/insper-riscv/base-sail:latest

FROM ${SAIL_IMAGE} AS sail

FROM ${ELF_IMAGE}
ARG ACT4_COMMIT
ARG ACT4_VERSION=
# A versão do Bundler que o Gemfile.lock do ACT4 registra ("BUNDLED WITH").
ARG BUNDLER_VERSION=4.0.23

# bash com pipefail: um comando que falha no meio de um pipe falha o RUN.
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

RUN test -n "${ACT4_COMMIT}" \
 || { echo "pass --build-arg ACT4_COMMIT=<commit>"; exit 1; }

# O Ruby 3.3 satisfaz o `ruby "~> 3.2"` do Gemfile. Os pacotes de desenvolvimento são o que as
# gems que compilam código nativo precisam.
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      ruby ruby-dev libyaml-dev libffi-dev zlib1g-dev libssl-dev libz3-dev \
 && rm -rf /var/lib/apt/lists/* \
 && gem install --no-document bundler -v "${BUNDLER_VERSION}"

COPY --from=sail /opt/riscv-foundation/sail /opt/riscv-foundation/sail
ENV PATH=/opt/riscv-foundation/sail/bin:$PATH

# As gems e os pacotes Python vão para diretórios fixos que qualquer usuário do contêiner pode
# escrever, para o checkout da imagem os achar e ainda poder acrescentar o que precisa, seja qual
# for o id de usuário do contêiner. O checkout é gravável pelo mesmo motivo: a suíte escreve o
# diretório `work/` dentro dele.
# As gems do UDB baixam os programas auxiliares e a biblioteca Z3 ao serem instaladas, no
# diretório de cache abaixo. O bundle roda no diretório do Gemfile do ACT4 e o uv na raiz do checkout.
ENV BUNDLE_PATH=/opt/act-bundle \
    UV_CACHE_DIR=/opt/act-uv-cache \
    XDG_CACHE_HOME=/opt/act-cache

RUN git init /tmp/act4 \
 && git -C /tmp/act4 fetch --depth 1 https://github.com/riscv/riscv-arch-test "${ACT4_COMMIT}" \
 && git -C /tmp/act4 checkout FETCH_HEAD \
 && env -C /tmp/act4/framework/src/act/data bundle install --jobs 4 \
 && env -C /tmp/act4 uv sync --frozen --all-packages \
 && mkdir -p /opt/riscv-foundation/act4 \
 && { echo "${ACT4_COMMIT}"; echo "${ACT4_VERSION:-$(sed -n 's/^## \[\([0-9][0-9.]*\)\].*/\1/p' /tmp/act4/CHANGELOG.md | head -n 1)} $(git -C /tmp/act4 log -1 --format=%cs) ($(echo "${ACT4_COMMIT}" | cut -c1-7))"; } > /opt/riscv-foundation/act4/.tag \
 && rm -rf /tmp/act4/.venv \
 && mv /tmp/act4 /opt/riscv-foundation/act4/riscv-arch-test \
 && chmod -R a+rwX /opt/act-bundle /opt/act-uv-cache /opt/act-cache /opt/riscv-foundation/act4/riscv-arch-test

# Falha o build se uma ferramenta do ambiente não responde ou falta uma biblioteca. Só o grep decide:
# o ldd termina com erro no Sail, que é estático, e o status dele fica fora do pipe.
RUN echo "act4      $(tail -n 1 /opt/riscv-foundation/act4/.tag)" \
 && ruby --version && bundle --version && sail_riscv_sim --version \
 && ! { ldd /opt/riscv-foundation/sail/bin/sail_riscv_sim || true; } | grep "not found"

LABEL act4.commit="${ACT4_COMMIT}"

WORKDIR /workspace
