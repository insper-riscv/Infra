# ci-vhdl

`ghcr.io/<organização>/ci-vhdl` é o nível 1 das imagens de CI, com o que um teste VHDL precisa. Ela copia o [`base-ghdl`](base-ghdl.md), o [`base-yosys`](base-yosys.md) e os solvers [`base-yices`](base-yices.md) e [`base-bitwuzla`](base-bitwuzla.md), e a imagem [`ci-elf`](ci-elf.md) e seguintes são construídas sobre ela. A visão geral das imagens está em [README.md](README.md).

## 1. O que contém

| Componente | Detalhe | Caminho |
| :--- | :--- | :--- |
| GHDL | backend LLVM, vindo de `base-ghdl` | `/opt/ghdl` |
| Yosys | lê o netlist Verilog que o GHDL sintetiza do VHDL, vindo de `base-yosys` | `/opt/yosys` |
| Plugin GHDL do Yosys | o `ghdl.so` do `ghdl/ghdl-yosys-plugin`, na release `ghdl-v6.x.y` mais recente, compilado contra o GHDL e o Yosys da imagem; carrega com `yosys -m ghdl`; `/opt/yosys/.ghdl-yosys-plugin.tag` guarda o commit, a versão e a data | `/opt/yosys/share/yosys/plugins` |
| SBY | roda o Yosys e os solvers, vindo de `base-yosys` | `/opt/yosys` |
| Yices | o solver `yices-smt2`, para o engine `smtbmc yices`, vindo de `base-yices` | `/opt/yices` |
| Bitwuzla | o solver `bitwuzla`, para o engine `smtbmc bitwuzla`, vindo de `base-bitwuzla` | `/opt/bitwuzla` |
| `abc` | os engines `abc bmc3` e `abc pdr`, que rodam pelo `yosys-abc`, vindo de `base-yosys` | `/opt/yosys` |
| `uv` | gerenciador de projetos Python, com o `uvx`, copiados da imagem oficial `ghcr.io/astral-sh/uv` da versão escolhida | `/usr/local/bin` |
| Python | 3.14, instalado pelo `uv` para todos os usuários, com `python3` e `python` no `PATH` | `/opt/uv/python` |
| cocotb | 2.1.0, instalado nesse Python | `/opt/uv/python` |
| `click` | 8.5.1, a biblioteca Python que o `sby` importa, instalada pelo `uv` | `/opt/uv/python` |
| Ferramentas de análise estática | `ruff`, `pycodestyle`, `pydocstyle`, `pylint`, `pyright`, `pyrefly`, `deptry`, `complexipy`, `codeclone` e `semgrep`, as que o job `python-static-analysis` do workflow `ci` do Tools roda, cada uma na release mais recente da major fixada em `docker/ci/vhdl/static-analysis.txt` | `/opt/static-analysis`, executáveis em `/usr/local/bin` |
| `riscv-tools` | a CLI do repositório Tools, instalada pelo `uv tool` a partir do commit que o workflow escolhe (`TOOLS_COMMIT`), com as dependências nas versões do `uv.lock` daquele commit; o `.tag` dela tem duas linhas, o commit e depois a versão da release cuja tag aponta para ele com a data do commit e o commit curto (`1.63.1 2026-12-06 (d043fa2)`) | `/opt/riscv-tools`, executável em `/usr/local/bin` |
| `shellcheck`, `shfmt` e `hadolint` | os executáveis estáticos copiados das imagens oficiais `koalaman/shellcheck`, `mvdan/shfmt` e `hadolint/hadolint`, na release mais recente de cada um | `/usr/local/bin` |
| Guias de contribuição | a pasta `contributing/` da `main` de `insper-riscv/.github`, com os guias em `pt-br/` e `en/` e as configurações de referência de cada linguagem em `referencias/<linguagem>/`; o `.tag` tem o commit e depois a data dele | `/opt/org-guides` |

O `gcc` e o `g++` do host também estão na imagem. O backend LLVM liga com o `gcc` o executável que elabora, e o cocotb é compilado com o `g++` no `arm64`, onde não tem wheel para Linux; o `uv sync` de cada projeto o compila lá também. A imagem não tem o comando `pip` no `PATH`; um projeto instala o restante das suas dependências com `uv sync`, que encontra este Python em vez de baixar outro.

