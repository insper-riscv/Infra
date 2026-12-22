# Docker images: overview

🌐 [Português](../../pt-br/docker/README.md) · [English](../../en/docker/README.md)

The project's Docker images hold what the RISC-V test flow needs. There are four kinds.

| Kind | Name | What it is |
| :--- | :--- | :--- |
| Base | `base-*` | one tool per image (GHDL, Yosys with SBY, the SMT solvers Yices and Bitwuzla, the GCC, the Linux GCC with glibc, picolibc, Spike, Rust, Sail, GTKWave) and nothing else; they exist to be copied from |
| CI | `ci-*` | the images a project's CI runs in; each is the one before it plus more tools, in levels |
| Final | `dev_tools` | the last level, for the Dev Container |
| Standalone | `ci-flutter` | Flutter for GTK applications, with `shellcheck`, `shfmt`, `hadolint` and the contribution guides, for the PlatformApp CI, outside the chain of levels |

The `Dockerfile`s are in the `docker` folder of this repository (`base/`, `ci/` and `dev-tools/`), and one workflow per base image and for `ci-flutter`, plus a single one (`CI images`) for the four assembled images, publishes them to the GitHub Container Registry, under `ghcr.io/<organization>/`. Every image is published for `linux/amd64` and `linux/arm64`, except `ci-flutter` (`linux/amd64` only), with the same versions of the same tools; GHDL has the LLVM backend on both, so a simulation behaves the same on a PC and on an ARM machine such as a Mac.

## 1. The levels

```text
base-ghdl    base-yosys    base-yices    base-bitwuzla    uv
     └───────────┴──────────┴──────────────┘
                 ▼
            ci-vhdl            GHDL, Yosys, solvers, uv, Python, cocotb, static analysis, lint, guides, riscv-tools
                 │
                 │      base-gcc → base-picolibc(-rv64), base-glibc  base-spike  base-rust
                 │              └────────┬─────────────────┴──────────┘
                 ▼                       ▼
            ci-elf   = ci-vhdl + GCC with picolibc and libstdc++ + Linux GCC with glibc + Spike + Rust + clang with libclang + clang-format/tidy
                 │
                 │      base-sail
                 │          │
                 ▼          ▼
            ci-act4   = ci-elf + Sail + ACT4 dependencies
                 │
                 │      base-gtkwave
                 │          │
                 ▼          ▼
            dev_tools = ci-act4 + GTKWave + user dev
```

| Level | Image | For | Adds to the level before |
| :--- | :--- | :--- | :--- |
| 1 | [`ci-vhdl`](ci-vhdl.md) | VHDL tests (cocotb, formal proofs) | GHDL, Yosys with SBY, the Yices and Bitwuzla solvers, `uv`, Python 3.14, cocotb, static analysis tools, `shellcheck`, `shfmt`, `hadolint`, the contribution guides in `/opt/org-guides`, `riscv-tools` |
| 2 | [`ci-elf`](ci-elf.md) | building ELFs (compiling assembly and C) and running them on Spike | the RISC-V GCC with picolibc, the Linux GCC with glibc, Spike, `clang`, `libclang`, `clang-format`, `clang-tidy`, Rust with the `riscv32i-unknown-none-elf` target, `rustfmt`, `clippy`, `cargo-audit`, `cargo-deny` and `cargo-binutils` |
| 3 | [`ci-act4`](ci-act4.md) | ACT4 certification | Sail, the dependencies of one ACT4 commit |
| 4 | [`dev_tools`](dev-tools.md) | Dev Container | GTKWave, the user `dev` |

A level contains every level below it, so a CI job takes the lowest level that has what it needs.

### 1.1. C and C++ libraries on demand

