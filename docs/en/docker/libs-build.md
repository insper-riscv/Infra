# libs-build

`libs-build` is the command of the [`ci-elf`](ci-elf.md) image that generates, for one `-march` and `-mabi`, the C and C++ libraries the image does not ship pre-built. The image ships ready only those of the `rv32i/ilp32` variant, so every other one is generated on the spot, in about 2 minutes. The code and data of the output equal those of the pre-built library of the same variant. The overview of the images is in [README.md](README.md).

`libs-build` has no cache, so each direct call generates everything again. The one that keeps the result is `riscv-tools`, in the `compile` and `build-libs` commands, which call `libs-build` only when the variant is missing and keep it in the `build/libs` folder of the project, under a key made of `march`, `mabi`, width, the commits of picolibc and GCC and the digest of `--digest`.

```bash
riscv-tools build-libs --march rv32imc --mabi ilp32
```

## 1. Interface

```bash
libs-build --march <string> --mabi <abi> --width 32|64 --out <dir>
libs-build --check
libs-build --digest
```

| Option | Meaning |
| :--- | :--- |
| `--march` | the variant's `-march`, such as `rv32imc_zmmul_zca`; it must start with `rv` and the width |
| `--mabi` | `ilp32`, `ilp32f`, `ilp32d`, `ilp32e`, `lp64`, `lp64f`, `lp64d` or `lp64e`; it must be of the width of `--march` |
| `--width` | `32` or `64` |
| `--out` | the output folder, created if missing |
| `--threads` | `single` (default) or `posix`, the thread model of the `libstdc++`; `posix` needs `LIBS_PTHREAD_INCLUDE`, the folder of `pthread.h`, and the program is compiled with it and with `-D_GLIBCXX_GTHREAD_USE_WEAK=0`. `pthread.h` does not need a rwlock: `std::shared_mutex` uses mutex and condition variable. The library and `bits/c++config.h` come with `_GLIBCXX_USE_SCHED_YIELD`, so `std::this_thread::yield()` calls the `sched_yield` of the port |
| `--check` | configures the `libstdc++` against the reduced GCC tree and writes nothing; it proves the tree serves the installed GCC |
| `--digest` | used alone, prints the SHA-256 of the Python modules of the generation and writes nothing; `riscv-tools` puts it in the cache key, so an image with a changed generator generates the libraries again |

The command exits with a non-zero status on any failure, and the cause goes to `stderr`. Status 2 is for an argument outside the allowed lists, before any compilation.

| Variable | Default | Meaning |
| :--- | :--- | :--- |
| `LIBS_PREFIX` | `/opt/riscv-foundation/riscv32-elf` | the GCC prefix |
| `LIBS_SRC` | `<prefix>/libs-src` | the folder with `gcc` and `picolibc` (section 2) |
| `LIBS_JOBS` | `nproc` | parallel processes of `ninja` and `make` |
| `LIBS_KEEP_WORK` | empty | when set, the temporary folder is not deleted, for debugging |
| `LIBS_PTHREAD_INCLUDE` | empty | the folder of `pthread.h`, required with `--threads posix` |

## 2. What the image ships to generate

The sources are in `/opt/riscv-foundation/riscv32-elf/libs-src`, left by the 32-bit [`base-picolibc`](base-picolibc.md).

| Folder | Contents | Size |
| :--- | :--- | ---: |
| `libs-src/gcc` | the GCC source reduced to what the `libstdc++` needs: `libstdc++-v3` (without the `testsuite`), `libgcc`, `config`, `include`, `libiberty`, `libbacktrace`, the root files, `gcc/configure`, `gcc/configure.tgt`, `gcc/BASE-VER`, `contrib/relpath.sh`, the `.h` and `.def` of `gcc/` and the `config-lang.in` of each language | 120 MB |
| `libs-src/picolibc` | the picolibc source at the image commit, with the RV64E patch and without `.git` | 68 MB |
| `libs-src/gcc-support` | the headers and the `libgcc.mvars` that the GCC `make` creates before `libgcc`, generated when the image is built by `scripts/gcc-support.sh` | 18 MB |

`scripts/gcc-min-tree.sh` does the reduction, after checking that `gcc/BASE-VER` is the version of the installed GCC. If the GCC starts asking for another file, the `libstdc++` `configure` or `make` fails on the missing file, and `libs-build` says the reduced tree is the cause. The `base-picolibc` build runs `libs-build --check` before publishing, so that failure shows up when the image is built.

The `ci-elf` adds what the generation asks of the host: `build-essential`, `libmpc-dev`, `libmpfr-dev`, `libgmp-dev`, `zlib1g-dev`, `gawk`, `bison`, `flex` and `texinfo`, and `meson` and `ninja` in a separate `uv` install, with both commands linked into `/usr/local/bin`.

## 3. What the command does

