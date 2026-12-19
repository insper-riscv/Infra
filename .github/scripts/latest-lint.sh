#!/bin/bash
# Imprime, um chave=valor por linha, o que as imagens de CI copiam sem versão
# fixa: para cada ferramenta de lint (shellcheck, shfmt e hadolint) a release
# mais nova que tem imagem oficial (a tag dessa imagem) e a ponta da main de
# insper-riscv/.github (cuja contributing/ vai para /opt/org-guides). O Rust vem
# da imagem base-rust (latest-rust.sh). Os estágios de planejamento passam esses
# valores aos Dockerfiles e os comparam com os rótulos das imagens publicadas.
# Precisa de git, curl e docker buildx; só lê dados públicos.
set -euo pipefail

# A mais nova das últimas tags de um repositório (que casa com a regex) cuja
# imagem existe; uma release pode ganhar tag antes de a imagem ser publicada.
# Argumentos: o repositório, o padrão do ls-remote, a regex e a imagem.
image_tag() {
  local repo="$1" pattern="$2" regex="$3" image="$4" tag
  for tag in $(git ls-remote --tags --refs "$repo" "$pattern" \
    | sed 's|.*refs/tags/||' | grep -E "$regex" | sort -V | tail -n 5 \
    | tac); do
    if docker buildx imagetools inspect "$image:$tag" >/dev/null 2>&1; then
      echo "$tag"
      return 0
    fi
  done
  echo "::error::no image of the last releases of $repo in $image" >&2
  return 1
}

main() {
  local semver='^v[0-9]+\.[0-9]+\.[0-9]+$' shellcheck shfmt hadolint guides
  shellcheck=$(image_tag https://github.com/koalaman/shellcheck 'v*' \
    "$semver" koalaman/shellcheck)
  shfmt=$(image_tag https://github.com/mvdan/sh 'v3.*' "$semver" mvdan/shfmt)
  hadolint=$(image_tag https://github.com/hadolint/hadolint 'v*' "$semver" \
    hadolint/hadolint)

  guides=$(git ls-remote https://github.com/insper-riscv/.github \
    refs/heads/main | cut -f1)
  grep -Eq '^[0-9a-f]{40}$' <<<"$guides" || {
    echo "::error::could not read the main of insper-riscv/.github:" \
      "'$guides'" >&2
    exit 1
  }

  cat <<EOF
shellcheck=$shellcheck
shfmt=$shfmt
hadolint=$hadolint
org_guides=$guides
EOF
}

main "$@"
