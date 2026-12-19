# ci-elf

`ghcr.io/<organization>/ci-elf` is level 2 of the CI images, with what builds and runs an ELF, that is, what compiles assembly and C. It is [`ci-vhdl`](ci-vhdl.md) plus the RISC-V GCC with picolibc and libstdc++ ([`base-gcc`](base-gcc.md)), the Linux GCC with glibc ([`base-glibc`](base-glibc.md)), Spike ([`base-spike`](base-spike.md)), Rust ([`base-rust`](base-rust.md)), `clang`, `clang-format` and `clang-tidy`. [`ci-act4`](ci-act4.md) and the images after it are built on it. The overview of the images is in [README.md](README.md).

The image ships a ready `libc`, `libstdc++` and `libgcc` only for the `rv32i/ilp32` variant. Those of any other variant, RV64 included, are generated on demand by [`libs-build`](libs-build.md), in about 2 minutes. `riscv-tools` calls the generator by itself in `compile` (or in `build-libs`) and keeps the result in `build/libs` in the project, so only the first compilation of each variant pays that time.

## 1. What it adds to ci-vhdl

| Component | Detail | Path |
| :--- | :--- | :--- |
| RISC-V GCC | `riscv32-unknown-elf` target, with the 384 library variants (192 of RV32 and 192 of RV64) of [`base-gcc`](base-gcc.md); with `LIBS_SET` `default` or `none`, the `libgcc` and the `crt`s stay only in the `rv32i/ilp32` variant, and the others come from [`libs-build`](libs-build.md) | `/opt/riscv-foundation/riscv32-elf` |
| GDB | the `riscv32-unknown-elf-gdb` of `base-gcc`, with Python and Guile embedded; the Python is the one `ci-vhdl` installs with `uv`, linked through the directory of the series (section 1.3.1 of [base-gcc.md](base-gcc.md)) | `/opt/riscv-foundation/riscv32-elf/bin` |
| OpenOCD | the `openocd` of `base-gcc`, with the RISC-V target and the adapters of section 1.4 of [base-gcc.md](base-gcc.md) | `/opt/riscv-foundation/riscv32-elf/bin` and `share/openocd` |
| Linux GCC | the `riscv64-unknown-linux-gnu-gcc` with glibc and libstdc++ of [`base-glibc`](base-glibc.md), when it is published | `/opt/riscv-foundation/riscv-linux` |
| `guile-3.0-libs` | the runtime of the Guile GDB embeds (`libguile` and its Scheme modules), of the series `base-gcc` built it with | `/usr/lib` and `/usr/share/guile` |
| picolibc and libstdc++ | the C and C++ libraries of that GCC, from `base-picolibc` (the 32-bit variants) and `base-picolibc-rv64` (the 64-bit variants), only for the variants of the pre-built set (`.libs-set` and `.libs-set-rv64`, section 2.5 of [base-picolibc.md](base-picolibc.md)). In the `default` set, that is `rv32i/ilp32`, and the 64-bit image brings no library. The library directories of the two images do not overlap, and the files both have (headers, specs and linker scripts) are identical | `/opt/riscv-foundation/riscv32-elf` |
| `libs-build` | the command that generates the other variants on demand ([libs-build.md](libs-build.md)), with the reduced GCC tree and the picolibc source that `base-picolibc` leaves in `libs-src` | `/usr/local/bin/libs-build` and `/opt/riscv-foundation/riscv32-elf/libs-src` |
| `libs-build` host packages | `build-essential`, `libmpc-dev`, `libmpfr-dev`, `libgmp-dev`, `zlib1g-dev`, `gawk`, `bison`, `flex` and `texinfo`, and `meson` and `ninja` in a separate `uv` install, with both commands in `/usr/local/bin` | `/usr`, `/opt/libs-build` |
| Spike | `spike` with its debug module at `0x70000000` and, when [`base-spike`](base-spike.md) brings it, `spike-debug` with it at `0x0`, to debug with OpenOCD | `/opt/riscv-foundation/spike` |
| Debug test suite | the `debug` folder of `riscv-tests` and `riscv-test-env`, with `pexpect`, `ptyprocess` and `PyYAML` in the `python3` of the image, and `netcat-openbsd` (section 1.1) | `/opt/riscv-tests` |
| Trace decoders | `etrace-model`, `etrace-decode` and `nexrv`, independent of the project decoders (section 1.2) | `/opt/riscv-trace`, with `bin` on the `PATH` |
| `device-tree-compiler` | the `dtc` that Spike calls to build the device tree | `/usr/bin` |
| `libmpc3` and `libmpfr6` | the libraries `cc1` of the RISC-V GCC links against, from Ubuntu | `/usr/lib` |
| `clang-format` and `clang-tidy` | those of the LLVM Ubuntu 26.04 packages, to check C and C++ code | `/usr/bin` |
| `clang` and `libclang` | of the same LLVM: `clang` compiles the C of the `-sys` crates for the host and for RV32, and `libclang` is the library `bindgen` loads to generate the bindings | `/usr/bin`, `/usr/lib` |
| Rust | the directory of [`base-rust`](base-rust.md): the stable toolchain with `rustfmt`, `clippy`, `rust-src`, `llvm-tools` and, in the `default` set, only the pre-compiled `riscv32i-unknown-none-elf` target (the other targets use `-Zbuild-std`, section 5 of [libs-build.md](libs-build.md)), `cargo-audit`, `cargo-deny`, `cargo-binutils` and the `rust-gdb` and `rust-lldb` scripts. `CARGO_HOME` is writable by any user, for the index and the dependencies `cargo` downloads, except for `bin` | `/opt/rust` (`RUSTUP_HOME` at `/opt/rust/rustup`, `CARGO_HOME` at `/opt/rust/cargo`) |

