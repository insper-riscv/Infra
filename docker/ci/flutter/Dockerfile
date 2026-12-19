# Flutter para Linux: analisa, testa e empacota aplicativos de desktop (o PlatformApp), com shellcheck,
# shfmt, hadolint e os guias de contribuição da organização. Só linux/amd64, a arquitetura em que o
# Flutter publica o SDK para Linux. Ver docs/pt-br/docker/ci-flutter.md.
#
#   docker build -f docker/ci/flutter/Dockerfile -t ci-flutter .

ARG BASE_IMAGE=ubuntu:26.04
# A versão estável do Flutter e o sha256 do pacote dela. O workflow passa os da
# release estável mais recente; vazios (build local), o build usa a release estável
# mais recente e o sha256 que a lista de releases publica.
ARG FLUTTER_VERSION=
ARG FLUTTER_SHA256=
# As tags das imagens oficiais do shellcheck, do shfmt e do hadolint de onde os executáveis são copiados.
# O workflow passa a release mais recente de cada um (vX.Y.Z); o padrão, para build local, é a tag
# flutuante que cada projeto publica.
ARG SHELLCHECK_VERSION=stable
ARG SHFMT_VERSION=latest
ARG HADOLINT_VERSION=latest
# O commit da main de insper-riscv/.github cujo contributing/ vai para /opt/org-guides. O workflow passa
# a ponta da main; vazio (build local), o build clona a ponta da main.
ARG ORG_GUIDES_COMMIT=

# Imagens oficiais de um executável estático cada; o COPY --from não expande variáveis, então cada uma
# ganha um estágio com nome.
FROM koalaman/shellcheck:${SHELLCHECK_VERSION} AS shellcheck
FROM mvdan/shfmt:${SHFMT_VERSION} AS shfmt
FROM hadolint/hadolint:${HADOLINT_VERSION} AS hadolint

# Baixa o SDK, confere o pacote e traz o que o build de Linux usa.
FROM ${BASE_IMAGE} AS sdk
ARG FLUTTER_VERSION
ARG FLUTTER_SHA256
# bash com pipefail: um comando que falha no meio de um pipe falha o RUN.
SHELL ["/bin/bash", "-o", "pipefail", "-c"]
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      ca-certificates curl git jq unzip xz-utils zip \
 && rm -rf /var/lib/apt/lists/*
RUN set -eu; \
    base=https://storage.googleapis.com/flutter_infra_release/releases; \
    curl -fsSL "$base/releases_linux.json" -o /tmp/releases.json; \
    if [ -n "$FLUTTER_VERSION" ]; then \
      query=".releases[] | select(.channel == \"stable\" and .version == \$v)"; \
    else \
      query=".current_release.stable as \$h | .releases[] | select(.hash == \$h and .channel == \"stable\")"; \
    fi; \
    release=$(jq -c --arg v "$FLUTTER_VERSION" "[$query] | first" /tmp/releases.json); \
    archive=$(printf '%s' "$release" | jq -er .archive); \
    sha=${FLUTTER_SHA256:-$(printf '%s' "$release" | jq -er .sha256)}; \
    curl -fsSL "$base/$archive" -o /tmp/flutter.tar.xz; \
    echo "$sha  /tmp/flutter.tar.xz" | sha256sum -c -; \
    tar -C /opt -xJf /tmp/flutter.tar.xz; \
    rm /tmp/flutter.tar.xz /tmp/releases.json; \
    printf '%s\n' "$(printf '%s' "$release" | jq -r .version)" > /opt/flutter/.tag
RUN git config --system --add safe.directory /opt/flutter \
 && /opt/flutter/bin/flutter config --no-analytics --enable-linux-desktop \
 && /opt/flutter/bin/flutter precache --linux --no-web --no-android --no-ios

# Os guias de contribuição da organização: só a pasta contributing/ de insper-riscv/.github, no commit
# dado ou na ponta da main, em /opt/org-guides. O .tag guarda o commit e depois a data dele.
FROM ${BASE_IMAGE} AS org-guides
# bash com pipefail: um comando que falha no meio de um pipe falha o RUN.
SHELL ["/bin/bash", "-o", "pipefail", "-c"]
ARG ORG_GUIDES_COMMIT
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends ca-certificates git \
 && rm -rf /var/lib/apt/lists/*
RUN repo=https://github.com/insper-riscv/.github \
 && git init -q /guides \
 && git -C /guides fetch -q --depth 1 "$repo" "${ORG_GUIDES_COMMIT:-refs/heads/main}" \
 && git -C /guides checkout -q "FETCH_HEAD^{commit}" \
 && { [ -z "${ORG_GUIDES_COMMIT}" ] || [ "$(git -C /guides rev-parse HEAD)" = "${ORG_GUIDES_COMMIT}" ]; } \
 && test -d /guides/contributing/referencias \
 && cp -R /guides/contributing /opt/org-guides \
 && { git -C /guides rev-parse HEAD; git -C /guides log -1 --format=%cs; } > /opt/org-guides/.tag \
 && chmod -R a+rX /opt/org-guides

# A imagem final: o SDK, o que compila e empacota um aplicativo GTK, as ferramentas de lint e os guias.
FROM ${BASE_IMAGE}
# bash com pipefail: um comando que falha no meio de um pipe falha o RUN.
SHELL ["/bin/bash", "-o", "pipefail", "-c"]
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      ca-certificates curl git unzip xz-utils zip \
      clang cmake ninja-build pkg-config libgtk-3-dev liblzma-dev libstdc++-15-dev \
 && rm -rf /var/lib/apt/lists/*
# shellcheck, shfmt e hadolint, executáveis estáticos copiados das imagens oficiais para /usr/local/bin,
# do root e executáveis por todos.
COPY --from=shellcheck --chown=0:0 --chmod=0755 /bin/shellcheck /usr/local/bin/shellcheck
COPY --from=shfmt --chown=0:0 --chmod=0755 /bin/shfmt /usr/local/bin/shfmt
COPY --from=hadolint --chown=0:0 --chmod=0755 /bin/hadolint /usr/local/bin/hadolint
# O UID é o do usuário dos executores do GitHub, para o contêiner escrever na
# cópia do repositório montada com --user; o grupo próprio do usuário tem GID fixo de mesmo número.
RUN groupadd --gid 1001 flutter \
 && useradd --create-home --uid 1001 --gid 1001 --shell /bin/bash flutter
COPY --from=sdk --chown=1001:1001 /opt/flutter /opt/flutter
RUN git config --system --add safe.directory /opt/flutter
COPY --from=org-guides /opt/org-guides /opt/org-guides
# Os rótulos registram o commit dos guias e as versões das ferramentas de lint copiadas acima.
ARG SHELLCHECK_VERSION
ARG SHFMT_VERSION
ARG HADOLINT_VERSION
ARG ORG_GUIDES_COMMIT
LABEL org-guides.commit="${ORG_GUIDES_COMMIT}" \
      shellcheck.version="${SHELLCHECK_VERSION}" \
      shfmt.version="${SHFMT_VERSION}" \
      hadolint.version="${HADOLINT_VERSION}"
ENV PATH=/opt/flutter/bin:$PATH
USER 1001:1001
# Falha o build se uma ferramenta não responde ou os guias não vieram.
RUN flutter config --no-analytics --enable-linux-desktop && flutter --version \
 && shellcheck --version && shfmt --version && hadolint --version \
 && test -s /opt/org-guides/referencias/dockerfile/.hadolint.yaml
WORKDIR /workspace
