# Documentação da Infra

🌐 [Português](../pt-br/README.md) · [English](../en/README.md)

## 1. Imagens Docker

| Documento | Assunto |
| :--- | :--- |
| [Visão geral](docker/README.md) | Níveis, tags, uso, atualização, publicação e limpeza |
| [ci-vhdl](docker/ci-vhdl.md) | Imagem dos testes VHDL |
| [ci-elf](docker/ci-elf.md) | Imagem para gerar e rodar ELFs |
| [libs-build](docker/libs-build.md) | Bibliotecas C e C++ sob demanda |
| [ci-act4](docker/ci-act4.md) | Imagem da certificação ACT4 |
| [ci-flutter](docker/ci-flutter.md) | Imagem do CI do PlatformApp |
| [dev_tools](docker/dev-tools.md) | Imagem do Dev Container |
| [base-ghdl](docker/base-ghdl.md) | GHDL |
| [base-yosys](docker/base-yosys.md) | Yosys e SBY |
| [base-yices](docker/base-yices.md) | Solver Yices |
| [base-bitwuzla](docker/base-bitwuzla.md) | Solver Bitwuzla |
| [base-gcc](docker/base-gcc.md) | GCC RISC-V |
| [base-picolibc](docker/base-picolibc.md) | Biblioteca C picolibc |
| [base-glibc](docker/base-glibc.md) | GCC de Linux com glibc |
| [base-rust](docker/base-rust.md) | Toolchain do Rust |
| [base-spike](docker/base-spike.md) | Simulador Spike |
| [base-sail](docker/base-sail.md) | Modelo Sail |
| [base-gtkwave](docker/base-gtkwave.md) | GTKWave |

## 2. Instalação numa máquina

| Documento | Assunto |
| :--- | :--- |
| [Instalação manual](manual/README.md) | Ordem dos guias e o que é comum a eles |
| [GCC](manual/GCC_SETUP.md) | GCC RISC-V, GDB e picolibc |
| [Spike](manual/SPIKE_SETUP.md) | Simulador de referência |
| [GHDL](manual/GHDL_SETUP.md) | GHDL com LLVM |
| [Yosys](manual/YOSYS_SETUP.md) | Yosys, SBY e solvers |
| [Python](manual/PYTHON_SETUP.md) | `uv`, Python e cocotb |
| [Sail](manual/SAIL_SETUP.md) | Modelo Sail |
| [ACT4](manual/ACT4_SETUP.md) | Dependências da certificação |
| [GTKWave](manual/GTKWAVE_SETUP.md) | Visualizador de formas de onda |

## 3. Workstation e automação

| Documento | Assunto |
| :--- | :--- |
| [Quartus Prime Lite](QUARTUS_INSTALL.md) | Instalação do Quartus |
| [Runners self-hosted](RUNNER_SETUP.md) | Runners do GitHub Actions |
| [Ações e workflows](REPOSITORY.md) | Pastas, ações compostas e workflows |

Uma workstation com placa segue o guia do Quartus e depois o dos runners, que precisa de Docker porque os jobs rodam nas imagens de CI. Uma workstation sem placa vai direto ao guia dos runners.

---

Copyright 2026 Insper. Licenciado sob a [Apache License, Version 2.0](../../LICENSE).