As ferramentas de análise estática ficam num ambiente próprio e não enxergam as dependências de um projeto. O `pylint`, o `pyright` e o `deptry` de um projeto continuam rodando com `uv run`, no ambiente dele.

O Python é fixado em 3.14 porque o cocotb mais recente, o 2.1.0, suporta o Python até a versão 3.14, e é por isso que os projetos exigem essa versão (`>=3.14,<3.15`). Um Python mais novo espera um cocotb que o suporte. A série está escrita só em `PYTHON_VERSION`: a conferência do `Dockerfile` a lê de lá, e o workflow `CI images` compara a versão exata que o plano leu dele. Outro minor muda `PYTHON_VERSION` e `COCOTB_VERSION`, e o GDB da `base-gcc` precisa ser reconstruído para ele.

Também vêm do Ubuntu `git`, `make`, `curl`, `jq` e `ca-certificates` (o checkout de um workflow, os Makefiles dos projetos, os instaladores, o `tclsh` do pacote `tcl`, com que os testes do `riscv-tools` rodam os scripts Tcl do Quartus, a leitura de JSON por scripts como a agregação dos resultados formais e os certificados com que `curl` e `git` verificam servidores HTTPS), a biblioteca `libglib2.0-0t64`, que as ferramentas de linha de comando de um Quartus montado do host usam e a imagem base do Ubuntu não traz, as bibliotecas que o GHDL liga (`libgnat-14`, `libllvm21`, `zlib1g-dev`, `libedit2`) as que o Yosys liga (`libreadline8t64`, `libtcl8.6`, `libffi8`), a `libgmp10`, que o `yices-smt2` liga, e a `libstdc++6` e a `libgcc-s1`, o runtime de C++.

### 1.1. O que se atualiza sozinho e o que é fixo

| Item | Versão | Muda quando |
| :--- | :--- | :--- |
| GHDL, Yosys, SBY | as da `base-ghdl` e da `base-yosys` | essas imagens ganham uma versão nova (automático) |
| Plugin GHDL do Yosys | a release `ghdl-v6.x.y` mais recente | sai uma release dessa série (automático, consultado todo dia) |
| Yices, Bitwuzla | as da `base-yices` e da `base-bitwuzla` | essas imagens ganham uma versão nova (automático) |
| `uv` | a release estável mais recente da série 0 | o `uv` lança uma versão nova (automático, consultado todo dia) |
| Python | o patch mais recente do 3.14 que o `uv` da imagem conhece | sai um `uv` novo (automático); o minor é o de `PYTHON_VERSION` |
| cocotb e `click` | 2.1.0 e 8.5.1, fixos | `COCOTB_VERSION` ou `CLICK_VERSION` é editado |
| Ferramentas de análise estática | a release mais recente da major de cada uma, fixada em `static-analysis.txt` | sai uma release dessa major (automático, consultado todo dia); outra major é escolhida editando o arquivo |
| `riscv-tools` | a release estável mais recente do Tools (`vX.Y.Z`), publicada depois que o workflow `ci` (os testes e a análise estática) passou | o Tools publica uma release (automático, o `Tools watch` consulta a cada 20 minutos) |
| `shellcheck`, `shfmt`, `hadolint` | a release mais recente de cada um, sem versão fixada | sai uma release de qualquer um deles (automático, consultado todo dia) |
| Guias de contribuição | a ponta da `main` de `insper-riscv/.github` | um commit novo nessa `main` (automático, o `Org guides watch` consulta a cada 30 minutos) |
| Os demais pacotes do Ubuntu | o que o Ubuntu 26.04 tem quando a imagem é construída | a imagem é reconstruída por outro motivo |

A imagem é construída quando muda algo que a tag de combinação nomeia (seção 2). Uma major nova em `static-analysis.txt` ou outra série em `GHDL_YOSYS_PLUGIN_SERIES`, no `Dockerfile`, entram nisso no run seguinte. As versões de Python, cocotb e `click` estão só nos rótulos, então editar `COCOTB_VERSION` ou `CLICK_VERSION` pede um run manual com `from_level` em `vhdl`.

O commit dos guias e as versões do `shellcheck`, do `shfmt` e do `hadolint` também ficam só nos rótulos, porque a tag de combinação está perto do limite de 128 caracteres. O `plan-vhdl` compara cada um com o rótulo da `ci-vhdl:latest` e constrói a imagem quando algum difere. Quando a `main` do `.github` muda, o `Org guides watch` dispara o `CI images` com `from_level` em `vhdl`, com as mesmas regras de fila e de espera depois de uma falha que o `Tools watch`.

