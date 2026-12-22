#!/bin/bash
# Biblioteca: é lida com `source` e não roda sozinha.
#
# levels_of imprime, numa linha e em ordem, os níveis do CI images (1 vhdl,
# 2 elf, 3 act4, 4 dev_tools) que os arquivos lidos do stdin alteram. Com
# RECIPES_ONLY=1 os workflows e as ações não contam, só as receitas e o que
# elas copiam; sem ele, uma mudança em ci-images.yml ou em build-image.yml
# vale para os quatro níveis.
levels_of() {
  local file found=""
  while IFS= read -r file; do
    case "$file" in
      docker/ci/vhdl/*) found+=$'1\n' ;;
      docker/ci/elf/* | scripts/libs-* | scripts/cxx-libs*)
        found+=$'2\n'
        ;;
      scripts/libs_build/*) found+=$'2\n' ;;
      scripts/gdb-sources.gdb) found+=$'2\n' ;;
      docker/ci/act4/*) found+=$'3\n' ;;
      docker/dev-tools/*) found+=$'4\n' ;;
      .github/scripts/image-checks/vhdl.sh) found+=$'1\n' ;;
      .github/scripts/image-checks/elf.sh) found+=$'2\n' ;;
      .github/scripts/image-checks/act4.sh) found+=$'3\n' ;;
      .github/scripts/image-checks/devtools.sh) found+=$'4\n' ;;
      .github/workflows/ci-images.yml | .github/workflows/build-image.yml | \
        .github/scripts/image-checks/lib.sh | .github/scripts/ci-* | \
        .github/scripts/label.sh)
        [[ "${RECIPES_ONLY:-0}" == 1 ]] || found+=$'1\n2\n3\n4\n'
        ;;
    esac
  done
  printf '%s' "$found" | sort -un | paste -sd' ' -
}
