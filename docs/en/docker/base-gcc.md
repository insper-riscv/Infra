# base-gcc

`ghcr.io/<organization>/base-gcc` holds the RISC-V GCC and GDB, with no C library, in `/opt/riscv-foundation/riscv32-elf`. [`base-picolibc`](base-picolibc.md) is compiled with it, and [`ci-elf`](ci-elf.md) copies both. The overview of the images is in [README.md](README.md), and the step by step of building the GCC by hand is in [GCC_SETUP.md](../manual/GCC_SETUP.md).

## 1. What it holds

| Item | Detail |
| :--- | :--- |
| binutils | the assembler, linker and archiver for the `riscv32-unknown-elf` target |
| RISC-V GCC | `riscv32-unknown-elf` target, C and C++ front ends, with the library variants of section 1.1 |
| libgcc | the compiler's support library, built with that compiler |
| GDB | the debugger for the `riscv32-unknown-elf` target, with the RISC-V simulator of the GDB tree and the two scripts it installs, described in section 1.3 |
| `/opt/riscv-foundation/riscv32-elf/.tag` | two lines. The first is the `riscv-gnu-toolchain` commit the install was built from, and the second is the GCC version the commit bundles (with `-dev` when its `gcc` is not a release), the date of the release (the date of the commit when it is not a release named for its date), the short commit, the GDB version and the number of library variants (`16.1.0 2026-10-29 (317ee3d), gdb 17.2, 384 variants`) |

### 1.1. Variants

| Base and floating point | `-march` of RV32 (each with no multiply, `_zmmul` and `m`), and the same three with the prefix `rv64` | RV32 `-mabi` | RV64 `-mabi` |
| :--- | :--- | :--- | :--- |
| I, no floating point | `rv32i`, `rv32i_zmmul`, `rv32im` | `ilp32` | `lp64` |
| I with F | `rv32if`, `rv32if_zmmul`, `rv32imf` | `ilp32`, `ilp32f` | `lp64`, `lp64f` |
| I with F and D | `rv32ifd`, `rv32ifd_zmmul`, `rv32imfd` | `ilp32`, `ilp32f`, `ilp32d` | `lp64`, `lp64f`, `lp64d` |
| E, no floating point | `rv32e`, `rv32e_zmmul`, `rv32em` | `ilp32e` | `lp64e` |
| E with F | `rv32ef`, `rv32ef_zmmul`, `rv32emf` | `ilp32e` | `lp64e` |

`_zmmul` is multiply in hardware and divide in software, `m` is both in hardware, and the name with neither has both in software. RV32E and RV64E allow only the `ilp32e` and `lp64e` ABIs (soft-float, so `float` is passed in integer registers even when F is present), and those ABIs do not support D, so there is no E variant with D. The hard-float ABIs (`ilp32f`, `ilp32d`, `lp64f` and `lp64d`) exist only for I. The Q extension has no ABI in RV32 or in RV64, so it has no variant.

The 24 combinations of base, multiply, floating point and ABI of each width are each built without or with three more choices, which gives 24 × 2 × 2 × 2 = 192 variants per width and 384 in all, with `rv32i/ilp32` the default (the root of the library directory). `scripts/gcc-multilib.sh` lists both widths, `--width 32` or `--width 64` lists one, and `--count` prints how many variants the list has.

| Axis | Choices |
| :--- | :--- |
| Width | RV32, RV64 |
| Base | I, E |
| Multiply | none, Zmmul, M |
| Floating point | none, F, F and D (D not with E) |
| A | without, with (atomic instructions) |
| C | without, with (compressed instructions) |
| B | without, with the group Zba, Zbb and Zbs together |

The name of a variant adds the letters `a` and `c` and the suffix `_zba_zbb_zbs` to the name of the base combination, so `rv32im` gives `rv32im`, `rv32ima`, `rv32imc`, `rv32imac` and the four of them with `_zba_zbb_zbs`, and `rv64im` gives the eight matching ones of RV64.

How the compiler chooses among the variants is in section 3 of [base-picolibc.md](base-picolibc.md). `libgcc` is built for each variant. The compiler writes the names of the variants in a normalized form, which section 2.4 of that document describes, and `-print-multi-lib` lists them.

The compiler is configured with `--with-isa-spec=20191213`, and the target libraries are compiled with `-Os` and the `medlow` code model, with `-mcmodel=medany` added automatically for the `lp64*` ABIs. The build installs binutils and the first compiler of the picolibc configuration, then builds libgcc with it; the second stage of `riscv-gnu-toolchain`, which would rebuild the compiler and libgcc against picolibc, is not run. `cc1` links against `libmpc3` and `libmpfr6`, installed in `ci-elf`. The image has no C library and no libstdc++, which come from `base-picolibc` (32 bits) and `base-picolibc-rv64` (64 bits). The executables are named `riscv32-unknown-elf-*`, so they do not clash with the host `gcc`.

### 1.2. Patch in libgcc

