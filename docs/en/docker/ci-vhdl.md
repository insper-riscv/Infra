# ci-vhdl

`ghcr.io/<organization>/ci-vhdl` is level 1 of the CI images, with what a VHDL test needs. It copies [`base-ghdl`](base-ghdl.md), [`base-yosys`](base-yosys.md) and the solvers [`base-yices`](base-yices.md) and [`base-bitwuzla`](base-bitwuzla.md), and [`ci-elf`](ci-elf.md) and the images after it are built on it. The overview of the images is in [README.md](README.md).

## 1. What it holds

| Component | Detail | Path |
| :--- | :--- | :--- |
| GHDL | LLVM backend, from `base-ghdl` | `/opt/ghdl` |
| Yosys | reads the Verilog netlist GHDL synthesizes from the VHDL, from `base-yosys` | `/opt/yosys` |
| GHDL plugin for Yosys | the `ghdl.so` of `ghdl/ghdl-yosys-plugin`, at its latest `ghdl-v6.x.y` release, built against the GHDL and the Yosys of the image; loaded with `yosys -m ghdl`; `/opt/yosys/.ghdl-yosys-plugin.tag` holds the commit, the version and the date | `/opt/yosys/share/yosys/plugins` |
| SBY | runs Yosys and the solvers, from `base-yosys` | `/opt/yosys` |
| Yices | the `yices-smt2` solver, for the `smtbmc yices` engine, from `base-yices` | `/opt/yices` |
| Bitwuzla | the `bitwuzla` solver, for the `smtbmc bitwuzla` engine, from `base-bitwuzla` | `/opt/bitwuzla` |
| `abc` | the engines `abc bmc3` and `abc pdr` run through `yosys-abc`, from `base-yosys` | `/opt/yosys` |
| `uv` | Python project manager, with `uvx`, copied from the official `ghcr.io/astral-sh/uv` image of the chosen version | `/usr/local/bin` |
| Python | 3.14, installed by `uv` for every user, with `python3` and `python` on the `PATH` | `/opt/uv/python` |
| cocotb | 2.1.0, installed in that Python | `/opt/uv/python` |
| `click` | 8.5.1, the Python library `sby` imports, installed by `uv` | `/opt/uv/python` |
| Static analysis tools | `ruff`, `pycodestyle`, `pydocstyle`, `pylint`, `pyright`, `pyrefly`, `deptry`, `complexipy`, `codeclone` and `semgrep`, the ones the `python-static-analysis` job of the Tools `ci` workflow runs, each at the latest release of the major fixed in `docker/ci/vhdl/static-analysis.txt` | `/opt/static-analysis`, executables in `/usr/local/bin` |
| `riscv-tools` | the CLI of the Tools repository, installed by `uv tool` from the commit the workflow chooses (`TOOLS_COMMIT`), with the dependencies at the versions of the `uv.lock` of that commit; its `.tag` has two lines, the commit and then the version of the release whose tag points at it with the date of the commit and the short commit (`1.63.1 2026-12-06 (d043fa2)`) | `/opt/riscv-tools`, executable in `/usr/local/bin` |
| `shellcheck`, `shfmt` and `hadolint` | the static executables copied from the official images `koalaman/shellcheck`, `mvdan/shfmt` and `hadolint/hadolint`, at the latest release of each | `/usr/local/bin` |
| Contribution guides | the `contributing/` folder of the `main` of `insper-riscv/.github`, with the guides in `pt-br/` and `en/` and the reference configurations of each language in `referencias/<language>/`; its `.tag` has the commit and then its date | `/opt/org-guides` |

The host `gcc` and `g++` are in the image too. The LLVM backend links the design it elaborates with `gcc`, and cocotb is compiled with `g++` on `arm64`, where it has no wheel for Linux; a project's `uv sync` compiles it there as well. The image has no `pip` command on the `PATH`; a project installs its other dependencies with `uv sync`, which finds this Python instead of downloading another.

