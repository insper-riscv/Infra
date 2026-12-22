# Changelog

🌐 [Português](CHANGELOG.md) · [English](CHANGELOG.en.md)

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). The version is the one in `pyproject.toml`, and each published version gets the tag `v<version>`.

## 1. Unreleased

### 1.1. Added

- `.github/dependabot.yml` for `github-actions`, `docker` and `uv`.
- Keyless `cosign` signature, SBOM and provenance attestations on every published image (`sign-image`), and how to verify them in `docs/*/docker/README.md`.
- `SECURITY.md`, `CODEOWNERS` and this changelog.
- Offline tests of the `ci-plan` action.
- `selftests` workflow, which runs every `test-*.sh` of `.github/scripts` on the pull request (the `green-commit` and Sail selftests and the ones to come), and the `libs-build-threads.sh` and `libs-set-act4.sh` tests in `libs-build-test`.
- `workflows` input of the `ci-plan` action and the section on the `CI: Gate` aggregator job in `docs/*/REPOSITORY.md`.
- Procedure to roll back a published image in `docs/*/docker/README.md`.

### 1.2. Changed

- The Python dependencies of the images go in with `--require-hashes`; `riscv-tools` lives in an environment at `/opt/riscv-tools/venv`.
- OpenOCD follows the newest `master` commit whose `snapshot` workflow is green, and GTKWave the newest `lts` commit at least 7 days old.
- The `riscv-arch-test` checkout of `ci-act4` is read-only (`1777` directories).
- The package cleanup keeps the signatures, SBOMs and attestations of the images it keeps.
- `CODEOWNERS` now names the `@insper-riscv/maintainers` team as owner instead of a user.
- `scripts/cleanup-images.sh` only accepts known package names.
- The recipe steps that used `sh` now use `bash`.
- `ci-plan` only accepts the approval artifact from a run of the `ci` workflow with `success` and the same workflow file as `main`.

---

Copyright 2026 Insper. Licensed under the [Apache License, Version 2.0](LICENSE).
