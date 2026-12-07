# Flutter para Linux: analisa, testa e empacota aplicativos de desktop (o PlatformApp).
# Só linux/amd64, a arquitetura em que o Flutter publica o SDK para Linux.
# Ver docs/pt-br/docker/ci-flutter.md.
#
#   docker build -f docker/ci/flutter/Dockerfile -t ci-flutter .

ARG BASE_IMAGE=ubuntu:26.04
# A versão estável do Flutter e o sha256 do pacote dela. O workflow passa os da
# release estável mais recente; vazios (build local), o build usa a release estável
# mais recente e o sha256 que a lista de releases publica.
ARG FLUTTER_VERSION=
ARG FLUTTER_SHA256=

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

# A imagem final: o SDK e o que compila e empacota um aplicativo GTK.
FROM ${BASE_IMAGE}
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      ca-certificates curl git unzip xz-utils zip \
      clang cmake ninja-build pkg-config libgtk-3-dev liblzma-dev libstdc++-15-dev \
 && rm -rf /var/lib/apt/lists/*
# O UID é o do usuário dos executores do GitHub, para o contêiner escrever na
# cópia do repositório montada com --user; o grupo próprio do usuário tem GID fixo de mesmo número.
RUN groupadd --gid 1001 flutter \
 && useradd --create-home --uid 1001 --gid 1001 --shell /bin/bash flutter
COPY --from=sdk --chown=1001:1001 /opt/flutter /opt/flutter
RUN git config --system --add safe.directory /opt/flutter
ENV PATH=/opt/flutter/bin:$PATH
USER 1001:1001
RUN flutter config --no-analytics --enable-linux-desktop && flutter --version
WORKDIR /workspace
