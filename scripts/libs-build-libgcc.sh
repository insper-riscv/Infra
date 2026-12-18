#!/usr/bin/env bash
# O estágio da libgcc de scripts/libs-build.sh, e a configuração do GCC que ele
# e scripts/gcc-support.sh compartilham. A libgcc é construída a partir do
# fonte reduzido do GCC e do "suporte" que scripts/gcc-support.sh gerou na
# imagem (os cabeçalhos e o libgcc.mvars que o make do GCC cria), sem construir
# o compilador. Biblioteca: é lida com `source` e não roda sozinha. Usa as
# globais work, src, prefix, tuple, libs_src, march, mabi e threads.
declare -g work src prefix tuple tool libs_src march mabi threads

# Roda o configure do fonte do GCC em $1 com as opções da base-gcc, mais os
# argumentos seguintes, no diretório atual.
gcc_configure() {
  local source="$1"
  shift
  "$source/configure" --target="$tuple" --prefix="$prefix" --disable-shared \
    --disable-threads --with-system-zlib --enable-tls --with-newlib \
    --with-picolibc --with-sysroot="$prefix/$tuple" --disable-libmudflap \
    --disable-libssp --disable-libquadmath --disable-libgomp --disable-nls \
    --disable-tm-clone-registry --with-arch=rv32i --with-abi=ilp32 \
    --with-isa-spec=20191213 --enable-languages=c,c++ \
    --with-multilib-generator=rv32i-ilp32-- \
    '--with-specs=%{mabi=lp64*:%{!mcmodel=*:-mcmodel=medany}}' \
    --with-build-time-tools="$work/btt" "$@"
}

# Constrói a libgcc e os crt do GCC da variante em $work/gccb, e a põe na
# frente da do GCC instalado (LIBS_GCC_B) para a picolibc e a libstdc++. Sem o
# suporte na imagem, fica a libgcc do GCC instalado. Em falha mostra o fim do
# log e termina com status 1.
build_libgcc() {
  local build="$work/libgcc/build" log="$work/libgcc.log" flags
  mkdir -p "$work/gccb"
  [[ -d "$libs_src/gcc-support" ]] || return 0
  mkdir -p "$build"
  [[ -d "$work/wrap" ]] || write_wrappers
  export CXX_SYNTH_LINE="ondemand/$mabi;@march=$march@mabi=$mabi"
  # Os caminhos do DWARF saem iguais aos da libgcc da imagem.
  flags="-Os -ffile-prefix-map=$src=/src/gcc"
  flags="$flags -ffile-prefix-map=$build=/build/gcc"
  cd "$build" || exit 1
  if ! {
    gcc_configure "$src" CFLAGS_FOR_TARGET="$flags" \
      && mkdir -p gcc && cp -a "$libs_src/gcc-support/." gcc/ \
      && make -j"$threads" -o all-gcc -o maybe-all-gcc -o configure-gcc \
        -o maybe-configure-gcc CC_FOR_TARGET="$work/wrap/wrap-gcc" \
        GCC_FOR_TARGET="$work/wrap/wrap-gcc" \
        AR_FOR_TARGET="$work/wrap/wrap-ar" \
        RANLIB_FOR_TARGET="$work/wrap/wrap-ranlib" NM_FOR_TARGET="$tool-nm" \
        COMPILER_NM_FOR_TARGET="$tool-nm" \
        all-target-libgcc
  } >"$log" 2>&1; then
    tail -n 40 "$log" >&2
    echo "libs-build: the libgcc build failed for $march/$mabi" >&2
    exit 1
  fi
  find "$build" -path "*/ondemand/$mabi/libgcc/*" -maxdepth 5 \
    \( -name libgcc.a -o -name libgcov.a -o -name 'crt*.o' \) \
    -exec cp {} "$work/gccb/" \;
  [[ -s "$work/gccb/libgcc.a" ]] || {
    echo "libs-build: no libgcc.a for $march/$mabi after the build" >&2
    exit 1
  }
  export LIBS_GCC_B="$work/gccb"
}
