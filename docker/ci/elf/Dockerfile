# Nível 2 das imagens: a imagem VHDL mais o GCC RISC-V, a picolibc (com libstdc++), o Spike, o
# clang-format, o clang-tidy, o clang com a libclang (para o bindgen) e o Rust com rustfmt, clippy,
# cargo-audit, cargo-deny e cargo-binutils, mais o GCC de Linux com a glibc (base-glibc), para linux/amd64 e
# linux/arm64. O GCC, a picolibc, o Spike, o GCC de Linux e o
# Rust são copiados de base-gcc, base-picolibc, base-spike e base-rust, e as variantes de 64 bits da
# picolibc de base-picolibc-rv64. Ver docs/pt-br/docker/ci-elf.md.
#   docker buildx build --platform linux/amd64,linux/arm64 -f docker/ci/elf/Dockerfile -t ci-elf \
#     --build-arg VHDL_IMAGE=ci-vhdl --build-arg GCC_IMAGE=base-gcc \
#     --build-arg PICOLIBC_IMAGE=base-picolibc --build-arg PICOLIBC_RV64_IMAGE=base-picolibc-rv64 \
#     --build-arg SPIKE_IMAGE=base-spike --build-arg RUST_IMAGE=base-rust .
#   (com o GCC de Linux, acrescente --build-arg GLIBC_IMAGE=base-glibc)

ARG VHDL_IMAGE=ghcr.io/insper-riscv/ci-vhdl:latest
ARG GCC_IMAGE=ghcr.io/insper-riscv/base-gcc:latest
ARG PICOLIBC_IMAGE=ghcr.io/insper-riscv/base-picolibc:latest
ARG PICOLIBC_RV64_IMAGE=ghcr.io/insper-riscv/base-picolibc-rv64:latest
ARG SPIKE_IMAGE=ghcr.io/insper-riscv/base-spike:latest
ARG RUST_IMAGE=ghcr.io/insper-riscv/base-rust:latest
# O GCC de Linux com a glibc (docker/base/glibc), num prefixo à parte. O padrão é um estágio vazio, para a
# imagem construir enquanto a base-glibc não está publicada; o workflow passa a imagem quando ela existe.
ARG GLIBC_IMAGE=no-glibc
# O meson e o ninja que o libs-build usa para compilar a picolibc de uma variante sob demanda.
ARG MESON_VERSION=1.12.1
ARG NINJA_VERSION=1.13.2
# O conjunto pré-compilado das imagens da picolibc (ver docker/base/picolibc). Com none, o Rust também fica
# sem os alvos pré-compilados e constrói o core e o alloc com -Zbuild-std.
ARG LIBS_SET=default

FROM ${GCC_IMAGE} AS gcc
FROM ${PICOLIBC_IMAGE} AS picolibc
FROM ${PICOLIBC_RV64_IMAGE} AS picolibc-rv64
FROM ${SPIKE_IMAGE} AS spike

# O Spike sem a informação de depuração dos binários dele (cerca de 1,7 GB); a depuração do programa que roda
# no Spike não usa essa informação. A filtragem é aqui porque removê-la numa camada posterior não encolheria.
FROM ${VHDL_IMAGE} AS spike-strip
SHELL ["/bin/bash", "-o", "pipefail", "-c"]
COPY --from=spike /opt/riscv-foundation/spike /opt/riscv-foundation/spike
RUN find /opt/riscv-foundation/spike -type f \( -perm -u+x -o -name "*.so" -o -name "*.a" \) -print0 \
 | while IFS= read -r -d "" f; do \
      if [ "$(head -c 4 "$f" | tail -c 3)" = ELF ] || [[ "$f" == *.a ]]; then strip --strip-debug "$f"; fi; \
    done
FROM ${VHDL_IMAGE} AS no-glibc
RUN mkdir -p /opt/riscv-foundation/riscv-linux
FROM ${GLIBC_IMAGE} AS glibc
FROM ${RUST_IMAGE} AS rust

