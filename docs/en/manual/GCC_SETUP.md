# Building the RISC-V GCC

How to build the RISC-V GCC from source and install it into the shared
cache `/opt/riscv-foundation`, on Debian-like (`apt`) and RHEL-like
(`dnf`/`yum`) distros. The build produces these binaries (all with the
`riscv32-unknown-elf-` prefix, omitted below) and libraries:

| Component | Role |
| :--- | :--- |
| `as` | Assembler |
| `ld`, `ld.bfd` | Linker |
| `ar`, `ranlib` | Creates and indexes static libraries (`.a`) |
| `objcopy` | Copies/converts a binary between formats (e.g. ELF to raw binary) |
| `objdump` | Disassembles a binary into assembly, lists sections and symbols |
| `nm` | Lists a binary's symbols |
| `readelf` | Inspects an ELF's internal structure |
| `addr2line` | Translates a memory address into a source file/line |
| `elfedit` | Edits fields of an ELF header |
| `size` | Shows the size of each section of a binary |
| `strings` | Lists human-readable text sequences inside a binary |
| `strip` | Removes symbols/debug info from a binary |
| `gcc`, `cpp` | C compiler and preprocessor |
| `g++`, `c++` | C++ compiler |
| `gcc-ar`, `gcc-nm`, `gcc-ranlib` | LTO-aware variants of `ar`/`nm`/`ranlib` |
| `gcov`, `gcov-dump`, `gcov-tool` | Code coverage |
| `lto-dump` | Inspects LTO information inside an object |
| `gdb` | Debugger: single-steps, breakpoints, reads registers and memory, against a remote target (simulator or hardware via JTAG/debug module) |
| `gdb-add-index` | Generates a symbol index for `gdb` to load faster |
| `gstack` | Prints the stack trace of a running process, via `gdb` |
| `run` | RISC-V simulator of the GDB tree: runs a compiled RISC-V binary on the host |
| picolibc (`libc.a` + headers) | Bare-metal C library, built for the `rv32i/ilp32` variant (the others come from `libs-build`, section 3.3): covers `printf`, `scanf`, `malloc` and `free` without depending on an operating system |
| `libstdc++` and `libsupc++` | C++ library, built for the `rv32i/ilp32` variant (the others come from `libs-build`) |

## 1. Dependencies

The toolchain's submodules (binutils, gcc and gdb) and picolibc are downloaded in section 2. `meson` and `ninja` build picolibc, and `jq` is used by `libs-build`. `libncurses-dev`, `python3-dev`, `guile-3.0-dev` and `pkg-config` (`ncurses-devel`, `python3-devel`, `guile30-devel` and `pkgconf-pkg-config` on RHEL-like) are used only by GDB, which embeds the system Python and Guile. On a distribution with no Guile 3.0 package, leave its package out and replace `--with-guile=guile-3.0` with `--with-guile=no` in section 3.

### 1.1. Debian-like (`apt`)

```bash
sudo apt-get install -y autoconf automake autotools-dev curl python3 \
  libmpc-dev libmpfr-dev libgmp-dev gawk build-essential bison flex texinfo \
  gperf libtool patchutils bc zlib1g-dev libexpat1-dev meson ninja-build git \
  ca-certificates libncurses-dev python3-dev guile-3.0-dev pkg-config jq
```

Check what is already installed:
```bash
dpkg -s autoconf automake autotools-dev curl python3 libmpc-dev libmpfr-dev \
  libgmp-dev gawk build-essential bison flex texinfo gperf libtool \
  patchutils bc zlib1g-dev libexpat1-dev meson ninja-build git ca-certificates \
  libncurses-dev python3-dev guile-3.0-dev pkg-config jq
```

### 1.2. RHEL-like (`dnf`/`yum`)

On RHEL 8 or newer, `yum` is an alias for `dnf`; the two commands are
equivalent.

```bash
sudo dnf install -y autoconf automake curl git python3 libmpc-devel \
  mpfr-devel gmp-devel gawk bison flex texinfo patchutils gcc gcc-c++ \
  zlib-devel expat-devel meson ninja-build ca-certificates ncurses-devel \
  python3-devel guile30-devel pkgconf-pkg-config jq
```

