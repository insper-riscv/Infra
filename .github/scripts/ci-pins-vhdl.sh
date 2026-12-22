#!/bin/bash
# Lê dos rótulos das últimas imagens dos componentes (GHDL, Yosys com SBY,
# Yices e Bitwuzla) os commits que entram na ci-vhdl, os nomeia e escreve em
# $GITHUB_OUTPUT o que os estágios seguintes usam: os commits, os nomes, as
# datas e os textos do resumo, e `short`, o nome da combinação (as versões que
# decidem se se constrói; a tag tem no máximo 128 caracteres, então as versões
# do Python, do cocotb e do click ficam nos rótulos e não nela). Com um
# componente ainda não publicado escreve `missing=true` (um erro numa execução
# manual).
#
# Ambiente: EVENT, OWNER, TOOLS_REPO, TOOLS, UV, ANALYSIS e PLUGIN.
set -euo pipefail

here="$(dirname "${BASH_SOURCE[0]}")"
# shellcheck source=.github/scripts/label.sh
source "$here/label.sh"
# shellcheck source=.github/scripts/name-of.sh
source "$here/name-of.sh"

# Imprime a versão que o configure do GHDL declara (um commit feito à mão que
# nenhuma tag aponta) ou a da release cuja tag aponta para o commit.
ghdl_release_of() {
  local release
  release=$(curl -fsSL \
    "https://raw.githubusercontent.com/ghdl/ghdl/$1/configure" 2>/dev/null \
    | sed -n 's/^ghdl_version="\(.*\)"/\1/p') || true
  if [[ -z "$release" ]]; then
    release=$(version_of https://github.com/ghdl/ghdl "$1")
  fi
  echo "$release"
}

main() {
  local ghdl yosys sby yices bitwuzla gh=https://github.com
  ghdl=$(label "$OWNER/base-ghdl:latest" ghdl.commit)
  yosys=$(label "$OWNER/base-yosys:latest" yosys.commit)
  sby=$(label "$OWNER/base-yosys:latest" sby.commit)
  yices=$(label "$OWNER/base-yices:latest" yices.commit)
  bitwuzla=$(label "$OWNER/base-bitwuzla:latest" bitwuzla.commit)
  if [[ -z "$ghdl" || -z "$yosys" || -z "$sby" || -z "$yices"
    || -z "$bitwuzla" ]]; then
    if [[ "$EVENT" == workflow_dispatch ]]; then
      echo "::error::could not read the latest GHDL, Yosys, Yices and" \
        "Bitwuzla images; run the workflows of those images first"
      exit 1
    fi
    # uma execução pode começar antes de os componentes existirem; as
    # execuções deles disparam esta quando terminam
    echo "::notice::the VHDL component images are not all published yet;" \
      "their runs trigger this workflow when they finish."
    echo "missing=true" >>"$GITHUB_OUTPUT"
    exit 0
  fi
  local ghdl_name yosys_name sby_name yices_name bitwuzla_name tools_name short
  ghdl_name=$(name_of $gh/ghdl/ghdl "$ghdl")
  yosys_name=$(name_of $gh/YosysHQ/yosys "$yosys")
  sby_name=$(name_of $gh/YosysHQ/sby "$sby")
  yices_name=$(name_of $gh/SRI-CSL/yices2 "$yices")
  bitwuzla_name=$(name_of $gh/bitwuzla/bitwuzla "$bitwuzla")
  tools_name=$(name_of "$gh/$TOOLS_REPO" "$TOOLS")
  short="ghdl-${ghdl_name}-yosys-${yosys_name}-sby-${sby_name}"
  short+="-yices-${yices_name}-bitwuzla-${bitwuzla_name}"
  short+="-tools-${tools_name}-uv-${UV}-sa-${ANALYSIS}-plugin-${PLUGIN}"
  {
    echo "ghdl=$ghdl"
    echo "yosys=$yosys"
    echo "sby=$sby"
    echo "yices=$yices"
    echo "bitwuzla=$bitwuzla"
    echo "ghdl_name=$ghdl_name"
    echo "ghdl_release=$(ghdl_release_of "$ghdl")"
    echo "ghdl_date=$(commit_date $gh/ghdl/ghdl "$ghdl")"
    echo "yosys_name=$yosys_name"
    echo "sby_name=$sby_name"
    echo "yices_name=$yices_name"
    echo "bitwuzla_name=$bitwuzla_name"
    echo "tools_name=$tools_name"
    echo "tools_version=$(version_of "$gh/$TOOLS_REPO" "$TOOLS")"
    echo "tools_date=$(commit_date "$gh/$TOOLS_REPO" "$TOOLS")"
    echo "yosys_show=$(describe_of $gh/YosysHQ/yosys "$yosys")"
    echo "sby_show=$(describe_of $gh/YosysHQ/sby "$sby")"
    echo "yices_show=$(describe_of $gh/SRI-CSL/yices2 "$yices")"
    echo "bitwuzla_show=$(describe_of $gh/bitwuzla/bitwuzla "$bitwuzla")"
    echo "tools_show=$(describe_of "$gh/$TOOLS_REPO" "$TOOLS")"
    echo "short=$short"
  } >>"$GITHUB_OUTPUT"
}

main "$@"
