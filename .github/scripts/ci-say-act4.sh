#!/bin/bash
# Diz o que o estágio 3 (ACT4) escolheu, numa anotação do run e no resumo dele.
#
# Ambiente: MISSING, BUILD, SHORT, SAIL_COMMIT, SAIL_VERSION, SAIL_DATE, ACT4,
# ACT4_VERSION e ACT4_DATE.
set -euo pipefail

# shellcheck source=.github/scripts/ci-say-lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/ci-say-lib.sh"

main() {
  local decision sail shown
  decision=$(decision "$MISSING" "$BUILD")
  sail="$SAIL_VERSION $SAIL_DATE (${SAIL_COMMIT:0:7})"
  shown="$ACT4_VERSION $ACT4_DATE (${ACT4:0:7})"
  echo "::notice title=Stage 3, ACT4::Sail $sail, ACT4 $shown. ${decision^}."
  stage_open "Stage 3, ACT4"
  row "Sail" "$sail"
  row "ACT4" "$shown"
  stage_close "$SHORT" "$decision"
}

main "$@"
