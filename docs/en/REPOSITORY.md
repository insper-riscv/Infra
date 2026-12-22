# Folders, composite actions and workflows

🌐 [Português](../pt-br/REPOSITORY.md) · [English](../en/REPOSITORY.md)

## 1. Folders

| Path | Content |
| :--- | :--- |
| `docker/` | The recipe (`Dockerfile`) of each image, in `base/` for the tools, `ci/` for the levels and `dev-tools/` |
| `.github/workflows/` | The workflows of section 2 |
| `.github/scripts/` | The scripts of section 3 |
| `.github/actions/` | The composite actions of section 4 |
| `.github/dependabot.yml` | The weekly updates of the actions, of the external base images of the recipes and of `uv.lock`; the internal `:latest` images are left out. A Dependabot pull request that changes `docker/` or `uv.lock` needs a commit that raises the version in `pyproject.toml` |
| `scripts/` | The list of GCC variants, the pre-built set of the libraries, the build of the C++ libraries, the `libs-build` that generates a variant on demand with the reduced GCC tree it needs, the source paths of GDB and the cleanup of old versions of the packages |
| `tests/` | The tests of the `version-bump` action, of `.dockerignore` (`test_dockerignore.py`), of the package cleanup, of the `ci-plan` action and of the on-demand library scripts, the `libs-*.sh` shell tests, which generate, link and debug the libraries inside `ci-elf`, and `isa_extensions.py`, which checks the Phase 1 extensions in it |
| `pyproject.toml` and `uv.lock` | The environment of the tests and of the Python tools of the guides (`dulwich`, `pytest`, `pylint`, `pyright`, `deptry` and `ruff`) |
| `docs/` | The documents, in `en/` and `pt-br/` |

## 2. Workflows

| Group | Workflows |
| :--- | :--- |
| Images | One per tool of the base images, `Flutter image`, `CI images` for the levels `ci-vhdl`, `ci-elf`, `ci-act4` and `dev_tools` and the shared build |
| Updates | `Tools watch`, `Org guides watch`, the warning about changed recipes and `Recipes`, which builds the changed recipe on the pull request (dry-run) and publishes it on the merge |
| Verification | `lint`, the check of the tree, `Libs build test`, the self-test of the `version-bump` action and the `selftests` workflow, which runs the self-tests of `green-commit.sh` and `sail-version.sh` on the pull request |
| Maintenance | The cleanup of old versions and `Failure alert`, which opens an Issue (or comments on the open one) when a scheduled workflow fails |

`Tools watch` starts the rebuild of the images when Tools publishes a new version, and the repositories start using the new image with no edit. It does not start while a `CI images` run is queued or running, nor for three hours after a failed run.

The image build resolves names first through the DNS resolvers of the runner and then through 1.1.1.1 and 8.8.8.8. The variable `BUILD_DNS`, a TOML list such as `["1.1.1.1"]`, replaces that list.

## 3. Scripts of the workflows

The scripts of `.github/scripts/` do the following:

1. Choose the latest upstream commit whose CI passed, with the self-test `test-green-commit.sh`.
2. Choose the Sail version, with the self-test `test-sail-version.sh`.
3. Find the latest versions of Rust and the `base-rust` tag.
4. Build the version names and the summary of the runs.
5. Find the latest release of `shellcheck`, `shfmt` and `hadolint` and the commit of the organization guides (`latest-lint.sh`).
6. Build the stages of `CI images`, one script per step, which the workflow only calls:

| Script | Step |
| :--- | :--- |
| `ci-from.sh`, `ci-levels.sh`, `ci-decide.sh` | which levels the event changes and whether each one is built (self-test `test-ci-levels.sh`) |
| `ci-uv.sh`, `ci-python.sh`, `ci-analysis.sh`, `ci-plugin.sh`, `ci-tools-commit.sh` | the versions and commits that go in `ci-vhdl` |
| `ci-pins-vhdl.sh`, `ci-skip-vhdl.sh`, `ci-pins-elf.sh`, `ci-sail.sh`, `ci-act4-commit.sh`, `ci-act4-version.sh`, `ci-gtkwave.sh` | the commits read from the labels of the component images and the decision to skip |
| `ci-combo.sh` | the name of the combination of a level and the decision to build it, the same for levels 2, 3 and 4 (self-test `test-ci-combo.sh`) |
| `ci-say-vhdl.sh`, `ci-say-elf.sh`, `ci-say-act4.sh`, `ci-say-devtools.sh` | the annotation and the summary of each stage, with `ci-say-lib.sh` |
| `label.sh` | the `label` function, which reads a label of a published image (also used by `Sail image` and `Picolibc image`) |
| `image-checks/*.sh` | the check of each level, which `build-image.yml` runs inside the image before publishing (input `check-script`) |
7. Decide whether the image of a version is already published or has to be built (`decide-build.sh`, with the self-test `test-decide-build.sh`), instead of the same logic repeated in each workflow.
8. Publish the manifest in two steps, with the candidate, the promotion to `latest` and the tag `previous` (`image-publish.sh`, with the self-test `test-image-publish.sh`).
9. Tell which image workflows a file makes stale (`recipe-workflows.sh` and `recipe-workflows.table`, with `test-recipe-workflows.sh`), for `Recipes` and `Recipe PR warning`.
10. Choose the kernel tag of `Glibc image` whose tarball is in the signed list (`kernel-tag.sh`, with `test-kernel-tag.sh`).
11. Choose the image the gate of this repository runs in, `latest` or, if it is broken, `previous` (`pick-image.sh`, with `test-pick-image.sh`).
12. Open an Issue when a scheduled workflow fails (`failure-alert.sh`, with `test-failure-alert.sh`).

