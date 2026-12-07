#!/usr/bin/env bash
# Prints, one key=value per line, what the CI images copy without a fixed version: for each of the lint
# tools (shellcheck, shfmt and hadolint) the newest release that has an official image (the tag of that
# image) and the tip of the main of insper-riscv/.github (whose contributing/ goes to /opt/org-guides). Rust
# comes from the base-rust image instead (latest-rust.sh). The plan stages pass these
# values to the Dockerfiles and compare them with the labels of the published images. Needs git, curl and
# docker buildx; reads public data only.
set -euo pipefail

# the newest of the last tags of a repository (matching a regex) whose image exists; a release can be
# tagged before its image is pushed
image_tag() {
  local repo="$1" pattern="$2" regex="$3" image="$4" tag
  for tag in $(git ls-remote --tags --refs "$repo" "$pattern" | sed 's|.*refs/tags/||' \
               | grep -E "$regex" | sort -V | tail -n 5 | tac); do
    if docker buildx imagetools inspect "$image:$tag" > /dev/null 2>&1; then
      echo "$tag"
      return 0
    fi
  done
  echo "::error::no image of the last releases of $repo in $image" >&2
  return 1
}

semver='^v[0-9]+\.[0-9]+\.[0-9]+$'
shellcheck=$(image_tag https://github.com/koalaman/shellcheck 'v*' "$semver" koalaman/shellcheck)
shfmt=$(image_tag https://github.com/mvdan/sh 'v3.*' "$semver" mvdan/shfmt)
hadolint=$(image_tag https://github.com/hadolint/hadolint 'v*' "$semver" hadolint/hadolint)

guides=$(git ls-remote https://github.com/insper-riscv/.github refs/heads/main | cut -f1)
grep -Eq '^[0-9a-f]{40}$' <<< "$guides" || { echo "::error::could not read the main of insper-riscv/.github: '$guides'" >&2; exit 1; }

cat << EOF
shellcheck=$shellcheck
shfmt=$shfmt
hadolint=$hadolint
org_guides=$guides
EOF
