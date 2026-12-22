# base-glibc

`ghcr.io/<organization>/base-glibc` holds the Linux GCC of `riscv-gnu-toolchain` (the `make linux` target) with glibc, the headers of the latest Linux kernel release and the `libstdc++` linked to glibc, under `/opt/riscv-foundation/riscv-linux`. It is a compiler separate from the bare-metal GCC of [`base-gcc`](base-gcc.md), with its own prefix, and it changes neither `base-gcc` nor [`base-picolibc`](base-picolibc.md). The overview of the images is in [README.md](README.md).

## 1. What it holds

| Item | Detail |
| :--- | :--- |
| Binutils and GCC | `riscv64-unknown-linux-gnu-*` (`gcc`, `g++`, `as`, `ld`, `readelf` and the rest), with C and C++ |
| glibc | built by the GCC of the same prefix, once for each variant (section 2), installed into the sysroot `/opt/riscv-foundation/riscv-linux/sysroot` |
| Kernel headers | those of the highest mainline release `vX.Y` of the Linux kernel, not the `linux-headers` of `riscv-gnu-toolchain`, installed for RISC-V into the sysroot, under `usr/include` (section 2.1) |
| `libstdc++`, `libsupc++` and `libgcc` | from the same GCC, linked to glibc, static and shared, plus the C++ headers in `riscv64-unknown-linux-gnu/include/c++/<GCC version>` |

The file `/opt/riscv-foundation/riscv-linux/.glibc.tag` has three lines. The first is the `riscv-gnu-toolchain` commit, the second the commit of the kernel tag, and the third has the GCC, glibc and kernel headers versions and the number of variants (`gcc 16.1.0, glibc 2.44, linux-headers 7.3, 4 variants`).

GCC and glibc come from the same `riscv-gnu-toolchain` commit, the one in the `riscv-gnu-toolchain.commit` label of `base-gcc`, so the Linux GCC version is the bare-metal GCC version. The kernel headers come from the kernel itself. There is no patch.

The libraries of the variants of section 2 come ready in the image. [`libs-build`](libs-build.md) generates only those of the bare-metal GCC.

## 2. Variants

There is a single multilib compiler, with the triplet `riscv64-unknown-linux-gnu`, and it picks the variant by `-march` and `-mabi`. An RV32 variant uses the same `riscv64-unknown-linux-gnu-gcc` with `-march=rv32...`, and the ELF comes out 32-bit.

| `-march` | `-mabi` | Directory in the sysroot | Interpreter of a dynamic program | glibc minimum kernel |
| :--- | :--- | :--- | :--- | :--- |
| `rv32imac` | `ilp32` | `lib32/ilp32` | `/lib/ld-linux-riscv32-ilp32.so.1` | 5.4 |
| `rv32imafdc` (`rv32gc`) | `ilp32d` | `lib32/ilp32d` | `/lib/ld-linux-riscv32-ilp32d.so.1` | 5.4 |
| `rv64imac` | `lp64` | `lib64/lp64` | `/lib/ld-linux-riscv64-lp64.so.1` | 4.15 |
| `rv64imafdc` (`rv64gc`) | `lp64d` | `lib64/lp64d` | `/lib/ld-linux-riscv64-lp64d.so.1` | 4.15 |

The set is that of `riscv-gnu-toolchain` itself. The Linux GCC does not accept `--with-multilib-generator` (only the ELF one does), so other variants cannot be chosen without changing the source. The RV32 glibc has only the `ilp32` and `ilp32d` ABIs (the `LIBC_SLIBDIR_RTLDDIR` entries of `sysdeps/unix/sysv/linux/riscv/configure.ac` list only those two), and the RV64 one only `lp64` and `lp64d`. The compiler default is `rv64gc` with `lp64d`.

The glibc version comes from `version.h` of the `glibc` submodule. The minimum kernel of each width is the `arch_minimum_kernel` of the glibc `configure.ac`, which glibc records in the `ABI-tag` note of `libc.so.6` (5.4.0 on RV32 and 4.15.0 on RV64). The build uses `--enable-kernel=3.0.0`, below those minimums, so the architecture one applies, with newer headers too.

### 2.1. Kernel headers

The release is the highest mainline tag `vX.Y` of Linus Torvalds's repository whose tarball `linux-X.Y.tar.xz` is already in the `sha256sums.asc` list of cdn.kernel.org (`.github/scripts/kernel-tag.sh`; a tag that was just created, with no tarball published yet, leaves the image at the previous version instead of failing the build), without `-rc` and without stable points `X.Y.Z`, never a moving branch. The `Dockerfile` downloads `linux-X.Y.tar.xz` from cdn.kernel.org, checks the PGP signature of the `sha256sums.asc` of the same directory (the key has to be `KERNEL_KEY`), its sha256 against it and the commit that `git archive` records in the tarball against `KERNEL_COMMIT`, installs it with `make headers_install ARCH=riscv` and hands the result to the `configure` of `riscv-gnu-toolchain` in `--with-linux-headers-src`, which uses it instead of its `linux-headers`. A new kernel release gives another image tag, and the workflow builds it.

