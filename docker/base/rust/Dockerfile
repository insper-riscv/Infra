# O toolchain do Rust para o CI, sozinho: o rustup com o perfil mínimo mais rustfmt, clippy, rust-src e
# llvm-tools, os alvos bare-metal RV32 (riscv32i, riscv32im, riscv32imc, riscv32imac e riscv32imafc
# -unknown-none-elf), o cargo-audit, o cargo-deny, o cargo-binutils e os scripts rust-gdb e rust-lldb com
# os pretty-printers. A imagem publicada contém só /opt/rust (RUSTUP_HOME em /opt/rust/rustup, CARGO_HOME
# em /opt/rust/cargo), e a ci-elf (docker/ci/elf/Dockerfile) o copia dali. Ver docs/pt-br/docker/base-rust.md.
#
# Sem argumento, instala a release estável mais recente de cada componente:
#
#   docker buildx build --platform linux/amd64,linux/arm64 -f docker/base/rust/Dockerfile -t base-rust .

ARG BASE_IMAGE=ubuntu:26.04

FROM ${BASE_IMAGE} AS build
# O toolchain que o rustup instala e as versões do cargo-audit, do cargo-deny e do cargo-binutils. O
# workflow Rust image passa a release estável mais recente de cada um (X.Y.Z); o padrão, para build local,
# é a release estável mais recente, resolvida no build.
ARG RUST_TOOLCHAIN=stable
ARG CARGO_AUDIT_VERSION=latest
ARG CARGO_DENY_VERSION=latest
ARG CARGO_BINUTILS_VERSION=latest

# bash com pipefail: um comando que falha no meio de um pipe falha o RUN.
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# gcc e libc6-dev são o ligador do host que o cargo install usa; o gdb do Ubuntu, que tem Python, só
# serve à checagem dos pretty-printers abaixo e não vai para a imagem publicada.
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      ca-certificates curl gcc libc6-dev gdb \
 && rm -rf /var/lib/apt/lists/*

ENV RUSTUP_HOME=/opt/rust/rustup \
    CARGO_HOME=/opt/rust/cargo \
    PATH=/opt/rust/cargo/bin:$PATH

# O rustup-init da arquitetura, conferido pelo sha256 publicado ao lado dele, instala o toolchain; o
# cargo-deny é o executável da release, conferido pelo sha256 que o projeto publica; o cargo-audit e o
# cargo-binutils são compilados com cargo install --locked, porque os projetos não publicam checksum. O
# .tag guarda as versões do rustc, do cargo-audit, do cargo-deny e do cargo-binutils, uma por linha. O
# llvm-tools traz uma segunda cópia da libLLVM do rustc (cerca de 200 MB), que vira um link para a primeira
# quando as duas são iguais.
WORKDIR /tmp/rust
RUN set -eu; \
    arch=$(uname -m); \
    sha_of() { grep -oE '^[0-9a-f]{64}' | head -n 1; }; \
    base="https://static.rust-lang.org/rustup/dist/$arch-unknown-linux-gnu"; \
    curl -fsSLO "$base/rustup-init"; \
    echo "$(curl -fsSL "$base/rustup-init.sha256" | sha_of)  rustup-init" | sha256sum -c -; \
    chmod +x rustup-init; \
    ./rustup-init -y --no-modify-path --profile minimal --default-toolchain "${RUST_TOOLCHAIN}" \
      --component rustfmt,clippy,rust-src,llvm-tools \
      --target riscv32i-unknown-none-elf,riscv32im-unknown-none-elf,riscv32imc-unknown-none-elf,riscv32imac-unknown-none-elf,riscv32imafc-unknown-none-elf; \
    install_crate() { \
      if [ "$2" = latest ]; then cargo install "$1" --locked --root "$CARGO_HOME"; \
      else cargo install "$1" --locked --root "$CARGO_HOME" --version "$2"; fi; \
    }; \
    install_crate cargo-audit "${CARGO_AUDIT_VERSION}"; \
    install_crate cargo-binutils "${CARGO_BINUTILS_VERSION}"; \
    deny="${CARGO_DENY_VERSION}"; \
    if [ "$deny" = latest ]; then \
      deny=$(curl -fsSL -o /dev/null -w '%{url_effective}' https://github.com/EmbarkStudios/cargo-deny/releases/latest \
             | sed 's|.*/tag/||'); \
    fi; \
    name="cargo-deny-$deny-$arch-unknown-linux-musl"; \
    curl -fsSLO "https://github.com/EmbarkStudios/cargo-deny/releases/download/$deny/$name.tar.gz"; \
    echo "$(curl -fsSL "https://github.com/EmbarkStudios/cargo-deny/releases/download/$deny/$name.tar.gz.sha256" | sha_of)  $name.tar.gz" \
      | sha256sum -c -; \
    tar -xzf "$name.tar.gz"; \
    install -m 0755 "$name/cargo-deny" "$CARGO_HOME/bin/cargo-deny"; \
    installed() { cargo install --list --root "$CARGO_HOME" | sed -n "s/^$1 v\([^:]*\):\$/\1/p"; }; \
    { rustc --version | cut -d' ' -f2; installed cargo-audit; echo "$deny"; installed cargo-binutils; } > /opt/rust/.tag; \
    grep -cE '^[0-9]+\.[0-9]+\.[0-9]+' /opt/rust/.tag | grep -qx 4 || { cat /opt/rust/.tag; echo "a version is missing from .tag"; exit 1; }; \
    sysroot=$(rustc --print sysroot); \
    for f in "$sysroot"/lib/rustlib/*/lib/libLLVM*; do \
      g="$sysroot/lib/${f##*/}"; \
      if [ -f "$f" ] && [ ! -L "$f" ] && [ -f "$g" ] && cmp -s "$f" "$g"; then ln -sf "../../../${f##*/}" "$f"; fi; \
    done; \
    find /tmp/rust -mindepth 1 -delete; \
    rm -rf "$CARGO_HOME/registry" "$CARGO_HOME/git" "$CARGO_HOME/.crates2.json" "$CARGO_HOME/.crates.toml"; \
    chmod -R a+rX /opt/rust/rustup; \
    chmod -R a+rX,go-w /opt/rust/cargo