# O Rust sem os alvos pré-compilados quando LIBS_SET=none, e só com o riscv32i (o padrão) quando
# LIBS_SET=default; o rust-src é o que o build-std usa para o resto.
# Removê-los numa camada posterior não encolheria a imagem, então a cópia é filtrada aqui.
FROM ${VHDL_IMAGE} AS rust-trim
SHELL ["/bin/bash", "-o", "pipefail", "-c"]
ARG LIBS_SET
# O rustup não renomeia arquivos de uma camada anterior do overlayfs, então a cópia é refeita na mesma camada em
# que os alvos saem.
COPY --from=rust /opt/rust /tmp/rust
RUN mkdir -p /opt && cp -a /tmp/rust /opt/rust && rm -rf /tmp/rust \
 && if [ "${LIBS_SET}" = none ] || [ "${LIBS_SET}" = default ]; then \
      export RUSTUP_HOME=/opt/rust/rustup CARGO_HOME=/opt/rust/cargo; \
      /opt/rust/cargo/bin/rustup target list --installed \
        | grep "^riscv" | { if [ "${LIBS_SET}" = default ]; then grep -v "^riscv32i-unknown"; else cat; fi; } \
        | xargs -r /opt/rust/cargo/bin/rustup target remove; \
    fi


# A libgcc e os crt do GCC: com LIBS_SET default ou none fica só a da raiz (rv32i/ilp32); as outras 383
# variantes (cerca de 2 GB) saem do libs-build. Removê-las numa camada posterior não encolheria a imagem.
FROM ${VHDL_IMAGE} AS gcc-trim
SHELL ["/bin/bash", "-o", "pipefail", "-c"]
ARG LIBS_SET
COPY --from=gcc /opt/riscv-foundation/riscv32-elf /opt/riscv-foundation/riscv32-elf
# Só sai quando a picolibc traz o que o libs-build usa para gerá-las de novo (libs-src/gcc-support); uma
# imagem de picolibc anterior a isso fica com as 384, senão nenhuma outra variante ligaria.
RUN --mount=type=bind,from=picolibc,source=/opt/riscv-foundation/riscv32-elf,target=/p32 \
    if [ -d /p32/libs-src/gcc-support ] && { [ "${LIBS_SET}" = default ] || [ "${LIBS_SET}" = none ]; }; then \
      prefix=/opt/riscv-foundation/riscv32-elf; gcc=$prefix/bin/riscv32-unknown-elf-gcc; \
      lib=$(dirname "$($gcc -print-libgcc-file-name)"); \
      $gcc -print-multi-lib | cut -d';' -f1 | grep -vx . | while read -r dir; do \
        rm -f "$lib/$dir/libgcc.a" "$lib/$dir/libgcov.a" "$lib/$dir"/crt*.o; \
      done; \
      test -s "$lib/libgcc.a"; touch "$prefix/.libgcc-root-only"; \
    fi

FROM ${VHDL_IMAGE}
# As versões do Rust, do cargo-audit, do cargo-deny e do cargo-binutils da base-rust copiada, que o workflow
# CI images lê dos rótulos dela (X.Y.Z) e passa para os rótulos desta imagem. Vazias num build local, que
# então deixa os rótulos vazios; quando dadas, o build falha se o .tag de /opt/rust tem outra versão.
ARG RUST_TOOLCHAIN=
ARG CARGO_AUDIT_VERSION=
ARG CARGO_DENY_VERSION=
ARG CARGO_BINUTILS_VERSION=
ARG LIBS_SET

# O GCC RISC-V, o Spike e o Rust, copiados abaixo, no PATH. O CARGO_HOME é gravável por qualquer
# usuário do contêiner, para o cargo guardar nele o índice e as dependências que baixa. O rust-gdb roda o
# GDB RISC-V (RUST_GDB) com os pretty-printers do Rust.
ENV RUSTUP_HOME=/opt/rust/rustup \
    CARGO_HOME=/opt/rust/cargo \
    RUST_GDB=riscv32-unknown-elf-gdb \
    PATH=/opt/riscv-foundation/riscv32-elf/bin:/opt/riscv-foundation/riscv-linux/bin:/opt/riscv-foundation/spike/bin:/opt/rust/cargo/bin:$PATH