The bare-metal GCC lists 384 library variants, but `ci-elf` and the levels above it ship a ready `libc`, `libstdc++` and `libgcc` only for the `rv32i/ilp32` variant, and none for RV64. Every other variant is generated on the spot by the `libs-build` command, in about 2 minutes ([libs-build.md](libs-build.md)). With `riscv-tools` (`compile` and `build-libs`), the result stays in the `build/libs` folder of the project, and later uses of the same variant reuse it. This is the `default` set of the `LIBS_SET` variable; the other sets are in section 2.5 of [base-picolibc.md](base-picolibc.md). The Linux GCC with glibc ships its variants ready ([base-glibc.md](base-glibc.md)).

The base images, one per tool:

| Image | Holds | File |
| :--- | :--- | :--- |
| `base-ghdl` | `/opt/ghdl` | [base-ghdl.md](base-ghdl.md) |
| `base-yosys` | `/opt/yosys` (Yosys and SBY) | [base-yosys.md](base-yosys.md) |
| `base-yices` | `/opt/yices` (the Yices 2 solver) | [base-yices.md](base-yices.md) |
| `base-bitwuzla` | `/opt/bitwuzla` (the Bitwuzla solver) | [base-bitwuzla.md](base-bitwuzla.md) |
| `base-gcc` | `/opt/riscv-foundation/riscv32-elf` (binutils, the GCC, libgcc, GDB with Python and Guile, and OpenOCD) | [base-gcc.md](base-gcc.md) |
| `base-picolibc` | the files picolibc installs into the GCC's sysroot | [base-picolibc.md](base-picolibc.md) |
| `base-picolibc-rv64` | the same files for the 64-bit variants | [base-picolibc.md](base-picolibc.md) |
| `base-glibc` | `/opt/riscv-foundation/riscv-linux` (the Linux GCC with glibc, the kernel headers and libstdc++, RV32 and RV64) | [base-glibc.md](base-glibc.md) |
| `base-spike` | `/opt/riscv-foundation/spike` | [base-spike.md](base-spike.md) |
| `base-rust` | `/opt/rust` (the Rust toolchain with the RV32 bare-metal targets and the `cargo` tools) | [base-rust.md](base-rust.md) |
| `base-sail` | `/opt/riscv-foundation/sail` | [base-sail.md](base-sail.md) |
| `base-gtkwave` | `/opt/gtkwave` | [base-gtkwave.md](base-gtkwave.md) |

A base image has no file system besides its install directory, so it cannot be run.

## 2. Tags and labels

| Image | Tags |
| :--- | :--- |
| `base-*` | the commit (or version) of the tool, and `latest`; the exact format is in each image's file |
| `ci-vhdl`, `ci-elf`, `ci-act4` and `dev_tools` | `latest`, `sha-<Infra commit>` and a combination tag that names everything in the image |
| `ci-flutter` | the Flutter version and `latest` |

The combination tag of a level names the start of the digest of the image below it and the components it adds. A component is named by its version when a release tag points at its commit (`6.0.0` for GHDL, `0.70` for Yosys, `2026.10.29` for the GCC when its commit is a dated release), and by the first 7 characters of its commit when none does (Spike, Sail, GTKWave and ACT4 follow a branch). A tag has at most 128 characters. Any change at any lower level therefore makes a new combination.

Every image carries the labels `org.opencontainers.image.title`, `description`, `source`, `revision` (the commit of this repository that built it) and `created`, set by the workflow, and the labels of its components, listed in the page of each image; an assembled image inherits the ones of the levels below. The labels are set explicitly because an image built on the Ubuntu base would otherwise inherit the title, the description and the date of the Ubuntu image.

## 3. Using the CI images

Pick the level that has the tools the job needs. Interactively, with the current directory mounted:

```bash
docker run --rm -it -v "$PWD:/workspace" ghcr.io/insper-riscv/ci-elf:latest
```

In a GitHub Actions job:

```yaml
jobs:
  sim:
    runs-on: ubuntu-26.04
    container:
      image: ghcr.io/insper-riscv/ci-elf:latest
    steps:
      - uses: actions/checkout@v7.0.1
      - run: riscv32-unknown-elf-gcc --version
```

