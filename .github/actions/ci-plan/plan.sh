#!/bin/bash
# Resolve as imagens de CI (tag latest) e avalia $GATES (nome|imagem|tokens) no
# checkout atual. Escreve `images` e `gates` (JSON de uma linha) em
# $GITHUB_OUTPUT. Um gate só é pulado quando o digest da imagem pôde ser lido e
# existe um artefato ci-pass-<gate>-<chave>, não expirado e enviado por uma
# execução de um ramo deste repositório (nunca um fork) que seja de um workflow
# de $WORKFLOWS (padrão: ci), tenha terminado com success e use o arquivo do
# workflow igual ao do ramo padrão. Na dúvida (digest
# ilegível, erro da API) o job roda. Uma nova execução com "debug logging"
# (RUNNER_DEBUG=1) e toda execução agendada ou manual nunca pulam.
set -euo pipefail
set -f # os tokens são globs para o git, não para o shell

: "${GATES=}" "${GITHUB_REPOSITORY:?}" "${GITHUB_OUTPUT:?}"
owner="${GITHUB_REPOSITORY_OWNER,,}"
workflows="${WORKFLOWS:-ci}"

# shellcheck source=.github/actions/ci-plan/plan-lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/plan-lib.sh"

images='{}'
gates='{}'
never_skip=false
declare -A digests=()

# Resolve cada imagem uma vez, e a referência que um job baixa é o digest que
# entrou na chave.
resolve_images() {
  local name ref
  for name in ci-vhdl ci-elf ci-act4 dev_tools ci-flutter; do
    digests[$name]=$(resolve_digest "$name" || true)
    ref="ghcr.io/$owner/$name:latest"
    [[ -z "${digests[$name]}" ]] \
      || ref="ghcr.io/$owner/$name@${digests[$name]}"
    images=$(jq -c --arg k "$name" --arg v "$ref" '. + {($k): $v}' \
      <<<"$images")
  done
}

# Avalia um gate e o acrescenta a gates. Argumentos: o nome, a imagem e os
# tokens.
evaluate_gate() {
  local gate="$1" image="$2" digest key artifact skip=false found
  [[ -n "$(jq -r --arg i "$image" '.[$i] // empty' <<<"$images")" ]] || {
    echo "::error::gate $gate: image '$image' is not one of the CI images"
    exit 1
  }
  digest=${digests[$image]}
  key=$(gate_key "$gate" "$image" "$digest" "$3")
  artifact="ci-pass-$gate-$key"
  if [[ "$never_skip" = false && -n "$digest" ]]; then
    found=$(count_passes "$artifact")
    if ((found > 0)); then
      skip=true
      echo "::notice::gate $gate: reusing the pass of the same inputs" \
        "($artifact)."
    fi
  fi
  echo "gate $gate: image ${digest:-unresolved} key $key skip=$skip"
  gates=$(jq -c --arg g "$gate" --arg k "$key" --arg a "$artifact" \
    --arg s "$skip" '. + {($g): {key: $k, artifact: $a, skip: $s}}' \
    <<<"$gates")
}

main() {
  local gate image tokens
  resolve_images
  case "${GITHUB_EVENT_NAME:-}" in
    schedule | workflow_dispatch) never_skip=true ;;
  esac
  if [[ "${RUNNER_DEBUG:-0}" = 1 ]]; then never_skip=true; fi

  while IFS='|' read -r gate image tokens; do
    gate="${gate//[[:space:]]/}"
    image="${image//[[:space:]]/}"
    [[ -n "$gate" ]] || continue
    evaluate_gate "$gate" "$image" "$tokens"
  done <<<"$GATES"

  echo "images=$images" >>"$GITHUB_OUTPUT"
  echo "gates=$gates" >>"$GITHUB_OUTPUT"
}

main "$@"