The static analysis tools live in their own environment and do not see a project's dependencies. A project's `pylint`, `pyright` and `deptry` still run with `uv run`, in its environment.

Python is pinned to 3.14 because the latest cocotb, 2.1.0, supports Python up to 3.14, which is why the projects require it (`>=3.14,<3.15`). A newer Python waits for a cocotb that supports it. The series is written only in `PYTHON_VERSION`: the check of the `Dockerfile` reads it from there, and the `CI images` workflow compares the exact version that the plan read from it. Another minor changes `PYTHON_VERSION` and `COCOTB_VERSION`, and the GDB of `base-gcc` has to be rebuilt for it.

Ubuntu also provides `git`, `make`, `curl`, `jq` and `ca-certificates` (the checkout of a workflow, the projects' Makefiles, the installers, `tclsh` from the `tcl` package, with which the tests of `riscv-tools` run the Tcl scripts of Quartus, the reading of JSON by scripts such as the aggregation of the formal results, and the certificates with which `curl` and `git` verify HTTPS servers), the library `libglib2.0-0t64`, which the command-line tools of a Quartus installation mounted from the host use and the Ubuntu base image does not have, the libraries GHDL links against (`libgnat-14`, `libllvm21`, `zlib1g-dev`, `libedit2`) the ones Yosys links against (`libreadline8t64`, `libtcl8.6`, `libffi8`), `libgmp10`, which `yices-smt2` links against, and `libstdc++6` and `libgcc-s1`, the C++ runtime.

### 1.1. What updates by itself and what is fixed

| Item | Version | Changes when |
| :--- | :--- | :--- |
| GHDL, Yosys, SBY | those of `base-ghdl` and `base-yosys` | those images get a new version (automatic) |
| GHDL plugin for Yosys | the latest `ghdl-v6.x.y` release | a release of that series is out (automatic, checked every day) |
| Yices, Bitwuzla | those of `base-yices` and `base-bitwuzla` | those images get a new version (automatic) |
| `uv` | the latest stable release of series 0 | `uv` releases a new version (automatic, checked every day) |
| Python | the latest patch of 3.14 that the `uv` of the image knows | a new `uv` is released (automatic); the minor is the one of `PYTHON_VERSION` |
| cocotb and `click` | 2.1.0 and 8.5.1, fixed | `COCOTB_VERSION` or `CLICK_VERSION` is edited |
| Static analysis tools | the latest release of the major of each, fixed in `static-analysis.txt` | a release of that major is out (automatic, checked every day); another major is chosen by editing the file |
| `riscv-tools` | the latest stable release of Tools (`vX.Y.Z`), published after its `ci` workflow (the tests and the static analysis) succeeded | Tools publishes a release (automatic, `Tools watch` checks every 20 minutes) |
| `shellcheck`, `shfmt`, `hadolint` | the latest release of each, with no fixed version | a release of any of them is out (automatic, checked every day) |
| Contribution guides | the tip of the `main` of `insper-riscv/.github` | a new commit on that `main` (automatic, `Org guides watch` checks every 30 minutes) |
| The other Ubuntu packages | whatever Ubuntu 26.04 has when the image is built | the image is rebuilt for another reason |

The image is built when something the combination tag names changes (section 2). A new major in `static-analysis.txt` or another series in `GHDL_YOSYS_PLUGIN_SERIES`, in the `Dockerfile`, count in the next run. The Python, cocotb and `click` versions are only in the labels, so editing `COCOTB_VERSION` or `CLICK_VERSION` takes a manual run with `from_level` set to `vhdl`.

The commit of the guides and the versions of `shellcheck`, `shfmt` and `hadolint` are also only in the labels, because the combination tag is close to the limit of 128 characters. `plan-vhdl` compares each of them with the label of `ci-vhdl:latest` and builds the image when any differs. When the `main` of `.github` changes, `Org guides watch` dispatches `CI images` with `from_level` set to `vhdl`, with the same queue and post-failure wait rules as `Tools watch`.

When Tools publishes a release, `Tools watch` dispatches `CI images` with `from_level` set to `vhdl`, which rebuilds the four levels. It compares `latest` with the latest release, so it also undoes a manual run with an older `tools_commit` in about 20 minutes, or after three hours if a `CI images` run failed more recently than that. While a `CI images` run is queued or running, it does not dispatch.

## 2. Publication

| Item | Value |
| :--- | :--- |
| Recipe | `docker/ci/vhdl/Dockerfile` |
| Workflow | `CI images`, jobs `plan-vhdl` and `vhdl` |
| Tags | `latest`, `sha-<Infra commit>`, `ghdl-<version>-yosys-<version>-sby-<version>-yices-<version>-bitwuzla-<version>-tools-<version>-uv-<version>-sa-<hash>-plugin-<version>` |
| Labels | `ghdl.commit`, `yosys.commit`, `sby.commit`, `yices.commit`, `bitwuzla.commit`, `tools.commit`, `tools.version`, `uv.version`, `python.version`, `cocotb.version`, `click.version`, `static-analysis.versions`, `ghdl-yosys-plugin.commit`, `org-guides.commit`, `shellcheck.version`, `shfmt.version` and `hadolint.version`; the last four come from the `Dockerfile` and carry over to the levels above |
| Schedule | every day, 03:00 UTC, and when `GHDL image`, `Yosys image`, `Yices image` or `Bitwuzla image` finishes (the first level of `CI images`), and when `Tools watch` or `Org guides watch` dispatches it |

`uv` is the one component with no image of ours. Every run takes the latest stable release of the series set in `UV_SERIES` (`0`), or the `uv_version` field of a manual run. The version goes into the combination tag, so a run for a version that is already published assembles nothing, and a new `uv` is picked up by the first run after its release.

Each `<version>` in the tag is the release version of the component, read from the tag that points at the pinned commit (`v0.70`, `1.8.12`, `Yices-2.6.5` or `yices-2.7.0`, always without the prefix). When the commit is not a release (Spike, Sail, GTKWave and ACT4 follow a branch), the first 7 characters of the commit are used.

The `<hash>` of the tag stands for the versions of the static analysis tools resolved in the run, so a new release of any of them makes a new combination.

Before publishing, the workflow checks that the commit each component left in the image (its `.tag` file) is the one pinned for it.

## 3. Manual run

| Field | Meaning |
| :--- | :--- |
| `confirm` | the value of the `IMAGE_PUBLISH_SECRET` secret |
| `from_level` | the level to rebuild from (`vhdl`, `elf`, `act4` or `devtools`): it and the ones above it are rebuilt, the ones below are reused |
| `uv_version` | the `uv` version; empty, the latest stable one of the series |
| `tools_commit` | the Tools commit (full hash); empty, the commit of the latest Tools release |

## 4. Building locally

```bash
docker build -f docker/ci/vhdl/Dockerfile -t ci-vhdl \
  --build-arg GHDL_IMAGE=base-ghdl --build-arg YOSYS_IMAGE=base-yosys \
  --build-arg YICES_IMAGE=base-yices --build-arg BITWUZLA_IMAGE=base-bitwuzla \
  --build-arg UV_VERSION="$(git ls-remote --tags --refs https://github.com/astral-sh/uv '0.*' | sed 's|.*refs/tags/||' | grep -E '^0\.[0-9]+\.[0-9]+$' | sort -V | tail -n 1)" .
```

| Argument | Default | Meaning |
| :--- | :--- | :--- |
| `BASE_IMAGE` | `ubuntu:26.04` | base image (multi-architecture) |
| `GHDL_IMAGE` | `base-ghdl:latest` | where GHDL comes from |
| `YOSYS_IMAGE` | `base-yosys:latest` | where Yosys and SBY come from |
| `GHDL_YOSYS_PLUGIN_REF` | empty (the latest `ghdl-v6.x.y` release) | commit or tag of the GHDL plugin to build |
| `YICES_IMAGE` | `base-yices:latest` | where Yices comes from |
| `BITWUZLA_IMAGE` | `base-bitwuzla:latest` | where Bitwuzla comes from |
| `GHDL_YOSYS_PLUGIN_SERIES` | `6` | series `ghdl-v<series>.N.P` of the GHDL plugin |
| `GHDL_YOSYS_PLUGIN_VERSION` | empty | plugin version written in its `.tag`, when `GHDL_YOSYS_PLUGIN_REF` is given |
| `UV_VERSION` | `0.13.13` (local builds only; the workflow passes the latest release of the 0 series) | `uv` version; the build fails with a message if it is empty |
| `STATIC_ANALYSIS_PINS` | empty (the latest release of the major of each tool in `static-analysis.txt`) | exact versions of the static analysis tools, separated by spaces |
| `PYTHON_VERSION` | `3.14` | Python installed by `uv` |
| `COCOTB_VERSION` | `2.1.0` | cocotb installed in it |
| `CLICK_VERSION` | `8.5.1` | `click`, used by `sby` |
| `TOOLS_COMMIT` | `c20e29e7a589f34656de80775cec8145511a47f6` (local builds only; the workflow passes the commit of the latest Tools release) | commit of Tools the image installs |
| `TOOLS_VERSION` | empty | version of the Tools release written in the `.tag` of `riscv-tools` |
| `TOOLS_DATE` | empty | date of the Tools commit written in the `.tag` of `riscv-tools` |
| `SHELLCHECK_VERSION` | `stable` | tag of the `koalaman/shellcheck` image `shellcheck` comes from |
| `SHFMT_VERSION` | `latest` | tag of the `mvdan/shfmt` image `shfmt` comes from |
| `HADOLINT_VERSION` | `latest` | tag of the `hadolint/hadolint` image `hadolint` comes from |
| `ORG_GUIDES_COMMIT` | empty (the tip of `main`) | commit of `insper-riscv/.github` whose `contributing/` goes to `/opt/org-guides`, written in the label `org-guides.commit` |

In a local build with an empty `ORG_GUIDES_COMMIT`, the Docker cache may reuse an old copy of the guides; the copied commit is in the `.tag` of `/opt/org-guides`, and `--no-cache` or a given commit take the current tip.

The build prints one line per component with its version and commit, and fails if GHDL does not run a VHDL-2008 design, if Yosys cannot load the GHDL plugin and synthesize a VHDL design through it, if Yosys and `sby` do not prove a small property with each engine (`yices`, `bitwuzla`, `abc bmc3` and `abc pdr`), if Python is not 3.14 with cocotb, if `shellcheck`, `shfmt` or `hadolint` do not answer, or if the guides lack the reference configurations.

## 5. Uses

### 5.1. Formal verification

GHDL turns a VHDL entity into a Verilog netlist, which Yosys reads and SBY proves properties on. The properties are written in SystemVerilog around the netlist, so the GHDL plugin for Yosys is not required; it is in the image for whoever prefers to synthesize directly with `yosys -m ghdl`:

```bash
ghdl -a --std=08 --workdir=work my_block.vhd
ghdl --synth --std=08 --workdir=work --out=verilog my_block > my_block.v
sby -f my_block.sby
```

The `.sby` file names the mode (`prove` for an unbounded proof by induction, `bmc` for a bounded check, `cover` to confirm the properties are not vacuous), the depth, the engine (`smtbmc bitwuzla`) and the files. A proof that fails writes a waveform of the counterexample next to the log.

---

Copyright 2026 Insper. Licensed under the [Apache License, Version 2.0](../../../LICENSE).
