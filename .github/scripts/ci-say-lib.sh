#!/bin/bash
# Biblioteca dos scripts ci-say-*.sh, que dizem o que um estágio escolheu numa
# anotação do run e no resumo dele (uma tabela com a versão, a data e o commit
# de cada componente). É lida com `source` e não roda sozinha.

# shellcheck source=.github/scripts/summary-row.sh
source "$(dirname "${BASH_SOURCE[0]}")/summary-row.sh"

# decision <nada a montar: true ou vazio> <constrói: true ou vazio> imprime a
# decisão do estágio por extenso.
decision() {
  if [[ "$1" == true ]]; then
    echo "nothing to assemble now"
  elif [[ "$2" == true ]]; then
    echo "the image is built"
  else
    echo "the image of this combination is reused"
  fi
}

# row <componente> <texto> acrescenta a linha de um componente ao resumo.
row() {
  summary_row "$@" >>"$GITHUB_STEP_SUMMARY"
}

# stage_open <título> abre o resumo do estágio com o cabeçalho da tabela.
stage_open() {
  {
    echo "### $1"
    echo
    echo "| Component | Version | Date | Commit |"
    echo "| :--- | :--- | :--- | :--- |"
  } >>"$GITHUB_STEP_SUMMARY"
}

# stage_close <combinação> <decisão> fecha o resumo com a combinação.
stage_close() {
  {
    echo
    echo "Combination \`${1:-none}\`, $2."
  } >>"$GITHUB_STEP_SUMMARY"
}