The `sha-<commit>` tag names the Infra commit, not the content, and moves to the new image when the same commit is rebuilt. Only the digest (`<image>@sha256:...`) identifies a content, and the cleanup of section 6 deletes what `latest` does not reach.

## 4. Automatic updates

Each base image has a workflow that runs every day (UTC) with no field to fill in. The four assembled images (`ci-vhdl`, `ci-elf`, `ci-act4` and `dev_tools`) are built by one workflow, `CI images`, whose jobs run one after the other, from level 1 to level 4. It runs every day, which also looks up `uv` (it has no base image) and picks up the latest GTKWave, and when a base image it uses finishes. A base image that finds nothing new still finishes successfully, so the workflow runs every day after the bases.

| Workflow | When | What it looks at |
| :--- | :--- | :--- |
| `GHDL image` | every day, 03:00 | the latest `6.x.y` release |
| `Picolibc image` | every day, 03:10, and when `GCC image` finishes | the latest `1.x.y` release, compiled with the latest GCC |
| `Yosys image` | every day, 03:00 | the latest `v0.N` release of Yosys, with the `sby` of the same version |
| `Yices image` | every day, 03:00 | the latest `Yices-2.N.P` or `yices-2.N.P` release |
| `Bitwuzla image` | every day, 03:00 | the latest `0.N.P` release |
| `GTKWave image` | every day, 03:00 | the head of the `lts` branch |
| `Spike image` | every day, 03:00 | the latest upstream commit with green CI (it can wait up to 60 minutes for a running one) |
| `Rust image` | every day, 03:00 | the latest stable release of Rust, `cargo-audit`, `cargo-deny` and `cargo-binutils` |
| `GCC image` | every day, 03:00 | the latest commit of `riscv-gnu-toolchain` whose `Build` succeeded |
| `Glibc image` | every day, 03:20, and when `GCC image` finishes | the `riscv-gnu-toolchain` commit of the latest `base-gcc` and the highest `vX.Y` release of the Linux kernel |
| `Sail image` | every day, 03:00 | the latest commit of the Sail `master` whose upstream `ci.yml` passed and that declares the Sail version the latest green ACT4 commit requires |
| `CI images` | every day, 03:00, when `GHDL image`, `Yosys image`, `Yices image`, `Bitwuzla image`, `GCC image`, `Picolibc image`, `Spike image`, `Rust image`, `Sail image` or `Glibc image` finishes, and when `Tools watch` or `Org guides watch` dispatches it | the latest `uv` of series 0, Tools, the GHDL plugin, the static analysis tools, the base images above, GTKWave, and the image of the level below at each level |
| `Flutter image` | every day, 03:20 | the latest stable release of Flutter |
| `Tools watch` | every 20 minutes | the latest `vX.Y.Z` release of Tools, compared with the `tools.commit` label of `ci-vhdl:latest`; if they differ, it dispatches `CI images` with `from_level` set to `vhdl`. It does not dispatch while a `CI images` run is queued or running, nor for three hours after a failed run |
| `Org guides watch` | every 30 minutes | the tip of the `main` of `insper-riscv/.github`, compared with the `org-guides.commit` label of `ci-vhdl:latest` and of `ci-flutter:latest`; if it differs, it dispatches `CI images` with `from_level` set to `vhdl` or `Flutter image`. An image without the label is left to the nightly run, and the queue and post-failure wait rules are those of `Tools watch` |

A run builds **only if the image for that version does not exist yet**; when nothing changed it ends in seconds with a notice.

