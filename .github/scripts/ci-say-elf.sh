#!/bin/bash
# Diz o que o estágio 2 (ELF) escolheu, numa anotação do run e no resumo dele.
#
# Ambiente: MISSING, BUILD, SHORT, GCC_COMMIT, GCC_VERSION, GCC_DATE, PICOLIBC,
# SPIKE_COMMIT, SPIKE_RELEASE, SPIKE_DATE, VARIANTS, RUST, CARGO_AUDIT,
# CARGO_DENY e CARGO_BINUTILS.
set -euo pipefail

# shellcheck source=.github/scripts/ci-say-lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/ci-say-lib.sh"

main() {
  local decision gcc spike
  decision=$(decision "$MISSING" "$BUILD")
  gcc="${GCC_VERSION:+$GCC_VERSION }$GCC_DATE (${GCC_COMMIT:0:7})"
  spike="${SPIKE_RELEASE:+$SPIKE_RELEASE }$SPIKE_DATE (${SPIKE_COMMIT:0:7})"
  echo "::notice title=Stage 2, ELF::GCC $gcc, picolibc $PICOLIBC," \
    "Spike $spike, ${VARIANTS:-unknown} library variants, Rust $RUST" \
    "(cargo-audit $CARGO_AUDIT, cargo-deny $CARGO_DENY," \
    "cargo-binutils $CARGO_BINUTILS). ${decision^}."
  stage_open "Stage 2, ELF"
  row "RISC-V GCC" "$gcc"
  row "Picolibc" "$PICOLIBC"
  row "Spike" "$spike"
  {
    echo "| Multilib variants | ${VARIANTS:-unknown} | | |"
    echo "| Rust | ${RUST:-unknown} | | |"
    echo "| cargo-audit | ${CARGO_AUDIT:-unknown} | | |"
    echo "| cargo-deny | ${CARGO_DENY:-unknown} | | |"
    echo "| cargo-binutils | ${CARGO_BINUTILS:-unknown} | | |"
  } >>"$GITHUB_STEP_SUMMARY"
  stage_close "$SHORT" "$decision"
}

main "$@"