The GCC, the Linux GCC, GDB, OpenOCD, picolibc, Spike and Rust are already on the `PATH`, and `RUST_GDB=riscv32-unknown-elf-gdb` makes `rust-gdb` open the RISC-V GDB of `base-gcc` with the Rust pretty-printers (they need a GDB with Python). The executables of the RISC-V GCC are named `riscv32-unknown-elf-*`, so they do not clash with the host `gcc` that comes from `ci-vhdl`.

The second line of `/opt/riscv-foundation/riscv32-elf/.tag` ends with `384 variants, libgcc for <n> RV32 and <m> RV64`. The first number is how many variants the compiler knows, and the other two count the `libgcc.a` files the image has, `1` and `0` with the `default` `LIBS_SET`. Asking GCC for the `libgcc` of a variant the image does not have is not an error, because it returns the `rv32i/ilp32` one, even for `rv64`. The right library comes from [`libs-build`](libs-build.md).

### 1.1. Debug test suite

The suite compiles programs, starts Spike and OpenOCD and debugs with GDB. It needs `spike-debug`, because the debug module ROM of Spike only works at address `0x0`, and it writes to the current folder, so it runs from a copy.

```bash
cp -a /opt/riscv-tests /tmp/riscv-tests && cd /tmp/riscv-tests/debug
./gdbserver.py targets/RISC-V/spike32.py --sim_cmd spike-debug
```

On the `spike32` target, two tests do not pass: `FreeRtosTest`, in which OpenOCD refuses the target in the FreeRTOS compatibility list, and `UnavailableHaltedTest`, which times out reading the exposed CSRs. `gdbserver.py` compiles with `/opt/riscv-tests/gcc`, which defines `NULL` for the semihosting program, and debugs with `riscv32-unknown-elf-gdb`; both variables already come in the environment of the image.

### 1.2. Trace decoders

Each one checks the project decoder against a second implementation.

