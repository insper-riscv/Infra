#!/usr/bin/env bash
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

# Imprime uma entrada "nome": "sha256" para cada .a de $out, separadas por
# vírgula.
sha256_entries() {
  local f sep=""
  for f in "$out"/*.a; do
    printf '%s    "%s": "%s"' "$sep" "${f##*/}" "$(sha256sum "$f" | cut -d' ' -f1)"
    sep=$',\n'
  done
  echo
}

# Escreve $out/stamp.json. Os commits vêm dos .tag do prefixo.
write_stamp() {
  local pico_commit gcc_commit
  copy_outputs
  pico_commit="$(head -n 1 "$prefix/.picolibc.tag")"
  gcc_commit="$(head -n 1 "$prefix/.tag")"
  cat >"$out/stamp.json" <<STAMP
{
  "picolibc_commit": "$pico_commit",
  "gcc_commit": "$gcc_commit",
  "gcc_version": "$("$tool-gcc" -dumpfullversion)",
  "march": "$march",
  "mabi": "$mabi",
  "width": $width,
  "threads": "${LIBS_THREADS:-single}",
  "flags": "-Os -g -mcmodel=$cmodel -msave-restore -fno-common",
  "sources": {
    "../../src": "$prefix/libs-src/picolibc",
    "/gcc-src/gcc": "$prefix/libs-src/gcc",
    "/src/gcc": "$prefix/libs-src/gcc"
  },
  "sha256": {
$(sha256_entries)  }
}
STAMP
}
