# Contribution Guide

🌐 [Português](CONTRIBUTING.md) · [English](CONTRIBUTING.en.md)

This document defines the mandatory coding, structural organization, documentation, and verification rules for any contribution to the `Infra` repository.

## 1. Container Standards

| Rule | Specification |
| :--- | :--- |
| Recipes | One image per tool, each in its own `docker/base/<tool>/Dockerfile`, `docker/ci/<level>/Dockerfile` or `docker/dev-tools/Dockerfile` |
| Build | Multi-stage, discarding compilers and sources from the final image |
| User | Unprivileged (non-root) final process with fixed UID/GID in `dev_tools` and `ci-flutter`; the `FROM scratch` images (files only) and the CI images, which run as root inside the job, are left out |
| Versions | Pinned versions of external tools and base images; only the internal `ghcr.io/insper-riscv/*:latest` images (`*_IMAGE` arguments), the majors of `docker/ci/vhdl/static-analysis.txt`, the lint and Rust tools (`SHELLCHECK_VERSION`, `SHFMT_VERSION`, `HADOLINT_VERSION`, `RUST_TOOLCHAIN`, `CARGO_AUDIT_VERSION`, `CARGO_DENY_VERSION` and `CARGO_BINUTILS_VERSION`, with the version recorded in a label) and the copy of the organization guides (`ORG_GUIDES_COMMIT`) float, so the automatic rebuild reaches the levels above |
| Secrets | Never in image layers or in `ARG`/`ENV`; use build secrets |
| Comments | In **Portuguese**, describing what each step produces |

## 2. Markdown Documentation Rules

Every `README`, `CONTRIBUTING`, and `AUTHORS` maintains mirrored versions in Portuguese (`*.md`) and English (`*.en.md`), following these rules:

1. **Language switcher and license footer:** every `README.md` and `README.en.md` includes the `🌐 [Português](...) · [English](...)` switcher at the top, and every `.md` file ends with the copyright footer linking to `LICENSE`.
2. **Numbered progressive sections:** all sections starting at `##` must be numbered (`## 1.`, `### 1.1.`, `## 2.`) in a logical reading order.
3. **Direct punctuation:**
   - **Em-dashes are prohibited** in prose and tables; use commas, parentheses, semicolons, or colons according to the actual syntactic relationship.
   - **Chained colons are prohibited** (more than one `:` in the same sentence or table cell).
4. **Behavior explanation:** never cite an internal file, module, or signal name as if the name itself explained what the system does; always describe the operation performed.
5. **Non-redundant tables and LaTeX:** structured data belongs in Markdown tables and mathematical/boolean equations in LaTeX blocks (`$$ ... $$` or `$ ... $`), without repeating in prose what the table or equation already states.
6. **No changelog or open TODOs in technical docs:** architecture and contract documents describe exclusively the current state, without historical bugfix notes or unimplemented work lists.
7. **Usage guides only instruct:** installation and run instructions say how to do it, without justifying the choice of method.

## 3. Mandatory Verification Before Opening a Pull Request

Any change to code, configuration, or documentation must pass the command below without errors before submission. The image of a changed recipe must also build, with the command of the "Building locally" section of its page in [docs/en/docker](docs/en/docker/README.md):

```bash
riscv-tools --root . check-tree --kind infra                     # Repository tree
```

The `tree` job, in its own workflow, checks the repository tree with `riscv-tools check-tree`.

When adding, renaming, or removing any versioned file, immediately update:
- `.github/workflows/`
- `docs/`
- `README.md`, `README.en.md`, and the affected documentation

---

Copyright 2026 Insper. Licensed under the [Apache License, Version 2.0](LICENSE).