The image carries a patch to `libgcc/config/riscv/save-restore.S` of GCC (`docker/base/gcc/patches/riscv-rv64e-save-restore.patch`), applied to the source before `configure`. That file has the `__riscv_save_N` and `__riscv_restore_N` routines the compiler calls with `-msave-restore`. The 64-bit branch saves and restores `s2` to `s11` without testing for the E base, which has only `ra`, `s0` and `s1`, so the `libgcc` of the `rv64e/lp64e` variants does not assemble (`illegal operands 'sd s4,64(sp)'`). The patch gives the 64-bit branch the handling the 32-bit one already has: in the E base it defines only routines 0 to 2 (the only ones the compiler calls, because the mask of saved registers goes no higher than `s1`), with `sd` and `ld` and frames of 8, 16 and 24 bytes, multiples of the 8-byte stack alignment of the `lp64e` ABI.

The build fails with a message that names the patch if it stops applying. That means GCC changed the file, and then it must be checked whether the change already handles RV64E, and the patch removed.

### 1.3. GDB

GDB comes from the `gdb` submodule of `riscv-gnu-toolchain` and is built by the `stamps/build-gdb-picolibc` rule of its Makefile, into the same prefix and with the same `configure` as binutils, without Python and without Guile and with `libexpat` (the XML target descriptions) linked statically. It installs these programs, with the `riscv32-unknown-elf-` prefix, besides its data files in `share/gdb`:

| Program | Role |
| :--- | :--- |
| `gdb` | debugger (breakpoints, single stepping, reading registers and memory) against a remote target, such as the GDB server of OpenOCD (`target remote`), or against the built-in simulator (`target sim`), for the `riscv`, `riscv:rv32` and `riscv:rv64` architectures |
| `run` | the RISC-V simulator of the GDB tree, which runs a RISC-V ELF on the host |
| `gdb-add-index` | script that adds to an ELF the symbol index `gdb` reads to load it faster |
| `gstack` | script that prints the call stack of a process through `gdb` |

`gdb` links dynamically against `libncursesw6` and `libtinfo6`, from the Ubuntu base image, `libgmp10` and `libstdc++6`, installed in `ci-vhdl`, and `libmpfr6`, installed in `ci-elf`. The build fails if `gdb` does not run, does not accept the `riscv:rv32` architecture, does not read an `rv32im` ELF compiled by the GCC of the image, or does not have the version recorded in the `.tag`.

## 2. Publication

| Item | Value |
| :--- | :--- |
| Recipe | `docker/base/gcc/Dockerfile` |
| Workflow | `GCC image` |
| Tags | `<GCC commit>` and `latest` |
| Labels | `riscv-gnu-toolchain.commit`, `riscv-gnu-toolchain.variants` (the number of library variants) and `riscv-gnu-toolchain.gdb` (the GDB version), besides the `org.opencontainers.image.*` ones described in [README.md](README.md) |
| Schedule | every day, 03:00 UTC |
| Platforms | `linux/amd64` and `linux/arm64` |

The GCC has no release to follow, so the scheduled run takes the latest commit of the `master` branch of `riscv-gnu-toolchain` on which its `Build` workflow succeeded, and builds only if the image for that commit does not exist or exists with another number of library variants than the recipe builds. The upstream `Build` takes hours, so that commit is usually about a day behind the head, and a commit still running is skipped, not waited for. A commit whose `Build` failed or was cancelled is skipped too. The image depends on no other image. The number of library variants is in a label because the commit alone does not say it: the run compares the label of the image of the commit with the number the recipe builds, and builds the same commit again when they differ. `Picolibc image` and `CI images` follow, as `README.md` describes.

## 3. Manual run

| Field | Meaning |
| :--- | :--- |
| `confirm` | the value of the `IMAGE_PUBLISH_SECRET` secret |
| `commit` | the `riscv-gnu-toolchain` commit; empty, the latest one whose upstream `Build` succeeded |
| `ignore_ci` | with no `commit`, take the head of the default branch whatever its CI says |
| `force` | rebuild and republish even if the image for that commit exists |

## 4. Building locally

```bash
docker build -f docker/base/gcc/Dockerfile -t base-gcc \
  --build-arg RISCV_GNU_TOOLCHAIN_COMMIT="$(git ls-remote https://github.com/riscv-collab/riscv-gnu-toolchain HEAD | cut -f1)" .
```

The build takes from tens of minutes to over an hour, depending on the machine.

| Argument | Default | Meaning |
| :--- | :--- | :--- |
| `BASE_IMAGE` | `ubuntu:26.04` | base image (multi-architecture) |
| `RISCV_GNU_TOOLCHAIN_COMMIT` | none | the `riscv-gnu-toolchain` commit |
| `RISCV_GNU_TOOLCHAIN_RELEASE` | empty | the release the commit belongs to; a release named for its date gives the date of line 2 of the `.tag`, and without one the date of the commit is used |
| `RISCV_GNU_TOOLCHAIN_GCC_VERSION` | empty | the GCC version on line 2 of the `.tag`; empty, it reads the `BASE-VER` of the GCC it builds |
| `RISCV_GNU_TOOLCHAIN_GDB_VERSION` | empty | the GDB version of the `riscv-gnu-toolchain.gdb` label; when given, the build fails if it differs from the version of the GDB it builds; empty, the label is empty |
| `MULTILIB` | the list of `scripts/gcc-multilib.sh` (the 384 variants) | the variants, in the format of the GCC option `--with-multilib-generator` |

---

Copyright 2026 Insper. Licensed under the [Apache License, Version 2.0](../../../LICENSE).
