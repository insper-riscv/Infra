# base-gcc

`ghcr.io/<organization>/base-gcc` holds the RISC-V GCC, GDB (with Python and Guile) and OpenOCD, with no C library, in `/opt/riscv-foundation/riscv32-elf`. [`base-picolibc`](base-picolibc.md) is compiled with it, and [`ci-elf`](ci-elf.md) copies both. The overview of the images is in [README.md](README.md), and the step by step of building the GCC by hand is in [GCC_SETUP.md](../manual/GCC_SETUP.md).

## 1. What it holds

| Item | Detail |
| :--- | :--- |
| binutils | the assembler, linker and archiver for the `riscv32-unknown-elf` target |
| RISC-V GCC | `riscv32-unknown-elf` target, C and C++ front ends, with the library variants of section 1.1 |
| libgcc | the compiler's support library, built with that compiler |
| GDB | the debugger for the `riscv32-unknown-elf` target, with Python and Guile embedded, the RISC-V simulator of the GDB tree and the two scripts it installs, described in section 1.3 |
| OpenOCD | the on-chip debug server, with the RISC-V target and the adapters of section 1.4 |
| `/opt/riscv-foundation/riscv32-elf/.tag` | two lines. The first is the `riscv-gnu-toolchain` commit the install was built from, and the second is the GCC version the commit bundles (with `-dev` when its `gcc` is not a release), the date of the release (the date of the commit when it is not a release named for its date), the short commit, the GDB version with the versions of the embedded Python, of the `uv` that installed it and of the embedded Guile, and the number of library variants (`16.1.0 2026-10-29 (317ee3d), gdb 17.2 (python 3.14.10, uv 0.13.13, guile 3.0.11), 384 variants`) |
| `/opt/riscv-foundation/riscv32-elf/.openocd.tag` | two lines, the OpenOCD commit and the version it prints in `openocd --version` |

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

How the compiler chooses among the variants is in section 3 of [base-picolibc.md](base-picolibc.md). `libgcc` is built for each variant in this image; in the `default` set `ci-elf` keeps only the `rv32i/ilp32` one and generates the others on demand with [`libs-build`](libs-build.md). The compiler writes the names of the variants in a normalized form, which section 2.4 of that document describes, and `-print-multi-lib` lists them.

The compiler is configured with `--with-isa-spec=20191213`, and the target libraries are compiled with `-Os` and the `medlow` code model, with `-mcmodel=medany` added automatically for the `lp64*` ABIs. The build installs binutils and the first compiler of the picolibc configuration, then builds libgcc with it; the second stage of `riscv-gnu-toolchain`, which would rebuild the compiler and libgcc against picolibc, is not run. `cc1` links against `libmpc3` and `libmpfr6`, installed in `ci-elf`. The image has no C library and no libstdc++, which come from `base-picolibc` (32 bits) and `base-picolibc-rv64` (64 bits). The executables are named `riscv32-unknown-elf-*`, so they do not clash with the host `gcc`.

### 1.2. Patch in libgcc

The image carries a patch to `libgcc/config/riscv/save-restore.S` of GCC (`docker/base/gcc/patches/riscv-rv64e-save-restore.patch`), applied to the source before `configure`. That file has the `__riscv_save_N` and `__riscv_restore_N` routines the compiler calls with `-msave-restore`. The 64-bit branch saves and restores `s2` to `s11` without testing for the E base, which has only `ra`, `s0` and `s1`, so the `libgcc` of the `rv64e/lp64e` variants does not assemble (`illegal operands 'sd s4,64(sp)'`). The patch gives the 64-bit branch the handling the 32-bit one already has: in the E base it defines only routines 0 to 2 (the only ones the compiler calls, because the mask of saved registers goes no higher than `s1`), with `sd` and `ld` and frames of 8, 16 and 24 bytes, multiples of the 8-byte stack alignment of the `lp64e` ABI.

The build fails with a message that names the patch if it stops applying. That means GCC changed the file, and then it must be checked whether the change already handles RV64E, and the patch removed.

### 1.3. GDB

GDB comes from the `gdb` submodule of `riscv-gnu-toolchain` and is built by the `stamps/build-gdb-picolibc` rule of its Makefile, into the same prefix and with the same `configure` as binutils, with Python and Guile embedded (section 1.3.1) and with `libexpat` (the XML target descriptions) linked statically. It installs these programs, with the `riscv32-unknown-elf-` prefix, besides its data files in `share/gdb`:

| Program | Role |
| :--- | :--- |
| `gdb` | debugger (breakpoints, single stepping, reading registers and memory) against a remote target, such as the GDB server of OpenOCD (`target remote`), or against the built-in simulator (`target sim`), for the `riscv`, `riscv:rv32` and `riscv:rv64` architectures |
| `run` | the RISC-V simulator of the GDB tree, which runs a RISC-V ELF on the host |
| `gdb-add-index` | script that adds to an ELF the symbol index `gdb` reads to load it faster |
| `gstack` | script that prints the call stack of a process through `gdb` |

