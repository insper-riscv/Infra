# ci-flutter

`ghcr.io/<organisation>/ci-flutter` holds the stable Flutter with what builds a GTK desktop application for Linux. It serves the CI of PlatformApp and is not part of the chain of VHDL images. The overview of the images is in [README.md](README.md).

## 1. Contents

| Item | Detail |
| :--- | :--- |
| Flutter | the stable release, in `/opt/flutter`, with the Linux desktop artifacts already downloaded |
| `/opt/flutter/.tag` | the version of Flutter |
| Build tools | `clang`, `cmake`, `ninja`, `pkg-config` and the GTK 3 headers |
| User | `flutter`, UID 1001, the one of the GitHub runners, and GID 1001 |

The image exists for `linux/amd64` only.

## 2. Publishing

| Item | Value |
| :--- | :--- |
| Recipe | `docker/ci/flutter/Dockerfile` |
| Workflow | `Flutter image` |
| Tags | `<Flutter version>` and `latest` |
| Label | `flutter.version` |
| Schedule | every day, 03:20 UTC |

The workflow builds only when the latest stable release has no image yet. The Flutter archive is checked against the sha256 the release list itself publishes.

## 3. Running by hand

| Field | Meaning |
| :--- | :--- |
| `confirm` | the value of the secret `IMAGE_PUBLISH_SECRET` |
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

---

Copyright 2026 Insper. Licensed under the [Apache License, Version 2.0](../../../LICENSE).
