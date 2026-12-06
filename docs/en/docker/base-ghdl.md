# base-ghdl

`ghcr.io/<organization>/base-ghdl` holds only GHDL, in `/opt/ghdl`. [`ci-vhdl`](ci-vhdl.md) copies that directory. The overview of the images is in [README.md](README.md).

## 1. What it holds

| Item | Detail |
| :--- | :--- |
| GHDL | LLVM backend, built from source, in `/opt/ghdl` |
| `/opt/ghdl/.tag` | two lines. The first is the commit of `ghdl/ghdl` the install was built from, and the second is the version, the date of the commit and the short commit (`6.1.0 2026-11-27 (4422d60)`): the version of the release whose tag points at the commit, or the one the commit declares in `configure` when it is not a release |

The LLVM backend runs on `amd64` and `arm64`, unlike `mcode`, which is x86 only; the two architectures must run the same simulator. With this backend `ghdl -r` needs a prior `ghdl -e` (or `ghdl --elab-run`). GHDL links against `libgnat`, `libllvm`, `zlib1g` and `libedit2`, installed in `ci-vhdl`.

## 2. Publication

| Item | Value |
| :--- | :--- |
| Recipe | `docker/base/ghdl/Dockerfile` |
| Workflow | `GHDL image` |
| Tags | `<commit>` and `latest` |
| Labels | `ghdl.commit` and `ghdl.version`, besides the `org.opencontainers.image.*` ones described in [README.md](README.md) |
| Schedule | every day, 03:00 UTC |
| Platforms | `linux/amd64` and `linux/arm64` |

The workflow takes the commit of the latest release of the `6.x.y` series of GHDL; moving to another series is an edit of `SERIES` in the workflow. The scheduled run builds only if the image for that commit does not exist.

## 3. Manual run

| Field | Meaning |
| :--- | :--- |
| `confirm` | the value of the `IMAGE_PUBLISH_SECRET` secret |
| `commit` | the commit to build; empty, the one of the latest `6.x.y` release |
| `force` | rebuild and republish even if the image for that commit exists |

## 4. Building locally

```bash
docker build -f docker/base/ghdl/Dockerfile -t base-ghdl \
  --build-arg GHDL_COMMIT="$(git ls-remote https://github.com/ghdl/ghdl 'refs/tags/v6.1.0' 'refs/tags/v6.1.0^{}' | tail -n 1 | cut -f1)" .
```

| Argument | Default | Meaning |
| :--- | :--- | :--- |
| `BASE_IMAGE` | `ubuntu:26.04` | base image (multi-architecture) |
| `GHDL_COMMIT` | none | the commit of `ghdl/ghdl` to build |
| `GHDL_VERSION` | empty | the release version, on line 2 of the `.tag`; empty, the version the commit declares in `configure` |

---

Copyright 2026 Insper. Licensed under the [Apache License, Version 2.0](../../../LICENSE).