## 3. Build verification

The `Dockerfile` fails before publishing if the headers of the sysroot are not those of `KERNEL_TAG`, if the compiler does not list the four variants, if the glibc minimum kernel of a variant is not the one of section 2, or if a C program and a C++ program (with `std::vector`, `std::map` and an exception) do not compile and link, static and dynamic, for each one. The script is `docker/base/glibc/smoke.sh`, which uses the functions of `smoke-lib.sh`, writes the programs with `programs.sh` and also checks the class, the machine, the floating-point ABI and the interpreter of each ELF. No program is run, because running them depends on Linux on RV32 and RV64.

## 4. Size and time

Measured with `riscv-gnu-toolchain` commit `317ee3d` and the kernel `v7.3` headers, in a build limited to 12 cores.

| Item | Value |
| :--- | :--- |
| Toolchain build time | 1409 s (about 23 minutes) |
| `make headers_install` | 13 s |
| Disk of the build tree | 13 GB |
| Prefix, symbols kept | 2.7 GB |
| Prefix, host programs stripped | 744 MB |
| Sysroot (glibc and headers) | 214 MB |
| `libexec` (`cc1`, `cc1plus` and the `lto`) | 204 MB |
| `bin` | 108 MB |
| `riscv64-unknown-linux-gnu` (`libstdc++` and C++ headers) | 120 MB |
| `lib` (`libgcc` and GCC headers) | 85 MB |

A static C++ program with a container and an exception is about 2 MB on RV64.

## 5. Publishing

| Item | Value |
| :--- | :--- |
| Recipe | `docker/base/glibc/Dockerfile` |
| Workflow | `Glibc image` |
| Image | `base-glibc` |
| Tags | `<riscv-gnu-toolchain commit>-<kernel commit>` and `latest` |
| Labels | `riscv-gnu-toolchain.commit`, `kernel.tag`, `kernel.commit`, `glibc.gcc`, `glibc.version` and `glibc.linux-headers`, besides the `org.opencontainers.image.*` described in [README.md](README.md) |
| Schedule | every day, 03:20 UTC, and when `GCC image` succeeds on `main` |
| Platforms | `linux/amd64` and `linux/arm64`, each built on its native runner, because the result includes the compiler, which is a host program |

## 6. Manual run

| Field | Meaning |
| :--- | :--- |
| `commit` | the `riscv-gnu-toolchain` commit; empty, the one of the latest `base-gcc` |
| `kernel_tag` | the kernel tag `vX.Y`; empty, the highest one |
| `force` | rebuild and republish even if the image for those commits exists |

## 7. Building locally

```bash
docker build -f docker/base/glibc/Dockerfile -t base-glibc \
  --build-arg RISCV_GNU_TOOLCHAIN_COMMIT="$(docker image inspect base-gcc --format '{{index .Config.Labels "riscv-gnu-toolchain.commit"}}')" \
  --build-arg KERNEL_TAG="$(git ls-remote --tags --refs https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git 'v*' | sed 's|.*refs/tags/||' | grep -E '^v[0-9]+\.[0-9]+$' | sort -V | tail -n 1)" .
```

| Argument | Default | Meaning |
| :--- | :--- | :--- |
| `BASE_IMAGE` | `ubuntu:26.04` | base image |
| `RISCV_GNU_TOOLCHAIN_COMMIT` | none | the `riscv-gnu-toolchain` commit to build |
| `KERNEL_TAG` | none | the kernel tag `vX.Y` the headers come from |
| `KERNEL_COMMIT` | empty | when given, the build fails if the commit of the tarball differs |
| `PREFIX` | `/opt/riscv-foundation/riscv-linux` | the install prefix, which the sysroot records |
| `GCC_VERSION`, `GLIBC_VERSION` and `LINUX_HEADERS_VERSION` | empty | when given, the build fails if the version it builds differs, and they go into the labels |

## 8. Usage

```bash
export PATH=/opt/riscv-foundation/riscv-linux/bin:$PATH
riscv64-unknown-linux-gnu-g++ -march=rv32gc -mabi=ilp32d -static -o app app.cpp   # RV32, static
riscv64-unknown-linux-gnu-g++ -march=rv64gc -mabi=lp64d -o app app.cpp            # RV64, dynamic
```

A dynamic program needs, on the target, the glibc of the variant in `/lib` (the interpreter of section 2) and `libstdc++.so.6`, `libgcc_s.so.1`, `libm.so.6` and `libc.so.6`, which are in the sysroot.

---

Copyright 2026 Insper. Licensed under the [Apache License, Version 2.0](../../../LICENSE).