If any `-devel`, `texinfo`, `meson` or `ninja-build` package is not found,
enable `crb` (RHEL, Rocky, Alma 9) or `powertools` (8), and EPEL for
`ninja-build`, and retry:
```bash
sudo dnf config-manager --set-enabled crb   # or powertools
```

Check what is already installed:
```bash
rpm -q autoconf automake curl git python3 libmpc-devel mpfr-devel gmp-devel \
  gawk bison flex texinfo patchutils gcc gcc-c++ zlib-devel expat-devel \
  meson ninja-build ca-certificates ncurses-devel \
  python3-devel guile30-devel pkgconf-pkg-config jq
```

## 2. Create the cache directory and the source

`/opt/riscv-foundation` is the shared cache directory of the RISC-V tools; adjust the name to your machine. GCC lives in `/opt/riscv-foundation/riscv32-elf`, and the `.tag`
file inside it holds the commit hash of the
[riscv-collab/riscv-gnu-toolchain](https://github.com/riscv-collab/riscv-gnu-toolchain)
that produced its contents.

On a workstation with the `runner` user (see
[RUNNER_SETUP.md](../RUNNER_SETUP.md), section 3), follow section 2.1; on a test machine, without that user, follow section 2.2.

### 2.1. Workstation with a runner

The directory belongs to `runner:runner` and has setgid. On a machine that already has the runner configured it already exists;
otherwise:

```bash
sudo mkdir -p /opt/riscv-foundation
sudo chown runner:runner /opt/riscv-foundation
sudo chmod 2775 /opt/riscv-foundation
```

### 2.2. Test machine, without the `runner` user

The build runs via `sudo`, and the directory has owner `root:root` and mode `755`:

```bash
sudo mkdir -p /opt/riscv-foundation
sudo chmod 755 /opt/riscv-foundation
```

### 2.3. Clone or update the source

This script and the one in section 3 run as whichever owner was chosen in
sections 2.1/2.2:

- On a **workstation (section 2.1)**, run as the `runner` user (or someone in its
  group):
  ```bash
  sudo -u runner bash -c '<script>'
  ```
- On a **test machine (section 2.2)**, run via `sudo`:
  ```bash
  sudo bash -c '<script>'
  ```

The source lives in `/opt/riscv-foundation/riscv-gnu-toolchain` and in
`/opt/riscv-foundation/picolibc`, next to the cache's `riscv32-elf`. picolibc is the latest `1.x.y` release
tag. If `SRC_DIR` does not exist yet, the script
clones the repository's default branch; if it already exists from a
previous run, it does a `pull` to bring in new commits, without needing to
reclone. Before the `pull` it reverts the
patches of section 3.2, so they cannot conflict with upstream:

```bash
set -euo pipefail
SRC_DIR=/opt/riscv-foundation/riscv-gnu-toolchain
PICO_DIR=/opt/riscv-foundation/picolibc

if [ -d "$SRC_DIR/.git" ]; then
  git -C "$SRC_DIR" submodule foreach git checkout -- .
  git -C "$SRC_DIR" pull --ff-only
else
  git clone https://github.com/riscv-collab/riscv-gnu-toolchain "$SRC_DIR"
fi
git -C "$SRC_DIR" submodule sync --recursive
git -C "$SRC_DIR" submodule update --init --depth 1 binutils gcc gdb

# picolibc: the latest 1.x.y release tag
PICO_TAG=$(git ls-remote --tags --refs https://github.com/picolibc/picolibc '1.*' | sed 's|.*refs/tags/||' \
           | grep -E '^1\.[0-9]+\.[0-9]+$' | sort -V | tail -n 1)
rm -rf "$PICO_DIR"
git clone --depth 1 --branch "$PICO_TAG" https://github.com/picolibc/picolibc "$PICO_DIR"
```

Only the three submodules used by the build are downloaded, each with
`--depth 1`, and they stay on disk in `SRC_DIR`.

## 3. Build and install into the cache

### 3.1. Variants

The compiler knows each of these variants, and this procedure builds `libgcc` for all of them, as
[`base-gcc`](../docker/base-gcc.md) does. [`ci-elf`](../docker/ci-elf.md) and the images above it keep only the
`rv32i/ilp32` one. picolibc and `libstdc++`
are pre-built for `rv32i/ilp32` only, and `libs-build` (section 3.3) generates those of another variant. A
library built for fewer extensions runs on a core with more of them, and not the other way around; the compiler
picks the variant by the `-march` and `-mabi` it is given (section 3 of
[base-picolibc.md](../docker/base-picolibc.md)).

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

### 3.2. Build

Run as the same owner as in section 2.3. With `SRC_DIR` already updated, this step checks whether the cache
needs updating and, if so, builds and installs:

```bash
set -euo pipefail
CACHE_DIR=/opt/riscv-foundation/riscv32-elf
SRC_DIR=/opt/riscv-foundation/riscv-gnu-toolchain
INFRA_DIR=/path/to/Infra
PICO_DIR=/opt/riscv-foundation/picolibc
MULTILIB="$(bash "$INFRA_DIR/scripts/gcc-multilib.sh")"
COMMIT=$(git -C "$SRC_DIR" rev-parse HEAD)

if [ "$(cat "$CACHE_DIR/.tag" 2>/dev/null)" = "$COMMIT" ] \
  && [ "$(cat "$CACHE_DIR/.picolibc.tag" 2>/dev/null)" = "$(git -C "$PICO_DIR" rev-parse HEAD)" ]; then
  echo "Cache is already at $COMMIT, nothing to do"
  exit 0
fi

BUILD_DIR=$(mktemp -d -p /var/tmp riscv-gcc-build.XXXXXX)
trap "rm -rf \"$BUILD_DIR\"" EXIT
cd "$BUILD_DIR"

rm -rf "$CACHE_DIR" && mkdir -p "$CACHE_DIR"

# patch of libgcc for RV64E, applied once to the source (git apply --check tells if it is already applied)
git -C "$SRC_DIR/gcc" apply --check "$INFRA_DIR/docker/base/gcc/patches/riscv-rv64e-save-restore.patch" && git -C "$SRC_DIR/gcc" apply "$INFRA_DIR/docker/base/gcc/patches/riscv-rv64e-save-restore.patch" || true

# binutils and GDB, with the Makefile of riscv-gnu-toolchain
"$SRC_DIR/configure" --prefix="$CACHE_DIR" --with-arch=rv32i --with-abi=ilp32 --enable-picolibc
make -j"$(nproc)" stamps/build-binutils-picolibc
make -j"$(nproc)" stamps/build-gdb-picolibc \
  GDB_TARGET_FLAGS_EXTRA="--with-python=python3 --with-guile=guile-3.0 --with-libexpat-type=static"

# the compiler, and libgcc for every variant
mkdir gcc && cd gcc
"$SRC_DIR/gcc/configure" --target=riscv32-unknown-elf --prefix="$CACHE_DIR" \
  --disable-shared --disable-threads --with-system-zlib --enable-tls \
  --with-newlib --with-picolibc --with-sysroot="$CACHE_DIR/riscv32-unknown-elf" \
  --disable-libmudflap --disable-libssp --disable-libquadmath --disable-libgomp \
  --disable-nls --disable-tm-clone-registry --src="$SRC_DIR/gcc" \
  --with-multilib-generator="$MULTILIB" \
  --with-arch=rv32i --with-abi=ilp32 --with-isa-spec=20191213 \
  --enable-languages=c,c++ \
  --with-specs='%{mabi=lp64*:%{!mcmodel=*:-mcmodel=medany}}' \
  CFLAGS_FOR_TARGET="-Os" CXXFLAGS_FOR_TARGET="-Os"
make -j"$(nproc)" all-gcc
make install-gcc
make -j"$(nproc)" all-target-libgcc
make install-target-libgcc
cd ..

# picolibc, compiled with that compiler for the rv32i/ilp32 variant
export PATH="$CACHE_DIR/bin:$PATH"
tool=riscv32-unknown-elf
git -C "$PICO_DIR" apply --check "$INFRA_DIR/docker/base/picolibc/patches/riscv-rv64e-macros.patch" && git -C "$PICO_DIR" apply "$INFRA_DIR/docker/base/picolibc/patches/riscv-rv64e-macros.patch"
list="$(bash "$INFRA_DIR/scripts/libs-set.sh" 32 default | cut -d';' -f1 | paste -sd,)"
cat > cross.txt <<EOF
[binaries]
c = ['$tool-gcc', '-nostdlib']
cpp = ['$tool-g++', '-nostdlib']
ar = '$tool-ar'
as = '$tool-as'
nm = '$tool-nm'
strip = '$tool-strip'
[host_machine]
system = 'unknown'
cpu_family = 'riscv32'
cpu = 'riscv32'
endian = 'little'
[properties]
c_args = ['-msave-restore', '-fno-common', '-mcmodel=medlow']
cpp_args = ['-msave-restore', '-fno-common', '-mcmodel=medlow']
skip_sanity_check = true
EOF
meson setup picolibc-build "$PICO_DIR" --cross-file cross.txt --buildtype=minsize \
  --prefix="$CACHE_DIR/$tool" -Dincludedir=include -Dlibdir=lib \
  -Dsysroot-install=true -Dsystem-libc=true -Dtests=false "-Dmultilib-list=$list"
ninja -C picolibc-build install
git -C "$PICO_DIR" rev-parse HEAD > "$CACHE_DIR/.picolibc.tag"

# libsupc++ and libstdc++ of the rv32i/ilp32 variant, against that picolibc
LIBS_SET=default bash "$INFRA_DIR/scripts/cxx-libs.sh" 32 "$SRC_DIR/gcc" "$CACHE_DIR" / 12

# sources and support that libs-build uses to generate the other variants
mkdir -p "$CACHE_DIR/libs-src/picolibc"
bash "$INFRA_DIR/scripts/gcc-min-tree.sh" "$SRC_DIR/gcc" "$CACHE_DIR/libs-src/gcc" "$($tool-gcc -dumpfullversion)"
LIBS_PREFIX="$CACHE_DIR" bash "$INFRA_DIR/scripts/gcc-support.sh" "$SRC_DIR/gcc" "$CACHE_DIR/libs-src/gcc-support"
tar -C "$PICO_DIR" --exclude=.git -cf - . | tar -C "$CACHE_DIR/libs-src/picolibc" -xf -
LIBS_PREFIX="$CACHE_DIR" bash "$INFRA_DIR/scripts/libs-build.sh" --check

echo "$COMMIT" > "$CACHE_DIR/.tag"
```

The script has six stages.

| Stage | What it does |
| :--- | :--- |
| binutils and GDB | The Makefile of riscv-gnu-toolchain builds and installs them for the `riscv32-unknown-elf` target; `--with-arch=rv32i` selects that target and the `ilp32` ABI, and GDB is built with the system Python and Guile embedded and with `libexpat` static |
| compiler | `gcc/configure` is run directly; `--with-multilib-generator` takes the variants as `<arch>-<abi>--` separated by `;` and implies multilib, and `--with-arch`/`--with-abi` set the default variant |
| `libgcc` | Built with the compiler of the previous stage, once for each variant |
| picolibc | Built by `meson` with that compiler for the `rv32i/ilp32` variant and installed into the sysroot |
| `libsupc++` and `libstdc++` | Built by `scripts/cxx-libs.sh` with the installed compiler, against picolibc, for the `rv32i/ilp32` variant |
| `libs-build` sources | The reduced GCC source, the `libgcc` support and the picolibc source go to `libs-src`, inside the cache; `--check` confirms that the reduced tree configures `libstdc++` |

- The build runs out-of-tree, in `/var/tmp`.
- `.tag` is written last.
- The code model `medlow` is the default of the compiler for the RV32 variants, and `--with-specs` adds `-mcmodel=medany` to the RV64 ones (ABIs `lp64*`); picolibc and libstdc++ use the same models.

The build adds the compilation tree, deleted at the end in `/var/tmp`. To adopt a new riscv-gnu-toolchain
release, run the commands from sections 2.3 and 3.2 again.

### 3.3. Generate the libraries of another variant

`libs-build` compiles the `libgcc`, picolibc and `libstdc++` of a variant other than `rv32i/ilp32`, in about
2 minutes on a 28-core machine. It writes only to `--out` and `/tmp`, so it runs as any user:

```bash
INFRA_DIR=/path/to/Infra
export PATH=/opt/riscv-foundation/riscv32-elf/bin:$PATH
bash "$INFRA_DIR/scripts/libs-build.sh" --march rv32imc --mabi ilp32 --width 32 --out "$HOME/libs/rv32imc"
```

To use the result, pass `-isystem <out>/include -B <out>/ -L <out>` to the compiler, besides
`--specs=picolibc.specs`. The full interface is in [libs-build.md](../docker/libs-build.md).

### 3.4. Reduce the size (optional)

This command removes the symbols of the host programs of the install (compiler, linker and the rest), which does not change what the
toolchain produces:

```bash
CACHE_DIR=/opt/riscv-foundation/riscv32-elf
find "$CACHE_DIR/bin" "$CACHE_DIR/libexec" "$CACHE_DIR/riscv32-unknown-elf/bin" -type f -perm /111 \
  -exec sh -c 'for f; do [ "$(head -c 4 "$f" | tail -c 3)" = ELF ] && strip --strip-unneeded "$f"; done; true' sh {} +
```

## 4. Verify

```bash
CACHE=/opt/riscv-foundation/riscv32-elf
cat "$CACHE/.tag"
"$CACHE/bin/riscv32-unknown-elf-gcc" --version
"$CACHE/bin/riscv32-unknown-elf-gdb" --version
"$CACHE/bin/riscv32-unknown-elf-gcc" -print-multi-lib
```

The last command should print one line for each variant of section 3.1 (384), and the first is the root, `.`, which is `rv32i/ilp32`.
To see which library a `-march` takes:

```bash
"$CACHE/bin/riscv32-unknown-elf-gcc" -march=rv32i -mabi=ilp32 --specs=picolibc.specs -print-file-name=libc.a
```

To check that no picolibc code of the default variant uses instructions an RV32I core does not implement
(CSR, atomics), the toolchain's own `objdump` reads `crt0.o` (the startup runtime) and `libc.a`:

```bash
"$CACHE/bin/riscv32-unknown-elf-objdump" -d "$CACHE/riscv32-unknown-elf/lib/crt0.o" \
  | grep -E 'csrr|csrw|lr\.w|sc\.w|amo'
"$CACHE/bin/riscv32-unknown-elf-objdump" -d "$CACHE/riscv32-unknown-elf/lib/libc.a" \
  | grep -E 'csrr|csrw|lr\.w|sc\.w|amo'
```

Neither search should return anything: a plain `rv32i` requires neither Zicsr nor the A (atomics) extension.

## 5. Global PATH

Adds the GCC binaries to the global `PATH`, by creating a wrapper for
each one in `/usr/local/bin`:

```bash
for f in /opt/riscv-foundation/riscv32-elf/bin/riscv32-unknown-elf-*; do
  [ -f "$f" ] || continue
  name=$(basename "$f")
  sudo rm -f "/usr/local/bin/$name"
  sudo tee "/usr/local/bin/$name" >/dev/null <<EOF
#!/bin/sh
exec "$f" "\$@"
EOF
  sudo chmod 755 "/usr/local/bin/$name"
done
```

Verify:
```bash
which riscv32-unknown-elf-gcc
```

Only needs to run again if a new release adds a binary with a new name;
the existing ones keep pointing to the same path.

---

Copyright 2026 Insper. Licensed under the [Apache License, Version 2.0](../../../LICENSE).
