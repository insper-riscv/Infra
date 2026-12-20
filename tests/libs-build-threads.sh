#!/bin/bash
# Teste do libs-build --threads posix na imagem ci-elf: gera as bibliotecas de
# rv32imac e rv32im e liga um programa com std::thread, std::mutex,
# std::shared_mutex e std::shared_ptr. As funções do pthread ficam sem
# definição (são do porte do FreeRTOS), então o teste prova a compilação e a
# ligação, não a execução. Confere que o yield() chama o sched_yield.
#
#   tests/libs-build-threads.sh <pthread-include>
#
#   pthread-include  a pasta do pthread.h (port/pthread/include do repositório
#                    FreeRTOS)
#
# Variáveis: LIBS_BUILD (o comando, padrão libs-build, ou bash
# scripts/libs-build.sh) e LIBS_PREFIX (o prefixo do GCC).
set -euo pipefail

prefix="${LIBS_PREFIX:-/opt/riscv-foundation/riscv32-elf}"
read -ra libs_build <<<"${LIBS_BUILD:-libs-build}"
tool="$prefix/bin/riscv32-unknown-elf"
# Os símbolos que o programa pode deixar sem definição: o porte os dá.
PORT_SYMBOLS='^(pthread_|sched_|usleep|nanosleep|clock_gettime'
PORT_SYMBOLS+='|__atomic_)'
readonly PORT_SYMBOLS
work=""

# Imprime a mensagem no stderr e termina com status 1.
fail() {
  echo "FAIL: $1" >&2
  exit 1
}

# Escreve o programa de várias tarefas.
write_program() {
  printf '%s\n' '#include <memory>' '#include <mutex>' \
    '#include <shared_mutex>' '#include <thread>' \
    'extern "C" int getentropy(void *, unsigned long) { return -1; }' \
    'static std::mutex lock;' 'static std::shared_mutex shared;' \
    'int main() {' '  auto total = std::make_shared<int>(0);' \
    '  std::thread worker([total] {' \
    '    std::lock_guard<std::mutex> guard(lock);' '    ++*total;' '  });' \
    '  worker.join();' '  std::shared_lock<std::shared_mutex> reader(shared);' \
    '  return *total == 1 ? 0 : 1;' '}' >"$work/t.cc"
}

# Confere que, na march $1, o yield chama sched_yield ($2 gerada, $3 pthread).
check_yield() {
  local march="$1" out="$2" include="$3"
  printf '%s\n' '#include <thread>' \
    'extern "C" void yield_once() { std::this_thread::yield(); }' \
    >"$work/y.cc"
  "$tool-g++" "-march=$march" -mabi=ilp32 -Os -std=gnu++23 \
    --specs=picolibcpp.specs -D_GLIBCXX_GTHREAD_USE_WEAK=0 \
    -isystem "$out/include" -isystem "$include" -c "$work/y.cc" -o "$out/y.o"
  grep -qE 'R_RISCV_CALL.*sched_yield' <<<"$("$tool-objdump" -dr "$out/y.o")" \
    || fail "$march: std::this_thread::yield() does not call sched_yield"
}

# Gera e liga para march $1, com o pthread.h de $2.
check_variant() {
  local march="$1" include="$2" out="$work/$1" log="$work/$1.log" name bad
  LIBS_PTHREAD_INCLUDE="$include" "${libs_build[@]}" --march "$march" \
    --mabi ilp32 --width 32 --threads posix --out "$out"
  grep -q '"threads": "posix"' "$out/stamp.json" || fail "$march: stamp.json"
  grep -q '_GLIBCXX_HAS_GTHREADS 1' "$out/include/bits/c++config.h" \
    || fail "$march: the libstdc++ has no threads"
  check_yield "$march" "$out" "$include"
  "$tool-g++" "-march=$march" -mabi=ilp32 -g -std=gnu++23 \
    --specs=picolibcpp.specs --oslib=semihost -D_GLIBCXX_GTHREAD_USE_WEAK=0 \
    -isystem "$out/include" -isystem "$include" "-B$out/" "-L$out" \
    "-T$prefix/riscv32-unknown-elf/lib/picolibcpp.ld" \
    -Wl,--defsym=__flash_size=16M -Wl,--defsym=__ram_size=4M \
    -Wl,--warn-unresolved-symbols "$work/t.cc" -o "$out/t.elf" 2>"$log" \
    || { cat "$log" >&2 && fail "$march: does not link"; }
  name="$(sed -n "s/.*undefined reference to \`\([^'(]*\).*/\1/p" "$log" \
    | sort -u)"
  bad="$(grep -vE "$PORT_SYMBOLS" <<<"$name" || true)"
  [[ -z "$bad" ]] || fail "$march: undefined outside the port: $bad"
  ! grep -q '^pthread_rwlock_' <<<"$name" \
    || fail "$march: the libstdc++ uses the pthread rwlock, not in the port"
  if [[ "$march" == *a* ]] && grep -q '^__atomic_' <<<"$name"; then
    fail "$march: atomics with the A extension call __atomic_*"
  fi
  echo "ok    $march: links std::thread, mutexes and shared_ptr;" \
    "the port gives" "$(tr '\n' ' ' <<<"$name")"
}

main() {
  if (($# != 1)) || [[ ! -s "$1/pthread.h" ]]; then
    echo "usage: $0 <pthread-include>" >&2
    exit 2
  fi
  work="$(mktemp -d /tmp/libs-build-threads.XXXXXX)"
  trap 'rm -rf "$work"' EXIT
  write_program
  check_variant rv32imac "$1"
  check_variant rv32im "$1"
}

main "$@"