| Command | Origin | Covers | Does not cover |
| :--- | :--- | :--- | :--- |
| `etrace-model` | Python reference model of the `E-Trace` specification (BSD-2-Clause) | the base instruction algorithm; `data_decoder_model.py`, next to it, decodes the data trace | implicit return, branch prediction and jump target cache |
| `etrace-decode` | the `simple` example of the FZI `riscv-etrace` (Apache-2.0), in Rust, with packets in the SMI format | full and delta address, sequentially inferable jump, implicit return and support packet | branch prediction, jump target cache and data trace |
| `nexrv` | C reference code of `N-Trace` (permissive IAR license in the source headers) | encoding, decoding, conversion and comparison of `N-Trace` | |

## 2. Publication

| Item | Value |
| :--- | :--- |
| Recipe | `docker/ci/elf/Dockerfile` |
| Workflow | `CI images`, jobs `plan-elf` and `elf` |
| Tags | `latest`, `sha-<Infra commit>` and `vhdl-<12 of the digest>-gcc-<name>-picolibc-<name>-spike-<name>-variants-<N>-rust-<base-rust tag>`, where `<N>` is the number of library variants of the GCC and the `base-rust` tag is the `rustc` version followed by a hash of the versions of the `cargo` tools. With `base-glibc`, the tag gains `-g<last 6 of the digest>`, and with a `LIBS_SET` other than `default`, `-<LIBS_SET>` |
| Labels | `riscv-gnu-toolchain.commit`, `picolibc.commit` and `riscv-isa-sim.commit`; `rust.version`, `cargo-audit.version`, `cargo-deny.version` and `cargo-binutils.version`, copied from the labels of `base-rust`; and those of `ci-vhdl`, inherited |
| Schedule | in the same run as `ci-vhdl`, right after it: every day, 03:00 UTC, and when `GCC image`, `Picolibc image`, `Spike image`, `Rust image` or `Glibc image` finishes |

The picolibc is the latest `base-picolibc` and `base-picolibc-rv64`. The workflow assembles only when those two images were compiled with the latest `base-gcc`; if a `GCC image` or a `Picolibc image` run is going, it waits.

Rust is `base-rust:latest`, which follows the latest stable release of Rust and of each tool. `plan-elf` reads the versions from its labels and puts its tag in the combination, so a new Rust or tool makes a new combination, which also rebuilds the levels above. `clang`, `clang-format` and `clang-tidy` follow the Ubuntu packages, like the other packages.

Before publishing, the workflow checks that the commits left in the image (the `.tag` files) are the pinned ones, that the GCC compiles with picolibc, that it has a libgcc for every library variant it lists (only when the image keeps them all, as section 1 describes) and a libc and a libstdc++ for every variant of the pre-built set, that `libs-build --check` configures the libstdc++ against the reduced GCC tree, that Spike does not place its debug module at address `0`, and that the `.tag` of `/opt/rust` has the versions of the `base-rust` labels. The `Dockerfile` also compiles and links a `no_std` crate for `riscv32i-unknown-none-elf` (except with `LIBS_SET=none`), builds a library with `core` and `alloc` through `-Zbuild-std`, compiles a C program for `rv64gc` and `rv32gc` when it ships the Linux GCC and runs `rust-gdb --version`. The build itself fails if GDB, in an empty environment (`env -i`), does not run Python, runs a Python of another series than the `python3` of the image, does not run Guile or runs a Guile of another series than the one recorded in the `.tag` of `base-gcc`, and if OpenOCD does not run, is not the version of `.openocd.tag` or lacks the `riscv` target and the `ftdi`, `usb_blaster`, `jtag_vpi`, `remote_bitbang`, `cmsis-dap` and `jlink` adapters.

## 3. Manual run

| Field | Meaning |
| :--- | :--- |
| `from_level` | the level to rebuild from (`vhdl`, `elf`, `act4` or `devtools`): it and the ones above it are rebuilt, the ones below are reused |

## 4. Building locally

