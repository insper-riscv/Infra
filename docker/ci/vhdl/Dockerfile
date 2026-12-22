# Nível 1 das imagens: GHDL, Yosys com SBY, o plugin do GHDL para o Yosys, os solvers SMT Yices
# e Bitwuzla, uv, Python com cocotb, as ferramentas de análise estática, shellcheck, shfmt, hadolint,
# os guias de contribuição da organização e o riscv-tools, para linux/amd64 e linux/arm64. O GHDL, o
# Yosys e os solvers são copiados de base-ghdl, base-yosys, base-yices e base-bitwuzla. Ver
# docs/pt-br/docker/ci-vhdl.md.
#
#   docker buildx build --platform linux/amd64,linux/arm64 -f docker/ci/vhdl/Dockerfile -t ci-vhdl \
#     --build-arg UV_VERSION=<0.x.y> .

ARG BASE_IMAGE=ubuntu:26.04
# Python e cocotb andam juntos (o cocotb fixa a versão do Python); click é o que o sby importa (o workflow CI images passa as versões fixadas aqui).
ARG PYTHON_VERSION=3.14
ARG COCOTB_VERSION=2.1.0
ARG CLICK_VERSION=8.5.1
ARG GHDL_IMAGE=ghcr.io/insper-riscv/base-ghdl:latest
ARG YOSYS_IMAGE=ghcr.io/insper-riscv/base-yosys:latest
ARG YICES_IMAGE=ghcr.io/insper-riscv/base-yices:latest
ARG BITWUZLA_IMAGE=ghcr.io/insper-riscv/base-bitwuzla:latest
# O commit de insper-riscv/Tools a instalar: a CLI (riscv-tools) vem com a imagem. O workflow CI images
# passa o commit da release estável mais recente (o Tools só a publica depois que o CI dele passou); este
# padrão serve para builds locais.
ARG TOOLS_COMMIT=c20e29e7a589f34656de80775cec8145511a47f6
# O plugin segue as tags de release ghdl-v<série>.N.P do ghdl/ghdl-yosys-plugin, da mesma major do GHDL.
# O workflow CI images passa o commit da mais recente como GHDL_YOSYS_PLUGIN_REF e a versão dela; vazio
# (build local), o build pega essa tag sozinho.
ARG GHDL_YOSYS_PLUGIN_SERIES=6
ARG GHDL_YOSYS_PLUGIN_REF=
ARG GHDL_YOSYS_PLUGIN_VERSION=
# A versão do uv (0.x.y): a imagem oficial ghcr.io/astral-sh/uv dessa versão fornece os executáveis uv e
# uvx. O padrão serve ao build local; o workflow CI images sempre o sobrescreve com a release mais
# recente da série 0.
ARG UV_VERSION=0.13.13
# As tags das imagens oficiais do shellcheck, do shfmt e do hadolint de onde os executáveis são copiados.
# O workflow CI images passa a release mais recente de cada um (vX.Y.Z); o padrão, para build local,
# é a tag flutuante que cada projeto publica.
ARG SHELLCHECK_VERSION=stable
ARG SHFMT_VERSION=latest
ARG HADOLINT_VERSION=latest
# O commit da main de insper-riscv/.github cujo contributing/ vai para /opt/org-guides. O workflow CI
# images passa a ponta da main; vazio (build local), o build clona a ponta da main.
ARG ORG_GUIDES_COMMIT=

FROM ${GHDL_IMAGE} AS ghdl
FROM ${YOSYS_IMAGE} AS yosys
FROM ${YICES_IMAGE} AS yices
FROM ${BITWUZLA_IMAGE} AS bitwuzla
FROM ghcr.io/astral-sh/uv:${UV_VERSION} AS uv
# Imagens oficiais de um executável estático cada, para linux/amd64 e linux/arm64; o COPY --from não
# expande variáveis, então cada uma ganha um estágio com nome.
FROM koalaman/shellcheck:${SHELLCHECK_VERSION} AS shellcheck
FROM mvdan/shfmt:${SHFMT_VERSION} AS shfmt
FROM hadolint/hadolint:${HADOLINT_VERSION} AS hadolint

