#!/bin/bash
# O que o modelo de threads posix de scripts/libs-build.sh pede além do build:
# a conferência do --threads e a macro do yield no c++config.h. Biblioteca: é
# lida com `source` por scripts/libs-build-cxx.sh e não roda sozinha.

# Define _GLIBCXX_USE_SCHED_YIELD no c++config.h $1. O --enable-libstdcxx-time
# do GCC, no modo auto, não tem caso para o alvo elf, e sem a macro o
# std::this_thread::yield() compila para um retorno vazio.
define_sched_yield() {
  local name=_GLIBCXX_USE_SCHED_YIELD
  sed -i "s|^/\\* #undef $name \\*/\$|#define $name 1|" "$1"
  grep -qx "#define $name 1" "$1" || {
    echo "libs-build: could not define $name in c++config.h" >&2
    exit 1
  }
}

# Confere o modelo de threads (LIBS_THREADS, do --threads) e o pthread.h que o
# posix pede.
check_threads() {
  export LIBS_THREADS="${LIBS_THREADS:-single}"
  [[ "$LIBS_THREADS" =~ ^(single|posix)$ ]] \
    || die "--threads must be single or posix"
  [[ "$LIBS_THREADS" = single ]] && return 0
  [[ -s "${LIBS_PTHREAD_INCLUDE:-}/pthread.h" ]] \
    || die "--threads posix needs LIBS_PTHREAD_INCLUDE with a pthread.h"
  LIBS_PTHREAD_INCLUDE="$(realpath "$LIBS_PTHREAD_INCLUDE")"
  export LIBS_PTHREAD_INCLUDE
  # O pthread.h do porte não tem rwlock: o configure não o procura, e o
  # std::shared_mutex usa a implementação da libstdc++ (mutex e condição).
  export ac_cv_type_pthread_rwlock_t=no
}
