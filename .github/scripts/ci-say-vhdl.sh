#!/bin/bash
# Diz o que o estágio 1 (VHDL) escolheu, numa anotação do run e no resumo dele.
#
# Ambiente: SKIP, BUILD, SHORT, UV, UV_SHOW, PYTHON, COCOTB, CLICK, ANALYSIS,
# PLUGIN, *_SHOW, TOOLS, GHDL_COMMIT, GHDL_RELEASE, GHDL_DATE, YOSYS, SBY,
# YICES, BITWUZLA, SHELLCHECK, SHFMT, HADOLINT e GUIDES.
set -euo pipefail

# shellcheck source=.github/scripts/ci-say-lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/ci-say-lib.sh"

main() {
  local decision ghdl pin
  decision=$(decision "$SKIP" "$BUILD")
  ghdl="${GHDL_RELEASE:+$GHDL_RELEASE }$GHDL_DATE (${GHDL_COMMIT:0:7})"
  echo "::notice title=Stage 1, VHDL::uv $UV, Python $PYTHON," \
    "cocotb $COCOTB, click $CLICK, Tools $TOOLS, GHDL $ghdl, Yosys $YOSYS," \
    "SBY $SBY, Yices $YICES, Bitwuzla $BITWUZLA, GHDL plugin $PLUGIN," \
    "static analysis $ANALYSIS, shellcheck $SHELLCHECK, shfmt $SHFMT," \
    "hadolint $HADOLINT, guides ${GUIDES:0:7}. ${decision^}."
  stage_open "Stage 1, VHDL"
  row "uv" "${UV_SHOW:-$UV}"
  row "Python" "${PYTHON_SHOW:-$PYTHON}"
  row "cocotb" "${COCOTB_SHOW:-$COCOTB}"
  row "Click" "${CLICK_SHOW:-$CLICK}"
  row "Tools" "$TOOLS"
  row "GHDL" "$ghdl"
  row "Yosys" "$YOSYS"
  row "SBY" "$SBY"
  row "Yices" "$YICES"
  row "Bitwuzla" "$BITWUZLA"
  row "GHDL plugin" "$PLUGIN"
  for pin in $ANALYSIS; do row "${pin%%[\[=]*}" "${pin##*==}"; done
  row "shellcheck" "$SHELLCHECK"
  row "shfmt" "$SHFMT"
  row "hadolint" "$HADOLINT"
  echo "| Org guides | | | ${GUIDES:0:7} |" >>"$GITHUB_STEP_SUMMARY"
  stage_close "$SHORT" "$decision"
}

main "$@"
