# ci-flutter

`ghcr.io/<organization>/ci-flutter` holds the stable Flutter with what builds a GTK desktop application for Linux. It serves the CI of PlatformApp and is not part of the chain of VHDL images. The overview of the images is in [README.md](README.md).

## 1. Contents

| Item | Detail |
| :--- | :--- |
| Flutter | the stable release, in `/opt/flutter`, with the Linux desktop artifacts already downloaded |
| `/opt/flutter/.tag` | the version of Flutter |
| Build tools | `clang`, `cmake`, `ninja`, `pkg-config` and the GTK 3 headers |
| Lint tools | `shellcheck`, `shfmt` and `hadolint`, static executables copied from the official images `koalaman/shellcheck`, `mvdan/shfmt` and `hadolint/hadolint`, at the latest release of each, in `/usr/local/bin` |
| Contribution guides | the `contributing/` folder of the `main` of `insper-riscv/.github`, in `/opt/org-guides`, with its commit and date in the `.tag` |
| User | `flutter`, UID 1001, the one of the GitHub runners, and GID 1001 |

The image exists for `linux/amd64` only: `Flutter image` calls `build-image.yml` with `arm64: false`, because Flutter does not publish the Linux SDK for arm64.

## 2. Publishing

| Item | Value |
| :--- | :--- |
| Recipe | `docker/ci/flutter/Dockerfile` |
| Workflow | `Flutter image` |
| Tags | `<Flutter version>` and `latest` |
| Labels | `flutter.version`, and from the `Dockerfile` `org-guides.commit`, `shellcheck.version`, `shfmt.version` and `hadolint.version` |
| Schedule | every day, 03:20 UTC, and when `Org guides watch` dispatches it |

The workflow builds when the latest stable release has no image yet, or when the tip of the `main` of `.github` or the latest release of `shellcheck`, `shfmt` or `hadolint` differs from the label of `ci-flutter:latest`. The Flutter archive is checked against the sha256 the release list itself publishes.

## 3. Running by hand

| Field | Meaning |
| :--- | :--- |
| `force` | rebuilds and republishes even if the image of the version exists |

## 4. Using it

In the application folder, the folder's user being the one of UID 1001:

```bash
docker run --rm -v "$PWD":/workspace ghcr.io/insper-riscv/ci-flutter:latest flutter test
```

## 5. Building locally

```bash
docker build -f docker/ci/flutter/Dockerfile -t ci-flutter .
```

| Argument | Default | Meaning |
| :--- | :--- | :--- |
| `BASE_IMAGE` | `ubuntu:26.04` | base image (multi-architecture) |
| `FLUTTER_VERSION` | empty (the latest stable release) | stable Flutter version |
| `FLUTTER_SHA256` | empty (the `sha256` the release list publishes for the version) | `sha256` of the Flutter package |
| `SHELLCHECK_VERSION` | `stable` | tag of the `koalaman/shellcheck` image `shellcheck` comes from |
| `SHFMT_VERSION` | `latest` | tag of the `mvdan/shfmt` image `shfmt` comes from |
| `HADOLINT_VERSION` | `latest` | tag of the `hadolint/hadolint` image `hadolint` comes from |
| `ORG_GUIDES_COMMIT` | empty (the tip of `main`) | commit of `insper-riscv/.github` whose `contributing/` goes to `/opt/org-guides` |

---

Copyright 2026 Insper. Licensed under the [Apache License, Version 2.0](../../../LICENSE).