1. Validates the arguments against the allowed lists.
2. Builds the `libgcc` of the variant with the `libgcc` of the reduced source and the support, and puts it before the GCC one for the next steps (about 15 s).
3. Builds the variant's picolibc with `meson`, without multilib, in a temporary directory.
4. Builds `libsupc++` and `libstdc++` with the same wrappers and the same `configure` as the pre-built construction, where the compiler wrapper answers `-print-multi-lib` with a single synthetic line instead of filtering the real GCC list, which does not have the variant.
5. Finds, through the GCC `-print-multi-directory` for the `-march` and `-mabi` pair, the "closest" directory where the GCC installed the `libstdc++`, and copies the files from there to `--out`.
6. Writes `stamp.json`.

Each step is a module of the Python package `scripts/libs_build`, which uses only the standard library and runs with the `python3` of the image. The commands `libs-build`, `cxx-libs` and `gcc-support` are bash launchers of a few lines (`scripts/libs-build.sh`, `scripts/cxx-libs.sh` and `scripts/gcc-support.sh`) that put the package folder in the `PYTHONPATH` and call `python3 -m libs_build <tool>`; for that reason the recipes copy the `scripts/libs_build/` folder to the same directory as the launcher.

| Module | Step |
| :--- | :--- |
| `cli.py` | the arguments, the allowed lists, `--digest` and the order of the steps |
| `libgcc.py` | step 2 and the GCC `configure` that `gcc-support` also uses |
| `picolibc.py` | step 3, with the `meson` cross file |
| `cxx.py`, `batch.py` and `threads.py` | steps 4 and 5, the `configure` and `make` of a batch of variants and the `posix` model |
| `stamp.py` | step 6 and the copy of the output |
| `wrappers.py` and `debug_flags.py` | the compiler, `ar` and `ranlib` wrappers and the debug flags |
| `cxx_libs.py` and `gcc_support.py` | the `cxx-libs` command (the batches of the `base-picolibc` image) and `gcc-support` |
| `scripts/gcc_multilib.py` | the list of GCC variants, called by `scripts/gcc-multilib.sh` |

The output in `--out` has the `libgcc.a` and the GCC `crt*.o` of the variant, `libc.a`, `libm.a`, `libstdc++.a`, `libsupc++.a`, `libstdc++exp.a`, the `crt0*.o`, `picolibc.ld` and the `include` folder, with the C++ headers of the variant (`bits/c++config.h` and the others). To compile and link with it, the compiler takes `-isystem <out>/include`, `-B <out>/` (the `crt0`s) and `-L <out>` (the libraries), besides the image `--specs=picolibc.specs` (`picolibcpp.specs` and the linker script `picolibcpp.ld` for C++).

### 3.1. The `stamp.json`

```json
{
  "picolibc_commit": "2ae376c6cdf4fef90ca2388ecf7a07457fa63cff",
  "gcc_commit": "317ee3dd0f45156fbfbd112db9899e0933fb2911",
  "gcc_version": "16.1.0",
  "march": "rv32imc_zmmul_zca",
  "mabi": "ilp32",
  "width": 32,
  "threads": "single",
  "flags": "-Os -g -mcmodel=medlow -msave-restore -fno-common",
  "sources": {
    "../../src": "/opt/riscv-foundation/riscv32-elf/libs-src/picolibc",
    "/gcc-src/gcc": "/opt/riscv-foundation/riscv32-elf/libs-src/gcc",
    "/src/gcc": "/opt/riscv-foundation/riscv32-elf/libs-src/gcc"
  },
  "sha256": {
    "libc.a": "1027f01a...",
    "libstdc++.a": "d6176c84..."
  }
}
```

The commits come from `/opt/riscv-foundation/riscv32-elf/.picolibc.tag` and `.tag`.

### 3.2. Reproducibility

The picolibc debug information and some `libstdc++` strings hold paths. The command makes them equal to those of the pre-built construction, and the code and data of the two outputs have the same MD5. The debug sections differ and are left out of that comparison.

| Library | Path in the pre-built one | What the command does |
| :--- | :--- | :--- |
| picolibc | build in `/build/out`, source in `/src` (`../../src` in the object file) | copies the source to `<temp>/src`, builds in `<temp>/build/out` and swaps the build directory for `/build/out` with `-fdebug-prefix-map` |
| `libstdc++` | source in `/gcc-src/gcc` | swaps the reduced source path for that one with `-ffile-prefix-map` |

`ar` and `ranlib` run in deterministic mode (`D`), as in the pre-built construction, so two runs of the command also give identical files.

## 4. Debugging

The libraries have debug information (`-g`), both the pre-built ones and those of `libs-build`, and the sources are in the image, in `libs-src`. The GDB of the `ci-elf` loads, on every run, the pairs that take the recorded path to the installed source.