The components that follow a commit instead of a release (`GCC image`, `Spike image`, `Sail image` and, in `CI images`, ACT4) choose the newest commit on which the upstream workflows they require succeeded. The summary of their run shows, for the commit it looked at, the upstream workflows required, the commits examined with the date and the result of each (`green`, `failed`, `pending`, `none` or `rejected`), and the commit chosen. `Spike image` requires `continuous-integration.yml` (Continuous Integration) and `debug-smoke.yml` (Debug Quick Test) of the upstream, and waits up to 60 minutes for a newer commit that is still running. `Sail image` and ACT4 (which requires `regress.yml`, ACT Regression, of the `act4` branch) wait up to 5 minutes, and `GCC image` does not wait. `Sail image` examines only the commits that declare the Sail version ACT4 requires, marks the others `rejected` and, when the image of the chosen commit already exists, only moves the `latest` tag to it ([base-sail.md](base-sail.md)).

The rules that hold for the assembled images (`ci-*` and `dev_tools`), which `CI images` applies at each level:

Each level has a stage before it, and the stage says what it selected in an annotation of the run and in its summary, a table with the version, the date and the commit of each component.

| Stage | Level | What it selects and reports |
| :--- | :--- | :--- |
| `plan-vhdl` | 1, `ci-vhdl` | the versions of uv, Python, cocotb, click, Tools and the static analysis tools and the commits of GHDL, Yosys, SBY, Yices, Bitwuzla and the GHDL plugin |
| `plan-elf` | 2, `ci-elf` | the commits of the GCC, picolibc and Spike, the digest of `base-glibc`, the number of library variants of the GCC, and the versions of Rust and of the `cargo` tools of `base-rust` |
| `plan-act4` | 3, `ci-act4` | the commit of Sail and its version, and the commit of ACT4 |
| `plan-dev_tools` | 4, `dev_tools` | the commit of GTKWave |

1. Each stage reads the commits in the labels of the components of its level and the digest of the image of the level below (the one just built in the run, or the one published for the combination). It names the combination with them and decides whether the level is built.
2. If a component of a level is not published yet, its stage ends with a notice, without failing, and that level and the ones above it do not run until the components finish. A manual run without them fails, with a message that points at the workflows to run first.
3. If a workflow it depends on is queued or going, `plan-vhdl` skips every stage with a notice, and the end of that run triggers it again; the last one to finish does the single assembly. A manual run never defers.
4. Each level publishes only for a combination that does not exist yet. A level that is skipped for that reason does not stop the next one, because the image below it may have changed; a level that fails stops the ones above it.
5. The number of library variants of the GCC is recorded in a label of `base-gcc` and of `base-picolibc`. `Picolibc image` builds again when the number in its image differs from the one of the GCC, even with the same commits in the tag, and `plan-elf` puts the number in the combination of `ci-elf`. So a `GCC image` run whose recipe changes the number of variants builds the same commit again, and it goes through the picolibc, the ELF image and the levels above it with no manual run in between.

**A changed component recipe is built by the `Recipes` workflow.** On the pull request, each image the change affects is built in `dry-run` (`linux/amd64` only, with the self-test of the image and nothing published), so a broken recipe shows up before the merge. On the merge into `main`, the same workflows run with `force` and publish. What each file affects is in `.github/scripts/recipe-workflows.table`, including the scripts the recipes copy, such as `scripts/gcc-multilib.sh` (`GCC image`) and the library ones (`Picolibc image` and `CI images`), and the `Recipe PR warning` comment of the pull request lists the affected images. A pull request from a fork does not build, because its token is read-only. The four levels of `CI images` have their own handling, described next.

The four levels of `CI images` are treated on their own, because their recipe has no version to watch:

| Event | What `CI images` does |
| :--- | :--- |
| Pull request that changes `docker/ci/**`, `docker/dev-tools/**`, `scripts/libs-*`, `scripts/cxx-libs*`, `scripts/gdb-sources.gdb` or the workflows `ci-images.yml` and `build-image.yml` | builds only the levels it changes, for `linux/amd64`, with the lower levels taken from `latest`, runs the check of the image and publishes nothing. A workflow change counts for the four levels. A pull request from a fork does not run |
| Push to `main` that changes one of those recipes or scripts | rebuilds and publishes from the lowest level changed, like a manual `from_level` |

