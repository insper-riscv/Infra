#!/bin/bash
# Imprime, um chave=valor por linha, o Rust estável mais novo, as releases mais
# novas de cargo-audit, cargo-deny e cargo-binutils e a tag da imagem base-rust
# que os contém (rust-tag.sh). Precisa de git e curl; só lê dados públicos.
set -euo pipefail
# shellcheck source=.github/scripts/rust-tag.sh
. "$(dirname "${BASH_SOURCE[0]}")/rust-tag.sh"

# A versão mais alta das tags de $1 que casam com $2, sem o prefixo $3, entre
# as que casam com a regex $4.
latest_tag() {
  git ls-remote --tags --refs "$1" "$2" | sed "s|.*refs/tags/$3||" \
    | grep -E "$4" | sort -V | tail -n 1
}

main() {
  local semver='^[0-9]+\.[0-9]+\.[0-9]+$' rust cargo_audit cargo_deny
  local cargo_binutils v channel
  channel='/^\[pkg\.rust\]/,/^version/ '
  channel+='s/^version = "\([0-9]*\.[0-9]*\.[0-9]*\) .*/\1/p'
  rust=$(curl -fsSL https://static.rust-lang.org/dist/channel-rust-stable.toml \
    | sed -n "$channel" \
    | head -n 1)
  cargo_audit=$(latest_tag https://github.com/rustsec/rustsec \
    'cargo-audit/v*' 'cargo-audit/v' "$semver")
  # a release que o GitHub marca como latest (publicada com os arquivos), e
  # não só a tag mais nova
  cargo_deny=$(curl -fsSL -o /dev/null -w '%{url_effective}' \
    https://github.com/EmbarkStudios/cargo-deny/releases/latest \
    | sed 's|.*/tag/||')
  cargo_binutils=$(latest_tag \
    https://github.com/rust-embedded/cargo-binutils 'v*' 'v' "$semver")
  for v in "$rust" "$cargo_audit" "$cargo_deny" "$cargo_binutils"; do
    grep -Eq "$semver" <<<"$v" || {
      echo "::error::not a version: '$v'" >&2
      exit 1
    }
  done

  cat <<EOF
rust=$rust
cargo_audit=$cargo_audit
cargo_deny=$cargo_deny
cargo_binutils=$cargo_binutils
tag=$(rust_tag "$rust" "$cargo_audit" "$cargo_deny" "$cargo_binutils")
EOF
}

main "$@"
