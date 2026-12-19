# Infra

🌐 [Português](README.md) · [English](README.en.md)

The infrastructure of the Insper RISC-V project: the Docker images with the test tools and the guides to set up a machine with them.

## 1. What is here

### 1.1. Images to use

| Image | What it is for |
| :--- | :--- |
| `ci-vhdl` | VHDL tests, with GHDL, Yosys, solvers, cocotb and code checkers |
| `ci-elf` | The above plus the RISC-V GCC, the Linux GCC with glibc, Spike, `clang` and Rust, to build and run ELFs |
| `ci-act4` | The above plus Sail, for the ACT4 certification |
| `dev_tools` | The above plus GTKWave, for the Dev Container |
| `ci-flutter` | Flutter for the CI of PlatformApp, separate from the others |

`ci-elf`, `ci-act4` and `dev_tools` ship pre-built, by default, only the C, C++ and Rust libraries of `rv32i/ilp32`. Those of the other variants are generated the first time the project asks for them, with the `riscv-tools build-libs` command, and reused from the cache in `build/libs`. Generating the C and C++ ones takes about 2 minutes.

### 1.2. Base images

| Images | What they are for |
| :--- | :--- |
| `base-ghdl`, `base-yosys` | VHDL simulator and the synthesis and formal proof tools |
| `base-yices`, `base-bitwuzla` | Solvers used by the formal proofs |
| `base-gcc`, `base-glibc`, `base-picolibc`, `base-picolibc-rv64`, `base-rust` | Compilers and C libraries for RISC-V |
| `base-spike`, `base-sail` | RISC-V reference models |
| `base-gtkwave` | Waveform viewer |

The images are published to `ghcr.io/insper-riscv` for `linux/amd64` and `linux/arm64`. `ci-flutter` is built for `linux/amd64` only.

### 1.3. Guides and automation

| Item | What it brings |
| :--- | :--- |
| [Manual installation](docs/en/manual/README.md) | Step by step for each tool, for distros with `apt` or `dnf` |
| [Quartus Prime Lite](docs/en/QUARTUS_INSTALL.md) | Installation on a workstation with an FPGA board |
| [Self-hosted runners](docs/en/RUNNER_SETUP.md) | Setup of a workstation for GitHub Actions |
| [Actions and workflows](docs/en/REPOSITORY.md) | Composite actions and the workflows that build the images |

## 2. How to use and test

To open an image with the current directory mounted:

```bash
docker run --rm -it -v "$PWD:/workspace" ghcr.io/insper-riscv/ci-vhdl:latest
```

To test this repository, run at its root, inside that image:

```bash
git config --global --add safe.directory /workspace
uv sync --frozen
riscv-tools --root . check-tree --kind infra
PATH="$PWD/.venv/bin:$PATH" riscv-tools --root . check-guides
uv run --frozen pytest tests
```

## 3. Where to start

| I want to | Read |
| :--- | :--- |
| Use the tools without installing anything | [Docker images](docs/en/docker/README.md) |
| Generate the C and C++ libraries of another variant | [libs-build](docs/en/docker/libs-build.md) |
| Install the tools on my machine | [Manual installation](docs/en/manual/README.md) |
| Turn a workstation into a runner | [Self-hosted runners](docs/en/RUNNER_SETUP.md) |
| Contribute to this repository | [Contribution guide](CONTRIBUTING.en.md) |
| See every document | [Documentation index](docs/en/README.md) |

## 4. License

The authors are in [AUTHORS.en.md](AUTHORS.en.md) and the citation metadata in [CITATION.cff](CITATION.cff).

---

Copyright 2026 Insper. Licensed under the [Apache License, Version 2.0](LICENSE).
