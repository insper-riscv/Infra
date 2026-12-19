# GTKWave, o visualizador de formas de onda, da branch lts (a linha de manutenção 3.3) do gtkwave/gtkwave,
# árvore GTK 3 (gtkwave3-gtk3): o GTK 3 tem backend Wayland, então roda nativamente no Wayland e no X11.
# Sozinho: a imagem publicada contém só o diretório de instalação, e a imagem de ferramentas de
# desenvolvimento (docker/dev-tools/Dockerfile) o copia dali.
#
# O commit do gtkwave/gtkwave a construir não tem valor padrão (a ponta da branch lts):
#
#   docker build -f docker/base/gtkwave/Dockerfile -t base-gtkwave \
#     --build-arg GTKWAVE_COMMIT="$(git ls-remote https://github.com/gtkwave/gtkwave refs/heads/lts | cut -f1)" .

ARG BASE_IMAGE=ubuntu:26.04

FROM ${BASE_IMAGE} AS build
ARG GTKWAVE_COMMIT

# bash com pipefail: um comando que falha no meio de um pipe falha o RUN.
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

RUN test -n "${GTKWAVE_COMMIT}" \
 || { echo "pass --build-arg GTKWAVE_COMMIT=<commit>"; exit 1; }

RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      build-essential git ca-certificates pkg-config gperf flex \
      libgtk-3-dev libbz2-dev liblzma-dev libjudy-dev zlib1g-dev \
 && rm -rf /var/lib/apt/lists/*

RUN git init /src \
 && git -C /src fetch --depth 1 https://github.com/gtkwave/gtkwave "${GTKWAVE_COMMIT}" \
 && git -C /src checkout FETCH_HEAD

# O Tcl não é necessário para ver uma forma de onda, e o banco de dados MIME é atualizado pela imagem
# que instala o GTKWave. O código desta linha é C antigo: um GCC atual (14 em diante) rejeita, por
# padrão, as assinaturas de callback que ele usa, então esses diagnósticos continuam avisos, como
# eram para os compiladores para os quais ele foi escrito.
WORKDIR /src/gtkwave3-gtk3
RUN CFLAGS="-O2 -std=gnu17 -Wno-error=incompatible-pointer-types -Wno-error=implicit-function-declaration -Wno-error=int-conversion" \
    ./configure --prefix=/opt/gtkwave --enable-gtk3 --disable-tcl --disable-mime-update \
 && make -j"$(nproc)" \
 && make install \
 && { echo "${GTKWAVE_COMMIT}"; echo "$(sed -n 's/^AC_INIT(gtkwave-gtk3, *\([0-9.]*\),.*/\1/p' configure.ac | head -n 1) $(git -C /src log -1 --format=%cs) ($(echo "${GTKWAVE_COMMIT}" | cut -c1-7))"; } > /opt/gtkwave/.tag \
 && rm -rf /src
WORKDIR /

# Falha o build, antes de publicar qualquer coisa, se o executável precisa em tempo de execução de
# uma biblioteca que esta imagem não instala. Só o grep decide: o status do ldd fica fora do pipe.
RUN ls /opt/gtkwave/bin && ! { ldd /opt/gtkwave/bin/gtkwave || true; } | grep "not found"


FROM scratch
ARG GTKWAVE_COMMIT
LABEL gtkwave.commit="${GTKWAVE_COMMIT}"
COPY --from=build /opt/gtkwave /opt/gtkwave
