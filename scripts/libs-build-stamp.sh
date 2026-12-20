#!/bin/bash
# A saída de scripts/libs-build.sh: copia os arquivos da picolibc e da
# libstdc++ para --out e escreve o stamp.json, com a chave de cache do Tools
# (march, mabi, width, picolibc_commit, gcc_commit) e o sha256 de cada .a.
# Biblioteca: é lida com `source` por aquele script e não roda sozinha. Usa as
# globais work, prefix, tuple, tool, out, march, mabi, width, cmodel cxx_lib e
# cxx_inc.
declare -g work prefix tuple tool out march mabi width cmodel cxx_lib cxx_inc

# Copia para $out os arquivos que o Tools usa (todas as .a, os crt0 e os .ld
# da picolibc, para --oslib=semihost também), e para $out/include os
# cabeçalhos de C++ da variante (bits/c++config.h e os demais), que o g++ só
# tem no sysroot para as variantes pré-compiladas.
copy_outputs() {
  local pico="$work/pico/inst/$tuple/lib" f
  for f in "$pico"/*.a "$pico"/*.o "$pico"/*.ld; do
    if [[ -e "$f" ]]; then cp -f "$f" "$out/"; fi
  done
  for f in "$work"/gccb/*; do
    if [[ -e "$f" ]]; then cp -f "$f" "$out/"; fi
  done
  mkdir -p "$out/include"
  cp -a "$cxx_inc/bits" "$out/include/"
  if [[ -d "$cxx_inc/ext" ]]; then cp -a "$cxx_inc/ext" "$out/include/"; fi
  for f in libstdc++.a libsupc++.a libstdc++exp.a; do
    [[ -e "$cxx_lib/$f" ]] && cp -f "$cxx_lib/$f" "$out/"
  done
  [[ -s "$out/libc.a" && -s "$out/picolibc.ld" ]] || {
    echo "libs-build: the picolibc build left no libc.a or picolibc.ld" >&2
    exit 1
  }
}

# Imprime o objeto {"nome.a": "sha256"} das .a de $out.
sha256_object() {
  local f
  for f in "$out"/*.a; do
    printf '%s\t%s\n' "${f##*/}" "$(sha256sum "$f" | cut -d' ' -f1)"
  done | jq -Rn '[inputs | split("\t") | {(.[0]): .[1]}] | add // {}'
}

# Escreve $out/stamp.json, com o jq para escapar os valores. Os commits vêm
# dos .tag do prefixo.
write_stamp() {
  local pico_commit gcc_commit version hashes
  copy_outputs
  pico_commit="$(head -n 1 "$prefix/.picolibc.tag")"
  gcc_commit="$(head -n 1 "$prefix/.tag")"
  version="$("$tool-gcc" -dumpfullversion)"
  hashes="$(sha256_object)"
  jq -n --arg pico "$pico_commit" --arg gcc "$gcc_commit" \
    --arg version "$version" --arg march "$march" --arg mabi "$mabi" \
    --argjson width "$width" --arg threads "${LIBS_THREADS:-single}" \
    --arg flags "-Os -g -mcmodel=$cmodel -msave-restore -fno-common" \
    --arg prefix "$prefix" --argjson sha "$hashes" \
    '{picolibc_commit: $pico, gcc_commit: $gcc, gcc_version: $version,
      march: $march, mabi: $mabi, width: $width, threads: $threads,
      flags: $flags, sources: {
        "../../src": "\($prefix)/libs-src/picolibc",
        "/gcc-src/gcc": "\($prefix)/libs-src/gcc",
        "/src/gcc": "\($prefix)/libs-src/gcc"},
      sha256: $sha}' >"$out/stamp.json"
}

# Imprime o sha256 do conteúdo do libs-build $1 e dos scripts que ele lê, ao
# lado deste, para quem guarda a saída saber que o gerador mudou. Um script
# novo entra na lista.
print_digest() {
  local dir f
  dir="$(dirname "${BASH_SOURCE[0]}")"
  for f in "$1" \
    "$dir"/{cxx-libs-wrappers,cxx-libs-batch,libs-debug-flags}.sh \
    "$dir"/libs-build-{picolibc,cxx,threads,libgcc,stamp}.sh; do
    cat "$f"
  done | sha256sum | cut -d' ' -f1
}
