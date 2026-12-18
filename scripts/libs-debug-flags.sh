#!/usr/bin/env bash
# Os flags de depuração da libstdc++: -g, com caminhos estáveis no DWARF, os
# mesmos na construção pré-compilada e na de scripts/libs-build.sh. O fonte vira
# /gcc-src/gcc (o GDB da ci-elf o leva ao fonte instalado), a pasta de
# construção, que é aleatória, vira /gcc-src/build, e os cabeçalhos da árvore de
# construção viram os instalados no sysroot, que o GDB acha sem ajuda. Veja
# docs/pt-br/docker/libs-build.md. Biblioteca: é lida com `source` por
# scripts/cxx-libs-batch.sh e não roda sozinha. Usa as globais src, prefix,
# tuple e tool.
declare -g src prefix tuple tool

# Imprime os flags para a pasta de construção $1. As linhas das variantes vêm de
# CXX_SYNTH_LINE ou do arquivo CXX_BATCH_LINES. O GCC usa o último
# -ffile-prefix-map que casa, então os mais específicos vêm depois.
cxx_debug_flags() {
  local build="$1" lines="${CXX_SYNTH_LINE:-}" dir ver flags headers
  [[ -n "$lines" ]] || lines="$(<"$CXX_BATCH_LINES")"
  ver="$("$tool-gcc" -dumpfullversion)"
  headers="$prefix/$tuple/include/c++/$ver"
  flags="-g -ffile-prefix-map=$src=/gcc-src/gcc"
  flags+=" -ffile-prefix-map=$build=/gcc-src/build"
  flags+=" -ffile-prefix-map=$build/$tuple/libstdc++-v3/include=$headers"
  while IFS=';' read -r dir _; do
    [[ "$dir" == . ]] && continue
    flags+=" -ffile-prefix-map=$build/$tuple/$dir/libstdc++-v3/include=$headers"
  done <<<"$lines"
  echo "$flags"
}
