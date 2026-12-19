#!/usr/bin/env bash
# A construção de um lote de variantes de scripts/cxx-libs.sh. O GCC da
# base-gcc é instalado sem o fonte nem a árvore de construção, então as
# bibliotecas do alvo são configuradas a partir do fonte gcc do mesmo commit do
# riscv-gnu-toolchain, com o compilador instalado no lugar do que seria
# construído. Cada lote é configurado, construído, instalado e tem a árvore de
# construção apagada, então o disco guarda um lote por vez para cada lote que
# roda ao mesmo tempo (cerca de 0,65 GB para cada variante). Os lotes são
# independentes (cada um tem a própria árvore de construção e de instalação, e
# instala arquivos que nenhum outro instala), então <jobs> deles rodam ao mesmo
# tempo, cada um com make -j<núcleos / jobs>: o make de um lote constrói as
# variantes uma depois da outra e deixa ociosa a maior parte de uma máquina
# grande. Biblioteca: é lida com `source` por aquele script e não roda
# sozinha. Usa as globais work,
# src, prefix, tuple, dest, width, cmodel e threads.
declare -g work src prefix tuple dest width cmodel threads
# shellcheck source=scripts/libs-debug-flags.sh
source "$(dirname "${BASH_SOURCE[0]}")/libs-debug-flags.sh"

# Configura, constrói e instala as bibliotecas de um lote, registrando a
# saída em $dir/log. Argumento: o diretório do lote (com build/).
configure_and_make() {
  local dir="$1" wrap="$work/wrap"
  local cc="$wrap/wrap-gcc" cxx="$wrap/wrap-g++"
  local ar="$wrap/wrap-ar" ranlib="$wrap/wrap-ranlib" dbg
  dbg="$(cxx_debug_flags "$dir/build")"
  local model=--disable-threads
  [[ "${LIBS_THREADS:-single}" = single ]] || model=--enable-threads=posix
  {
    "$src/configure" --target="$tuple" --prefix="$prefix" \
      --disable-shared "$model" --with-system-zlib --enable-tls \
      --with-newlib --with-picolibc --with-sysroot="$prefix/$tuple" \
      --disable-libmudflap --disable-libssp --disable-libquadmath \
      --disable-libgomp --disable-nls --disable-tm-clone-registry \
      --with-arch=rv32i --with-abi=ilp32 --with-isa-spec=20191213 \
      --enable-languages=c,c++ --with-build-time-tools="$work/btt" \
      CC_FOR_TARGET="$cc" CXX_FOR_TARGET="$cxx" AR_FOR_TARGET="$ar" \
      RANLIB_FOR_TARGET="$ranlib" \
      CFLAGS_FOR_TARGET="-Os -mcmodel=$cmodel $dbg" \
      CXXFLAGS_FOR_TARGET="-Os -mcmodel=$cmodel $dbg" \
      &&
      # Os alvos do compilador são marcados como atualizados (-o), então o make
      # não constrói o GCC, e os compiladores vão na linha de comando porque os
      # valores do configure não chegam às regras. Com CXX_MAKE_GOAL definida
      # (configure-target-libstdc++-v3, em scripts/libs-build.sh --check) o make
      # só vai até esse alvo e nada é instalado.
      make -j"$threads" -o all-gcc -o maybe-all-gcc -o all-target-libgcc \
        -o maybe-all-target-libgcc \
        CC_FOR_TARGET="$cc" GCC_FOR_TARGET="$cc" CXX_FOR_TARGET="$cxx" \
        RAW_CXX_FOR_TARGET="$cxx" AR_FOR_TARGET="$ar" \
        RANLIB_FOR_TARGET="$ranlib" \
        "${CXX_MAKE_GOAL:-all-target-libstdc++-v3}" \
      &&
      # install-target-libstdc++-v3 depende de install-target-libgcc, que não
      # é construído aqui.
      { [[ -n "${CXX_MAKE_GOAL:-}" ]] \
        || make -C "$tuple/libstdc++-v3" DESTDIR="$dir/inst" install; }
  } >"$dir/log" 2>&1
}

# A instalação trata a primeira variante de um lote como a padrão: ela também
# põe as bibliotecas dela na raiz de lib e o c++config.h dela no diretório
# bits padrão. Só a variante da raiz (rv32i/ilp32, a primeira do primeiro lote
# da largura 32) mantém esses; as outras mantêm só os próprios diretórios, então
# nenhum lote sobrescreve o que outro instalou. Argumentos: o diretório do
# lote e o arquivo com as linhas dele.
drop_default_variant() {
  local dir="$1" lines="$2"
  if [ "$width" = 64 ] || ! grep -q '^\.;' "$lines"; then
    find "$dir/inst$prefix/$tuple/lib" -maxdepth 1 -type f \
      \( -name 'libstdc++*' -o -name 'libsupc++*' \) -delete
    find "$dir/inst$prefix/$tuple"/include/c++/*/"$tuple" \
      -mindepth 1 -maxdepth 1 ! -name 'rv*' -exec rm -rf {} +
  fi
}

# Constrói e instala um lote (o arquivo com as linhas dele) numa árvore de
# construção própria, depois o copia para destdir. Roda num subshell, então o
# diretório e a variável que ele define ficam nesse lote.
build_batch() (
  local lines="$1" id n start dir
  id="$(basename "$lines")"
  n="$(wc -l <"$lines")"
  start="$(date +%s)"
  dir="$work/run.$id"
  mkdir "$dir" "$dir/build"
  export CXX_BATCH_LINES="$lines"
  cd "$dir/build" || exit 1
  configure_and_make "$dir" || {
    tail -n 120 "$dir/log"
    echo "batch $id failed" >&2
    exit 1
  }
  drop_default_variant "$dir" "$lines"
  # Um lote por vez escreve em destdir: os lotes compartilham diretórios pai e
  # os cabeçalhos que todo lote instala com o mesmo conteúdo.
  flock "$work/merge.lock" cp -a "$dir/inst/." "$dest/"
  rm -rf "$dir"
  echo "batch $id: $n variants in $(($(date +%s) - start)) s"
)
