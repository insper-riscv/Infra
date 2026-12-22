#!/bin/bash
# Lê o commit do GTKWave do rótulo da última imagem base-gtkwave e escreve
# `gtkwave`, `gtkwave_name`, `version` (a que o fonte declara, a que a imagem
# escreve no .tag; só informativa) e `date` em $GITHUB_OUTPUT. Com a imagem
# ainda não publicada escreve `missing=true` (um erro numa execução manual).
#
# Ambiente: EVENT e OWNER.
set -euo pipefail

here="$(dirname "${BASH_SOURCE[0]}")"
# shellcheck source=.github/scripts/label.sh
source "$here/label.sh"
# shellcheck source=.github/scripts/name-of.sh
source "$here/name-of.sh"

main() {
  local gtkwave version url=https://github.com/gtkwave/gtkwave raw
  gtkwave=$(label "$OWNER/base-gtkwave:latest" gtkwave.commit)
  if [[ -z "$gtkwave" ]]; then
    if [[ "$EVENT" == workflow_dispatch ]]; then
      echo "::error::could not read the latest GTKWave image; run the" \
        "workflow of that image first"
      exit 1
    fi
    echo "::notice::the GTKWave image is not published yet; the next run" \
      "picks it up."
    echo "missing=true" >>"$GITHUB_OUTPUT"
    exit 0
  fi
  raw=https://raw.githubusercontent.com/gtkwave/gtkwave
  version=$(curl -fsSL "$raw/$gtkwave/gtkwave3-gtk3/configure.ac" \
    2>/dev/null | sed -n 's/^AC_INIT(gtkwave-gtk3, *\([0-9.]*\),.*/\1/p' \
    | head -n 1) || true
  {
    echo "gtkwave=$gtkwave"
    echo "gtkwave_name=$(name_of $url "$gtkwave")"
    echo "version=${version:-unknown}"
    echo "date=$(commit_date $url "$gtkwave")"
  } >>"$GITHUB_OUTPUT"
}

main "$@"