```bash
docker build -f docker/ci/elf/Dockerfile -t ci-elf \
  --build-arg VHDL_IMAGE=ci-vhdl --build-arg GCC_IMAGE=base-gcc --build-arg PICOLIBC_IMAGE=base-picolibc \
  --build-arg PICOLIBC_RV64_IMAGE=base-picolibc-rv64 --build-arg SPIKE_IMAGE=base-spike --build-arg RUST_IMAGE=base-rust .
```

To include the Linux GCC, add `--build-arg GLIBC_IMAGE=base-glibc`.

| Argument | Default | Meaning |
| :--- | :--- | :--- |
| `VHDL_IMAGE` | `ci-vhdl:latest` | the level below |
| `GCC_IMAGE` | `base-gcc:latest` | where the GCC comes from |
| `PICOLIBC_IMAGE` | `base-picolibc:latest` | where picolibc comes from |
| `PICOLIBC_RV64_IMAGE` | `base-picolibc-rv64:latest` | where the 64-bit variants of picolibc come from |
| `SPIKE_IMAGE` | `base-spike:latest` | where Spike comes from |
| `RUST_IMAGE` | `base-rust:latest` | where Rust comes from |
| `MESON_VERSION` and `NINJA_VERSION` | the versions pinned in the recipe | the `meson` and `ninja` of `libs-build` |
| `GLIBC_IMAGE` | `no-glibc` (empty stage) | where the Linux GCC with glibc comes from (see [base-glibc.md](base-glibc.md)), copied to `/opt/riscv-foundation/riscv-linux`; the workflow passes `base-glibc` by digest when it is published |
| `LIBS_SET` | `default` | the set of the picolibc images; with `default` Rust ships only the `riscv32i-unknown-none-elf` target, and with `none` none |
| `RUST_TOOLCHAIN`, `CARGO_AUDIT_VERSION`, `CARGO_DENY_VERSION` and `CARGO_BINUTILS_VERSION` | empty | the versions of the copied `base-rust`, for the labels; when given, the build fails if the `.tag` of `/opt/rust` has another |
| `RISCV_TESTS_COMMIT` and `RISCV_TEST_ENV_COMMIT` | the commits pinned in the recipe | the debug test suite of `riscv-tests` and `riscv-test-env` |
| `TRACE_SPEC_COMMIT`, `RISCV_ETRACE_COMMIT` and `NEXUS_TRACE_COMMIT` | the commits pinned in the recipe | the sources of `etrace-model`, `etrace-decode` and `nexrv` |
| `PEXPECT_VERSION`, `PTYPROCESS_VERSION` and `PYYAML_VERSION` | the versions pinned in the recipe | the Python modules of the debug test suite |

## 5. Verifying

```bash
docker run --rm ci-elf riscv32-unknown-elf-gcc --version
docker run --rm ci-elf riscv32-unknown-elf-gcc -print-multi-lib
docker run --rm ci-elf spike --help
docker run --rm ci-elf cargo clippy --version
docker run --rm ci-elf rustup target list --installed
docker run --rm ci-elf clang-tidy --version
docker run --rm ci-elf riscv32-unknown-elf-gdb -batch -ex "python import sys; print(sys.version)" -ex "guile (display (version)) (newline) (force-output)"
docker run --rm ci-elf openocd --version
docker run --rm -v "$PWD:/infra:ro" ci-elf uv run --no-project /infra/tests/isa_extensions.py
```

The last command compiles, for each extension of phase 1, a program in C, C++ and Rust and checks in the disassembly that the instruction was generated. The cases are in `tests/isa_extensions.toml`, and where the compiler does not generate the instruction the case uses inline `asm` and says why. The `Libs build test` workflow runs the same command.

The second command prints one line for each library variant of [`base-gcc`](base-gcc.md), and `cat /opt/riscv-foundation/riscv32-elf/.libs-set` those the image ships pre-built for 32 bits.

---

Copyright 2026 Insper. Licensed under the [Apache License, Version 2.0](../../../LICENSE).
