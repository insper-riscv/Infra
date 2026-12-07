#!/usr/bin/env bash
# Prints, one key=value per line, the latest stable Rust and the latest releases of cargo-audit,
# cargo-deny and cargo-binutils, and the tag of the base-rust image that holds them (rust-tag.sh).
# Needs git and curl; reads public data only.
set -euo pipefail
# shellcheck source=.github/scripts/rust-tag.sh
. "$(dirname "${BASH_SOURCE[0]}")/rust-tag.sh"

latest_tag() {
  git ls-remote --tags --refs "$1" "$2" | sed "s|.*refs/tags/$3||" | grep -E "$4" | sort -V | tail -n 1
}

semver='^[0-9]+\.[0-9]+\.[0-9]+$'
rust=$(curl -fsSL https://static.rust-lang.org/dist/channel-rust-stable.toml \
       | sed -n '/^\[pkg\.rust\]/,/^version/ s/^version = "\([0-9]*\.[0-9]*\.[0-9]*\) .*/\1/p' | head -n 1)
cargo_audit=$(latest_tag https://github.com/rustsec/rustsec 'cargo-audit/v*' 'cargo-audit/v' "$semver")
# the release GitHub marks as the latest (published with its files), not just the newest tag
cargo_deny=$(curl -fsSL -o /dev/null -w '%{url_effective}' https://github.com/EmbarkStudios/cargo-deny/releases/latest \
             | sed 's|.*/tag/||')
cargo_binutils=$(latest_tag https://github.com/rust-embedded/cargo-binutils 'v*' 'v' "$semver")
for v in "$rust" "$cargo_audit" "$cargo_deny" "$cargo_binutils"; do
  grep -Eq "$semver" <<< "$v" || { echo "::error::not a version: '$v'" >&2; exit 1; }
done

cat << EOF
rust=$rust
cargo_audit=$cargo_audit
cargo_deny=$cargo_deny
cargo_binutils=$cargo_binutils
tag=$(rust_tag "$rust" "$cargo_audit" "$cargo_deny" "$cargo_binutils")
EOF
