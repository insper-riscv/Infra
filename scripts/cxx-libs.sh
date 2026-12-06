#!/usr/bin/env bash
# Constrói a libsupc++ e a libstdc++ do GCC RISC-V para as variantes de biblioteca de uma largura, contra a
# picolibc já instalada no prefixo desse GCC, e as instala sob DESTDIR. É o estágio C++ de
# docker/base/picolibc/Dockerfile.
#
# O GCC da base-gcc é instalado sem o fonte nem a árvore de construção, então as bibliotecas do alvo são
# configuradas a partir do fonte gcc do mesmo commit do riscv-gnu-toolchain, com o compilador instalado
# no lugar do que seria construído. As variantes são construídas em lotes: cada lote é configurado,
# construído, instalado e tem a árvore de construção apagada, então o disco guarda um lote por vez
# para cada lote que roda ao mesmo tempo. Os lotes são independentes entre si (cada um tem a própria árvore
# de construção e de instalação, e instala arquivos que nenhum outro lote instala), então <jobs> deles rodam
# ao mesmo tempo, cada um com make -j<núcleos / jobs>: o make de um lote constrói as variantes uma
# depois da outra e deixa ociosa a maior parte de uma máquina grande.
# A libatomic não é construída, porque o GCC não a suporta para um alvo ELF bare-metal.
#
#   scripts/cxx-libs.sh <width> <gcc-source> <prefix> <destdir> <batch-size> [<jobs>]
#
#   width        32 ou 64: quais variantes do compilador construir (para 32, a raiz do diretório de
#                bibliotecas e toda variante rv32; para 64, toda variante rv64)
#   gcc-source   o diretório gcc do riscv-gnu-toolchain
#   prefix       onde o GCC e a picolibc estão instalados (/opt/riscv-foundation/riscv32-elf)
#   destdir      a raiz sob a qual as bibliotecas e os cabeçalhos são instalados
#   batch-size   quantas variantes são construídas antes de a árvore de construção ser apagada
#   jobs         quantos lotes são construídos ao mesmo tempo (padrão 1), ou auto para um lote
#                a cada 7 núcleos da máquina (no mínimo 1); o disco guarda cerca de 0,65 GB para
#                cada variante de cada lote em execução
set -euo pipefail

[ "$#" -eq 5 ] || [ "$#" -eq 6 ] || { echo "usage: $0 <width> <gcc-source> <prefix> <destdir> <batch-size> [<jobs>]" >&2; exit 2; }
width="$1"; src="$2"; prefix="$3"; dest="$4"; batch="$5"; jobs="${6:-1}"
if [ "$jobs" = auto ]; then
  jobs=$(( $(nproc) / 7 ))
  [ "$jobs" -ge 1 ] || jobs=1
fi
case "$jobs" in ''|*[!0-9]*|0) echo "jobs must be a positive integer or auto" >&2; exit 2 ;; esac
threads=$(( $(nproc) / jobs ))
[ "$threads" -ge 1 ] || threads=1
tuple=riscv32-unknown-elf
tool="$prefix/bin/$tuple"

case "$width" in
  32) pick='^(\.|rv32)' ; cmodel=medlow ;;
  64) pick='^rv64' ; cmodel=medany ;;
  *) echo "width must be 32 or 64" >&2; exit 2 ;;
esac

work="$(mktemp -d /tmp/cxx-libs.XXXXXX)"
trap 'rm -rf "$work"' EXIT

# O configure e o build perguntam ao compilador quais são as variantes (-print-multi-lib). Estes wrappers
# respondem só com as linhas do lote em construção, que é como um lote é escolhido.
mkdir "$work/wrap"
for lang in gcc g++; do
  cat > "$work/wrap/wrap-$lang" <<WRAP
#!/bin/bash
for arg in "\$@"; do
  case "\$arg" in
    -print-multi-lib|--print-multi-lib) $tool-$lang "\$@" | grep -Fx -f "\$CXX_BATCH_LINES"; exit ;;
  esac
done
exec $tool-$lang "\$@"
WRAP
  chmod +x "$work/wrap/wrap-$lang"
done

# Os arquivos .a são tornados determinísticos: ar e ranlib rodam no modo D (sem data, dono nem modo de
# arquivo no .a), então os mesmos objetos dão o mesmo libstdc++.a, libstdc++exp.a e libsupc++.a em
# qualquer máquina e em qualquer dia. O libtool chama $AR com flags próprias (cru), então o wrapper
# acrescenta D às letras de operação em vez de depender de AR_FLAGS.
cat > "$work/wrap/wrap-ar" <<WRAP
#!/bin/bash
# o libtool chama: ar --plugin <plugin lto> cru <arquivo> <objetos>; o D vai nas letras de operação.
args=()
done=0
for arg in "\$@"; do
  if [ "\$done" = 0 ] && [[ "\$arg" =~ ^-?[a-zA-Z]+\$ ]] && [[ "\$arg" != -[Vh] ]]; then
    arg="\${arg}D"; done=1
  fi
  args+=("\$arg")
done
exec $tool-ar "\${args[@]}"
WRAP
cat > "$work/wrap/wrap-ranlib" <<WRAP
#!/bin/bash
exec $tool-ranlib -D "\$@"
WRAP
chmod +x "$work/wrap/wrap-ar" "$work/wrap/wrap-ranlib"

