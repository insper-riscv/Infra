#!/bin/bash
# Lê o commit e a versão do Sail do rótulo da última imagem base-sail e escreve
# `sail`, `sail_version`, `sail_date` e `sail_name` em $GITHUB_OUTPUT. Com a
# imagem ainda não publicada escreve `missing=true` (um erro numa execução
# manual).
#
# Ambiente: EVENT e OWNER.
set -euo pipefail

here="$(dirname "${BASH_SOURCE[0]}")"
# shellcheck source=.github/scripts/label.sh
source "$here/label.sh"
# shellcheck source=.github/scripts/name-of.sh
source "$here/name-of.sh"

main() {
  local sail version url=https://github.com/riscv/sail-riscv
  sail=$(label "$OWNER/base-sail:latest" sail-riscv.commit)
  version=$(label "$OWNER/base-sail:latest" sail-riscv.version)
  if [[ -z "$sail" || -z "$version" ]]; then
    if [[ "$EVENT" == workflow_dispatch ]]; then
      echo "::error::could not read the latest Sail image; run the" \
        "workflow of that image first"
      exit 1
    fi
    echo "::notice::the Sail image is not published yet; its run triggers" \
      "this workflow when it finishes."
    echo "missing=true" >>"$GITHUB_OUTPUT"
    exit 0
  fi
  {
    echo "sail=$sail"
    echo "sail_version=$version"
    echo "sail_date=$(commit_date $url "$sail")"
    echo "sail_name=$(name_of $url "$sail")"
  } >>"$GITHUB_OUTPUT"
}

main "$@"
