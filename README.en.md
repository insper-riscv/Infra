# Infra

🌐 [Português](README.md) · [English](README.en.md)

The infrastructure of the RV32 project: the Docker images with the tools of the tests, the step by step guides to install those tools by hand, and the guide to set up a workstation, with or without an FPGA board, as self-hosted GitHub Actions runners. The guides cover Debian-like (`apt`) and RHEL-like (`dnf`/`yum`) distros.

## 1. Which guide to follow

| I want to | Read |
| :--- | :--- |
| use the tools without installing them, in CI or in a Dev Container | [Docker images](docs/en/docker/README.md) |
| install the tools directly on a machine | [Manual installation](docs/en/manual/README.md) |
| install Quartus Prime Lite on a workstation | [QUARTUS_INSTALL.md](docs/en/QUARTUS_INSTALL.md) |
| set up a workstation as self-hosted runners (formal, build, certification, simulated tests and FPGA boards) | [RUNNER_SETUP.md](docs/en/RUNNER_SETUP.md) |

A workstation with a board follows [QUARTUS_INSTALL.md](docs/en/QUARTUS_INSTALL.md) and then [RUNNER_SETUP.md](docs/en/RUNNER_SETUP.md), which needs Docker because the jobs run in the CI images. A workstation without a board goes straight to [RUNNER_SETUP.md](docs/en/RUNNER_SETUP.md).

## 2. The images

The images come in three kinds, described in the [overview of the images](docs/en/docker/README.md), which also has the file of each one.

| Image | Holds |
| :--- | :--- |
| `base-*` | one tool each: GHDL, Yosys with SBY, the RISC-V GCC, picolibc, Spike, Sail and GTKWave |
| `ci-vhdl` | GHDL, Yosys, `uv`, Python and cocotb, for the VHDL tests |
| `ci-elf` | the above plus the RISC-V GCC with picolibc and Spike, for building ELFs (compiling assembly and C) and running them on Spike |
| `ci-act4` | the above plus Sail and the dependencies of ACT4, for the ACT4 certification |
| `dev_tools` | the above plus GTKWave and the user `dev`, for the Dev Container |
| `ci-flutter` | the stable Flutter and what builds a GTK application, for the CI of PlatformApp (outside the chain above, `linux/amd64` only) |

Every image is published to `ghcr.io/insper-riscv` for `linux/amd64` and `linux/arm64`, except `ci-flutter`, and a daily workflow of each base image looks for a new version of its tool.

## 3. The repository

| Path | Content |
| :--- | :--- |
| `docker/` | the recipe (`Dockerfile`) of each image, in `base/` for the tools, `ci/` for the levels and `dev-tools/` |
| `.github/workflows/` | one workflow per image, the shared build, the warning about changed recipes and the cleanup of old versions |
| `.github/scripts/` | the choice of the latest upstream commit whose CI passed, with its test |
| `scripts/` | the cleanup of old versions of the packages |
| `docs/` | the guides, in `en/` and `pt-br/` |

## 4. Composite actions and CI workflows of the repositories

The repositories of the project reuse two composite actions of this repository, in `.github/actions/`.

| Action | What it does |
| :--- | :--- |
| `ci-plan` | Resolves the CI images (always the tag `latest`) and decides, for each expensive job (`formal` and `unit-tests`), whether the result of an earlier run of the same tree can be reused. The digest that `latest` has at the moment of the run goes into the cache key, so a new image never reuses the result of the old one |
| `version-bump` | Fails the pull request that changes the repository without raising the version in `pyproject.toml` and `uv.lock` |

The `tools-watch.yml` workflow triggers the rebuild of the images when Tools publishes a new release, and the repositories use the new image with no edit. It does not dispatch while a `CI images` run is queued or running, nor for three hours after a failed run. The image build resolves names through the public servers 1.1.1.1 and 8.8.8.8, so `apt-get` does not depend on the runner DNS. The repositories call the actions as `insper-riscv/Infra/.github/actions/<action>@main`.

## 5. Contributing

- [CONTRIBUTING.en.md](CONTRIBUTING.en.md): the rules of contribution and the verification before opening a Pull Request.
- [AUTHORS.en.md](AUTHORS.en.md): the authors with commits in the repository.
- [CITATION.cff](CITATION.cff): the metadata to cite the software.

---

Copyright 2026 Insper. Licensed under the [Apache License, Version 2.0](LICENSE).