Quando o Tools publica uma release, o `Tools watch` dispara o `CI images` com `from_level` em `vhdl`, o que reconstrói os quatro níveis. Ele compara a `latest` com a release mais recente, então também desfaz um run manual com `tools_commit` mais antigo em cerca de 20 minutos, ou depois de três horas se um run do `CI images` falhou há menos tempo que isso. Enquanto um `CI images` está na fila ou em execução, ele não dispara.

## 2. Publicação

| Item | Valor |
| :--- | :--- |
| Receita | `docker/ci/vhdl/Dockerfile` |
| Workflow | `CI images`, jobs `plan-vhdl` e `vhdl` |
| Tags | `latest`, `sha-<commit do Infra>`, `ghdl-<versão>-yosys-<versão>-sby-<versão>-yices-<versão>-bitwuzla-<versão>-tools-<versão>-uv-<versão>-sa-<hash>-plugin-<versão>` |
| Rótulos | `ghdl.commit`, `yosys.commit`, `sby.commit`, `yices.commit`, `bitwuzla.commit`, `tools.commit`, `tools.version`, `uv.version`, `python.version`, `cocotb.version`, `click.version`, `static-analysis.versions`, `ghdl-yosys-plugin.commit`, `org-guides.commit`, `shellcheck.version`, `shfmt.version` e `hadolint.version`; os quatro últimos vêm do `Dockerfile` e passam para os níveis de cima |
| Agenda | todo dia, 03:00 UTC, e quando `GHDL image`, `Yosys image`, `Yices image` ou `Bitwuzla image` termina (o primeiro nível do `CI images`), e quando o `Tools watch` ou o `Org guides watch` dispara |

O `uv` é o único componente sem imagem nossa. Todo run usa a release estável mais recente da série definida em `UV_SERIES` (`0`), ou o campo `uv_version` de um run manual. A versão entra na tag de combinação, então um run para uma versão já publicada não monta nada, e um `uv` novo é pego pelo primeiro run depois do lançamento.

Cada `<versão>` da tag é a da release do componente, lida da tag que aponta para o commit fixado (`v0.70`, `1.8.12`, `Yices-2.6.5` ou `yices-2.7.0`, sempre sem o prefixo). Quando o commit não é uma release (Spike, Sail, GTKWave e ACT4 seguem uma branch), entram os 7 primeiros caracteres do commit.

O `<hash>` da tag resume as versões das ferramentas de análise estática resolvidas no run, então uma release nova de qualquer uma delas gera uma combinação nova.

Antes de publicar, o workflow confere que o commit que cada componente deixou na imagem (o arquivo `.tag`) é o que foi fixado para ele.

## 3. Execução manual

| Campo | Significado |
| :--- | :--- |
| `confirm` | o valor do secret `IMAGE_PUBLISH_SECRET` |
| `from_level` | o nível a partir do qual reconstruir (`vhdl`, `elf`, `act4` ou `devtools`): ele e os de cima são reconstruídos, os de baixo são reaproveitados |
| `uv_version` | a versão do `uv`; vazio, a estável mais recente da série |
| `tools_commit` | o commit do Tools (hash completo); vazio, o da release mais recente do Tools |

## 4. Construindo localmente

```bash
docker build -f docker/ci/vhdl/Dockerfile -t ci-vhdl \
  --build-arg GHDL_IMAGE=base-ghdl --build-arg YOSYS_IMAGE=base-yosys \
  --build-arg YICES_IMAGE=base-yices --build-arg BITWUZLA_IMAGE=base-bitwuzla \
  --build-arg UV_VERSION="$(git ls-remote --tags --refs https://github.com/astral-sh/uv '0.*' | sed 's|.*refs/tags/||' | grep -E '^0\.[0-9]+\.[0-9]+$' | sort -V | tail -n 1)" .
```

