# Changelog

🌐 [Português](CHANGELOG.md) · [English](CHANGELOG.en.md)

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). The version is the one in `pyproject.toml`, and each published version gets the tag `v<version>`.

## 1. Unreleased

### 1.1. Added

- `.github/dependabot.yml` for `github-actions`, `docker` and `uv`.
- `SECURITY.md`, `CODEOWNERS` and this changelog.
- Offline tests of the `ci-plan` action.
- Procedure to roll back a published image in `docs/*/docker/README.md`.

### 1.2. Changed

- `CODEOWNERS` now names the `@insper-riscv/maintainers` team as owner instead of a user.
- `scripts/cleanup-images.sh` only accepts known package names.
- The recipe steps that used `sh` now use `bash`.

---

Copyright 2026 Insper. Licensed under the [Apache License, Version 2.0](LICENSE).