`gdb` links dynamically against `libncursesw6` and `libtinfo6`, from the Ubuntu base image, `libgmp10` and `libstdc++6`, installed in `ci-vhdl`, `libmpfr6` and `libguile-3.0` (package `guile-3.0-libs`), installed in `ci-elf`, and the `libpython3.14` of the `uv` Python that `ci-vhdl` installs in `/opt/uv/python`. The build fails if `gdb` does not run, does not accept the `riscv:rv32` architecture, does not read an `rv32im` ELF compiled by the GCC of the image, does not have the version recorded in the `.tag`, or if, in an empty environment (`env -i`), the embedded Python or Guile does not run or is not the version recorded in the `.tag` and asked for in the build arguments.

#### 1.3.1. Embedded Python and Guile

The embedded Python is the same as in `ci-vhdl`. The build stage copies `uv` from the official `ghcr.io/astral-sh/uv` image and installs with it the Python of the series of the `ARG PYTHON_VERSION` of `docker/ci/vhdl/Dockerfile` in `/opt/uv/python`, the path `ci-vhdl` uses. Next to the directory of the version (`cpython-3.14.10-linux-<architecture>-gnu`), `uv` keeps there a link named for the series (`cpython-3.14-linux-<architecture>-gnu`) that points to the installed version. GDB is configured through the directory of the series, with `--with-python=<series>/bin/python3`, `--with-python-libdir=<series>/lib` and the `rpath` of `libpython` at `<series>/lib`. Python exists only in the build stage; the final `FROM scratch` image holds only the GDB files, and in `ci-elf` GDB uses the Python that comes from `ci-vhdl` at the same path.

At startup GDB hands `libpython` the path `<series>/bin/python` as the program name, and `libpython` resolves the link and finds the standard library in the directory of the installed version. That is why GDB runs Python in an empty environment, with no `PYTHONHOME` and no `PATH`, and does not depend on the `/usr/local/bin/python3` link.

| Change in the Python of `ci-vhdl` | Effect on GDB | What to do |
| :--- | :--- | :--- |
| new version of the same series (`3.14.10` to `3.14.11`) | the link of the series now points to the new version, and GDB uses it without being rebuilt | nothing |
| new series (`3.14` to `3.15`) | the link of the old series no longer exists and the `ci-elf` build fails the series check | the scheduled `GCC image` run rebuilds the image when the `gdb.python` label has another series; by hand, run `GCC image` with `force` and then `CI images` with `from_level` set to `elf` |

Guile is the one of the Ubuntu of the base image, the `guile-<series>-dev` package at build time (series `3.0`, the `GUILE_SERIES` argument), linked as a shared library. `ci-elf` installs the runtime of the same series, the `guile-3.0-libs` package, with `libguile` and its Scheme modules, which `libguile` finds through the paths recorded in it, with no `GUILE_LOAD_PATH`.

### 1.4. OpenOCD

OpenOCD is the official one (`openocd-org/openocd`), where the RISC-V target is in `src/target/riscv`, built in a stage of its own and copied into the same prefix, the `bin/openocd` executable and the configuration scripts in `share/openocd`. The commit is the one given in `OPENOCD_COMMIT`; the workflow uses the head of the `master` branch, where every commit went through the review and the build of the OpenOCD Gerrit.

| Adapter | Use |
| :--- | :--- |
| `usb_blaster` | Intel USB Blaster, both generations (`usb_blaster lowlevel_driver ublast2` for the II) |
| `ftdi` | FTDI based adapters (MPSSE) |
| `jtag_vpi` and `remote_bitbang` | JTAG over TCP, to debug the processor simulated in GHDL and Spike |
| `cmsis-dap` | CMSIS-DAP v1 (HID) and v2 (USB) |
| `jlink` | SEGGER J-Link |

The other adapters those libraries allow are built too, and `openocd -c 'adapter list' -c shutdown` lists them. `jimtcl` (the Tcl interpreter of OpenOCD) is linked statically; `openocd` links dynamically against `libusb-1.0-0`, `libftdi1-2`, `libhidapi-hidraw0` and `libjaylink0`, installed in `ci-elf`, and `libssl3`, `libm`, `libz` and `libudev1`, from the base image. The build fails if `openocd` does not run, is not the given commit and version, or lacks the `riscv` target and the adapters of the table. OpenOCD is distributed under the GPL-2.0-or-later.

## 2. Publication

| Item | Value |
| :--- | :--- |
| Recipe | `docker/base/gcc/Dockerfile` |
| Workflow | `GCC image` |
| Tags | `<GCC commit>` and `latest` |
| Labels | `riscv-gnu-toolchain.commit`, `riscv-gnu-toolchain.variants` (the number of library variants), `riscv-gnu-toolchain.gdb` (empty in the images the workflow publishes, so the GDB version is read from the `.tag` of section 1), `gdb.python`, `gdb.uv` and `gdb.guile` (the versions of the Python, `uv` and Guile embedded in GDB), `openocd.commit` and `openocd.version`, besides the `org.opencontainers.image.*` ones described in [README.md](README.md) |
| Schedule | every day, 03:00 UTC |
| Platforms | `linux/amd64` and `linux/arm64` |

