#!/bin/bash
# Diz o que o estágio 4 (dev tools) escolheu, numa anotação do run e no resumo
# dele.
#
# Ambiente: MISSING, BUILD, SHORT, GTKWAVE_COMMIT, GTKWAVE_VERSION e
# GTKWAVE_DATE.
set -euo pipefail

# shellcheck source=.github/scripts/ci-say-lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/ci-say-lib.sh"

main() {
  local decision gtkwave
  decision=$(decision "$MISSING" "$BUILD")
  gtkwave="$GTKWAVE_VERSION $GTKWAVE_DATE (${GTKWAVE_COMMIT:0:7})"
  echo "::notice title=Stage 4, dev tools::GTKWave $gtkwave. ${decision^}."
  stage_open "Stage 4, dev tools"
  row "GTKWave" "$gtkwave"
  stage_close "$SHORT" "$decision"
}

main "$@"