| Recorded path | Installed source | Library |
| :--- | :--- | :--- |
| `/build/out/../../src` | `libs-src/picolibc` | picolibc |
| `../../src` | `libs-src/picolibc` | picolibc |
| `/gcc-src/gcc` | `libs-src/gcc` | `libstdc++` and `libsupc++` |
| `/src/gcc` | `libs-src/gcc` | `libgcc` |

A GDB outside the image uses the same pairs, with `set substitute-path <recorded path> <source copy>`. The C++ headers already show the sysroot path.

In the GDB simulator, the flash and RAM of `picolibc.ld` must be asked for, with `target sim --model RV32IMC --memory-region 0x10000000,0x1000000 --memory-region 0x20000000,0x1000000`. Without `--model`, the simulator is an RV32I.

## 5. Rust

Rust builds its libraries with its own `cargo`, from the `rust-src` of the image, without a separate command.

```bash
RUSTC_BOOTSTRAP=1 CARGO_PROFILE_RELEASE_DEBUG=2 RUSTFLAGS="-Ctarget-feature=+m,+c" \
  cargo build --release -Zbuild-std=core,alloc --target riscv32i-unknown-none-elf
```

| Item | Value |
| :--- | :--- |
| Base target | `riscv32i`, `riscv32e` or `riscv64imac` (`-unknown-none-elf`); to pass `float` in registers, `riscv32imafc` (ABI `ilp32f`) or `riscv64gc` (ABI `lp64d`) |
| Extensions | `-Ctarget-feature`; `rustc` warns on the unstable ones, such as `f`, `d` and `zcmp` |
| Debugging | `CARGO_PROFILE_RELEASE_DEBUG=2`, which also applies to `core` and `alloc` |
| Without network | the `std` dependencies are in the `CARGO_HOME` cache of the image |

In the `default` set, the image ships only the `riscv32i-unknown-none-elf` target pre-compiled, and none with `LIBS_SET=none`. `riscv-tools build-libs --rust` keeps the `core` and `alloc` of each target and set of extensions in `build/libs` in the project.

## 6. Tests

| Test | What it proves | Where it runs |
| :--- | :--- | :--- |
| `tests/test_libs_scripts.py` | the choice of the sets and the `act4` file, the GCC source reduction, the argument validation and `--digest`, with a fake compiler | `uv run pytest tests`, without the image |
| `tests/test_libs_python.py` | the Python modules: the list of GCC variants, the `yield` macro in `c++config.h`, the threads model, the wrappers, the debug flags, the pruning of a batch, the choice of headers and the content of `stamp.json` | `uv run pytest tests`, without the image |
| `tests/libs-build-md5.sh` | generates up to three variants the image ships pre-built and compares the MD5 of each file with the pre-built one, without the debug sections; generates the first again and compares the two generations byte by byte | inside the `ci-elf` |
| `tests/libs-build-link.sh` | compiles and links a C and a C++ program with a container and an exception for variants outside the pre-built set (one RV32 and one RV64), only with the generated libraries and headers | inside the `ci-elf` |
| `tests/libs-gdb.sh` | stops in the GDB simulator inside `memcpy`, `printf`, a `libstdc++` function and a `libgcc` one and checks the source listing | inside the `ci-elf` |
| `tests/libs-gdb-rust.sh` | builds a Rust library with `-Zbuild-std`, stops in the GDB simulator inside `core::fmt::write` and checks the source listing of `libcore` | inside the `ci-elf` |
| `tests/libs-build-threads.sh` | generates `rv32imac` and `rv32im` with `--threads posix` and links a program with `std::thread`, `std::mutex`, `std::shared_mutex` and `std::shared_ptr`, and checks in the object that `yield()` calls `sched_yield`; it takes the folder of `pthread.h` and does not run the program | inside the `ci-elf` |
| `tests/libs-set-act4.sh` | every line of `libs-set-act4.txt` is in the GCC list and pre-built | inside a `ci-elf` with the `act4` set |

```bash
docker run --rm -v "$PWD:/work" -w /work ghcr.io/<organization>/ci-elf:latest \
  bash tests/libs-build-md5.sh
```

Each variant takes about 2 minutes; with 22 cores, 123 s for RV32 and 124 s for RV64 (measured). The output takes about 80 MB for RV32 and 120 MB for RV64. With `LIBS_BUILD=scripts/libs-build.sh` the test uses the repository copy instead of the image command.

## 7. Limitations

| # | Limitation | Consequence |
| ---: | :--- | :--- |
| 1 | The GCC only uses the generated library and headers with the options of section 3 | Without them, on a variant the image does not ship, C++ does not compile (`c++config.h` is missing). An RV32 C program with the `ilp32` ABI links, with no warning, against the `rv32i/ilp32` libraries; with a floating point ABI or on RV64, the link fails |
| 2 | `picolibc.specs` is not generated, because the build without multilib does not produce it | `--specs=picolibc.specs` is the image one |

---

Copyright 2026 Insper. Licensed under the [Apache License, Version 2.0](../../../LICENSE).