The GCC has no release to follow, so the scheduled run takes the latest commit of the `master` branch of `riscv-gnu-toolchain` on which its `Build` workflow succeeded, and builds only if the image for that commit does not exist or exists with another number of library variants than the recipe builds. The upstream `Build` takes hours, so that commit is usually about a day behind the head, and a commit still running is skipped, not waited for. A commit whose `Build` failed or was cancelled is skipped too. The number of library variants is in a label because the commit alone does not say it: the run compares the label of the image of the commit with the number the recipe builds, and builds the same commit again when they differ. For the same reason, the run rebuilds the commit when the series of the `gdb.python` label differs from the series of the Python of `ci-vhdl`. The Python version is the latest of the series the latest `uv` knows (the workflow copies the `/uv` binary out of the official image and runs it on the runner, because that image has no shell and no libc `uv` can detect), the Guile version is that of the Ubuntu package, and OpenOCD is the head of the `master` branch at build time. `Picolibc image`, `Glibc image` and `CI images` follow, as the [overview of the images](README.md) describes.

## 3. Manual run

| Field | Meaning |
| :--- | :--- |
| `commit` | the `riscv-gnu-toolchain` commit; empty, the latest one whose upstream `Build` succeeded |
| `openocd_commit` | the OpenOCD commit; empty, the head of the `master` branch |
| `ignore_ci` | with no `commit`, take the head of the default branch whatever its CI says |
| `force` | rebuild and republish even if the image for that commit exists |

## 4. Building locally

```bash
docker build -f docker/base/gcc/Dockerfile -t base-gcc \
  --build-arg RISCV_GNU_TOOLCHAIN_COMMIT="$(git ls-remote https://github.com/riscv-collab/riscv-gnu-toolchain HEAD | cut -f1)" \
  --build-arg PYTHON_VERSION="$(sed -n 's/^ARG PYTHON_VERSION=//p' docker/ci/vhdl/Dockerfile)" \
  --build-arg OPENOCD_COMMIT="$(git ls-remote https://github.com/openocd-org/openocd refs/heads/master | cut -f1)" .
```

The build takes from tens of minutes to over an hour, depending on the machine.

| Argument | Default | Meaning |
| :--- | :--- | :--- |
| `BASE_IMAGE` | `ubuntu:26.04` | base image (multi-architecture) |
| `RISCV_GNU_TOOLCHAIN_COMMIT` | none | the `riscv-gnu-toolchain` commit |
| `RISCV_GNU_TOOLCHAIN_RELEASE` | empty | the release the commit belongs to; a release named for its date gives the date of line 2 of the `.tag`, and without one the date of the commit is used |
| `RISCV_GNU_TOOLCHAIN_GCC_VERSION` | empty | the GCC version on line 2 of the `.tag`; empty, it reads the `BASE-VER` of the GCC it builds |
| `RISCV_GNU_TOOLCHAIN_GDB_VERSION` | empty | the GDB version of the `riscv-gnu-toolchain.gdb` label; when given, the build fails if it differs from the version of the GDB it builds; empty, the label is empty |
| `PYTHON_VERSION` | none | the Python embedded in GDB, the series of the `ARG PYTHON_VERSION` of `docker/ci/vhdl/Dockerfile` (`3.14`) or a full version of it (`3.14.10`), which goes in the `gdb.python` label; with the full version, the build fails if the installed Python is another one |
| `UV_IMAGE` | `ghcr.io/astral-sh/uv:latest` | the official `uv` image the build stage copies the `uv` that installs that Python from |
| `UV_VERSION` | empty | the `uv` version of the `gdb.uv` label; when given, the build fails if the copied `uv` is another one |
| `GUILE_SERIES` | `3.0` | the series of the Guile embedded in GDB, the Ubuntu package `guile-<series>-dev` |
| `GUILE_VERSION` | empty | the Guile version of the `gdb.guile` label; when given, the build fails if the linked Guile is another one |
| `OPENOCD_COMMIT` | none | the OpenOCD commit, which goes in the `openocd.commit` label and on line 1 of `.openocd.tag` |
| `OPENOCD_VERSION` | empty | the version in the `configure.ac` of that commit (`0.12.0+dev`), for the `openocd.version` label; when given, the build fails if the built OpenOCD is another one |
| `MULTILIB` | the list of `scripts/gcc-multilib.sh` (the 384 variants) | the variants, in the format of the GCC option `--with-multilib-generator` |

---

Copyright 2026 Insper. Licensed under the [Apache License, Version 2.0](../../../LICENSE).
