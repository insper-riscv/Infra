# Infra

🌐 [Português](README.md) · [English](README.en.md)

A infraestrutura do projeto RV32: as imagens Docker com as ferramentas dos testes, os guias passo a passo para instalar essas ferramentas à mão e o guia para configurar uma workstation, com ou sem placa FPGA, como runners self-hosted do GitHub Actions. Os guias cobrem distros Debian-like (`apt`) e RHEL-like (`dnf`/`yum`).

## 1. Qual guia seguir

| Quero | Leia |
| :--- | :--- |
| Usar as ferramentas sem instalá-las, no CI ou num Dev Container | [Imagens Docker](docs/pt-br/docker/README.md) |
| Instalar as ferramentas direto numa máquina | [Instalação manual](docs/pt-br/manual/README.md) |
| Instalar o Quartus Prime Lite numa workstation | [QUARTUS_INSTALL.md](docs/pt-br/QUARTUS_INSTALL.md) |
| Configurar uma workstation como runners self-hosted (formal, build, certificação, testes simulados e placas FPGA) | [RUNNER_SETUP.md](docs/pt-br/RUNNER_SETUP.md) |

Uma workstation com placa segue o [QUARTUS_INSTALL.md](docs/pt-br/QUARTUS_INSTALL.md) e depois o [RUNNER_SETUP.md](docs/pt-br/RUNNER_SETUP.md), que precisa de Docker porque os jobs rodam nas imagens de CI. Uma workstation sem placa vai direto ao [RUNNER_SETUP.md](docs/pt-br/RUNNER_SETUP.md).

## 2. As imagens

As imagens são de quatro tipos, descritos na [visão geral das imagens](docs/pt-br/docker/README.md), que também tem o arquivo de cada uma.

| Imagem | Contém |
| :--- | :--- |
| `base-*` | uma ferramenta cada: GHDL, Yosys com SBY, Yices, Bitwuzla, GCC RISC-V, picolibc, Spike, Rust, Sail e GTKWave |
| `ci-vhdl` | GHDL, Yosys com SBY, os solvers Yices e Bitwuzla, `uv`, Python, cocotb, ferramentas de análise estática, `shellcheck`, `shfmt`, `hadolint`, os guias de contribuição da organização e `riscv-tools`, para os testes VHDL |
| `ci-elf` | a anterior mais o GCC RISC-V com picolibc, o Spike, o `clang` com a `libclang`, o `clang-format`, o `clang-tidy` e o Rust (da `base-rust`), para gerar ELFs (compilar assembly e C) e rodá-los no Spike |
| `ci-act4` | a anterior mais o Sail e as dependências do ACT4, para a certificação ACT4 |
| `dev_tools` | a anterior mais o GTKWave e o usuário `dev`, para o Dev Container |
| `ci-flutter` | o Flutter estável, o que constrói um aplicativo GTK, `shellcheck`, `shfmt`, `hadolint` e os guias de contribuição, para o CI do PlatformApp (fora da cadeia acima, só `linux/amd64`) |

Toda imagem é publicada em `ghcr.io/insper-riscv` para `linux/amd64` e `linux/arm64`, salvo a `ci-flutter`, e um workflow diário de cada imagem base procura uma versão nova da ferramenta dela.

## 3. O repositório

| Caminho | Conteúdo |
| :--- | :--- |
| `docker/` | a receita (`Dockerfile`) de cada imagem, em `base/` para as ferramentas, `ci/` para os níveis e `dev-tools/` |
| `.github/workflows/` | um workflow por imagem base e o `Flutter image`, o `CI images` para os quatro níveis (`ci-vhdl`, `ci-elf`, `ci-act4` e `dev_tools`), o build compartilhado, o `Tools watch` e o `Org guides watch`, o aviso de receitas alteradas, o `lint`, a conferência da árvore, o autoteste da ação `version-bump` e a limpeza de versões antigas |
| `.github/scripts/` | a escolha do commit mais recente do upstream cujo CI passou e a da versão do Sail, cada uma com o seu autoteste (`test-green-commit.sh` e `test-sail-version.sh`), as versões mais recentes do Rust e a tag da `base-rust`, os nomes de versão e o resumo dos runs |
| `scripts/` | a lista de variantes do GCC, o build das bibliotecas C++ e a limpeza de versões antigas dos pacotes |
| `tests/` | os testes da ação `version-bump` |
| `pyproject.toml` e `uv.lock` | o ambiente dos testes e das ferramentas de Python dos guias (`dulwich`, `pytest`, `pylint`, `pyright`, `deptry` e `ruff`) |
| `docs/` | os guias, em `en/` e `pt-br/` |

