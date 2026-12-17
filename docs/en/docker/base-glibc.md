# base-glibc

`ghcr.io/<organization>/base-glibc` holds the Linux GCC of `riscv-gnu-toolchain` (the `make linux` target) with glibc, the kernel headers and the `libstdc++` linked to glibc, under `/opt/riscv-foundation/riscv-linux`. It is a compiler separate from the bare-metal GCC of [`base-gcc`](base-gcc.md), with its own prefix, and it changes neither `base-gcc` nor [`base-picolibc`](base-picolibc.md). The overview of the images is in [README.md](README.md).

## 1. What it holds

| Item | Detail |
| :--- | :--- |
| Binutils and GCC | `riscv64-unknown-linux-gnu-*` (`gcc`, `g++`, `as`, `ld`, `readelf` and the rest), with C and C++ |
| glibc | built by the GCC of the same prefix, once for each variant (section 2), installed into the sysroot `/opt/riscv-foundation/riscv-linux/sysroot` |
| Kernel headers | those of `linux-headers/include` in `riscv-gnu-toolchain`, in the sysroot, under `usr/include` |
| `libstdc++`, `libsupc++` and `libgcc` | from the same GCC, linked to glibc, static and shared, plus the C++ headers in `riscv64-unknown-linux-gnu/include/c++/<GCC version>` |

The file `/opt/riscv-foundation/riscv-linux/.glibc.tag` has two lines. The first is the `riscv-gnu-toolchain` commit, and the second has the GCC, glibc and kernel headers versions and the number of variants (`gcc 16.1.0, glibc 2.44, linux-headers 6.16, 4 variants`).

GCC, glibc and the headers all come from the same `riscv-gnu-toolchain` commit, the one in the `riscv-gnu-toolchain.commit` label of `base-gcc`, so the Linux GCC version is the bare-metal GCC version. There is no patch.

## 2. Variants

There is a single multilib compiler, with the triplet `riscv64-unknown-linux-gnu`, and it picks the variant by `-march` and `-mabi`. An RV32 variant uses the same `riscv64-unknown-linux-gnu-gcc` with `-march=rv32...`, and the ELF comes out 32-bit.

| `-march` | `-mabi` | Directory in the sysroot | Interpreter of a dynamic program | glibc minimum kernel |
| :--- | :--- | :--- | :--- | :--- |
| `rv32imac` | `ilp32` | `lib32/ilp32` | `/lib/ld-linux-riscv32-ilp32.so.1` | 5.4 |
| `rv32imafdc` (`rv32gc`) | `ilp32d` | `lib32/ilp32d` | `/lib/ld-linux-riscv32-ilp32d.so.1` | 5.4 |
| `rv64imac` | `lp64` | `lib64/lp64` | `/lib/ld-linux-riscv64-lp64.so.1` | 4.15 |
| `rv64imafdc` (`rv64gc`) | `lp64d` | `lib64/lp64d` | `/lib/ld-linux-riscv64-lp64d.so.1` | 4.15 |

The set is that of `riscv-gnu-toolchain` itself. The Linux GCC does not accept `--with-multilib-generator` (only the ELF one does), so other variants cannot be chosen without changing the source. The RV32 glibc has only the `ilp32` and `ilp32d` ABIs (the `LIBC_SLIBDIR_RTLDDIR` entries of `sysdeps/unix/sysv/linux/riscv/configure.ac` list only those two), and the RV64 one only `lp64` and `lp64d`. The compiler default is `rv64gc` with `lp64d`.

The glibc version, `2.44`, comes from `version.h` of the `glibc` submodule, and the kernel headers version, `6.16`, from `linux-headers/include/linux/version.h`. The minimum kernel of each width is the `arch_minimum_kernel` of the glibc `configure.ac`, and the build uses `--enable-kernel=3.0.0`, below that minimum, so the architecture one applies.

## 3. Build verification

The `Dockerfile` fails before publishing if the compiler does not list the four variants, or if a C program and a C++ program (with `std::vector`, `std::map` and an exception) do not compile and link, static and dynamic, for each one. The script is `docker/base/glibc/smoke.sh`, and it also checks the class, the machine, the floating-point ABI and the interpreter of each ELF. No program is run, because running them depends on Linux on RV32 and RV64.

## 4. Size and time

Measured with `riscv-gnu-toolchain` commit `317ee3d`, in a 28-core build (a workstation shared with other jobs).

| Item | Value |
| :--- | :--- |
| Build time | 1128 s (about 19 minutes) |
| Prefix, symbols kept | 2.7 GB |
| Prefix, host programs stripped | 744 MB |
| Sysroot (glibc and headers) | 213 MB |
| `libexec` (`cc1`, `cc1plus` and the `lto`) | 204 MB |
| `bin` | 108 MB |
| `riscv64-unknown-linux-gnu` (`libstdc++` and C++ headers) | 120 MB |
| `lib` (`libgcc` and GCC headers) | 85 MB |

A static C++ program with a container and an exception is about 2 MB on RV64.

## 5. Publishing

| Item | Value |
| :--- | :--- |
| Recipe | `docker/base/glibc/Dockerfile` |
| Image | `base-glibc` |
| Tags | `<riscv-gnu-toolchain commit>` and `latest` |
| Labels | `riscv-gnu-toolchain.commit`, `glibc.gcc`, `glibc.version` and `glibc.linux-headers`, besides the `org.opencontainers.image.*` described in [README.md](README.md) |
| Platforms | `linux/amd64` and `linux/arm64`, each built on its native runner, because the result includes the compiler, which is a host program |

## 6. Building locally

```bash
docker build -f docker/base/glibc/Dockerfile -t base-glibc \
  --build-arg RISCV_GNU_TOOLCHAIN_COMMIT="$(docker image inspect base-gcc --format '{{index .Config.Labels "riscv-gnu-toolchain.commit"}}')" .
```

| Argument | Default | Meaning |
| :--- | :--- | :--- |
| `BASE_IMAGE` | `ubuntu:26.04` | base image |
| `RISCV_GNU_TOOLCHAIN_COMMIT` | none | the `riscv-gnu-toolchain` commit to build |
| `PREFIX` | `/opt/riscv-foundation/riscv-linux` | the install prefix, which the sysroot records |
| `GCC_VERSION`, `GLIBC_VERSION` and `LINUX_HEADERS_VERSION` | empty | when given, the build fails if the version it builds differs, and they go into the labels |

## 7. Usage

```bash
export PATH=/opt/riscv-foundation/riscv-linux/bin:$PATH
riscv64-unknown-linux-gnu-g++ -march=rv32gc -mabi=ilp32d -static -o app app.cpp   # RV32, static
riscv64-unknown-linux-gnu-g++ -march=rv64gc -mabi=lp64d -o app app.cpp            # RV64, dynamic
```

A dynamic program needs, on the target, the glibc of the variant in `/lib` (the interpreter of section 2) and `libstdc++.so.6`, `libgcc_s.so.1`, `libm.so.6` and `libc.so.6`, which are in the sysroot.

---

Copyright 2026 Insper. Licensed under the [Apache License, Version 2.0](../../../LICENSE).