A pull request never triggers the cleanup or the `workflow_run` of another workflow.

Each architecture is built on a runner of its own (`ubuntu-26.04` for `linux/amd64` and `ubuntu-26.04-arm` for `linux/arm64`), because the GCC and GHDL builds take hours under emulation. A final job joins the two images into one manifest with the tags, so `docker pull` gives each machine its own.

`base-picolibc` and `base-picolibc-rv64` are the exception. picolibc and libstdc++ are libraries of the RISC-V target, so the content does not depend on the architecture of the machine that compiles, and each image is built once, on `linux/amd64`, by a single `docker/build-push-action` with `platforms: linux/amd64,linux/arm64`. The final stage of the `Dockerfile` only copies the files, so the `linux/arm64` variant is produced without running anything, and there is no separate manifest job. The two are the two rows of a matrix of the same job (`WIDTH` 32 and 64) and run on the `build` runner (self-hosted) or, with the variable `RUNNERS_BUILD` set to `hosted`, on `ubuntu-26.04`.

### 4.1. Two-step publication

`build-image.yml` first publishes the tags of the commit and the tag `candidate`, checks the published image with the same self-test that ran before the push and only then moves `latest`. Before moving it, it copies today's `latest` to the tag `previous`, the rollback image. An image that fails the check never reaches `latest`.

### 4.2. Manual runs

Every image workflow can be started in **Actions → Run workflow**. Section 5 says who can start them. The components have `commit` (empty: the latest) and `force` (rebuild and republish even if the image for that commit exists). `CI images` has `from_level` instead of `force`: it rebuilds that level and the ones above it, whatever is published; the other fields are in the file of each image.

## 5. Publishing and security

The image workflows publish to `ghcr.io/<organization>/`, with the run's own `GITHUB_TOKEN`. The visibility of each package (public or private) is set in the package's settings on GitHub, not by the workflow. All the packages must be reachable by whoever will use them, and `CI images` reads the component packages.

GitHub authorizes manual runs, both publication and cleanup: only a member of the organization with write permission on the repository can start a workflow. Scheduled runs and the ones `Tools watch` and `Org guides watch` dispatch start from `main`, and its protection is the gate for that path.


### 5.1. Verifying an image

Every digest published by `build-image.yml`, `Picolibc image` and `Flutter image` is signed with `cosign`, keyless (the identity is that of the workflow, recorded in Rekor), and carries two attestations in the registry: the SBOM in SPDX and the build provenance. The signature covers the digest, so it covers every tag of it.

```bash
digest=$(docker buildx imagetools inspect ghcr.io/insper-riscv/ci-vhdl:latest --format '{{.Manifest.Digest}}')
cosign verify "ghcr.io/insper-riscv/ci-vhdl@$digest" \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  --certificate-identity-regexp '^https://github.com/insper-riscv/Infra/\.github/workflows/'
gh attestation verify "oci://ghcr.io/insper-riscv/ci-vhdl@$digest" --owner insper-riscv
```

The SBOM covers the `linux/amd64` platform of the image. The cleanup of section 6 keeps the signature and the attestations of the images it keeps.

### 5.2. Hashes and checksums in the installs

| Install | Verification |
| :--- | :--- |
| `riscv-tools` (`ci-vhdl`) | the dependencies come from the `uv.lock` of the Tools commit with their hashes (`uv export` without `--no-hashes`) and go in with `--require-hashes`; the Tools package comes from the pinned commit, which is its hash |
| `cocotb` and `click` (`ci-vhdl`), static analysis tools (`ci-vhdl`), `meson` and `ninja` and the debug suite (`ci-elf`) | `uv pip compile --generate-hashes` resolves the requested version and all dependencies, and the install uses `--require-hashes` on that file. The hash comes from the same index (PyPI), so it guarantees that what is installed is what was resolved, not the authenticity of the index |
| Sail, Rust (`rustup-init`), `cargo-deny`, Flutter | the SHA-256 comes from the vendor itself (the GitHub releases API, the `.sha256` of `static.rust-lang.org`, the Flutter release list). It proves integrity, not authenticity, and none of them publishes a signature the build can check without pinning a key. Pinning the SHA-256 in the repository would contradict the automatic update of the images, which chooses the version on every run |

