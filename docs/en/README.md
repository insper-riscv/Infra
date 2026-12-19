# Infra documentation

🌐 [Português](../pt-br/README.md) · [English](../en/README.md)

## 1. Docker images

| Document | Subject |
| :--- | :--- |
| [Overview](docker/README.md) | Levels, tags, use, updates, publishing and cleanup |
| [ci-vhdl](docker/ci-vhdl.md) | Image of the VHDL tests |
| [ci-elf](docker/ci-elf.md) | Image to build and run ELFs |
| [libs-build](docker/libs-build.md) | C and C++ libraries on demand |
| [ci-act4](docker/ci-act4.md) | Image of the ACT4 certification |
| [ci-flutter](docker/ci-flutter.md) | Image of the CI of PlatformApp |
| [dev_tools](docker/dev-tools.md) | Image of the Dev Container |
| [base-ghdl](docker/base-ghdl.md) | GHDL |
| [base-yosys](docker/base-yosys.md) | Yosys and SBY |
| [base-yices](docker/base-yices.md) | Yices solver |
| [base-bitwuzla](docker/base-bitwuzla.md) | Bitwuzla solver |
| [base-gcc](docker/base-gcc.md) | RISC-V GCC |
| [base-picolibc](docker/base-picolibc.md) | picolibc C library |
| [base-glibc](docker/base-glibc.md) | Linux GCC with glibc |
| [base-rust](docker/base-rust.md) | Rust toolchain |
| [base-spike](docker/base-spike.md) | Spike simulator |
| [base-sail](docker/base-sail.md) | Sail model |
| [base-gtkwave](docker/base-gtkwave.md) | GTKWave |

## 2. Installation on a machine

| Document | Subject |
| :--- | :--- |
| [Manual installation](manual/README.md) | Order of the guides and what they share |
| [GCC](manual/GCC_SETUP.md) | RISC-V GCC, GDB and picolibc |
| [Spike](manual/SPIKE_SETUP.md) | Reference simulator |
| [GHDL](manual/GHDL_SETUP.md) | GHDL with LLVM |
| [Yosys](manual/YOSYS_SETUP.md) | Yosys, SBY and solvers |
| [Python](manual/PYTHON_SETUP.md) | `uv`, Python and cocotb |
| [Sail](manual/SAIL_SETUP.md) | Sail model |
| [ACT4](manual/ACT4_SETUP.md) | Dependencies of the certification |
| [GTKWave](manual/GTKWAVE_SETUP.md) | Waveform viewer |

## 3. Workstation and automation

| Document | Subject |
| :--- | :--- |
| [Quartus Prime Lite](QUARTUS_INSTALL.md) | Quartus installation |
| [Self-hosted runners](RUNNER_SETUP.md) | GitHub Actions runners |
| [Actions and workflows](REPOSITORY.md) | Folders, composite actions and workflows |

A workstation with a board follows the Quartus guide and then the runner guide, which needs Docker because the jobs run in the CI images. A workstation without a board goes straight to the runner guide.

---

Copyright 2026 Insper. Licensed under the [Apache License, Version 2.0](../../LICENSE).
