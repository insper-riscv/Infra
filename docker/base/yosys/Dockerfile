# Yosys e SBY construídos a partir do código-fonte, sozinhos: as ferramentas formais que provam
# propriedades do netlist Verilog que o GHDL sintetiza do VHDL. A imagem publicada contém só o diretório
# de instalação, e a imagem completa (docker/ci/vhdl/Dockerfile) o copia dali.
#
# Os dois repositórios são lançados em passo (Yosys v0.N e sby v0.N), então a imagem tem um de cada
# com a mesma versão. Os commits a construir não têm valor padrão:
#
#   docker build -f docker/base/yosys/Dockerfile -t base-yosys \
#     --build-arg YOSYS_COMMIT="$(git ls-remote https://github.com/YosysHQ/yosys 'refs/tags/v0.70^{}' | cut -f1)" \
#     --build-arg SBY_COMMIT="$(git ls-remote https://github.com/YosysHQ/sby 'refs/tags/v0.70^{}' | cut -f1)" .
#
# O front-end SystemVerilog baseado em Slang (a maior parte do build) fica de fora: as
# propriedades são lidas com o `read_verilog -formal -sv` embutido.

ARG BASE_IMAGE=ubuntu:26.04

FROM ${BASE_IMAGE} AS build
ARG YOSYS_COMMIT
ARG YOSYS_VERSION=
ARG SBY_COMMIT
ARG SBY_VERSION=

# bash com pipefail: um comando que falha no meio de um pipe falha o RUN.
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

RUN test -n "${YOSYS_COMMIT}" && test -n "${SBY_COMMIT}" \
 || { echo "pass --build-arg YOSYS_COMMIT=<commit> --build-arg SBY_COMMIT=<commit>"; exit 1; }

# cmake, um compilador C++20 (build-essential), flex e bison constroem o Yosys; readline, libffi, Tcl
# e zlib são as bibliotecas opcionais que ele usa quando existem. python3 roda os scripts do build,
# e python3-click serve só à verificação no fim deste estágio (o sby o importa).
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      build-essential cmake git ca-certificates python3 pkg-config gawk bison flex \
      libreadline-dev libffi-dev libfl-dev tcl-dev zlib1g-dev \
      python3-click \
 && rm -rf /var/lib/apt/lists/*

# Os submódulos de que um build sem Slang precisa: ABC (otimização lógica), symfpu (as células de
# ponto flutuante) e as três bibliotecas que o Yosys embute.
RUN git init /yosys \
 && git -C /yosys fetch --depth 1 https://github.com/YosysHQ/yosys "${YOSYS_COMMIT}" \
 && git -C /yosys checkout FETCH_HEAD \
 && git -C /yosys submodule update --init --depth 1 abc libs/symfpu libs/cxxopts libs/fmt libs/tomlplusplus

WORKDIR /yosys
RUN cmake -B build . \
      -DCMAKE_BUILD_TYPE=Release \
      -DCMAKE_INSTALL_PREFIX=/opt/yosys \
      -DYOSYS_USE_BUNDLED_LIBS=ON \
      -DYOSYS_WITHOUT_SLANG=ON \
      -DYOSYS_ENABLE_UNIT_TESTS=OFF \
 && cmake --build build --parallel "$(nproc)" \
 && cmake --install build --strip \
 && { echo "${YOSYS_COMMIT}"; echo "${YOSYS_VERSION:-unknown} $(git -C /yosys log -1 --format=%cs) ($(echo "${YOSYS_COMMIT}" | cut -c1-7))"; } > /opt/yosys/.tag \
 && rm -rf /yosys
WORKDIR /

# O sby é Python: instala-se ao lado do Yosys, no mesmo share/yosys/python3. A string de versão dele
# vem do `git describe`, que um clone de um só commit não responde, então ela é informada: a maior tag
# de release que aponta para o commit (duas releases podem compartilhar um), ou o commit curto quando
# não há nenhuma.
RUN git init /sby \
 && git -C /sby fetch --depth 1 https://github.com/YosysHQ/sby "${SBY_COMMIT}" \
 && git -C /sby checkout FETCH_HEAD \
 && tag="$(git ls-remote --tags https://github.com/YosysHQ/sby | sed -n "s|^${SBY_COMMIT}[[:space:]]refs/tags/\(.*\)^{}\$|\1|p" | sort -V | tail -n 1)" \
 && make -C /sby install PREFIX=/opt/yosys YOSYS_RELEASE_VERSION="SBY ${tag:-$(printf %.7s "${SBY_COMMIT}")}" \
 && { echo "${SBY_COMMIT}"; echo "${SBY_VERSION:-unknown} $(git -C /sby log -1 --format=%cs) ($(echo "${SBY_COMMIT}" | cut -c1-7))"; } > /opt/yosys/.sby.tag \
 && rm -rf /sby

# Falha o build, antes de publicar qualquer coisa, se os dois não funcionam juntos: uma prova pequena com o
# motor abc (pdr), que roda dentro do Yosys e não precisa de solver SMT. A propriedade tem de ser uma que o abc
# enxergue: com uma sempre verdadeira (um contador de 2 bits abaixo de 4) o motor não acha saída e termina em erro.
# O diretório da prova é apagado no fim.
WORKDIR /tmp/yosys-check
RUN set -e; export PATH="/opt/yosys/bin:${PATH}"; \
    yosys -V; \
    printf '%s\n' \
      'module t (input clk, input en);' \
      '  reg [3:0] c = 0;' \
      '  always @(posedge clk) if (en) c <= (c == 9) ? 4'"'"'d0 : c + 1;' \
      '  always @* assert(c <= 9);' \
      'endmodule' > f.sv; \
    printf '%s\n' '[options]' 'mode prove' 'depth 12' 'aigsmt none' '[engines]' 'abc pdr' \
      '[script]' 'read_verilog -formal -sv f.sv' 'prep -top t' '[files]' 'f.sv' > f.sby; \
    sby -f f.sby > sby.log 2>&1 || { cat sby.log; exit 1; }; \
    tail -n 1 sby.log; \
    rm -rf /tmp/yosys-check
WORKDIR /


FROM scratch
ARG YOSYS_COMMIT
ARG SBY_COMMIT
LABEL yosys.commit="${YOSYS_COMMIT}"
LABEL sby.commit="${SBY_COMMIT}"
COPY --from=build /opt/yosys /opt/yosys
