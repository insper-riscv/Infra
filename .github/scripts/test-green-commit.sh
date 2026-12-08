#!/usr/bin/env bash
# Tests of green-commit.sh against canned answers of the GitHub API, so the choice of the
# commit (wait for a running one, skip a failed one, accept a re-run) is checked without the
# network:  bash .github/scripts/test-green-commit.sh
set -euo pipefail

# green-commit.sh writes a block to the summary of the run, and in a workflow that is the summary of
# the job that runs this test: the canned scenarios would fill it with commits that do not exist.
unset GITHUB_STEP_SUMMARY

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
script="$here/green-commit.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
# The stand-in of gh and the helpers are in test-green-commit-lib.sh, and the
# cases in test-green-commit-cases-1.sh (1 to 8) and -2.sh (9 to 12).
# shellcheck source=.github/scripts/test-green-commit-lib.sh
source "$here/test-green-commit-lib.sh"
# shellcheck source=.github/scripts/test-green-commit-cases-1.sh
source "$here/test-green-commit-cases-1.sh"
# shellcheck source=.github/scripts/test-green-commit-cases-2.sh
source "$here/test-green-commit-cases-2.sh"

if [ "$fail" -eq 0 ]; then
  echo "all cases passed"
else
  echo "FAILED"
  exit 1
fi