### 5.3. What stays floating and what stays writable

- The internal images `ghcr.io/insper-riscv/*:latest`, the actions by version and the lint and Rust tools keep floating by decision of the maintainer (version table of `CONTRIBUTING.md`).
- The `CARGO_HOME` of the `base-rust` and `ci-elf` images and the `uv` cache of `ci-act4` stay writable by any user: they are caches that `cargo` and `uv` write (lock files included) with the id of whoever runs the container, `root` in CI and the host id in a `docker run -u`. The Rust `bin` belongs to `root` only. The `riscv-arch-test` checkout in `ci-act4` is read-only, with `1777` directories like `/tmp`: any user creates `work/` and `.venv`, and nobody changes a file of the image.
- The `non_provider_patterns` and `validity_checks` options of secret scanning stay off because of a limitation of the GitHub free plan.


## 6. Cleaning old versions

Every publication adds versions to the package and no workflow removes them on its own. `scripts/cleanup-images.sh` deletes the old ones and keeps what the tag `latest` reaches: the manifest tagged `latest` and every manifest below it (the image of each architecture and its attestation). Those manifests have no tag of their own and are what keeps `latest` pullable, so a plain "delete the untagged versions" would break it. Everything else is deleted, tagged or not, including the tags of earlier commits.

```bash
scripts/cleanup-images.sh                        # every package, only listing
scripts/cleanup-images.sh base-gcc dev_tools    # only these, only listing
scripts/cleanup-images.sh --delete base-gcc     # really deletes
```

| Safeguard | What it does |
| :--- | :--- |
| Listing first | it deletes only with `--delete` (the workflow: the `delete` field, off by default) |
| Minimum age | a version younger than `MIN_AGE_MINUTES` (120 by default) is never deleted, because a publication pushes the image of each architecture without a tag and tags the manifest above them only at the end |
| No `latest` | a package with no version tagged `latest`, or whose manifest cannot be read, is left untouched |
| Missing manifest | a manifest that `latest` references and that is no longer in the registry is reported as a warning and does not stop the run |
| Read error | any other error while reading a manifest (network, rate limit, authentication) leaves the package untouched |
| Arguments | an unknown option, a name that is not a package or a `MIN_AGE_MINUTES` that is not an integer exit with status 2, deleting nothing |

The workflow `Clean up old image versions` runs it by hand. With `delete` on it also refuses to run while any image workflow is queued or running.

## 7. Reverting an image

A bad image published as `latest` reaches every repository on its next run. The path depends on whether the previous version is still in the registry, which holds while the cleanup of section 6 keeps `previous`: it keeps what `latest` and `previous` reach.

| Situation | Procedure |
| :--- | :--- |
| The previous version still has the tag `previous` | Point `latest` at it with `docker buildx imagetools create --tag ghcr.io/insper-riscv/<image>:latest ghcr.io/insper-riscv/<image>:previous`. It needs write permission on the package, and the gate of this repository already falls back to `previous` on its own when `latest` fails the check of the tools |
| The previous version is still in the package, without the tag | Find its digest on the package page on GitHub (**Packages → Versions**) and point `latest` at it with `docker buildx imagetools create --tag ghcr.io/insper-riscv/<image>:latest ghcr.io/insper-riscv/<image>@sha256:<digest>`. It needs write permission on the package |
| The cleanup already deleted the previous version | Revert the recipe (or the tool version) in a pull request, merge it and run the image workflow with `force` (or `CI images` with `from_level`), as in section 4.2 |

Run the cleanup again only once the good image is published and confirmed.

---

Copyright 2026 Insper. Licensed under the [Apache License, Version 2.0](../../../LICENSE).
