# Changelog

🌐 [Português](CHANGELOG.md) · [English](CHANGELOG.en.md)

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). The version is the one in `pyproject.toml`, and each published version gets the tag `v<version>`.

## 1. Unreleased

### 1.1. Added

- `Recipes` workflow: builds the changed recipe on the pull request (dry-run) and publishes it on the merge; `.github/scripts/recipe-workflows.table` says which file affects which image.
- Two-step publication (`candidate`, check of the published image, `latest`) and the tag `previous` for the rollback.
- `Failure alert` workflow, which opens an Issue when a scheduled workflow fails.
- `Glibc image` failed on 12/21 because the kernel tag `v7.4` already existed but the signed `sha256sums.asc` did not list its tarball yet; the rule of `kernel-tag.sh` avoids it.
- `kernel-tag.sh`, `pick-image.sh`, `image-publish.sh`, `failure-alert.sh` and `recipe-workflows.sh`, each with a self-test, and the `selftests` workflow.
- `CI images` builds, in the pull request and without publishing, the levels whose recipes or scripts change, and rebuilds on merge from the lowest level changed (`ci-levels.sh`, `ci-from.sh`, `ci-decide.sh` and the `ci-scripts-selftest` selftest).
- `SECURITY.md`, `CODEOWNERS` and this changelog.
- Offline tests of the `ci-plan` action.
- Procedure to roll back a published image in `docs/*/docker/README.md`.

### 1.2. Changed

- The `lint` and `tree` gate runs on the `latest` of `ci-vhdl` or, if it is broken, on `previous`; `actionlint` and `yamllint` come from `uv.lock`, with a pinned version.
- `Glibc image` only accepts the kernel tag whose tarball is in the signed list `sha256sums.asc`.
- The package cleanup also keeps what the tag `previous` reaches.
- The missing-library check (`ldd`) of `CI images`, `ci-act4` and `dev_tools` now fails for real: `!` had no effect under `set -e`.
- `CODEOWNERS` now names the `@insper-riscv/maintainers` team as owner instead of a user.
- `scripts/cleanup-images.sh` only accepts known package names.
- The recipe steps that used `sh` now use `bash`.

---

Copyright 2026 Insper. Licensed under the [Apache License, Version 2.0](LICENSE).