FROM ${BASE_IMAGE} AS toolchain

# libglib2.0-0t64 para o quartus do host conseguir falar com o servidor interno;
# git, make, curl, jq e ca-certificates para quem usa a imagem (o jq lê o JSON dos resultados formais);
# libgnat, libllvm, zlib1g-dev e libedit2 para o GHDL;
# gcc e libc6-dev ligam o que o GHDL elabora;
# g++ compila o cocotb no arm64;
# libreadline8t64, libtcl8.6 e libffi8 para o Yosys;
# tcl (tclsh) para os testes do riscv-tools rodarem os scripts Tcl do Quartus que ele gera, em vez de pulá-los;
# libgmp10 para o yices-smt2, e libstdc++6 e libgcc-s1 para o runtime de C++.
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      libglib2.0-0t64 \
      git make curl jq ca-certificates \
      libgnat-14 libllvm21 zlib1g-dev libedit2 \
      gcc libc6-dev \
      g++ \
      libreadline8t64 libtcl8.6 libffi8 tcl \
      libgmp10 libstdc++6 libgcc-s1 \
 && rm -rf /var/lib/apt/lists/*

COPY --from=ghdl /opt/ghdl /opt/ghdl
COPY --from=yosys /opt/yosys /opt/yosys

# Compila o ghdl.so contra o GHDL e o Yosys acima e o instala onde `yosys -m ghdl` o procura. Só esse
# arquivo vai para a imagem final.
FROM toolchain AS ghdl-plugin
ARG GHDL_YOSYS_PLUGIN_SERIES
ARG GHDL_YOSYS_PLUGIN_REF
ARG GHDL_YOSYS_PLUGIN_VERSION
# bash com pipefail: um comando que falha no meio de um pipe falha o RUN.
SHELL ["/bin/bash", "-o", "pipefail", "-c"]
# O .tag do plugin: o commit compilado, depois a versão, a data e o commit curto.
RUN repo=https://github.com/ghdl/ghdl-yosys-plugin \
 && ref="${GHDL_YOSYS_PLUGIN_REF}" version="${GHDL_YOSYS_PLUGIN_VERSION}" \
 && if [ -z "$ref" ]; then \
      ref=$(git ls-remote --tags --refs "$repo" "ghdl-v${GHDL_YOSYS_PLUGIN_SERIES}.*" | sed 's|.*refs/tags/||' \
            | grep -E "^ghdl-v${GHDL_YOSYS_PLUGIN_SERIES}\.[0-9]+\.[0-9]+$" | sort -V | tail -n 1) \
      && test -n "$ref" && version="${ref#ghdl-v}"; \
    fi \
 && git init /plugin \
 && git -C /plugin fetch --depth 1 "$repo" "$ref" \
 && git -C /plugin checkout "FETCH_HEAD^{commit}" \
 && commit=$(git -C /plugin rev-parse HEAD) \
 && { echo "$commit"; echo "${version:-unknown} $(git -C /plugin log -1 --format=%cs) ($(echo "$commit" | cut -c1-7))"; } > /ghdl-yosys-plugin.tag \
 && make -C /plugin -j"$(nproc)" GHDL=/opt/ghdl/bin/ghdl YOSYS_CONFIG=/opt/yosys/bin/yosys-config \
 && make -C /plugin install GHDL=/opt/ghdl/bin/ghdl YOSYS_CONFIG=/opt/yosys/bin/yosys-config

# Os guias de contribuição da organização: só a pasta contributing/ de insper-riscv/.github, no commit
# dado ou na ponta da main, em /opt/org-guides. O .tag guarda o commit e depois a data dele.
FROM toolchain AS org-guides
# bash com pipefail: um comando que falha no meio de um pipe falha o RUN.
SHELL ["/bin/bash", "-o", "pipefail", "-c"]
ARG ORG_GUIDES_COMMIT
RUN repo=https://github.com/insper-riscv/.github \
 && git init -q /guides \
 && git -C /guides fetch -q --depth 1 "$repo" "${ORG_GUIDES_COMMIT:-refs/heads/main}" \
 && git -C /guides checkout -q "FETCH_HEAD^{commit}" \
 && { [ -z "${ORG_GUIDES_COMMIT}" ] || [ "$(git -C /guides rev-parse HEAD)" = "${ORG_GUIDES_COMMIT}" ]; } \
 && test -d /guides/contributing/referencias \
 && cp -R /guides/contributing /opt/org-guides \
 && { git -C /guides rev-parse HEAD; git -C /guides log -1 --format=%cs; } > /opt/org-guides/.tag \
 && chmod -R a+rX /opt/org-guides

FROM toolchain

# bash com pipefail: um comando que falha no meio de um pipe falha o RUN.
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

COPY --from=ghdl-plugin /opt/yosys/share/yosys/plugins/ghdl.so /opt/yosys/share/yosys/plugins/ghdl.so
COPY --from=ghdl-plugin /ghdl-yosys-plugin.tag /opt/yosys/.ghdl-yosys-plugin.tag
COPY --from=yices /opt/yices /opt/yices
COPY --from=bitwuzla /opt/bitwuzla /opt/bitwuzla

# uv e uvx da versão dada, copiados da imagem oficial ghcr.io/astral-sh/uv (estágio uv) para
# /usr/local/bin, sem instalador, recibo nem atualizador.
ARG UV_VERSION
RUN test -n "${UV_VERSION}" || { echo "pass --build-arg UV_VERSION=<0.x.y>"; exit 1; }
COPY --from=uv /uv /uvx /usr/local/bin/
RUN uv --version

# shellcheck, shfmt e hadolint, executáveis estáticos copiados das imagens oficiais (estágios acima)
# para /usr/local/bin, do root e executáveis por todos.
COPY --from=shellcheck --chown=0:0 --chmod=0755 /bin/shellcheck /usr/local/bin/shellcheck
COPY --from=shfmt --chown=0:0 --chmod=0755 /bin/shfmt /usr/local/bin/shfmt
COPY --from=hadolint --chown=0:0 --chmod=0755 /bin/hadolint /usr/local/bin/hadolint

ENV PATH=/opt/ghdl/bin:/opt/yosys/bin:/opt/yices/bin:/opt/bitwuzla/bin:$PATH

# Python do uv num diretório que todo usuário lê, com cocotb e click instalados nele e python3
# no PATH. --break-system-packages porque o uv marca o Python dele como gerenciado externamente.
ARG PYTHON_VERSION
ARG COCOTB_VERSION
ARG CLICK_VERSION
ENV UV_PYTHON_INSTALL_DIR=/opt/uv/python \
    UV_PYTHON_PREFERENCE=only-managed
RUN uv python install "${PYTHON_VERSION}" \
 && python="$(uv python find "${PYTHON_VERSION}")" \
 && printf '%s\n' "cocotb==${COCOTB_VERSION}" "click==${CLICK_VERSION}" \
    | uv pip compile --quiet --generate-hashes --python "$python" -o /tmp/python-packages.txt - \
 && uv pip install --break-system-packages --require-hashes --python "$python" -r /tmp/python-packages.txt \
 && rm /tmp/python-packages.txt \
 && ln -s "$python" /usr/local/bin/python3 \
 && ln -s "$python" /usr/local/bin/python \
 && chmod -R a+rX /opt/uv

# As ferramentas de análise estática num ambiente virtual próprio, com os executáveis ligados em
# /usr/local/bin. STATIC_ANALYSIS_PINS é a lista de versões exatas que o workflow CI images resolveu;
# vazia (build local), vale a release mais recente da major que static-analysis.txt fixa para cada ferramenta.
# Elas não enxergam as dependências de um projeto: pylint, pyright
# e deptry de um projeto continuam rodando com `uv run` no ambiente dele.
ARG STATIC_ANALYSIS_PINS=
COPY docker/ci/vhdl/static-analysis.txt /tmp/static-analysis.txt
RUN if [ -n "${STATIC_ANALYSIS_PINS}" ]; then echo "${STATIC_ANALYSIS_PINS}" | tr ' ' '\n' > /tmp/static-analysis.txt; fi \
 && python="$(uv python find "${PYTHON_VERSION}")" \
 && uv venv --python "$python" /opt/static-analysis \
 && uv pip compile --quiet --generate-hashes --python /opt/static-analysis/bin/python -o /tmp/static-analysis.lock /tmp/static-analysis.txt \
 && uv pip install --require-hashes --python /opt/static-analysis/bin/python -r /tmp/static-analysis.lock \
 && for t in ruff pycodestyle pydocstyle pylint pyright pyrefly deptry complexipy codeclone semgrep; do \
      ln -s "/opt/static-analysis/bin/$t" "/usr/local/bin/$t"; \
    done \
 && rm /tmp/static-analysis.txt /tmp/static-analysis.lock \
 && chmod -R a+rX /opt/static-analysis

# riscv-tools, do commit do Tools dado, em ambiente próprio com o executável em
# /usr/local/bin (o código é público, então não precisa de credenciais). As dependências ficam nas
# versões e nos hashes do uv.lock daquele commit (--require-hashes); o pacote do próprio Tools vem do
# commit, que é o hash dele.
ARG TOOLS_COMMIT
ARG TOOLS_VERSION=
# A data do commit, escrita no .tag antes do commit (vazia em build local).
ARG TOOLS_DATE=
RUN repo=https://github.com/insper-riscv/Tools \
 && git init -q /tmp/tools \
 && git -C /tmp/tools fetch -q --depth 1 "$repo" "${TOOLS_COMMIT}" \
 && git -C /tmp/tools checkout -q "FETCH_HEAD^{commit}" \
 && uv export -q --project /tmp/tools --frozen --no-dev --no-emit-project -o /tmp/tools.txt \
 && python="$(uv python find "${PYTHON_VERSION}")" \
 && uv venv -q --python "$python" /opt/riscv-tools/venv \
 && uv pip install -q --require-hashes --python /opt/riscv-tools/venv/bin/python -r /tmp/tools.txt \
 && uv pip install -q --no-deps --python /opt/riscv-tools/venv/bin/python "git+$repo@${TOOLS_COMMIT}" \
 && ln -s /opt/riscv-tools/venv/bin/riscv-tools /usr/local/bin/riscv-tools \
 && rm -rf /tmp/tools /tmp/tools.txt \
 && { echo "${TOOLS_COMMIT}"; echo "${TOOLS_VERSION:-unknown} ${TOOLS_DATE:+${TOOLS_DATE} }($(echo "${TOOLS_COMMIT}" | cut -c1-7))"; } > /opt/riscv-tools/.tag \
 && chmod -R a+rX /opt/riscv-tools

# Os guias de contribuição da organização (estágio org-guides), herdados pelos níveis de cima. Os rótulos
# registram o commit dos guias e as versões das ferramentas de lint copiadas acima.
COPY --from=org-guides /opt/org-guides /opt/org-guides
ARG SHELLCHECK_VERSION
ARG SHFMT_VERSION
ARG HADOLINT_VERSION
ARG ORG_GUIDES_COMMIT
LABEL org-guides.commit="${ORG_GUIDES_COMMIT}" \
      shellcheck.version="${SHELLCHECK_VERSION}" \
      shfmt.version="${SHFMT_VERSION}" \
      hadolint.version="${HADOLINT_VERSION}"

# Falha o build aqui, não no CI de quem usa: o GHDL roda um design VHDL-2008, e o sby prova uma propriedade com
# cada engine (os solvers Yices e Bitwuzla e os engines abc) e reporta, com
# status 2, a que não vale. O diretório do teste é apagado no fim.
WORKDIR /tmp/vhdl-check
RUN set -e; \
    printf '%s\n' \
      'library ieee; use ieee.std_logic_1164.all;' \
      'entity t is end;' \
      'architecture a of t is signal s : std_logic := '"'"'1'"'"'; begin' \
      '  process begin assert s = '"'"'1'"'"' severity failure; report "ghdl ok"; wait; end process;' \
      'end;' > t.vhd; \
    echo "ghdl      $(ghdl --version | head -n 1) (.tag $(tail -n 1 /opt/ghdl/.tag))"; \
    ghdl -a --std=08 t.vhd; \
    ghdl --elab-run --std=08 t; \
    printf '%s\n' \
      'library ieee; use ieee.std_logic_1164.all;' \
      'entity p is port (a, b : in std_logic; y : out std_logic); end;' \
      'architecture r of p is begin y <= a and b; end;' > p.vhd; \
    yosys -q -m ghdl -p "ghdl --std=08 p.vhd -e p; hierarchy -top p; proc; select -assert-count 1 t:\$and"; \
    echo "yosys     $(yosys -V) (.tag $(tail -n 1 /opt/yosys/.tag))"; \
    echo "uv        $(uv --version)"; \
    python3 -c "import sys, cocotb, importlib.metadata as m; assert sys.version_info[:2] == tuple(map(int, '${PYTHON_VERSION}'.split('.')[:2])), '${PYTHON_VERSION}'; print('python   ', sys.version.split()[0], 'cocotb', cocotb.__version__, 'click', m.version('click'))"; \
    echo "gcc host  $(gcc --version | head -n 1)"; \
    for t in ruff pycodestyle pydocstyle pylint pyright pyrefly deptry complexipy codeclone semgrep; do \
      echo "$t  $("$t" --version 2>&1 | head -n 1)"; \
    done; \
    riscv-tools --help > /dev/null; \
    echo "tools     riscv-tools (.tag $(tail -n 1 /opt/riscv-tools/.tag))"; \
    echo "shellcheck $(shellcheck --version | sed -n 's/^version: //p')"; \
    echo "shfmt     $(shfmt --version)"; \
    echo "hadolint  $(hadolint --version)"; \
    test -s /opt/org-guides/referencias/dockerfile/.hadolint.yaml; \
    echo "guides    $(head -n 1 /opt/org-guides/.tag) $(tail -n 1 /opt/org-guides/.tag)"; \
    echo "sby       $(sby --version 2>&1 | head -n 1) (.tag $(tail -n 1 /opt/yosys/.sby.tag))"; \
    echo "yices     $(yices-smt2 --version | head -n 1) (.tag $(tail -n 1 /opt/yices/.tag))"; \
    echo "bitwuzla  $(bitwuzla --version) (.tag $(tail -n 1 /opt/bitwuzla/.tag))"; \
    printf '%s\n' \
      'module t (input clk, input en);' \
      '  reg [3:0] c = 0;' \
      '  always @(posedge clk) if (en) c <= (c == 9) ? 4'"'"'d0 : c + 1;' \
      '  always @* assert(c <= 9);' \
      'endmodule' > f.sv; \
    sed 's/c <= 9/c <= 8/' f.sv > g.sv; \
    sby_file() { printf '%s\n' '[options]' "mode $2" 'depth 12' "$4" '[engines]' "$3" \
      '[script]' "read_verilog -formal -sv $5" 'prep -top t' '[files]' "$5" > "$1.sby"; }; \
    for e in yices bitwuzla; do \
      sby_file "$e" prove "smtbmc $e" '' f.sv; \
      sby -f "$e.sby" > "$e.log" 2>&1 || { cat "$e.log"; exit 1; }; \
      echo "proof     smtbmc $e: $(tail -n 1 "$e.log")"; \
    done; \
    sby_file abc-bmc3 bmc 'abc bmc3' 'aigsmt none' f.sv; \
    sby_file abc-pdr prove 'abc pdr' 'aigsmt none' f.sv; \
    for e in abc-bmc3 abc-pdr; do \
      sby -f "$e.sby" > "$e.log" 2>&1 || { cat "$e.log"; exit 1; }; \
      echo "proof     $e: $(tail -n 1 "$e.log")"; \
    done; \
    sby_file neg bmc 'abc bmc3' 'aigsmt none' g.sv; \
    rc=0; sby -f neg.sby > neg.log 2>&1 || rc=$?; \
    [ "$rc" = 2 ] || { cat neg.log; echo "a refuted property must end with status 2, got $rc"; exit 1; }; \
    echo "refuted   abc-bmc3: status 2 for a property that does not hold"; \
    rm -rf /tmp/vhdl-check

WORKDIR /workspace
