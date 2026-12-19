#!/bin/bash
# Teste da depuração da libcore na imagem ci-elf: constrói com -Zbuild-std uma
# biblioteca Rust que formata um número, liga-a a um programa C com a picolibc,
# para no simulador do GDB dentro de core::fmt::write e confere que o GDB lista
# o fonte da libcore. Roda sem rede.
#
#   tests/libs-gdb-rust.sh
#
# Variável: LIBS_PREFIX (o prefixo do GCC).
set -euo pipefail

prefix="${LIBS_PREFIX:-/opt/riscv-foundation/riscv32-elf}"
tool="$prefix/bin/riscv32-unknown-elf"
# Onde o picolibc.ld põe a flash e a RAM, que o simulador só tem se pedir.
SIM_MEMORY="--memory-region 0x10000000,0x1000000"
SIM_MEMORY+=" --memory-region 0x20000000,0x1000000"
readonly SIM_MEMORY
readonly TARGET=riscv32i-unknown-none-elf
work=""

# Imprime a mensagem no stderr e termina com status 1.
fail() {
  echo "FAIL: $1" >&2
  exit 1
}

# Escreve o crate (staticlib no_std) e o programa C que o chama.
write_sources() {
  mkdir -p "$work/lib/src"
  printf '%s\n' '[package]' 'name = "dbg"' 'version = "0.0.0"' \
    'edition = "2021"' '[lib]' 'crate-type = ["staticlib"]' \
    '[profile.release]' 'panic = "abort"' >"$work/lib/Cargo.toml"
  printf '%s\n' '#![no_std]' 'use core::fmt::Write;' 'struct Null;' \
    'impl Write for Null {' \
    '    fn write_str(&mut self, _: &str) -> core::fmt::Result { Ok(()) }' \
    '}' '#[unsafe(no_mangle)]' 'pub extern "C" fn format(x: u32) {' \
    '    let _ = write!(Null, "value {}", x);' '}' \
    '#[panic_handler]' \
    'fn panic(_: &core::panic::PanicInfo) -> ! { loop {} }' \
    >"$work/lib/src/lib.rs"
  printf '%s\n' 'void format(unsigned);' 'volatile unsigned n = 42;' \
    'int main(void) { format(n); return 0; }' >"$work/main.c"
}

main() {
  local out
  work="$(mktemp -d /tmp/libs-gdb-rust.XXXXXX)"
  trap 'rm -rf "$work"' EXIT
  write_sources
  RUSTC_BOOTSTRAP=1 CARGO_PROFILE_RELEASE_DEBUG=2 cargo build --quiet \
    --offline --release -Zbuild-std=core,alloc --target "$TARGET" \
    --manifest-path "$work/lib/Cargo.toml"
  "$tool-gcc" -march=rv32i -mabi=ilp32 -g --specs=picolibc.specs \
    --oslib=semihost -Wl,--defsym=__flash_size=16M \
    -Wl,--defsym=__ram_size=4M "$work/main.c" \
    "$work/lib/target/$TARGET/release/libdbg.a" -o "$work/a.elf"
  out="$("$tool-gdb" -batch -ex "target sim $SIM_MEMORY" -ex load \
    -ex 'break core::fmt::write' -ex run -ex list "$work/a.elf" 2>&1)" \
    || fail "gdb failed: $out"
  grep -qE "^Breakpoint 1, " <<<"$out" || fail "no stop in libcore: $out"
  grep -qF "No such file" <<<"$out" && fail "no source for libcore: $out"
  grep -qE "^[0-9]+[[:space:]]" <<<"$out" || fail "no listing: $out"
  echo "ok    stopped in core::fmt::write and listed $(
    sed -n 's/.* at \(.*\)/\1/p' <<<"$out" | head -n 1
  )"
}

main "$@"
