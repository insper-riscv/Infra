# base-rust

`ghcr.io/<organization>/base-rust` holds the Rust toolchain to build, test and debug bare-metal RV32 code, with the `cargo` tools the organization guides require, in `/opt/rust`. [`ci-elf`](ci-elf.md) copies that directory and, in the `default` set, keeps only the pre-compiled `riscv32i-unknown-none-elf` target; the others use `-Zbuild-std` (section 5 of [libs-build.md](libs-build.md)). The overview of the images is in [README.md](README.md).

## 1. What it holds

| Item | Detail | Path |
| :--- | :--- | :--- |
| Toolchain | `rustc`, `cargo` and the host `std` of the stable release, installed by `rustup` with the minimal profile | `/opt/rust/rustup` (`RUSTUP_HOME`) |
| Components | `rustfmt`, `clippy`, `rust-src` and `llvm-tools` (`llvm-objdump`, `llvm-size`, `llvm-nm`, `llvm-objcopy` and the others of the LLVM of `rustc`) | `/opt/rust/rustup` |
| Targets | `riscv32i-unknown-none-elf`, `riscv32im-unknown-none-elf`, `riscv32imc-unknown-none-elf`, `riscv32imac-unknown-none-elf` and `riscv32imafc-unknown-none-elf`, all tier 2, with `core` and `alloc` prebuilt | `/opt/rust/rustup` |
| `cargo-audit` | built with `cargo install --locked`, because the project publishes no checksum | `/opt/rust/cargo/bin` (`CARGO_HOME`) |
| `cargo-deny` | the release executable, checked against the sha256 the project publishes | `/opt/rust/cargo/bin` |
| `cargo-binutils` | built with `cargo install --locked`; the `cargo objdump`, `cargo size`, `cargo nm`, `cargo objcopy` and `cargo strip` subcommands, and the `rust-objdump`, `rust-size` and other executables, which call `llvm-tools` | `/opt/rust/cargo/bin` |
| `rust-gdb` and `rust-lldb` | the scripts that ship with `rustc`, with the Rust pretty-printers in `lib/rustlib/etc` of the toolchain; `rust-gdb` runs the GDB named by `RUST_GDB` and `rust-lldb` the `lldb` on the `PATH` | `/opt/rust/cargo/bin` |
| `/opt/rust/.tag` | four lines, one for the `rustc` version, one for the `cargo-audit` version, one for the `cargo-deny` version and one for the `cargo-binutils` version | `/opt/rust` |

`RUSTUP_HOME` is readable by any user. `CARGO_HOME` is writable too, so `cargo` can keep the index and the dependencies it downloads there, except for `bin`, which only `root` changes. The image has no file system besides `/opt/rust`, so whoever copies it sets `RUSTUP_HOME=/opt/rust/rustup` and `CARGO_HOME=/opt/rust/cargo` and puts `/opt/rust/cargo/bin` on the `PATH`.

### 1.1. Debugging

The `rust-gdb` pretty-printers are Python scripts, so the GDB `RUST_GDB` names needs embedded Python to show `Vec`, `String`, `Option` and the other `std` types in readable form; without Python, `rust-gdb` opens GDB and shows the types as raw structures. `ci-elf` points `RUST_GDB` at the `riscv32-unknown-elf-gdb` of [`base-gcc`](base-gcc.md). The build of this image checks that the pretty-printers load with the Ubuntu `gdb`, which has Python, on a host program.

A host program loads the pretty-printers by itself, through the `.debug_gdb_scripts` section `rustc` writes into it. An ELF of the `*-unknown-none-elf` targets has no such section, so, in a GDB with Python, the pretty-printers are loaded by the script that ships with the toolchain:

```bash
rust-gdb -ex "source $(rustc --print sysroot)/lib/rustlib/etc/gdb_load_rust_pretty_printers.py" program.elf
```

`rust-lldb` needs an `lldb` on the `PATH`, which neither this image nor `ci-elf` has (section 4).

### 1.2. RV32E

