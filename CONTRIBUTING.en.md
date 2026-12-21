# Contribution Guide

🌐 [Português](CONTRIBUTING.md) · [English](CONTRIBUTING.en.md)

This document defines the mandatory coding, structural organization, documentation, and verification rules for any contribution to the `Infra` repository.

## 1. Organization Guides

The rules of each language are those of the guides in the [`insper-riscv/.github`](https://github.com/insper-riscv/.github/tree/main/contributing) repository, which apply to every repository of the organization; this document only adds what belongs to `Infra`.

| Language | Where it appears here | Guide |
| :--- | :--- | :--- |
| Dockerfile | `docker/` | [dockerfile.md](https://github.com/insper-riscv/.github/blob/main/contributing/en/dockerfile.md) |
| Bash | `.github/scripts/`, `.github/actions/ci-plan/`, `scripts/`, `tests/*.sh`, `docker/base/glibc/*.sh` and the `RUN` steps of the recipes | [bash.md](https://github.com/insper-riscv/.github/blob/main/contributing/en/bash.md) |
| Markdown | `README`, `CONTRIBUTING`, `AUTHORS` and `docs/` | [markdown.md](https://github.com/insper-riscv/.github/blob/main/contributing/en/markdown.md) |
| Python | `.github/actions/version-bump/check_version_bump.py` and `tests/` | [python.md](https://github.com/insper-riscv/.github/blob/main/contributing/en/python.md) |

The common rules of the organization (language, suppressions, secrets and verification) are in the [index of the guides](https://github.com/insper-riscv/.github/blob/main/contributing/README.en.md) and apply here too.

## 2. Container Standards

| Rule | Specification |
| :--- | :--- |
| Recipes | One image per tool, each in its own `docker/base/<tool>/Dockerfile`, `docker/ci/<level>/Dockerfile` or `docker/dev-tools/Dockerfile` |
| Build | Multi-stage, discarding compilers and sources from the final image |
| User | Unprivileged (non-root) final process with fixed UID/GID in `dev_tools` and `ci-flutter`; the `FROM scratch` images (files only) and the CI images, which run as root inside the job, are left out |
| Versions | Pinned versions of external tools and base images; only the internal `ghcr.io/insper-riscv/*:latest` images (`*_IMAGE` arguments), the majors of `docker/ci/vhdl/static-analysis.txt`, the lint and Rust tools (`SHELLCHECK_VERSION`, `SHFMT_VERSION`, `HADOLINT_VERSION`, `RUST_TOOLCHAIN`, `CARGO_AUDIT_VERSION`, `CARGO_DENY_VERSION` and `CARGO_BINUTILS_VERSION`, with the version recorded in a label), the default of `UV_IMAGE` in `base-gcc` and the copy of the organization guides (`ORG_GUIDES_COMMIT`) float, so the automatic rebuild reaches the levels above |
| Base image | `ubuntu:26.04`, the latest LTS (the same as the `ubuntu-26.04` runners), and not a DHI image (`dhi.io`), because the images install packages with `apt` and the CI ones run as root inside the job |
| `apt` packages | No pinned version (the hadolint `DL3008` is ignored in `.hadolint.yaml`), because the CI images stay on `:latest` and update themselves on every rebuild, without pinning package versions |
| Secrets | Never in image layers or in `ARG`/`ENV`; use build secrets |
| Comments | In **Portuguese**, describing what each step produces |

## 3. Mandatory Verification Before Opening a Pull Request

Any change to code, configuration, or documentation must pass the commands below without errors before submission. The image of a changed recipe must also build, with the command of the "Building locally" section of its page in [docs/en/docker](docs/en/docker/README.md):

```bash
riscv-tools --root . check-tree --kind infra                     # Repository tree
uv sync --frozen                                                 # Project environment
PATH="$PWD/.venv/bin:$PATH" riscv-tools --root . check-guides    # Organization guides (Dockerfile, Bash, Markdown and Python)
uv run pytest tests                                              # Python tests of the repository
```

The `Repository: Tree` job, in its own workflow, checks the repository tree with `riscv-tools check-tree`.

The `lint` workflow has the `CI: Lint`, `Repository: Guides` and `Python: Unit-Test` jobs. The first two check the Dockerfiles, scripts, workflows and Python script with the tools of the organization guides, and every language that `riscv-tools check-guides` covers (Dockerfile, Bash, Markdown and the others in the repository), and the third runs `pytest` over `tests/`, the tests of the `check_version_bump.py` script, of `.dockerignore`, of the on-demand library scripts, of the package cleanup and of the `ci-plan` action. The three jobs first install the environment of `pyproject.toml` with `uv sync --frozen`, which brings the `dulwich` so that pyright and pyrefly resolve the imports of the `version-bump` action script and of the tests. The `Repository: Guides` job also runs `riscv-tools --root . check-names`, which rejects old names.

When adding, renaming, or removing any versioned file, immediately update:
- `.github/workflows/`
- `docs/`
- `README.md`, `README.en.md`, and the affected documentation

---

Copyright 2026 Insper. Licensed under the [Apache License, Version 2.0](LICENSE).
