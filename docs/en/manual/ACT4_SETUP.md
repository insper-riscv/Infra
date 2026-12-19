# Installing the ACT4 environment

The dependencies to run the ACT4 suite (riscv-arch-test, the Architectural Certification Tests), which are the Python packages of one ACT4 commit, among them the UDB (`riscv-udb`). The RISC-V GCC ([GCC_SETUP.md](GCC_SETUP.md)), `uv` and Python ([PYTHON_SETUP.md](PYTHON_SETUP.md)) and Sail ([SAIL_SETUP.md](SAIL_SETUP.md)) are installed before. The install produces:

| Component | Role |
| :--- | :--- |
| `/opt/act-uv-cache` | The Python packages of that commit, in the cache of `uv` |

## 1. Dependencies

### 1.1. Debian-like (`apt`)

The commands were run on Ubuntu 26.04.

```bash
sudo apt-get install -y make git ca-certificates
```

### 1.2. RHEL-like (`dnf`/`yum`)

On RHEL 8 or newer, `yum` is an alias for `dnf`; the two commands are equivalent.

```bash
sudo dnf install -y make git ca-certificates
```

## 2. Build and install

Run the script as root (for example with `sudo -i`): it writes into `/opt` and, where noted, into `/usr/local/bin` and `/etc/profile.d`.

```bash
set -euo pipefail
ACT4_COMMIT=<commit of riscv/riscv-arch-test that the project pins>

# fixed directory that any user can write to
cat > /etc/profile.d/act4.sh <<'EOF'
export UV_CACHE_DIR=/opt/act-uv-cache
EOF
. /etc/profile.d/act4.sh
mkdir -p "$UV_CACHE_DIR"

BUILD_DIR=$(mktemp -d -p /var/tmp act4-build.XXXXXX)
trap "rm -rf \"$BUILD_DIR\"" EXIT
git init "$BUILD_DIR/act4"
git -C "$BUILD_DIR/act4" fetch --depth 1 https://github.com/riscv/riscv-arch-test "$ACT4_COMMIT"
git -C "$BUILD_DIR/act4" checkout FETCH_HEAD

(cd "$BUILD_DIR/act4" && uv sync --frozen --all-packages)

chmod -R a+rwX "$UV_CACHE_DIR"
```

- Set `ACT4_COMMIT` to the commit of `riscv/riscv-arch-test` that the project pins.
- `/etc/profile.d/act4.sh` points `UV_CACHE_DIR` at the directory in every shell, and any user can write to it.

To update, run the script of section 2 again.

## 3. Verify

The ACT4 commit requires an exact Sail version, the `REQUIRED_SAIL_VERSION` in `framework/src/act/config.py` of that commit, and `sail_riscv_sim --version` must print it. If the installed one differs, run the script of [SAIL_SETUP.md](SAIL_SETUP.md) with `VERSION` set to the required one; if there is no release of that version, build the `riscv/sail-riscv` commit that declares it, as [base-sail](../docker/base-sail.md) does.

```bash
sail_riscv_sim --version
```

Then, in the ACT4 directory, the suite is generated, compiled and run as in the ACT4 documentation. The compiler of the install is `riscv32-unknown-elf-gcc`, so the configuration of the DUT names it:

```yaml
compiler_exe: riscv32-unknown-elf-gcc
objdump_exe: riscv32-unknown-elf-objdump
ref_model_exe: sail_riscv_sim
```

---

Copyright 2026 Insper. Licensed under the [Apache License, Version 2.0](../../../LICENSE).