The `selftests` workflow runs every `test-*.sh` of `.github/scripts/` on the pull request.

## 4. Composite actions

The repositories of the project reuse the actions below, called as `insper-riscv/Infra/.github/actions/<action>@main`.

| Action | What it does | Inputs | Outputs |
| :--- | :--- | :--- | :--- |
| `ci-plan` | Resolves the CI images (the digest the tag `latest` has at the run) and tells, for each expensive job the caller declares, whether the result of an earlier run can be reused | `gates`, one line `name\|image\|paths` per job, `workflows` and `token` | `images` and `gates`, in JSON, with `key`, `artifact` and `skip` per job |
| `host-dns` | Discovers the DNS resolvers of the runner and returns the TOML list the image build uses in the `[dns]` section of BuildKit, without the loopback ones and with 1.1.1.1 and 8.8.8.8 at the end | None | `nameservers` |
| `version-bump` | Fails the pull request that changes the repository without raising the version in `pyproject.toml` and `uv.lock`, reading the repository with the `dulwich` library through `uv run --script` (the action installs `uv` when it is missing) | `base`, the ref already fetched (`origin/main`), and `exempt`, globs of exempt paths | None |

### 4.1. Rules of `ci-plan`

- The image of a job is `ci-vhdl`, `ci-elf`, `ci-act4`, `dev_tools` or `ci-flutter`. The reference in `images` uses that digest (the tag `latest` when it cannot be read). The key joins the current digest of its `latest` with the files of the paths (`!` excludes; with no included path, the whole tree).
- The job that passes uploads an artifact named `artifact`; without it nothing is reused.
- Nothing is skipped on a scheduled, manual or debug logging run, when the digest cannot be read anonymously or when the artifact came from a fork.
- The artifact only counts when the run that uploaded it belongs to a workflow listed in `workflows` (default `ci`), concluded with `success` and used, at the commit of the run, the same workflow file as the default branch. A branch that changes another workflow, or this one, produces no accepted proof. A repository whose gates live in another workflow lists its name in `workflows` (names separated by commas); without it its gates are never skipped.

### 4.2. Aggregator job of the consumer repositories

A skipped job counts as a passed check in the ruleset. So a repository that uses `ci-plan` keeps an aggregator job that always runs and is the only check the ruleset requires:

```yaml
gate:
  name: "CI: Gate"
  if: ${{ always() }}
  needs: [reuse, lint, test]
  runs-on: ubuntu-26.04
  steps:
    - name: Fail unless every job passed or was reused
      env:
        NEEDS: ${{ toJSON(needs) }}
        GATES: ${{ needs.reuse.outputs.gates }}
      run: |
        # reuse must pass; every other job passes, or is skipped only when the plan says skip=true
        jq -e '.reuse.result == "success"' <<<"$NEEDS"
        jq -e --argjson gates "$GATES" '
          to_entries | map(select(.key != "reuse")) | all(
            .value.result == "success"
            or (.value.result == "skipped" and $gates[.key].skip == "true"))' <<<"$NEEDS"
```

The name of each job in `needs` is the name of the gate in `gates`. A job skipped because `reuse` failed has no `skip=true` and fails the aggregator.

### 4.3. Rules of `version-bump`

The action does not ask for the version when the base has no `pyproject.toml` or when only submodule pointers and exempt paths change. The paths exempt by default are `docs/**`, `**/*.md`, `LICENSE`, `AUTHORS*`, `CITATION.cff`, `codeclone.baseline.json` and `.github/**`.

The `version-bump-selftest.yml` workflow runs the action of its own branch on a hosted runner, with the `uv` of the runner and without it. A change is thus tested before it reaches the repositories that use it as a required check.

---

Copyright 2026 Insper. Licensed under the [Apache License, Version 2.0](../../LICENSE).
