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

The images come in four kinds, described in the [overview of the images](docs/en/docker/README.md), which also has the file of each one.

| Image | Holds |
| :--- | :--- |
| `base-*` | one tool each: GHDL, Yosys with SBY, Yices, Bitwuzla, the RISC-V GCC, picolibc, Spike, Rust, Sail and GTKWave |
| `ci-vhdl` | GHDL, Yosys with SBY, the Yices and Bitwuzla solvers, `uv`, Python, cocotb, static analysis tools, `shellcheck`, `shfmt`, `hadolint`, the contribution guides of the organization and `riscv-tools`, for the VHDL tests |
| `ci-elf` | the above plus the RISC-V GCC with picolibc, Spike, `clang` with `libclang`, `clang-format`, `clang-tidy` and Rust (from `base-rust`), for building ELFs (compiling assembly and C) and running them on Spike |
| `ci-act4` | the above plus Sail and the dependencies of ACT4, for the ACT4 certification |
| `dev_tools` | the above plus GTKWave and the user `dev`, for the Dev Container |
| `ci-flutter` | the stable Flutter, what builds a GTK application, `shellcheck`, `shfmt`, `hadolint` and the contribution guides, for the CI of PlatformApp (outside the chain above, `linux/amd64` only) |

Every image is published to `ghcr.io/insper-riscv` for `linux/amd64` and `linux/arm64`, except `ci-flutter`, and a daily workflow of each base image looks for a new version of its tool.

## 3. The repository

| Path | Content |
| :--- | :--- |
| `docker/` | the recipe (`Dockerfile`) of each image, in `base/` for the tools, `ci/` for the levels and `dev-tools/` |
| `.github/workflows/` | one workflow per base image and `Flutter image`, `CI images` for the four levels (`ci-vhdl`, `ci-elf`, `ci-act4` and `dev_tools`), the shared build, `Tools watch` and `Org guides watch`, the warning about changed recipes, `lint`, the check of the tree, the self-test of the `version-bump` action and the cleanup of old versions |
| `.github/scripts/` | the choice of the latest upstream commit whose CI passed and of the Sail version, each with its own self-test (`test-green-commit.sh` and `test-sail-version.sh`), the latest versions of Rust and the `base-rust` tag, the version names and the summary of the runs |
| `scripts/` | the list of GCC variants, the build of the C++ libraries and the cleanup of old versions of the packages |
| `tests/` | the tests of the `version-bump` action |
| `pyproject.toml` and `uv.lock` | the environment of the tests and of the Python tools of the guides (`dulwich`, `pytest`, `pylint`, `pyright`, `deptry` and `ruff`) |
| `docs/` | the guides, in `en/` and `pt-br/` |

## 4. Composite actions and CI workflows of the repositories

The repositories of the project reuse three composite actions of this repository, in `.github/actions/`.

| Action | What it does | Inputs | Outputs |
| :--- | :--- | :--- | :--- |
| `ci-plan` | Resolves the CI images (always the tag `latest`) and tells, for each expensive job the caller declares, whether the result of an earlier run can be reused | `gates`, one line `name\|image\|paths` per job, and `token` | `images` and `gates`, in JSON, with `key`, `artifact` and `skip` per job |
| `host-dns` | Discovers the DNS resolvers of the runner and returns the TOML list the image build uses in the `[dns]` section of BuildKit, without the loopback ones and with 1.1.1.1 and 8.8.8.8 at the end | none | `nameservers` |
| `version-bump` | Fails the pull request that changes the repository without raising the version in `pyproject.toml` and `uv.lock`, reading the repository with the `dulwich` library through `uv run --script` (the action installs `uv` when it is missing) | `base`, the ref already fetched (`origin/main`), and `exempt`, globs of exempt paths | none |

Rules of `ci-plan`:

- The image of a job is `ci-vhdl`, `ci-elf`, `ci-act4` or `dev_tools`. The key joins the current digest of its `latest` with the files of the paths (`!` excludes; with no path included, the whole tree).
- The job that passes uploads an artifact named as `artifact`; without it nothing is reused.
- Nothing is skipped in a scheduled or manual run or with debug logging, when the digest cannot be read anonymously, or when the artifact came from a fork.

`version-bump` asks for no version when the base has no `pyproject.toml`, or when only submodule pointers and exempt paths changed, which by default are `docs/**`, `**/*.md`, `LICENSE`, `AUTHORS*`, `CITATION.cff`, `codeclone.baseline.json` and `.github/**`. The `version-bump-selftest.yml` workflow runs the action of the branch on a hosted runner, with the `uv` of the runner and without it, before any change reaches the repositories that use it as a required check.

The `tools-watch.yml` workflow triggers the rebuild of the images when Tools publishes a new release, and the repositories use the new image with no edit. It does not dispatch while a `CI images` run is queued or running, nor for three hours after a failed run. The image build resolves names through the DNS of the runner first and then through 1.1.1.1 and 8.8.8.8; the variable `BUILD_DNS`, a TOML list such as `["1.1.1.1"]`, replaces that list. The repositories call the actions as `insper-riscv/Infra/.github/actions/<action>@main`.

## 5. Contributing

- [CONTRIBUTING.en.md](CONTRIBUTING.en.md): the rules of contribution and the verification before opening a Pull Request.
- [AUTHORS.en.md](AUTHORS.en.md): the authors with commits in the repository.
- [CITATION.cff](CITATION.cff): the metadata to cite the software.

---

Copyright 2026 Insper. Licensed under the [Apache License, Version 2.0](LICENSE).