# bash com pipefail: um comando que falha no meio de um pipe falha o RUN.
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# libmpc3 e libmpfr6 são o que o cc1 do GCC RISC-V liga; guile-3.0-libs é o runtime do Guile que o
# GDB embute (a libguile e os módulos Scheme dela), da mesma série com que a base-gcc o construiu (o
# Python que o GDB embute é o do uv que a ci-vhdl já traz); libusb-1.0-0, libftdi1-2, libhidapi-hidraw0
# e libjaylink0 são as bibliotecas dos adaptadores que o OpenOCD liga; o Spike não precisa de nada além da
# imagem base. clang-format, clang-tidy e clang, da versão do LLVM que o Ubuntu 26.04 tem: o clang compila
# o C dos crates -sys para o host e para o RV32, e a libclang da mesma versão é o que o bindgen carrega. O
# clang-tidy já depende do clang e da libclang versionados; o pacote clang só acrescenta o comando clang.
# A última linha é o que o libs-build pede ao host: o compilador do build e as bibliotecas que o configure
# das bibliotecas do alvo no fonte do GCC procura (as mesmas da receita da base-picolibc), e o meson procura
# um compilador C do host até num build cruzado.
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      libmpc3 libmpfr6 guile-3.0-libs \
      libusb-1.0-0 libftdi1-2 libhidapi-hidraw0 libjaylink0 \
      clang-format clang-tidy clang \
      build-essential libmpc-dev libmpfr-dev libgmp-dev zlib1g-dev gawk bison flex texinfo \
 && rm -rf /var/lib/apt/lists/*

# O meson e o ninja do libs-build, num ambiente à parte (o uv já vem da ci-vhdl) com só os dois comandos
# ligados em /usr/local/bin, para o python do ambiente não tomar o lugar do python3 da imagem. O
# libs-build gera, a partir da árvore reduzida do GCC e do fonte da picolibc que a base-picolibc deixa em
# /opt/riscv-foundation/riscv32-elf/libs-src, as bibliotecas de uma variante que a imagem não traz
# pré-compilada. Ver docs/pt-br/docker/ci-elf.md.
ARG MESON_VERSION
ARG NINJA_VERSION
RUN uv venv --quiet /opt/libs-build \
 && uv pip install --quiet --python /opt/libs-build/bin/python "meson==${MESON_VERSION}" "ninja==${NINJA_VERSION}" \
 && ln -s /opt/libs-build/bin/meson /usr/local/bin/meson \
 && ln -s /opt/libs-build/bin/ninja /usr/local/bin/ninja
COPY --chmod=755 scripts/libs-build.sh /usr/local/bin/libs-build
COPY scripts/libs-build-picolibc.sh scripts/libs-build-cxx.sh scripts/libs-build-stamp.sh scripts/libs-build-libgcc.sh \
     scripts/cxx-libs-wrappers.sh scripts/cxx-libs-batch.sh scripts/libs-debug-flags.sh scripts/libs-set.sh scripts/libs-set-act4.txt \
     /usr/local/bin/

COPY --from=rust-trim /opt/rust /opt/rust
LABEL rust.version="${RUST_TOOLCHAIN}" \
      cargo-audit.version="${CARGO_AUDIT_VERSION}" \
      cargo-deny.version="${CARGO_DENY_VERSION}" \
      cargo-binutils.version="${CARGO_BINUTILS_VERSION}"

COPY --from=gcc-trim /opt/riscv-foundation/riscv32-elf /opt/riscv-foundation/riscv32-elf
# As duas imagens da picolibc instalam no mesmo prefixo: os diretórios de biblioteca delas não se sobrepõem, e
# todo arquivo que as duas têm (os cabeçalhos, as specs, os scripts de ligação, os cabeçalhos de C++) deve ser
# igual, senão o copiado por último substituiria o outro.
RUN --mount=type=bind,from=picolibc,source=/opt/riscv-foundation/riscv32-elf,target=/p32 \
    --mount=type=bind,from=picolibc-rv64,source=/opt/riscv-foundation/riscv32-elf,target=/p64 \
    set -e; \
    find /p64 -type f | while read -r f; do \
      f="${f#/p64/}"; \
      if [ -e "/p32/$f" ] && ! cmp -s "/p64/$f" "/p32/$f"; then echo "the picolibc images differ in $f"; exit 1; fi; \
    done
COPY --from=picolibc /opt/riscv-foundation/riscv32-elf /opt/riscv-foundation/riscv32-elf
COPY --from=picolibc-rv64 /opt/riscv-foundation/riscv32-elf /opt/riscv-foundation/riscv32-elf
COPY --from=spike-strip /opt/riscv-foundation/spike /opt/riscv-foundation/spike
COPY --from=glibc /opt/riscv-foundation/riscv-linux /opt/riscv-foundation/riscv-linux

# Todo GDB desta imagem acha os fontes das bibliotecas (libs-src): o pacote gdb.function do diretório de
# dados é importado na partida, e o módulo carrega os substitute-path.
COPY scripts/gdb-sources.gdb /opt/riscv-foundation/gdb-sources.gdb
RUN printf '%s\n' 'import gdb' 'gdb.execute("source /opt/riscv-foundation/gdb-sources.gdb")' \
      > /opt/riscv-foundation/riscv32-elf/share/gdb/python/gdb/function/insper_sources.py

# Falha o build aqui, não no CI de quem usa: o GCC compila com a picolibc e tem libgcc, tem
# libgcc, libc e libstdc++ para cada variante de biblioteca que lista, o Spike roda, o Rust copiado é o das
# versões pedidas, um crate no_std compila e liga para o RV32IM, e o rust-gdb roda o GDB RISC-V.
RUN set -e; \
    echo "gcc       $(riscv32-unknown-elf-gcc --version | head -n 1) (riscv-gnu-toolchain $(tail -n 1 /opt/riscv-foundation/riscv32-elf/.tag))"; \
    riscv32-unknown-elf-gcc --specs=picolibc.specs -E -x c /dev/null -o /dev/null; \
    test -s "$(riscv32-unknown-elf-gcc -print-libgcc-file-name)"; \
    echo "picolibc  $(tail -n 1 /opt/riscv-foundation/riscv32-elf/.picolibc.tag)"; \
    echo "picolibc  $(tail -n 1 /opt/riscv-foundation/riscv32-elf/.picolibc-rv64.tag) (64 bits)"; \
    prefix=/opt/riscv-foundation/riscv32-elf; \
    if [ ! -e "$prefix/.libgcc-root-only" ]; then \
      riscv32-unknown-elf-gcc -print-multi-lib | while read -r line; do \
        read -ra v <<< "$(printf '%s' "${line#*;}" | sed 's/@/ -/g')"; \
        test -s "$(riscv32-unknown-elf-gcc "${v[@]}" -print-libgcc-file-name)" || exit 1; \
      done; \
    fi; \
    cat "$prefix/.libs-set" "$prefix/.libs-set-rv64" > /tmp/libs-set 2>/dev/null \
      || riscv32-unknown-elf-gcc -print-multi-lib > /tmp/libs-set; \
    while read -r line; do \
      read -ra v <<< "$(printf '%s' "${line#*;}" | sed 's/@/ -/g')"; \
      test -s "$(riscv32-unknown-elf-gcc "${v[@]}" --specs=picolibc.specs -print-file-name=libc.a)" || exit 1; \
      test -s "$(riscv32-unknown-elf-g++ "${v[@]}" --specs=picolibc.specs -print-file-name=libstdc++.a)" || exit 1; \
    done < /tmp/libs-set; \
    echo "libs      $(wc -l < /tmp/libs-set) of $(riscv32-unknown-elf-gcc -print-multi-lib | wc -l) variants pre-built"; \
    rm /tmp/libs-set; \
    if [ -d "$prefix/libs-src" ]; then libs-build --check; else echo "libs      no libs-src in the picolibc images: libs-build cannot generate variants"; fi; \
    if [ -x /opt/riscv-foundation/riscv-linux/bin/riscv64-unknown-linux-gnu-gcc ]; then \
      printf '%s\n' '#include <stdio.h>' 'int main(void) { puts("ok"); return 0; }' > /tmp/linux.c; \
    for v in rv64gc:lp64d rv32gc:ilp32d; do \
      riscv64-unknown-linux-gnu-gcc "-march=${v%:*}" "-mabi=${v#*:}" /tmp/linux.c -o /tmp/linux.elf || exit 1; \
    done; \
      echo "glibc     $(tail -n 1 /opt/riscv-foundation/riscv-linux/.glibc.tag)"; rm /tmp/linux.c /tmp/linux.elf; \
    else echo "glibc     not in this image (no GLIBC_IMAGE)"; fi; \
    test -s /opt/riscv-foundation/spike/.tag; \
    echo "spike     $(spike --help 2>&1 | head -n 1) (commit $(tail -n 1 /opt/riscv-foundation/spike/.tag))"; \
    echo "clang     $(clang --version | head -n 1), $(clang-format --version), $(clang-tidy --version | grep -m 1 version)"; \
    echo "rust      $(cargo --version), $(cargo fmt --version), $(cargo clippy --version)"; \
    echo "cargo     $(cargo audit --version), $(cargo deny --version), $(cargo size --version)"; \
    line=1; for want in "${RUST_TOOLCHAIN}" "${CARGO_AUDIT_VERSION}" "${CARGO_DENY_VERSION}" "${CARGO_BINUTILS_VERSION}"; do \
      have=$(sed -n "${line}p" /opt/rust/.tag); \
      if [ -n "$want" ] && [ "$want" != "$have" ]; then echo "base-rust has $have on line $line of .tag, not $want"; exit 1; fi; \
      line=$((line + 1)); \
    done; \
    tmp=$(mktemp -d); \
    cargo new --quiet --vcs none --bin "$tmp/bare"; \
    printf '%s\n' '#![no_std]' '#![no_main]' \
      '#[unsafe(no_mangle)]' 'pub extern "C" fn _start() -> ! { loop {} }' \
      '#[panic_handler]' 'fn panic(_: &core::panic::PanicInfo) -> ! { loop {} }' > "$tmp/bare/src/main.rs"; \
    if [ "${LIBS_SET}" != none ]; then \
      cargo build --quiet --release --manifest-path "$tmp/bare/Cargo.toml" --target riscv32i-unknown-none-elf; \
      riscv32-unknown-elf-objdump -f "$tmp/bare/target/riscv32i-unknown-none-elf/release/bare" | grep -q 'elf32-littleriscv'; \
    fi; \
    rm -rf "$tmp" "$CARGO_HOME/registry"; \
    tmp=$(mktemp -d); \
    cargo new --quiet --vcs none --lib "$tmp/std"; \
    printf '%s\n' '#![no_std]' 'extern crate alloc;' \
      'pub fn f(v: &alloc::vec::Vec<u32>) -> u32 { v.iter().sum() }' > "$tmp/std/src/lib.rs"; \
    RUSTC_BOOTSTRAP=1 CARGO_PROFILE_RELEASE_DEBUG=2 RUSTFLAGS="-Ctarget-feature=+m,+c,+zba" \
      cargo build --quiet --release -Zbuild-std=core,alloc --target riscv32i-unknown-none-elf --manifest-path "$tmp/std/Cargo.toml"; \
    rm -rf "$tmp"; chmod -R a+rwX "$CARGO_HOME"; \
    echo "rust-gdb  $(rust-gdb --version | head -n 1)"

# Falha o build se o GDB, num ambiente vazio (env -i), não roda Python, roda um Python de outra série
# que o python3 da imagem (a libpython que ele liga é a da série), não roda Guile ou roda um Guile de
# outra série que a do .tag; ou se o OpenOCD não roda, não é a versão do .openocd.tag ou não tem o
# alvo riscv e os adaptadores ftdi, usb_blaster, jtag_vpi, remote_bitbang, cmsis-dap e jlink.
RUN set -e; \
    gdb=/opt/riscv-foundation/riscv32-elf/bin/riscv32-unknown-elf-gdb; \
    one="$(env -i "$gdb" -batch -ex 'python print(1)')"; \
    test "$one" = 1 || { echo "the GDB does not run Python: '$one'"; exit 1; }; \
    gdb_python="$(env -i "$gdb" -batch -ex 'python import sys; print("%d.%d" % sys.version_info[:2])')"; \
    image_python="$(python3 -c 'import sys; print("%d.%d" % sys.version_info[:2])')"; \
    test "$gdb_python" = "$image_python" \
      || { echo "the GDB embeds Python $gdb_python and the image has Python $image_python: rebuild the GCC image with force"; exit 1; }; \
    one="$(env -i "$gdb" -batch -ex 'guile (display 1) (force-output)')"; \
    test "$one" = 1 || { echo "the GDB does not run Guile: '$one'"; exit 1; }; \
    gdb_guile="$(env -i "$gdb" -batch -ex 'guile (display (effective-version)) (force-output)')"; \
    built_guile="$(tail -n 1 /opt/riscv-foundation/riscv32-elf/.tag | sed -n 's/.*, guile \([0-9]*\.[0-9]*\)\.[0-9]*), .*/\1/p')"; \
    { test -n "$built_guile" && test "$gdb_guile" = "$built_guile"; } \
      || { echo "the GDB was built with Guile '$built_guile' and runs Guile '$gdb_guile'"; exit 1; }; \
    echo "gdb       $("$gdb" --version | head -n 1) (python $gdb_python, guile $gdb_guile)"; \
    version="$(openocd --version 2>&1 | head -n 1)"; \
    test "$(tail -n 1 /opt/riscv-foundation/riscv32-elf/.openocd.tag)" = "$version" \
      || { echo "openocd --version prints '$version', not the version of .openocd.tag"; exit 1; }; \
    adapters="$(openocd -c 'adapter list' -c shutdown 2>&1)"; \
    for a in ftdi usb_blaster jtag_vpi remote_bitbang cmsis-dap jlink; do \
      grep -qw -- "$a" <<< "$adapters" || { echo "OpenOCD has no $a adapter"; exit 1; }; \
    done; \
    grep -qw riscv <<< "$(openocd -c 'target types' -c shutdown 2>&1)" || { echo "OpenOCD has no riscv target"; exit 1; }; \
    echo "openocd   $version (commit $(head -n 1 /opt/riscv-foundation/riscv32-elf/.openocd.tag))"

WORKDIR /workspace
