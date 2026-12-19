# Building Spike

The Spike build (`riscv-software-src/riscv-isa-sim`) produces these
binaries and libraries:

| Component | Role |
| :--- | :--- |
| `spike` | The RISC-V reference simulator itself: runs a compiled binary and reports the state of memory/registers |
| `spike-debug` | `spike` with the debug module at address `0x0`, used by the debug suite of `riscv-tests` |
| `spike-dasm` | Disassembles chunks of RISC-V machine code into assembly |
| `elf2hex` | Converts an ELF binary into a hex file, the format used by FPGA boot memories (BRAM) |
| `xspike` | Spike's graphical (X11) front-end |
| `termios-xspike` | Serial-terminal variant of `xspike` |
| `spike-log-parser` | Parses the execution log Spike produces |
| `libfesvr` | The "front-end server" library: loads the ELF, implements the syscalls the simulated binary calls |
| `libriscv` | The simulation's core library: decodes and executes RISC-V instructions |
| `libdisasm` | Disassembly library used by `spike-dasm` and by Spike itself |
| `libsoftfloat` | Software floating-point library, used by the simulation of the F/D/Q extensions |

## 1. Dependencies

Spike is built from source and does not need `uv`.

### 1.1. Debian-like (`apt`)

```bash
sudo apt-get install -y build-essential git ca-certificates device-tree-compiler \
  libboost-regex-dev libboost-system-dev
```

Check what is already installed:
```bash
dpkg -s build-essential git ca-certificates device-tree-compiler libboost-regex-dev libboost-system-dev
```

### 1.2. RHEL-like (`dnf`/`yum`)

On RHEL 8 or newer, `yum` is an alias for `dnf`; the two commands are equivalent.

```bash
sudo dnf install -y gcc gcc-c++ make git ca-certificates dtc boost-devel boost-regex boost-system
```

If `boost-devel` or `dtc` are not found, enable the `crb` repository (RHEL, Rocky, Alma 9) or `powertools` (8) and retry:
```bash
sudo dnf config-manager --set-enabled crb   # or powertools
```

Check what is already installed:
```bash
rpm -q gcc gcc-c++ make git ca-certificates dtc boost-devel boost-regex boost-system
```

## 2. Create the cache directory and the source

`/opt/riscv-foundation` is the shared cache directory of the RISC-V tools; adjust the name to your machine. Spike lives in `/opt/riscv-foundation/spike`, and the `.tag` file inside it holds the commit hash of
[riscv-software-src/riscv-isa-sim](https://github.com/riscv-software-src/riscv-isa-sim)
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

The source lives in `/opt/riscv-foundation/riscv-isa-sim`, next to the
cache's `spike`. If `SRC_DIR` does not exist yet, the script clones the
repository's default branch; if it already exists from a previous run, it
does a `pull` to bring in new commits, without needing to reclone. Before the `pull`, it undoes the
edit that section 3 makes to `riscv/platform.h`, so it does not conflict with upstream:

```bash
set -euo pipefail
SRC_DIR=/opt/riscv-foundation/riscv-isa-sim

if [ -d "$SRC_DIR/.git" ]; then
  git -C "$SRC_DIR" checkout -- riscv/platform.h
  git -C "$SRC_DIR" pull --ff-only
else
  git clone https://github.com/riscv-software-src/riscv-isa-sim "$SRC_DIR"
fi
git -C "$SRC_DIR" submodule update --init --depth 1 berkeley-softfloat-3
```

## 3. Build and install into the cache

Run as the same owner as in section 2.3. With `SRC_DIR` already updated,
this step checks whether the cache needs updating and, if so, builds and
installs:

```bash
set -euo pipefail
CACHE_DIR=/opt/riscv-foundation/spike
SRC_DIR=/opt/riscv-foundation/riscv-isa-sim
TAG="$(git -C "$SRC_DIR" rev-parse HEAD)-debug-start"
git -C "$SRC_DIR" checkout -- riscv/platform.h

if [ "$(cat "$CACHE_DIR/.tag" 2>/dev/null)" = "$TAG" ]; then
  echo "Cache is already at $TAG, nothing to do"
  exit 0
fi

BUILD_DIR=$(mktemp -d -p /var/tmp riscv-isa-sim-build.XXXXXX)
trap "rm -rf \"$BUILD_DIR\"" EXIT
cd "$BUILD_DIR"

rm -rf "$CACHE_DIR" && mkdir -p "$CACHE_DIR"
"$SRC_DIR/configure" --prefix="$CACHE_DIR"
make -j"$(nproc)"
cp spike spike-debug
sed -i "s/^#define DEBUG_START .*/#define DEBUG_START        0x70000000/" "$SRC_DIR/riscv/platform.h"
make -j"$(nproc)"
make install
install -m 0755 spike-debug "$CACHE_DIR/bin/spike-debug"
echo "$TAG" > "$CACHE_DIR/.tag"
```

- `--prefix` points at the cache itself, and `make install` installs the binaries there.
- The build runs out-of-tree, in `/var/tmp`.
- `DEBUG_START` (in `riscv/platform.h`) is the address of the Spike debug module. `spike-debug` is built with the original value, `0x0`, and `spike` with `0x70000000`, so it does not overlap a target instruction memory at `0x0`. The `-debug-start` suffix in `.tag` marks a cache built with this edit.
- `.tag` is written last.

## 4. Verify

```bash
cat /opt/riscv-foundation/spike/.tag
/opt/riscv-foundation/spike/bin/spike --help
/opt/riscv-foundation/spike/bin/spike --isa=rv32im -m0x0:0x10000 --pc=0 \
  --disable-dtb /dev/null 2>&1 | grep overlap
```

`.tag` must end in `-debug-start`, and the `grep` must print nothing.

## 5. Global PATH

Adds the Spike binaries to the global `PATH`, by creating a wrapper for
each one in `/usr/local/bin`:

```bash
for f in /opt/riscv-foundation/spike/bin/*; do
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
which spike
```

Only needs to run again if a new version adds a binary with a new name;
the existing ones keep pointing to the same path.

---

Copyright 2026 Insper. Licensed under the [Apache License, Version 2.0](../../../LICENSE).
