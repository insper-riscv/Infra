#!/usr/bin/env bash
# O estágio da libstdc++ de scripts/libs-build.sh: constrói a libsupc++ e a
# libstdc++ de uma variante com os wrappers e o configure de
# scripts/cxx-libs-batch.sh. O GCC não lista a variante, então o wrapper do
# compilador responde ao -print-multi-lib com uma linha sintética (a variável
# CXX_SYNTH_LINE) no lugar de filtrar a lista real. O GCC instala o resultado
# no diretório "mais próximo" da variante, que a função acha de novo para
# copiar. Biblioteca: é lida com `source` por aquele script e não roda
# sozinha. Usa as globais work, src, prefix, tuple, tool, march, mabi, cmodel e
# threads.
#
# O caminho do fonte aparece em strings da libstdc++ (o debug.cc, por
# exemplo), e a construção pré-compilada roda com o fonte em /gcc-src/gcc. O
# -ffile-prefix-map troca o caminho do fonte reduzido por esse, e a saída sai
# idêntica à da imagem.
declare -g work src prefix tuple tool march mabi cxx_lib cxx_inc
readonly PREBUILT_GCC_SRC=/gcc-src/gcc

# Prepara os wrappers e a linha sintética, e cria o diretório de construção
# $work/cxx/build. Em falha termina com status 1.
prepare_cxx() {
  mkdir -p "$work/cxx/build"
  write_wrappers
  export CXX_SYNTH_LINE="ondemand/$mabi;@march=$march@mabi=$mabi"
  export CXX_EXTRA_FLAGS="-ffile-prefix-map=$src=$PREBUILT_GCC_SRC"
}

# Se o log tem a marca de um arquivo que falta no fonte reduzido, diz isso.
# Argumento: o arquivo de log.
explain_cxx_failure() {
  tail -n 40 "$1" >&2
  if grep -qE "No such file or directory|cannot find input file" "$1"; then
    echo "libs-build: the reduced GCC tree lacks a file the GCC now asks" \
      "for: update scripts/gcc-min-tree.sh" >&2
  fi
  echo "libs-build: the libstdc++ build failed for $march/$mabi" >&2
  exit 1
}

# Só configura a libstdc++ (CXX_MAKE_GOAL), para provar que a árvore reduzida
# serve ao GCC instalado.
check_cxx_source() {
  prepare_cxx
  cd "$work/cxx/build" || exit 1
  CXX_MAKE_GOAL=configure-target-libstdc++-v3 configure_and_make "$work/cxx" \
    || explain_cxx_failure "$work/cxx/log"
  echo "libs-build: the reduced GCC tree configures the libstdc++"
}

# Constrói a libstdc++ da variante e define cxx_lib, o diretório com os .a, e
# cxx_inc, o dos cabeçalhos da variante (bits/c++config.h e os demais).
# A variante dos .a é a que o GCC escolheria para o par
# -march/-mabi, pois é nela que ele procura a biblioteca.
build_cxx() {
  local multidir
  prepare_cxx
  cd "$work/cxx/build" || exit 1
  configure_and_make "$work/cxx" || explain_cxx_failure "$work/cxx/log"
  multidir="$("$tool-gcc" "-march=$march" "-mabi=$mabi" -print-multi-directory)"
  cxx_lib="$work/cxx/inst$prefix/$tuple/lib/$multidir"
  [[ -s "$cxx_lib/libstdc++.a" && -s "$cxx_lib/libsupc++.a" ]] || {
    echo "libs-build: no libstdc++ in $multidir after the build" >&2
    exit 1
  }
  cxx_inc="$(find_headers)"
  [[ -s "$cxx_inc/bits/c++config.h" ]] || {
    echo "libs-build: no c++config.h for the variant after the build" >&2
    exit 1
  }
}

# Imprime o diretório que tem o bits/c++config.h da variante construída: o da
# linha sintética (ondemand/<mabi>) e, se o GCC não criou esse, o da raiz, que
# é o da variante quando o par -march e -mabi é o padrão do compilador.
find_headers() {
  local root="$work/cxx/inst$prefix/$tuple/include/c++" config
  config="$(find "$root" -path '*/ondemand/*/bits/c++config.h' | head -n 1)"
  [[ -n "$config" ]] \
    || config="$(find "$root" -path "*/$tuple/bits/c++config.h" | head -n 1)"
  [[ -z "$config" ]] || dirname "$(dirname "$config")"
}
