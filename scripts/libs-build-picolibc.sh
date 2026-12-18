#!/usr/bin/env bash
# O estágio da picolibc de scripts/libs-build.sh: compila a libc e a libm de
# uma variante com o meson, sem multilib, e deixa em $work/pico/inst os
# arquivos que a saída leva. Biblioteca: é lida com `source` por aquele script
# e não roda sozinha. Usa as globais work, tool, tuple, libs_src, march, mabi,
# width e threads.
#
# A informação de depuração da picolibc guarda o diretório de construção e o
# caminho do fonte relativo a ele, então a saída só é idêntica à da imagem se
# os dois forem os mesmos: a construção pré-compilada roda em /build/out com o
# fonte em /src (../../src). Aqui o fonte é uma cópia em $work/src (o meson
# resolve links) e a pasta de construção é $work/build/out, o que dá o mesmo
# caminho relativo, e o
# -fdebug-prefix-map troca o diretório de construção por /build/out. O
# -Dspecsdir leva os .specs para $work: por padrão o meson os instala ao lado
# do GCC, dentro do prefixo da imagem, com o caminho temporário.
declare -g work tool tuple libs_src march mabi width threads

# Escreve o arquivo cross do meson em $work/cross.txt. Os c_args são os da
# regra de picolibc do riscv-gnu-toolchain e os que docker/base/picolibc
# passa na construção pré-compilada (modelo medlow em toda largura), seguidos
# do -march e do -mabi da variante e, em RV64, do -mcmodel=medany que a
# picolibc acrescenta às variantes rv64. Sem multilib a picolibc não passa o
# -march e o -mabi à ligação dos crt0 (ld -r), e o ld escolheria a emulação
# de 32 bits para uma variante rv64, então eles vão também em c_link_args.
write_cross_file() {
  local bflag=""
  [[ -z "${LIBS_GCC_B:-}" ]] || bflag=", '-B$LIBS_GCC_B/'"
  local args="'-msave-restore', '-fno-common', '-mcmodel=medlow'"
  args="$args, '-march=$march', '-mabi=$mabi'"
  [[ "$width" = 64 ]] && args="$args, '-mcmodel=medany'"
  args="$args, '-fdebug-prefix-map=$work/build/out=/build/out'"
  cat >"$work/cross.txt" <<CROSS
[binaries]
c = ['$tool-gcc', '-nostdlib'$bflag]
cpp = ['$tool-g++', '-nostdlib'$bflag]
ar = '$tool-ar'
as = '$tool-as'
nm = '$tool-nm'
strip = '$tool-strip'
[host_machine]
system = 'unknown'
cpu_family = 'riscv$width'
cpu = 'riscv$width'
endian = 'little'
[properties]
c_args = [$args]
cpp_args = [$args]
skip_sanity_check = true
[built-in options]
c_link_args = ['-march=$march', '-mabi=$mabi'$bflag]
CROSS
}

# Configura, compila e instala a picolibc em $work/pico/inst. Em falha, mostra
# o fim do log e termina com status 1.
build_picolibc() {
  local log="$work/pico.log"
  write_cross_file
  mkdir -p "$work/build/out" "$work/pico"
  cp -a "$libs_src/picolibc" "$work/src"
  if ! {
    meson setup "$work/build/out" "$work/src" \
      --cross-file "$work/cross.txt" --buildtype=minsize \
      --prefix="$work/pico/inst/$tuple" -Dincludedir=include -Dlibdir=lib \
      -Dtests=false -Dmultilib=false -Dsystem-libc=false \
      -Dspecsdir="$work/pico/specs" \
      && ninja -C "$work/build/out" -j "$threads" install
  } >"$log" 2>&1; then
    tail -n 40 "$log" >&2
    echo "libs-build: the picolibc build failed for $march/$mabi" >&2
    exit 1
  fi
}
