# Nível 2 das imagens: a imagem VHDL mais o GCC RISC-V, a picolibc (com libstdc++), o Spike, o
# clang-format, o clang-tidy, o clang com a libclang (para o bindgen) e o Rust com rustfmt, clippy,
# cargo-audit, cargo-deny e cargo-binutils, para linux/amd64 e linux/arm64. O GCC, a picolibc, o Spike e o
# Rust são copiados de base-gcc, base-picolibc, base-spike e base-rust, e as variantes de 64 bits da
# picolibc de base-picolibc-rv64. Ver docs/pt-br/docker/ci-elf.md.
#   docker buildx build --platform linux/amd64,linux/arm64 -f docker/ci/elf/Dockerfile -t ci-elf \
#     --build-arg VHDL_IMAGE=ci-vhdl --build-arg GCC_IMAGE=base-gcc \
#     --build-arg PICOLIBC_IMAGE=base-picolibc --build-arg PICOLIBC_RV64_IMAGE=base-picolibc-rv64 \
#     --build-arg SPIKE_IMAGE=base-spike --build-arg RUST_IMAGE=base-rust .

ARG VHDL_IMAGE=ghcr.io/insper-riscv/ci-vhdl:latest
ARG GCC_IMAGE=ghcr.io/insper-riscv/base-gcc:latest
ARG PICOLIBC_IMAGE=ghcr.io/insper-riscv/base-picolibc:latest
ARG PICOLIBC_RV64_IMAGE=ghcr.io/insper-riscv/base-picolibc-rv64:latest
ARG SPIKE_IMAGE=ghcr.io/insper-riscv/base-spike:latest
ARG RUST_IMAGE=ghcr.io/insper-riscv/base-rust:latest

FROM ${GCC_IMAGE} AS gcc
FROM ${PICOLIBC_IMAGE} AS picolibc
FROM ${PICOLIBC_RV64_IMAGE} AS picolibc-rv64
FROM ${SPIKE_IMAGE} AS spike
FROM ${RUST_IMAGE} AS rust

FROM ${VHDL_IMAGE}
# As versões do Rust, do cargo-audit, do cargo-deny e do cargo-binutils da base-rust copiada, que o workflow
# CI images lê dos rótulos dela (X.Y.Z) e passa para os rótulos desta imagem. Vazias num build local, que
# então deixa os rótulos vazios; quando dadas, o build falha se o .tag de /opt/rust tem outra versão.
ARG RUST_TOOLCHAIN=
ARG CARGO_AUDIT_VERSION=
ARG CARGO_DENY_VERSION=
ARG CARGO_BINUTILS_VERSION=

# O GCC RISC-V, o Spike e o Rust, copiados abaixo, no PATH. O CARGO_HOME é gravável por qualquer
# usuário do contêiner, para o cargo guardar nele o índice e as dependências que baixa. O rust-gdb roda o
# GDB RISC-V (RUST_GDB) com os pretty-printers do Rust.
ENV RUSTUP_HOME=/opt/rust/rustup \
    CARGO_HOME=/opt/rust/cargo \
    RUST_GDB=riscv32-unknown-elf-gdb \
    PATH=/opt/riscv-foundation/riscv32-elf/bin:/opt/riscv-foundation/spike/bin:/opt/rust/cargo/bin:$PATH

# bash com pipefail: um comando que falha no meio de um pipe falha o RUN.
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# libmpc3 e libmpfr6 são o que o cc1 do GCC RISC-V liga; o Spike não precisa de nada além da
# imagem base. clang-format, clang-tidy e clang, da versão do LLVM que o Ubuntu 26.04 tem: o clang compila
# o C dos crates -sys para o host e para o RV32, e a libclang da mesma versão é o que o bindgen carrega. O
# clang-tidy já depende do clang e da libclang versionados; o pacote clang só acrescenta o comando clang.
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      libmpc3 libmpfr6 \
      clang-format clang-tidy clang \
 && rm -rf /var/lib/apt/lists/*

COPY --from=rust /opt/rust /opt/rust
LABEL rust.version="${RUST_TOOLCHAIN}" \
      cargo-audit.version="${CARGO_AUDIT_VERSION}" \
      cargo-deny.version="${CARGO_DENY_VERSION}" \
      cargo-binutils.version="${CARGO_BINUTILS_VERSION}"

COPY --from=gcc /opt/riscv-foundation/riscv32-elf /opt/riscv-foundation/riscv32-elf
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
COPY --from=spike /opt/riscv-foundation/spike /opt/riscv-foundation/spike

# Falha o build aqui, não no CI de quem usa: o GCC compila com a picolibc e tem libgcc, tem
# libgcc, libc e libstdc++ para cada variante de biblioteca que lista, o Spike roda, o Rust copiado é o das
# versões pedidas, um crate no_std compila e liga para o RV32IM, e o rust-gdb roda o GDB RISC-V.
RUN set -e; \
    echo "gcc       $(riscv32-unknown-elf-gcc --version | head -n 1) (riscv-gnu-toolchain $(tail -n 1 /opt/riscv-foundation/riscv32-elf/.tag))"; \
    riscv32-unknown-elf-gcc --specs=picolibc.specs -E -x c /dev/null -o /dev/null; \
    test -s "$(riscv32-unknown-elf-gcc -print-libgcc-file-name)"; \
    echo "picolibc  $(tail -n 1 /opt/riscv-foundation/riscv32-elf/.picolibc.tag)"; \
    echo "picolibc  $(tail -n 1 /opt/riscv-foundation/riscv32-elf/.picolibc-rv64.tag) (64 bits)"; \
    riscv32-unknown-elf-gcc -print-multi-lib | while read -r line; do \
      read -ra v <<< "$(printf '%s' "${line#*;}" | sed 's/@/ -/g')"; \
      test -s "$(riscv32-unknown-elf-gcc "${v[@]}" -print-libgcc-file-name)" || exit 1; \
      test -s "$(riscv32-unknown-elf-gcc "${v[@]}" --specs=picolibc.specs -print-file-name=libc.a)" || exit 1; \
      test -s "$(riscv32-unknown-elf-g++ "${v[@]}" --specs=picolibc.specs -print-file-name=libstdc++.a)" || exit 1; \
    done; \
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
    cargo build --quiet --release --manifest-path "$tmp/bare/Cargo.toml" --target riscv32im-unknown-none-elf; \
    riscv32-unknown-elf-objdump -f "$tmp/bare/target/riscv32im-unknown-none-elf/release/bare" | grep -q 'elf32-littleriscv'; \
    rm -rf "$tmp" "$CARGO_HOME/registry"; chmod -R a+rwX "$CARGO_HOME"; \
    echo "rust-gdb  $(rust-gdb --version | head -n 1)"

WORKDIR /workspace