# Falha o build, antes de publicar qualquer coisa, se uma ferramenta não roda, se um crate no_std não
# compila e liga para o RV32IM, ou se o rust-gdb não carrega os pretty-printers (com o gdb do Ubuntu, que
# tem Python, num programa do host).
WORKDIR /tmp/check
RUN set -eu; \
    cat /opt/rust/.tag; \
    cargo fmt --version; cargo clippy --version; cargo audit --version; cargo deny --version; cargo size --version; \
    rustup target list --installed; \
    cargo new --quiet --vcs none --bin bare; \
    printf '%s\n' '#![no_std]' '#![no_main]' \
      '#[unsafe(no_mangle)]' 'pub extern "C" fn _start() -> ! { loop {} }' \
      '#[panic_handler]' 'fn panic(_: &core::panic::PanicInfo) -> ! { loop {} }' > bare/src/main.rs; \
    for target in riscv32i-unknown-none-elf riscv32im-unknown-none-elf; do \
      cargo build --quiet --release --manifest-path bare/Cargo.toml --target "$target"; \
      rust-size "bare/target/$target/release/bare"; \
    done; \
    cargo new --quiet --vcs none --bin host; \
    printf '%s\n' 'fn main() {' '    let v = vec![1, 2, 3];' '    println!("{}", v.len());' '}' > host/src/main.rs; \
    cargo build --quiet --manifest-path host/Cargo.toml; \
    rust-gdb --version | head -n 1; \
    out=$(rust-gdb -batch -ex 'set disable-randomization off' -ex 'break main.rs:3' -ex run -ex 'print v' host/target/debug/host 2>&1); \
    grep -E 'size=3.*\{1, 2, 3\}' <<< "$out" || { echo "$out"; echo "rust-gdb did not load the pretty-printers"; exit 1; }; \
    test -x "$(rustc --print sysroot)/bin/rust-lldb"; \
    rm -rf /tmp/check "$CARGO_HOME/registry"; \
    find "$CARGO_HOME" -mindepth 1 -maxdepth 1 ! -name bin -exec chmod -R a+rwX {} +; \
    chmod -R a+rX,go-w "$CARGO_HOME/bin"; chmod 1777 "$CARGO_HOME"
WORKDIR /


FROM scratch
ARG RUST_TOOLCHAIN=stable
ARG CARGO_AUDIT_VERSION=latest
ARG CARGO_DENY_VERSION=latest
ARG CARGO_BINUTILS_VERSION=latest
# As versões pedidas ao build; o workflow Rust image passa as resolvidas (X.Y.Z).
LABEL rust.version="${RUST_TOOLCHAIN}" \
      cargo-audit.version="${CARGO_AUDIT_VERSION}" \
      cargo-deny.version="${CARGO_DENY_VERSION}" \
      cargo-binutils.version="${CARGO_BINUTILS_VERSION}"
COPY --from=build /opt/rust /opt/rust
