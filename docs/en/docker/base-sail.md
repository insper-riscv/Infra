# base-sail

`ghcr.io/<organization>/base-sail` holds the Sail RISC-V model (`sail_riscv_sim`) compiled from one commit of `riscv/sail-riscv`, in `/opt/riscv-foundation/sail`. [`ci-act4`](ci-act4.md) copies that directory. The overview of the images is in [README.md](README.md).

## 1. What it holds

| Item | Detail |
| :--- | :--- |
| `sail_riscv_sim` | the model's executable, statically linked, in `/opt/riscv-foundation/sail/bin` |
| `/opt/riscv-foundation/sail/.tag` | two lines. The first is the commit of `sail-riscv`, and the second is the release number the commit declares, the date of the commit and its short commit (`0.16 2026-11-03 (dc286e6)`) |

The build fetches the commit by its hash, downloads the Sail compiler that commit requires (`cmake/sail_required_version.txt`, the binary release of `rems-project/sail` for the build's architecture), checks the downloaded package with `sha256sum` against the SHA-256 of the build argument of the architecture or, without it, against the digest GitHub publishes for the asset in the releases API, and compiles the model with CMake and Ninja, the way the upstream compiles its release. It then checks that `sail_riscv_sim --version` prints the release number the commit declares in `cmake/project_version.cmake`, which is the value ACT4 compares with its own requirement, and that the executable has no missing library. Any mismatch fails the build.

## 2. Publication

| Item | Value |
| :--- | :--- |
| Recipe | `docker/base/sail/Dockerfile` |
| Workflow | `Sail image` |
| Tags | the commit, and `latest` |
| Labels | `sail-riscv.version` (the release number the commit declares) and `sail-riscv.commit`, besides the `org.opencontainers.image.*` ones described in [README.md](README.md) |
| Schedule | every day, 03:00 UTC |
| Platforms | `linux/amd64` and `linux/arm64` |

The Sail version is the one ACT4 requires, read on every run from the same ACT4 commit that [`ci-act4`](ci-act4.md) follows (the latest one on the `act4` branch of `riscv/riscv-arch-test` with a green `ACT Regression` workflow). The commit is the latest one on the `master` branch of `riscv/sail-riscv` on which the upstream's own `ci.yml` workflow finished successfully and that declares that version, searched from the newest backwards among the 100 most recent commits. The upstream merges through a merge queue, so that workflow runs on `merge_group` as well as on `push`, and a success on either counts. A commit that declares another version is skipped without looking at its CI, one still running is waited for a few minutes and one that failed is skipped. When none of those commits declares the required version, the run fails, nothing is published and the `latest` tag stays where it was.

| State of the chosen commit | What the run does |
| :--- | :--- |
| its image does not exist, or the manual run asks for `force` | builds and publishes it with the commit tag and `latest` |
| its image exists and `latest` points to another commit, newer or older | copies its manifest to the `latest` tag, without rebuilding |
| its image exists and is already `latest` | nothing |

Before choosing, the `pin` job runs the self-tests of the choice scripts. The one of `test-green-commit.sh` ignores `UPSTREAM_EVENTS` and the other settings of the job environment: each case starts from the defaults of the script and sees only what it defines itself. A self-test that fails ends the run before anything is published.

## 3. Manual run

| Field | Meaning |
| :--- | :--- |
| `confirm` | the value of the `IMAGE_PUBLISH_SECRET` secret |
| `commit` | the commit to build (full hash), which must declare the Sail version ACT4 requires, or the run fails without publishing; empty, the one chosen as in section 2 |
| `force` | rebuild and republish even if the image for that commit exists; without it, an existing image only gets the `latest` tag |

## 4. Building locally

```bash
docker build -f docker/base/sail/Dockerfile -t base-sail \
  --build-arg SAIL_COMMIT=<full commit hash> \
  --build-arg SAIL_VERSION=0.16 .
```

| Argument | Default | Meaning |
| :--- | :--- | :--- |
| `BASE_IMAGE` | `ubuntu:26.04` | base image (multi-architecture) |
| `SAIL_COMMIT` | none | the `riscv/sail-riscv` commit |
| `SAIL_VERSION` | none | the release number the commit declares |
| `SAIL_COMPILER_SHA256_AMD64` | empty (the digest of the asset in the GitHub releases API) | SHA-256 of `sail-Linux-x86_64.tar.gz` of the Sail compiler release |
| `SAIL_COMPILER_SHA256_ARM64` | empty (the digest of the asset in the GitHub releases API) | SHA-256 of `sail-Linux-aarch64.tar.gz` of the Sail compiler release |

---

Copyright 2026 Insper. Licensed under the [Apache License, Version 2.0](../../../LICENSE).
