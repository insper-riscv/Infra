#!/bin/bash
# Escolhe o commit do plugin do GHDL para o Yosys: a última tag de release
# ghdl-v<série>.N.P do plugin, da série que docker/ci/vhdl/Dockerfile fixa (a
# major do GHDL). A versão vai na tag da combinação, então uma tag nova faz uma
# imagem nova. Escreve `commit`, `version` e `show` em $GITHUB_OUTPUT.
set -euo pipefail

# shellcheck source=.github/scripts/name-of.sh
source "$(dirname "${BASH_SOURCE[0]}")/name-of.sh"

main() {
  local upstream=https://github.com/ghdl/ghdl-yosys-plugin series tag commit
  series=$(sed -n 's/^ARG GHDL_YOSYS_PLUGIN_SERIES=//p' \
    docker/ci/vhdl/Dockerfile)
  grep -Eq '^[0-9]+$' <<<"$series" || {
    echo "::error::no plugin series in docker/ci/vhdl/Dockerfile: '$series'"
    exit 1
  }
  tag=$(git ls-remote --tags --refs "$upstream" "ghdl-v${series}.*" \
    | sed 's|.*refs/tags/||' \
    | grep -E "^ghdl-v${series}\.[0-9]+\.[0-9]+$" | sort -V | tail -n 1) \
    || true
  [[ -n "$tag" ]] || {
    echo "::error::no release tag of the series ${series} in $upstream"
    exit 1
  }
  # uma tag anotada tem uma segunda linha, resolvida para o commit (^{})
  commit=$(git ls-remote "$upstream" "refs/tags/$tag" "refs/tags/$tag^{}" \
    | tail -n 1 | cut -f1)
  grep -Eq '^[0-9a-f]{40}$' <<<"$commit" || {
    echo "::error::could not resolve the commit of $tag: '$commit'"
    exit 1
  }
  echo "$tag $commit"
  {
    echo "commit=$commit"
    echo "version=${tag#ghdl-v}"
    echo "show=${tag#ghdl-v} $(commit_date "$upstream" "$commit")" \
      "(${commit:0:7})"
  } >>"$GITHUB_OUTPUT"
}

main "$@"