# O configure das bibliotecas do alvo pega ar e ranlib do diretório de ferramentas de build e
# os grava no libtool, então a variável AR_FOR_TARGET sozinha não chega aos arquivos .a. Uma cópia
# desse diretório (links) com os dois wrappers no lugar de ar e ranlib é o que o configure recebe.
mkdir "$work/btt"
for f in "$prefix/$tuple/bin"/*; do ln -s "$f" "$work/btt/$(basename "$f")"; done
ln -sf "$work/wrap/wrap-ar" "$work/btt/ar"
ln -sf "$work/wrap/wrap-ranlib" "$work/btt/ranlib"

"$tool-gcc" -print-multi-lib | grep -E "$pick" > "$work/all.txt"
total="$(wc -l < "$work/all.txt")"
split -l "$batch" -d "$work/all.txt" "$work/batch."
echo "libstdc++ for $total variants of width $width, in batches of $batch"

cc="$work/wrap/wrap-gcc"
cxx="$work/wrap/wrap-g++"
ar="$work/wrap/wrap-ar"
ranlib="$work/wrap/wrap-ranlib"
# Constrói e instala um lote (o arquivo com as linhas dele) numa árvore de construção própria, depois o copia para
# destdir. Roda num subshell, então o diretório e a variável que ele define ficam nesse lote.
build_batch() (
  lines="$1"
  id="$(basename "$lines")"
  n="$(wc -l < "$lines")"
  start="$(date +%s)"
  dir="$work/run.$id"
  mkdir "$dir" "$dir/build"
  export CXX_BATCH_LINES="$lines"
  cd "$dir/build"
  {
    "$src/configure" --target="$tuple" --prefix="$prefix" \
      --disable-shared --disable-threads --with-system-zlib --enable-tls --with-newlib --with-picolibc \
      --with-sysroot="$prefix/$tuple" \
      --disable-libmudflap --disable-libssp --disable-libquadmath --disable-libgomp --disable-nls \
      --disable-tm-clone-registry \
      --with-arch=rv32i --with-abi=ilp32 --with-isa-spec=20191213 --enable-languages=c,c++ \
      --with-build-time-tools="$work/btt" \
      CC_FOR_TARGET="$cc" CXX_FOR_TARGET="$cxx" AR_FOR_TARGET="$ar" RANLIB_FOR_TARGET="$ranlib" \
      CFLAGS_FOR_TARGET="-Os -mcmodel=$cmodel" CXXFLAGS_FOR_TARGET="-Os -mcmodel=$cmodel"
    # Os alvos do compilador são marcados como atualizados (-o), então o make não constrói o GCC, e os
    # compiladores vão na linha de comando porque os valores do configure não chegam às regras.
    make -j"$threads" -o all-gcc -o maybe-all-gcc -o all-target-libgcc -o maybe-all-target-libgcc \
      CC_FOR_TARGET="$cc" GCC_FOR_TARGET="$cc" CXX_FOR_TARGET="$cxx" RAW_CXX_FOR_TARGET="$cxx" \
      AR_FOR_TARGET="$ar" RANLIB_FOR_TARGET="$ranlib" \
      all-target-libstdc++-v3
    # install-target-libstdc++-v3 depende de install-target-libgcc, que não é construído aqui.
    make -C "$tuple/libstdc++-v3" DESTDIR="$dir/inst" install
  } > "$dir/log" 2>&1 || { tail -n 120 "$dir/log"; echo "batch $id failed" >&2; exit 1; }
  # A instalação trata a primeira variante de um lote como a padrão: ela também põe as bibliotecas dela na
  # raiz de lib e o c++config.h dela no diretório bits padrão. Só a variante da raiz
  # (rv32i/ilp32, a primeira do primeiro lote da largura 32) mantém esses; as outras mantêm só os
  # próprios diretórios, então nenhum lote sobrescreve o que outro instalou.
  if [ "$width" = 64 ] || ! grep -q '^\.;' "$lines"; then
    find "$dir/inst$prefix/$tuple/lib" -maxdepth 1 -type f \( -name 'libstdc++*' -o -name 'libsupc++*' \) -delete
    find "$dir"/inst"$prefix/$tuple"/include/c++/*/"$tuple" -mindepth 1 -maxdepth 1 ! -name 'rv*' -exec rm -rf {} +
  fi
  # Um lote por vez escreve em destdir: os lotes compartilham diretórios pai e os cabeçalhos
  # que todo lote instala com o mesmo conteúdo.
  flock "$work/merge.lock" cp -a "$dir/inst/." "$dest/"
  rm -rf "$dir"
  echo "batch $id: $n variants in $(( $(date +%s) - start )) s"
)

# No máximo <jobs> lotes rodam ao mesmo tempo, cada um num grupo de processos próprio (set -m), para que parar um
# pare também o make e os compiladores sob ele. O primeiro lote que falha para os outros e o script.
set -m
failed=0
pids=()
for lines in "$work"/batch.*; do
  while [ "$(jobs -rp | wc -l)" -ge "$jobs" ]; do
    wait -n || failed=1
    [ "$failed" = 0 ] || break 2
  done
  build_batch "$lines" &
  pids+=("$!")
done
while [ "$failed" = 0 ] && [ -n "$(jobs -rp)" ]; do
  wait -n || failed=1
done
if [ "$failed" != 0 ]; then
  for pid in "${pids[@]}"; do kill -- "-$pid" 2>/dev/null || true; done
  wait || true
  exit 1
fi
