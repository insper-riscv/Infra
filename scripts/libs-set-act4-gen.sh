#!/bin/bash
# Regenera o conteúdo de scripts/libs-set-act4.txt: os diretórios de variante
# do GCC que os testes do ACT4 (e os perfis completos de integração) usam.
# Ferramenta de manutenção, que não roda no CI. Para cada `# MARCH:` dos
# testes .S de rv32i e rv32e que só tem extensões que o processador
# implementa, pergunta ao GCC o diretório de variante do par -march e -mabi
# (ilp32e na base E, ilp32 na I). O resultado é a lista sem repetição, no
# formato do arquivo.
#
#   scripts/libs-set-act4-gen.sh <act4-tests> [<march>...]
#
#   act4-tests  a pasta tests do riscv-arch-test (com rv32i e rv32e)
#   march       -march extra a incluir, como o do perfil completo
#
# Variável: LIBS_TOOL (prefixo das ferramentas, padrão
# /opt/riscv-foundation/riscv32-elf/bin/riscv32-unknown-elf).
set -euo pipefail

tool="${LIBS_TOOL:-/opt/riscv-foundation/riscv32-elf/bin/riscv32-unknown-elf}"
# Extensões que o processador implementa; um MARCH com outra fica de fora.
EXT='zicsr|zifencei|zicclsm|zicntr|zihpm|zmmul|zba|zbb|zbs|zbc'
EXT+='|zbkb|zbkc|zbkx|zca|zcb|zcmop|zcmp|zimop|zicond'
readonly EXT
readonly MARCH_RE="^rv32[ie]m?c?(_($EXT))*$"

# Imprime os -march dos cabeçalhos `# MARCH:` das pastas rv32i e rv32e que
# o processador implementa. Argumento: a pasta tests.
act4_marches() {
  grep -rh --include='*.S' '^# MARCH:' "$1/rv32i" "$1/rv32e" \
    | sed -E 's/^# MARCH: *//; s/\$\{XLEN\}/32/' | sort -u \
    | grep -E "$MARCH_RE" || true
}

# Imprime o diretório de variante que o GCC escolhe para o -march $1.
variant_dir() {
  local abi=ilp32
  [[ "$1" == rv32e* ]] && abi=ilp32e
  "$tool-gcc" "-march=$1" "-mabi=$abi" -print-multi-directory
}

main() {
  local tests="${1:-}" march
  { (($# >= 1)) && [[ -d "$tests/rv32i" ]]; } || {
    echo "usage: $0 <act4-tests> [<march>...]" >&2
    exit 2
  }
  shift
  {
    act4_marches "$tests"
    printf '%s\n' "$@"
  } | sort -u | while read -r march; do
    [[ -z "$march" ]] || variant_dir "$march" || echo "skipped $march" >&2
  done | sort -u
}

main "$@"