## 4. Ações compostas e workflows de CI dos repositórios

Os repositórios do projeto reutilizam três ações compostas deste repositório, em `.github/actions/`.

| Ação | O que faz | Entradas | Saídas |
| :--- | :--- | :--- | :--- |
| `ci-plan` | Resolve as imagens de CI (sempre a tag `latest`) e diz, para cada trabalho caro que o chamador declara, se o resultado de uma execução anterior pode ser reaproveitado | `gates`, uma linha `nome\|imagem\|caminhos` por trabalho, e `token` | `images` e `gates`, em JSON, com `key`, `artifact` e `skip` por trabalho |
| `host-dns` | Descobre os DNS do runner e devolve a lista TOML que o build das imagens usa na seção `[dns]` do BuildKit, sem os de loopback e com 1.1.1.1 e 8.8.8.8 no fim | nenhuma | `nameservers` |
| `version-bump` | Falha o pull request que muda o repositório sem subir a versão do `pyproject.toml` e do `uv.lock`, lendo o repositório com a biblioteca `dulwich` pelo `uv run --script` (a ação instala o `uv` quando falta) | `base`, a ref já buscada (`origin/main`), e `exempt`, globs de caminhos isentos | nenhuma |

Regras do `ci-plan`:

- A imagem de um trabalho é `ci-vhdl`, `ci-elf`, `ci-act4` ou `dev_tools`. A chave junta o digest atual da `latest` dela com os arquivos dos caminhos (`!` exclui; sem caminho incluído, a árvore inteira).
- O job que passa envia um artefato com o nome `artifact`; sem ele nada é reaproveitado.
- Nada é pulado em run agendado, manual ou com debug logging, quando o digest não pode ser lido anonimamente ou quando o artefato veio de um fork.

O `version-bump` não exige a versão quando a base não tem `pyproject.toml` ou quando só mudam ponteiros de submódulo e caminhos isentos, que por padrão são `docs/**`, `**/*.md`, `LICENSE`, `AUTHORS*`, `CITATION.cff`, `codeclone.baseline.json` e `.github/**`. O workflow `version-bump-selftest.yml` roda a ação desta branch num runner hospedado, com o `uv` do runner e sem ele, antes de qualquer mudança chegar aos repositórios que a usam como check obrigatório.

O workflow `tools-watch.yml` dispara a reconstrução das imagens quando o Tools publica uma versão nova, e os repositórios passam a usar a imagem nova sem nenhuma edição. Ele não dispara enquanto um `CI images` está na fila ou rodando, nem por três horas depois de uma execução que falhou. O build das imagens resolve nomes primeiro pelos DNS do runner e depois por 1.1.1.1 e 8.8.8.8; a variável `BUILD_DNS`, uma lista TOML como `["1.1.1.1"]`, substitui essa lista. Os repositórios chamam as ações por `insper-riscv/Infra/.github/actions/<ação>@main`.

## 5. Contribuindo

- [CONTRIBUTING.md](CONTRIBUTING.md): as regras de contribuição e a verificação antes de abrir um Pull Request.
- [AUTHORS.md](AUTHORS.md): os autores com commits no repositório.
- [CITATION.cff](CITATION.cff): os metadados para citar o software.

---

Copyright 2026 Insper. Licenciado sob a [Apache License, Version 2.0](LICENSE).
