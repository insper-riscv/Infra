#!/bin/bash
# Decide o que o CI images faz agora e escreve `skip` (nada a montar) e `build`
# (o nível 1 se constrói) em $GITHUB_OUTPUT. Nada a fazer quando um componente
# ainda não está publicado, ou quando um run de componente está na fila ou
# rodando (o fim dele dispara este workflow de novo, e o último a terminar faz a
# única montagem). A imagem do GTKWave não está entre eles: o fim dela não
# dispara este workflow, e a próxima execução a pega. Os outros níveis decidem
# sozinhos. Só a agenda e o fim de um componente esperam um componente em
# execução: a manual, o push de uma receita e o pull request montam já.
#
# Ambiente: EVENT, OWNER, REPO, GH_TOKEN, MISSING, COMBINATION, FROM, LEVELS e
# os valores das ferramentas de lint (SHELLCHECK, SHFMT, HADOLINT, GUIDES).
set -euo pipefail

components="ghdl-image.yml yosys-image.yml yices-image.yml bitwuzla-image.yml \
gcc-image.yml picolibc-image.yml spike-image.yml rust-image.yml \
sail-image.yml glibc-image.yml"

# Imprime quantos runs de componentes estão na fila ou rodando. Um workflow
# que o GitHub ainda não conhece faz o gh falhar, e conta como nenhum.
pending_runs() {
  local workflow status count total=0
  for workflow in $components; do
    for status in queued in_progress; do
      count=$(gh run list -R "$REPO" --workflow "$workflow" \
        --status "$status" --json databaseId --jq length 2>/dev/null \
        || echo 0)
      total=$((total + count))
    done
  done
  echo "$total"
}

# Imprime o que diferiu entre os rótulos da ci-vhdl:latest e o que esta
# execução resolveu. Um rótulo vazio (imagem publicada antes de a receita
# registrá-lo) não conta, para que uma receita sem os rótulos não reconstrua
# a cada execução.
changed_labels() {
  local labels pair published changed=""
  labels=$(docker buildx imagetools inspect "$OWNER/ci-vhdl:latest" \
    --format '{{json .Image}}' 2>/dev/null \
    | jq -c '."linux/amd64".config.Labels // {}' 2>/dev/null || echo '{}')
  for pair in "org-guides.commit=$GUIDES" "shellcheck.version=$SHELLCHECK" \
    "shfmt.version=$SHFMT" "hadolint.version=$HADOLINT"; do
    published=$(jq -r --arg k "${pair%%=*}" '.[$k] // empty' <<<"$labels")
    if [[ -n "$published" && "$published" != "${pair#*=}" ]]; then
      changed="${changed:+$changed, }${pair%%=*} $published -> ${pair#*=}"
    fi
  done
  echo "$changed"
}

main() {
  local pending=0 changed=""
  if [[ "$EVENT" == schedule || "$EVENT" == workflow_run ]]; then
    pending=$(pending_runs)
  fi
  changed=$(changed_labels)
  if [[ "$MISSING" == true ]]; then
    echo "skip=true" >>"$GITHUB_OUTPUT"
  elif ((pending > 0)); then
    echo "::notice::a component image run is still going; it triggers" \
      "this workflow when it finishes."
    echo "skip=true" >>"$GITHUB_OUTPUT"
  elif [[ -n "$changed" && "$EVENT" != pull_request ]]; then
    echo "::notice::rebuilding ci-vhdl: $changed."
    echo "build=true" >>"$GITHUB_OUTPUT"
  else
    "$(dirname "${BASH_SOURCE[0]}")/ci-decide.sh" 1 "$OWNER/ci-vhdl" \
      "$COMBINATION"
  fi
}

main "$@"
