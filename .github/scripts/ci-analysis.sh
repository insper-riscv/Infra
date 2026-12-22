#!/bin/bash
# Resolve as ferramentas de análise estática da ci-vhdl. static-analysis.txt
# fixa só a major de cada uma, então toda execução pega as releases mais novas
# que o resolvedor aceita juntas. A imagem instala exatamente essas versões, e
# um hash delas entra na tag da combinação: uma release nova de qualquer
# ferramenta faz uma imagem nova. Escreve `pins` e `hash` em $GITHUB_OUTPUT.
#
# Ambiente: PYTHON (o patch do Python) e RUNNER_TEMP (onde ci-python.sh deixou
# o uv).
set -euo pipefail

list=docker/ci/vhdl/static-analysis.txt

main() {
  local resolved pins="" spec name version
  resolved=$("$RUNNER_TEMP/uv-bin/uv" pip compile -q --no-header \
    --no-annotate --python-version "$PYTHON" \
    --python-platform x86_64-unknown-linux-gnu "$list")
  # cada linha da lista é nome[extras]==major.*; o resolvedor imprime
  # nome==versão
  while IFS= read -r spec; do
    name=${spec%%[\[=]*}
    version=$(sed -n "s/^$name==\([0-9A-Za-z.+!]*\).*/\1/p" <<<"$resolved")
    [[ -n "$version" ]] || {
      echo "::error::the resolver gave no version of $name"
      exit 1
    }
    pins="${pins:+$pins }${spec%%==*}==$version"
  done < <(grep -vE '^[[:space:]]*(#|$)' "$list")
  echo "$pins"
  {
    echo "pins=$pins"
    echo "hash=$(printf '%s' "$pins" | sha256sum | cut -c1-7)"
  } >>"$GITHUB_OUTPUT"
}

main "$@"
