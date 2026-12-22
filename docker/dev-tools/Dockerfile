# Nível 4 das imagens, o final: a imagem ACT4 (que traz os níveis VHDL e ELF) mais o GTKWave e o
# usuário dev, para um Dev Container. O GTKWave é copiado de base-gtkwave. Ver docs/pt-br/docker/dev-tools.md.
#
#   docker build -f docker/dev-tools/Dockerfile -t dev_tools .
#   docker run --rm -it -v "$PWD:/work" dev_tools

ARG ACT4_IMAGE=ghcr.io/insper-riscv/ci-act4:latest
ARG GTKWAVE_IMAGE=ghcr.io/insper-riscv/base-gtkwave:latest

FROM ${GTKWAVE_IMAGE} AS gtkwave

FROM ${ACT4_IMAGE}

# bash com pipefail: um comando que falha no meio de um pipe falha o RUN.
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# build-essential e pkg-config para os projetos que compilam C; gnat é o runtime Ada de que os
# builds do próprio GHDL e algumas bibliotecas precisam. O resto é o que o GTKWave liga e usa em
# execução (GTK 3, com os backends Wayland e X11, um tema de ícones e o banco MIME); o GTKWave
# é compilado na imagem dele e copiado. O GTK carrega o EGL em execução (pelo libepoxy), então o ldd não
# o lista: sem libegl1 e um driver Mesa o GTKWave aborta no Wayland com "Couldn't open libEGL.so.1".
# tcl fornece o tclsh, que os testes do riscv-tools usam para rodar os scripts Tcl do Quartus que ele gera.
# libicu78 é a biblioteca de globalização de que os servidores de linguagem .NET de extensões de editor (como a V4P)
# precisam; sem ela abortam ao iniciar.
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      build-essential pkg-config gnat \
      libgtk-3-0t64 libjudydebian1 libbz2-1.0 liblzma5 \
      libegl1 libegl-mesa0 libgl1 libgl1-mesa-dri \
      adwaita-icon-theme shared-mime-info libicu78 tcl \
 && rm -rf /var/lib/apt/lists/*

COPY --from=gtkwave /opt/gtkwave /opt/gtkwave
ENV PATH=/opt/gtkwave/bin:$PATH

# Falha o build se o GTKWave não tem uma biblioteca, ligada ou carregada em execução (EGL). Só o
# grep decide, sem o status do ldd; o `!` não serve, porque o `set -e` ignora um comando invertido. O
# segundo grep lê a lista inteira, sem fechar o pipe antes do fim.
RUN libs="$(ldd /opt/gtkwave/bin/gtkwave 2>&1 || true)" \
 && if grep -q "not found" <<< "$libs"; then echo "$libs"; exit 1; fi \
 && ldconfig -p | grep "libEGL.so.1" > /dev/null

# O usuário dev tem UID e GID fixos, 1001: o 1000 é do usuário ubuntu da imagem base.
RUN groupadd --gid 1001 dev \
 && useradd --create-home --uid 1001 --gid 1001 --shell /bin/bash dev \
 && mkdir -p /work \
 && chown 1001:1001 /work

USER 1001:1001
WORKDIR /work
CMD ["/bin/bash"]
