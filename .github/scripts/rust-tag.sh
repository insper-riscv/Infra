#!/usr/bin/env bash
# Defines rust_tag, which names a base-rust image by what it holds: the rustc version followed by the first 7
# characters of the sha256 of the versions of cargo-audit, cargo-deny and cargo-binutils, e.g. 1.92.0-3f9a1c2.
# The Rust image workflow tags the image with it, and plan-elf of CI images computes it again from the
# labels of base-rust:latest to name the ELF combination and to build from that exact image. Sourced.

# rust_tag <rustc> <cargo-audit> <cargo-deny> <cargo-binutils>
rust_tag() {
  printf '%s-%s' "$1" \
    "$(printf 'cargo-audit %s cargo-deny %s cargo-binutils %s' "$2" "$3" "$4" | sha256sum | cut -c1-7)"
}
