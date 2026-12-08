#!/usr/bin/env bash
# Functions for the plan stages of ci-images.yml, to be sourced.
#
# version_of <repository url> <commit> prints the version of the release whose tag points at the
# commit (the highest one, without the v or Yices-/yices- prefix: the Yices upstream names its tags with a
# capital Y up to 2.6.5 and in lower case from 2.7.0), and nothing when no release tag does.
#
# name_of <repository url> <commit> prints how a component is named in a tag: that version, or the
# first 7 characters of the commit when there is none (Spike, Sail, GTKWave and ACT4 follow a
# branch, and a commit of the GCC that is not a dated release has no version either).
# gcc_version_of is in gcc-version-of.sh, sourced here so that sourcing this
# file defines it too.
# shellcheck source=.github/scripts/gcc-version-of.sh
source "$(dirname "${BASH_SOURCE[0]}")/gcc-version-of.sh"

version_of() {
  local tag
  tag=$(git ls-remote --tags "$1" 2>/dev/null \
    | awk -v c="$2" '$1 == c { sub("refs/tags/", "", $2); sub(/\^\{\}$/, "", $2); print $2 }' \
    | grep -E '^(v|[Yy]ices-)?[0-9]+(\.[0-9]+)+$' | sort -V | tail -n 1) || true
  if [ -n "$tag" ]; then printf '%s' "${tag#v}" | sed 's/^[Yy]ices-//'; fi
}

name_of() {
  local version
  version=$(version_of "$1" "$2")
  if [ -n "$version" ]; then printf '%s' "$version"; else printf '%s' "${2:0:7}"; fi
}

# Defines commit_date <repository url> <commit>, which prints the committer date of the commit
# (YYYY-MM-DD, in the time zone the commit records), the same date `git log -1 --format=%cs` gives
# in the image that builds that commit. It fetches only the commit, without file contents.
commit_date() {
  local dir
  dir=$(mktemp -d)
  git -C "$dir" init -q
  git -C "$dir" fetch -q --depth 1 --filter=blob:none "$1" "$2" 2>/dev/null \
    && git -C "$dir" log -1 --format=%cs FETCH_HEAD
  rm -rf "$dir"
}

# release_of <repository url> <commit> prints the release the commit belongs to: the version of the release whose
# tag points at it (as version_of does) or, for a commit between releases, the nearest earlier release tag with
# -dev (v1.1.0 becomes 1.1.0-dev), and nothing when the repository has no release tag. It fetches only the
# commits and the tags, without file contents.
release_of() {
  local v dir
  v=$(version_of "$1" "$2")
  if [ -n "$v" ]; then
    printf '%s' "$v"; return 0
  fi
  dir=$(mktemp -d)
  git -C "$dir" init -q
  v=$(git -C "$dir" fetch -q --filter=tree:0 --tags "$1" "$2" 2>/dev/null \
    && git -C "$dir" describe --tags --abbrev=0 --match 'v[0-9]*' --match '[0-9]*' FETCH_HEAD 2>/dev/null) || true
  rm -rf "$dir"
  if [ -n "$v" ]; then printf '%s-dev' "${v#v}"; fi
}

# release_date_of <repository url> <commit> prints the date of the release the commit is, which a release
# named for its date (riscv-gnu-toolchain: 2026.10.29) gives by its tag (2026-10-29), and otherwise the date of the
# commit (commit_date, below). The tag date is the day the release was published, and can be later than the commit.
release_date_of() {
  local v
  v=$(version_of "$1" "$2")
  case "$v" in
    [0-9][0-9][0-9][0-9].[0-9][0-9].[0-9][0-9]) printf '%s' "${v//./-}" ;;
    *) commit_date "$1" "$2" ;;
  esac
}

# describe_of <repository url> <commit> prints how the summaries show a component: "<version> <date> (<commit>)",
# the version of the release whose tag points at the commit (left out when none does), the date of the commit and its
# first 7 characters, the same as the second line of the .tag of its image.
describe_of() {
  local v d
  v=$(version_of "$1" "$2")
  d=$(commit_date "$1" "$2")
  printf '%s%s (%s)' "${v:+$v }" "$d" "${2:0:7}"
}

# tag_show_of <repository url> <version> prints how the summaries show a release found by its version, "<version> <date>
# (<commit>)" as describe_of does, for the commit its tag points at (the tag is the version, with or without a v, and
# an annotated tag is followed to its commit). It prints nothing when the repository has no such tag.
tag_show_of() {
  local commit
  commit=$(git ls-remote "$1" "refs/tags/$2" "refs/tags/$2^{}" "refs/tags/v$2" "refs/tags/v$2^{}" 2>/dev/null \
    | awk '{ c = $1 } END { print c }') || true
  if [ -n "$commit" ]; then describe_of "$1" "$commit"; fi
}