| Argumento | Padrão | Significado |
| :--- | :--- | :--- |
| `BASE_IMAGE` | `ubuntu:26.04` | imagem base (multi-arquitetura) |
| `GHDL_IMAGE` | `base-ghdl:latest` | de onde vem o GHDL |
| `YOSYS_IMAGE` | `base-yosys:latest` | de onde vêm o Yosys e o SBY |
| `GHDL_YOSYS_PLUGIN_REF` | vazio (a release `ghdl-v6.x.y` mais recente) | commit ou tag do plugin do GHDL a compilar |
| `YICES_IMAGE` | `base-yices:latest` | de onde vem o Yices |
| `BITWUZLA_IMAGE` | `base-bitwuzla:latest` | de onde vem o Bitwuzla |
| `GHDL_YOSYS_PLUGIN_SERIES` | `6` | série `ghdl-v<série>.N.P` do plugin do GHDL |
| `GHDL_YOSYS_PLUGIN_VERSION` | vazio | versão do plugin gravada no `.tag` dele, quando `GHDL_YOSYS_PLUGIN_REF` é dado |
| `UV_VERSION` | `0.13.13` (só para build local; o workflow passa a release mais recente da série 0) | versão do `uv`; o build falha com uma mensagem se ela vier vazia |
| `STATIC_ANALYSIS_PINS` | vazio (a release mais recente da major de cada ferramenta em `static-analysis.txt`) | versões exatas das ferramentas de análise estática, separadas por espaço |
| `PYTHON_VERSION` | `3.14` | Python instalado pelo `uv` |
| `COCOTB_VERSION` | `2.1.0` | cocotb instalado nele |
| `CLICK_VERSION` | `8.5.1` | `click`, usado pelo `sby` |
| `TOOLS_COMMIT` | `c20e29e7a589f34656de80775cec8145511a47f6` (só para build local; o workflow passa o commit da release mais recente do Tools) | commit do Tools que a imagem instala |
| `TOOLS_VERSION` | vazio | versão da release do Tools gravada no `.tag` do `riscv-tools` |
| `TOOLS_DATE` | vazio | data do commit do Tools gravada no `.tag` do `riscv-tools` |
| `SHELLCHECK_VERSION` | `stable` | tag da imagem `koalaman/shellcheck` de onde vem o `shellcheck` |
| `SHFMT_VERSION` | `latest` | tag da imagem `mvdan/shfmt` de onde vem o `shfmt` |
| `HADOLINT_VERSION` | `latest` | tag da imagem `hadolint/hadolint` de onde vem o `hadolint` |
| `ORG_GUIDES_COMMIT` | vazio (a ponta da `main`) | commit de `insper-riscv/.github` cujo `contributing/` vai para `/opt/org-guides`, gravado no rótulo `org-guides.commit` |

Num build local com `ORG_GUIDES_COMMIT` vazio, o cache do Docker pode reaproveitar uma cópia antiga dos guias; o commit copiado está no `.tag` de `/opt/org-guides`, e `--no-cache` ou o commit passado pegam a ponta atual.

O build imprime uma linha por componente, com a versão e o commit, e falha se o GHDL não roda um projeto VHDL-2008, se o Yosys não carrega o plugin do GHDL e sintetiza um design VHDL por ele, se o Yosys e o `sby` não provam uma propriedade pequena com cada engine (`yices`, `bitwuzla`, `abc bmc3` e `abc pdr`), se o Python não é o 3.14 com cocotb, se o `shellcheck`, o `shfmt` ou o `hadolint` não respondem ou se os guias não trazem as configurações de referência.

## 5. Usos

### 5.1. Verificação formal

O GHDL transforma uma entidade VHDL num netlist Verilog, que o Yosys lê e sobre o qual o SBY prova propriedades. As propriedades são escritas em SystemVerilog em volta do netlist, então o plugin do GHDL para o Yosys não é necessário; ele está na imagem para quem prefere sintetizar direto com `yosys -m ghdl`:

```bash
ghdl -a --std=08 --workdir=work meu_bloco.vhd
ghdl --synth --std=08 --workdir=work --out=verilog meu_bloco > meu_bloco.v
sby -f meu_bloco.sby
```

O arquivo `.sby` informa o modo (`prove` para uma prova ilimitada por indução, `bmc` para uma checagem limitada, `cover` para confirmar que as propriedades não são vazias), a profundidade, o motor (`smtbmc bitwuzla`) e os arquivos. Uma prova que falha grava uma forma de onda do contraexemplo ao lado do log.

---

Copyright 2026 Insper. Licenciado sob a [Apache License, Version 2.0](../../../LICENSE).
