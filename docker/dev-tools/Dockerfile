# Nível 4 das imagens, o final: a imagem ACT4 (que traz os níveis VHDL e ELF) mais o GTKWave e o
# usuário dev, para um Dev Container. O GTKWave é copiado de base-gtkwave. Ver docs/pt-br/docker/dev-tools.md.
#
#   docker build -f docker/dev-tools/Dockerfile -t dev_tools .
#   docker run --rm -it -v "$PWD:/work" dev_tools

ARG ACT4_IMAGE=ghcr.io/insper-riscv/ci-act4:latest
ARG GTKWAVE_IMAGE=ghcr.io/insper-riscv/base-gtkwave:latest

FROM ${GTKWAVE_IMAGE} AS gtkwave

FROM ${ACT4_IMAGE}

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

# Falha o build se o GTKWave não tem uma biblioteca, ligada ou carregada em execução (EGL).
RUN ! ldd /opt/gtkwave/bin/gtkwave | grep "not found" \
 && ldconfig -p | grep -q "libEGL.so.1"

RUN useradd --create-home --shell /bin/bash dev \
 && mkdir -p /work \
 && chown dev:dev /work

USER dev
WORKDIR /work
CMD ["/bin/bash"]
