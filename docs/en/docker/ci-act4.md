# ci-act4

`ghcr.io/<organization>/ci-act4` is level 3 of the CI images, with what the certification needs, that is the ACT4 suite (riscv-arch-test, the Architectural Certification Tests). It is [`ci-elf`](ci-elf.md), whose RISC-V GCC builds the ELFs, plus Sail ([`base-sail`](base-sail.md)), Ruby, Bundler and the dependencies of one ACT4 commit. [`dev_tools`](dev-tools.md) is built on it. The overview of the images is in [README.md](README.md).

## 1. What it adds to ci-elf

| Item | Detail | Version |
| :--- | :--- | :--- |
| Sail | `sail_riscv_sim`, in `/opt/riscv-foundation/sail`, from `base-sail` | the one in `base-sail` |
| Ruby and Bundler | ACT4 reads its configuration through the UDB gems | Ruby 3.3 from Ubuntu, Bundler 4.0.23 |
| Ruby gems of ACT4 (the UDB gems and their dependencies) | installed in `/opt/act-bundle` | the ones the commit in the label `act4.commit` records |
| Python packages of ACT4 | in the `uv` cache `/opt/act-uv-cache` | the ones that commit records |
| helper programs and the Z3 library that the UDB gems download | in `/opt/act-cache` | the ones the gems ask for |
| ACT4 (the tests and the framework) | the checkout of the commit in the label `act4.commit`, offline, in `/opt/riscv-foundation/act4/riscv-arch-test` | the same commit as the gems and packages above |
| `/opt/riscv-foundation/act4/.tag` | two lines. The first is the ACT4 commit, and the second is the release the commit is on top of, the number of commits after it, the date of the commit and the short commit (`4.1.0+596 2026-11-04 (1e712a7)`). The release is the first version of the `CHANGELOG.md` of that commit, and the workflow passes the whole version to the build; a build without it writes only the release | the commit in the label `act4.commit` |

The three cache directories and the ACT4 checkout can be written by any user of the container, because the suite writes its `work/` directory inside the checkout.

## 2. Running the ACT4 suite

The ACT4 checkout is already in the image, at the same commit as the gems. Run the container with it as the working directory and mount the DUT directory:

```bash
docker run --rm -it --user "$(id -u):$(id -g)" -e HOME=/tmp -e UV_LINK_MODE=copy \
  -v "$PWD:/dut" -w /opt/riscv-foundation/act4/riscv-arch-test ghcr.io/insper-riscv/ci-act4:latest bash
```

Inside the container, the suite is generated, compiled and run as in the ACT4 documentation. The compiler of the image is `riscv32-unknown-elf-gcc`, so the configuration of the DUT names it:

```yaml
compiler_exe: riscv32-unknown-elf-gcc
objdump_exe: riscv32-unknown-elf-objdump
ref_model_exe: sail_riscv_sim
```

Then, in the ACT4 directory:

```bash
CONFIG_FILES=<directory of the DUT>/test_config.yaml make EXTENSIONS=I,M
```

With the configuration `config/sail/sail-rv32-max` of ACT4 and only those two compiler names changed, the suite for the extension I generates its ELFs and Sail runs all of them.

`--user` makes the files that ACT4 creates belong to you, `HOME=/tmp` gives tools that want a home directory one that any user can write, and `UV_LINK_MODE=copy` avoids a warning when the `uv` cache and the working directory are on different file systems. On a Docker daemon that remaps user namespaces, add `--userns=host`.

## 3. Publication

| Item | Value |
| :--- | :--- |
| Recipe | `docker/ci/act4/Dockerfile` |
| Workflow | `CI images`, jobs `plan-act4` and `act4` |
| Tags | `latest`, `sha-<Infra commit>` and `elf-<12 of the ci-elf digest>-sail-<name>-act4-<7 of the ACT4 commit>` |
| Labels | `act4.commit`, `act4.version` and `sail-riscv.commit` |
| Schedule | in the same run as `ci-elf`, right after it: every day, 03:00 UTC, and when `Sail image` finishes |

The ACT4 commit whose dependencies are installed is the latest commit of the `act4` branch of `riscv/riscv-arch-test` on which its `ACT Regression` workflow (`regress.yml`) succeeded, looked up on every run (a newer commit still running is waited for up to 5 minutes), so the image follows the suite and a new commit makes a new tag. The commit is accepted only if the Sail of the image is the version it requires, and [`base-sail`](base-sail.md) publishes exactly the version the latest green ACT4 commit requires. When it is not, the run keeps the ACT4 commit of the published `ci-act4` and warns, and it fails if that commit does not match the Sail either. A project that uses ACT4 as a submodule takes the commit from the label `act4.commit`.

| Manual run field | Meaning |
| :--- | :--- |
| `confirm` | the value of the `IMAGE_PUBLISH_SECRET` secret |
| `from_level` | the level to rebuild from (`vhdl`, `elf`, `act4` or `devtools`): it and the ones above it are rebuilt, the ones below are reused |
| `act4_commit` | the `riscv/riscv-arch-test` commit; empty, the latest green commit of the `act4` branch. The run fails if the Sail of the image is not the version that commit requires |

## 4. Building locally

```bash
docker build -f docker/ci/act4/Dockerfile -t ci-act4 \
  --build-arg ELF_IMAGE=ci-elf --build-arg SAIL_IMAGE=base-sail \
  --build-arg ACT4_COMMIT=<commit of riscv/riscv-arch-test> .
```

| Argument | Default | Meaning |
| :--- | :--- | :--- |
| `ELF_IMAGE` | `ci-elf:latest` | the level below |
| `SAIL_IMAGE` | `base-sail:latest` | where Sail comes from |
| `ACT4_COMMIT` | none | the `riscv/riscv-arch-test` commit whose dependencies go in |
| `ACT4_VERSION` | empty | version written in the second line of the `.tag`; empty, the release in the `CHANGELOG.md` of the commit |
| `BUNDLER_VERSION` | `4.0.23` | the Bundler the `Gemfile.lock` of ACT4 records |

The build ends by checking `ruby --version`, `bundle --version` and `sail_riscv_sim --version`, and that Sail has no missing library.

---

Copyright 2026 Insper. Licensed under the [Apache License, Version 2.0](../../../LICENSE).
