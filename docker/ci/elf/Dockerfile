# Nível 2 das imagens: a imagem VHDL mais o GCC RISC-V, a picolibc (com libstdc++), o Spike, o
# clang-format, o clang-tidy e o Rust com rustfmt, clippy, cargo-audit e cargo-deny, para linux/amd64 e
# linux/arm64. O GCC, a picolibc e o Spike são copiados de base-gcc, base-picolibc e base-spike, e as
# variantes de 64 bits da picolibc de base-picolibc-rv64. Ver docs/pt-br/docker/ci-elf.md.
#   docker buildx build --platform linux/amd64,linux/arm64 -f docker/ci/elf/Dockerfile -t ci-elf \
#     --build-arg VHDL_IMAGE=ci-vhdl --build-arg GCC_IMAGE=base-gcc \
#     --build-arg PICOLIBC_IMAGE=base-picolibc --build-arg PICOLIBC_RV64_IMAGE=base-picolibc-rv64 \
#     --build-arg SPIKE_IMAGE=base-spike .

ARG VHDL_IMAGE=ghcr.io/insper-riscv/ci-vhdl:latest
ARG GCC_IMAGE=ghcr.io/insper-riscv/base-gcc:latest
ARG PICOLIBC_IMAGE=ghcr.io/insper-riscv/base-picolibc:latest
ARG PICOLIBC_RV64_IMAGE=ghcr.io/insper-riscv/base-picolibc-rv64:latest
ARG SPIKE_IMAGE=ghcr.io/insper-riscv/base-spike:latest
# O toolchain do Rust que o rustup instala e as versões do cargo-audit e do cargo-deny. O workflow CI
# images passa a release estável mais recente de cada um (X.Y.Z); o padrão, para build local, é a
# release estável mais recente, resolvida no build.
ARG RUST_TOOLCHAIN=stable
ARG CARGO_AUDIT_VERSION=latest
ARG CARGO_DENY_VERSION=latest

FROM ${GCC_IMAGE} AS gcc
FROM ${PICOLIBC_IMAGE} AS picolibc
FROM ${PICOLIBC_RV64_IMAGE} AS picolibc-rv64
FROM ${SPIKE_IMAGE} AS spike

# O Rust em /opt/rust: o rustup-init da arquitetura, conferido pelo sha256 publicado ao lado dele,
# instala o toolchain com o perfil mínimo mais rustfmt e clippy; o cargo-deny é o executável da release,
# conferido pelo sha256 que o projeto publica, e o cargo-audit é compilado com cargo install --locked, porque
# o projeto não publica checksum. O .tag guarda as três versões.
FROM ${VHDL_IMAGE} AS rust
ARG RUST_TOOLCHAIN
ARG CARGO_AUDIT_VERSION
ARG CARGO_DENY_VERSION
# bash com pipefail: um comando que falha no meio de um pipe falha o RUN.
SHELL ["/bin/bash", "-o", "pipefail", "-c"]
ENV RUSTUP_HOME=/opt/rust/rustup \
    CARGO_HOME=/opt/rust/cargo
WORKDIR /tmp/rust
RUN set -eu; \
    arch=$(uname -m); \
    sha_of() { grep -oE '^[0-9a-f]{64}' | head -n 1; }; \
    base="https://static.rust-lang.org/rustup/dist/$arch-unknown-linux-gnu"; \
    curl -fsSLO "$base/rustup-init"; \
    echo "$(curl -fsSL "$base/rustup-init.sha256" | sha_of)  rustup-init" | sha256sum -c -; \
    chmod +x rustup-init; \
    ./rustup-init -y --no-modify-path --profile minimal --default-toolchain "${RUST_TOOLCHAIN}" \
      --component rustfmt,clippy; \
    if [ "${CARGO_AUDIT_VERSION}" = latest ]; then \
      "$CARGO_HOME/bin/cargo" install cargo-audit --locked --root "$CARGO_HOME"; \
    else \
      "$CARGO_HOME/bin/cargo" install cargo-audit --locked --root "$CARGO_HOME" --version "${CARGO_AUDIT_VERSION}"; \
    fi; \
    audit=$("$CARGO_HOME/bin/cargo-audit" audit --version | awk '{print $NF}'); \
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
    { "$CARGO_HOME/bin/rustc" --version | cut -d' ' -f2; echo "$audit"; echo "$deny"; } > /opt/rust/.tag; \
    rm -rf /tmp/rust "$CARGO_HOME/registry"; \
    chmod -R a+rX /opt/rust/rustup; \
    chmod -R a+rwX /opt/rust/cargo

FROM ${VHDL_IMAGE}
ARG RUST_TOOLCHAIN
ARG CARGO_AUDIT_VERSION
ARG CARGO_DENY_VERSION

# O GCC RISC-V, o Spike e o Rust, copiados abaixo, no PATH. O CARGO_HOME é gravável por qualquer
# usuário do contêiner, para o cargo guardar nele o índice e as dependências que baixa.
ENV RUSTUP_HOME=/opt/rust/rustup \
    CARGO_HOME=/opt/rust/cargo \
    PATH=/opt/riscv-foundation/riscv32-elf/bin:/opt/riscv-foundation/spike/bin:/opt/rust/cargo/bin:$PATH

# bash com pipefail: um comando que falha no meio de um pipe falha o RUN.
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# libmpc3 e libmpfr6 são o que o cc1 do GCC RISC-V liga; o Spike não precisa de nada além da
# imagem base. clang-format e clang-tidy, da versão do LLVM que o Ubuntu 26.04 tem.
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      libmpc3 libmpfr6 \
      clang-format clang-tidy \
 && rm -rf /var/lib/apt/lists/*

COPY --from=rust /opt/rust /opt/rust
# Os rótulos registram as versões do Rust, do cargo-audit e do cargo-deny pedidas ao build.
LABEL rust.version="${RUST_TOOLCHAIN}" \
      cargo-audit.version="${CARGO_AUDIT_VERSION}" \
      cargo-deny.version="${CARGO_DENY_VERSION}"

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
# libgcc, libc e libstdc++ para cada variante de biblioteca que lista, e o Spike roda.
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
    echo "clang     $(clang-format --version), $(clang-tidy --version | grep -m 1 version)"; \
    echo "rust      $(cargo --version), $(cargo fmt --version), $(cargo clippy --version)"; \
    echo "cargo     $(cargo audit --version), $(cargo deny --version)"

WORKDIR /workspace