The `riscv32e-unknown-none-elf`, `riscv32em-unknown-none-elf` and `riscv32emc-unknown-none-elf` targets are tier 3, so `rustup` has no prebuilt `core` for them. The `rust-src` of the image lets it be compiled along with the project, on the stable toolchain itself:

```bash
RUSTC_BOOTSTRAP=1 cargo build --release -Z build-std=core --target riscv32em-unknown-none-elf
```

`RUSTC_BOOTSTRAP=1` unlocks the unstable `-Z build-std` option on stable, with no guarantee that it stays the same between versions. The nightly toolchain, which accepts it without that variable, would add 666 MB to the image.

## 2. Publication

| Item | Value |
| :--- | :--- |
| Recipe | `docker/base/rust/Dockerfile` |
| Workflow | `Rust image` |
| Tags | `<rustc>-<hash>` and `latest`, where `<hash>` is the first 7 characters of the sha256 of the versions of `cargo-audit`, `cargo-deny` and `cargo-binutils` (`1.100.1-5084c4a`) |
| Labels | `rust.version`, `cargo-audit.version`, `cargo-deny.version` and `cargo-binutils.version`, plus the `org.opencontainers.image.*` ones described in [README.md](README.md) |
| Schedule | every day, 03:00 UTC |
| Platforms | `linux/amd64` and `linux/arm64` |

The scheduled run resolves the latest stable release of Rust (the `channel-rust-stable.toml` of `static.rust-lang.org`) and of each tool, and builds only when the tag of that combination does not exist yet. `plan-elf` of `CI images` reads the labels of `base-rust:latest`, computes the same tag and puts it in the `ci-elf` combination.

## 3. Manual run

| Field | Meaning |
| :--- | :--- |
| `rust` | the Rust version (`X.Y.Z`); empty, the latest stable |
| `cargo_audit`, `cargo_deny` and `cargo_binutils` | the version of each tool (`X.Y.Z`); empty, the latest release |
| `force` | rebuilds and republishes even if the image of those versions already exists |

## 4. What is left out

| Item | Measured cost (`linux/amd64`) | Reason |
| :--- | :--- | :--- |
| `cargo-expand` | 12 MB, 20 s to compile | it only shows the code after macro expansion, useful during development and not in CI |
| `cargo-bloat` | 2 MB, 7 s to compile | it measures size per function; `cargo size` and `cargo nm` of `cargo-binutils` cover CI |
| `probe-rs` (`probe-rs-tools`) | 45 MB (`probe-rs`, `cargo-flash` and `cargo-embed`), 82 s to compile, and `libudev-dev` at build time | GDB and DAP server for JTAG probes; the board flow of the project uses the USB-Blaster through Quartus, which `probe-rs` does not support |
| Ubuntu `lldb` | 33 MB of packages in `ci-elf`, on top of the LLVM `clang-tidy` already brings | `rust-gdb` with the RISC-V GDB already covers debugging |

## 5. Building locally

```bash
docker buildx build --platform linux/amd64,linux/arm64 -f docker/base/rust/Dockerfile -t base-rust .
```

| Argument | Default | Meaning |
| :--- | :--- | :--- |
| `BASE_IMAGE` | `ubuntu:26.04` | base image of the build stage (multi-architecture) |
| `RUST_TOOLCHAIN` | `stable` | the toolchain `rustup` installs (`stable` or `X.Y.Z`) |
| `CARGO_AUDIT_VERSION` | `latest` (the latest release, resolved during the build) | `cargo-audit` version |
| `CARGO_DENY_VERSION` | `latest` (the latest release, resolved during the build) | `cargo-deny` version |
| `CARGO_BINUTILS_VERSION` | `latest` (the latest release, resolved during the build) | `cargo-binutils` version |

The build fails, before publishing, if a tool does not run, if a `no_std` crate does not compile and link for `riscv32i-unknown-none-elf` and `riscv32im-unknown-none-elf`, or if `rust-gdb` does not load the pretty-printers.

---

Copyright 2026 Insper. Licensed under the [Apache License, Version 2.0](../../../LICENSE).
