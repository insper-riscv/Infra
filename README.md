# Infra

🌐 [Português](README.md) · [English](README.en.md)

A infraestrutura do projeto Insper RISC-V: as imagens Docker com as ferramentas de teste e os guias para montar uma máquina com elas.

## 1. O que há aqui

### 1.1. Imagens para usar

| Imagem | Para que serve |
| :--- | :--- |
| `ci-vhdl` | Testes VHDL, com GHDL, Yosys, solvers, cocotb e verificadores de código |
| `ci-elf` | A anterior mais GCC RISC-V, GCC de Linux com glibc, Spike, `clang` e Rust, para gerar e rodar ELFs |
| `ci-act4` | A anterior mais o Sail, para a certificação ACT4 |
| `dev_tools` | A anterior mais o GTKWave, para o Dev Container |
| `ci-flutter` | Flutter para o CI do PlatformApp, separada das outras |

A `ci-elf`, a `ci-act4` e a `dev_tools` trazem pré-compiladas, por padrão, só as bibliotecas C, C++ e Rust de `rv32i/ilp32`. As das outras variantes são geradas na primeira vez que o projeto as pede, com o comando `riscv-tools build-libs`, e reaproveitadas do cache em `build/libs`. Gerar as de C e C++ leva cerca de 2 minutos.

### 1.2. Imagens de base

| Imagens | Para que servem |
| :--- | :--- |
| `base-ghdl`, `base-yosys` | Simulador VHDL e ferramentas de síntese e prova formal |
| `base-yices`, `base-bitwuzla` | Solvers usados nas provas formais |
| `base-gcc`, `base-glibc`, `base-picolibc`, `base-picolibc-rv64`, `base-rust` | Compiladores e bibliotecas C para RISC-V |
| `base-spike`, `base-sail` | Modelos de referência do RISC-V |
| `base-gtkwave` | Visualizador de formas de onda |

As imagens são publicadas em `ghcr.io/insper-riscv` para `linux/amd64` e `linux/arm64`. A `ci-flutter` sai só para `linux/amd64`.

### 1.3. Guias e automação

| Item | O que traz |
| :--- | :--- |
| [Instalação manual](docs/pt-br/manual/README.md) | Passo a passo de cada ferramenta, para distros com `apt` ou `dnf` |
| [Quartus Prime Lite](docs/pt-br/QUARTUS_INSTALL.md) | Instalação numa workstation com placa FPGA |
| [Runners self-hosted](docs/pt-br/RUNNER_SETUP.md) | Configuração de uma workstation para o GitHub Actions |
| [Ações e workflows](docs/pt-br/REPOSITORY.md) | Ações compostas e workflows que constroem as imagens |

## 2. Como usar e testar

Para abrir uma imagem com o diretório atual montado:

```bash
docker run --rm -it -v "$PWD:/workspace" ghcr.io/insper-riscv/ci-vhdl:latest
```

Para testar este repositório, rode na raiz dele, dentro dessa imagem:

```bash
git config --global --add safe.directory /workspace
uv sync --frozen
riscv-tools --root . check-tree --kind infra
PATH="$PWD/.venv/bin:$PATH" riscv-tools --root . check-guides
uv run --frozen pytest tests
```

## 3. Por onde começar

| Quero | Leia |
| :--- | :--- |
| Usar as ferramentas sem instalar nada | [Imagens Docker](docs/pt-br/docker/README.md) |
| Gerar as bibliotecas C e C++ de outra variante | [libs-build](docs/pt-br/docker/libs-build.md) |
| Instalar as ferramentas na minha máquina | [Instalação manual](docs/pt-br/manual/README.md) |
| Transformar uma workstation em runner | [Runners self-hosted](docs/pt-br/RUNNER_SETUP.md) |
| Contribuir com este repositório | [Guia de contribuição](CONTRIBUTING.md) |
| Ver todos os documentos | [Índice da documentação](docs/pt-br/README.md) |

## 4. Licença

Os autores estão em [AUTHORS.md](AUTHORS.md) e os metadados de citação em [CITATION.cff](CITATION.cff).

---

Copyright 2026 Insper. Licenciado sob a [Apache License, Version 2.0](LICENSE).
