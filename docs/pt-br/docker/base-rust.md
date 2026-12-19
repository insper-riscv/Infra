# base-rust

`ghcr.io/<organização>/base-rust` contém o toolchain do Rust para compilar, testar e depurar código bare-metal RV32, com as ferramentas do `cargo` que os guias da organização exigem, em `/opt/rust`. A [`ci-elf`](ci-elf.md) copia esse diretório e, no conjunto `default`, mantém só o alvo pré-compilado `riscv32i-unknown-none-elf`; os demais usam `-Zbuild-std` (seção 5 de [libs-build.md](libs-build.md)). A visão geral das imagens está em [README.md](README.md).

## 1. O que contém

| Item | Detalhe | Caminho |
| :--- | :--- | :--- |
| Toolchain | o `rustc`, o `cargo` e a `std` do host, da release estável, instalados pelo `rustup` com o perfil mínimo | `/opt/rust/rustup` (`RUSTUP_HOME`) |
| Componentes | `rustfmt`, `clippy`, `rust-src` e `llvm-tools` (`llvm-objdump`, `llvm-size`, `llvm-nm`, `llvm-objcopy` e os demais do LLVM do `rustc`) | `/opt/rust/rustup` |
| Alvos | `riscv32i-unknown-none-elf`, `riscv32im-unknown-none-elf`, `riscv32imc-unknown-none-elf`, `riscv32imac-unknown-none-elf` e `riscv32imafc-unknown-none-elf`, todos de tier 2, com a `core` e a `alloc` pré-compiladas | `/opt/rust/rustup` |
| `cargo-audit` | compilado com `cargo install --locked`, porque o projeto não publica checksum | `/opt/rust/cargo/bin` (`CARGO_HOME`) |
| `cargo-deny` | o executável da release, conferido pelo sha256 que o projeto publica | `/opt/rust/cargo/bin` |
| `cargo-binutils` | compilado com `cargo install --locked`; os subcomandos `cargo objdump`, `cargo size`, `cargo nm`, `cargo objcopy` e `cargo strip`, e os executáveis `rust-objdump`, `rust-size` e os demais, que chamam o `llvm-tools` | `/opt/rust/cargo/bin` |
| `rust-gdb` e `rust-lldb` | os scripts que vêm com o `rustc`, com os pretty-printers do Rust em `lib/rustlib/etc` do toolchain; o `rust-gdb` roda o GDB nomeado por `RUST_GDB` e o `rust-lldb`, o `lldb` do `PATH` | `/opt/rust/cargo/bin` |
| `/opt/rust/.tag` | quatro linhas, uma para a versão do `rustc`, uma para a do `cargo-audit`, uma para a do `cargo-deny` e uma para a do `cargo-binutils` | `/opt/rust` |

O `RUSTUP_HOME` é legível por qualquer usuário. O `CARGO_HOME` também é gravável, para o `cargo` guardar nele o índice e as dependências que baixa, menos o `bin`, que só o `root` altera. A imagem não tem sistema de arquivos além de `/opt/rust`, então quem a copia define `RUSTUP_HOME=/opt/rust/rustup`, `CARGO_HOME=/opt/rust/cargo` e põe `/opt/rust/cargo/bin` no `PATH`.

### 1.1. Depuração

Os pretty-printers do `rust-gdb` são scripts Python, então o GDB que `RUST_GDB` nomeia precisa ter Python embutido para mostrar `Vec`, `String`, `Option` e os demais tipos da `std` de forma legível; sem Python, o `rust-gdb` abre o GDB e mostra os tipos como estruturas cruas. A `ci-elf` aponta `RUST_GDB` para o `riscv32-unknown-elf-gdb` da [`base-gcc`](base-gcc.md). O build desta imagem confere a carga dos pretty-printers com o `gdb` do Ubuntu, que tem Python, num programa do host.

Um programa do host carrega os pretty-printers sozinho, pela seção `.debug_gdb_scripts` que o `rustc` grava nele. Um ELF dos alvos `*-unknown-none-elf` não tem essa seção, então, num GDB com Python, os pretty-printers são carregados pelo script que vem com o toolchain:

```bash
rust-gdb -ex "source $(rustc --print sysroot)/lib/rustlib/etc/gdb_load_rust_pretty_printers.py" programa.elf
```

O `rust-lldb` precisa de um `lldb` no `PATH`, que esta imagem e a `ci-elf` não têm (seção 4).

### 1.2. RV32E

Os alvos `riscv32e-unknown-none-elf`, `riscv32em-unknown-none-elf` e `riscv32emc-unknown-none-elf` são de tier 3, então o `rustup` não tem a `core` deles pré-compilada. O `rust-src` da imagem permite compilá-la junto com o projeto, no próprio toolchain estável:

```bash
RUSTC_BOOTSTRAP=1 cargo build --release -Z build-std=core --target riscv32em-unknown-none-elf
```

O `RUSTC_BOOTSTRAP=1` libera no estável a opção instável `-Z build-std`, sem garantia de que ela continue igual entre versões. O toolchain nightly, que a aceita sem essa variável, acrescentaria 666 MB à imagem.

## 2. Publicação

| Item | Valor |
| :--- | :--- |
| Receita | `docker/base/rust/Dockerfile` |
| Workflow | `Rust image` |
| Tags | `<rustc>-<hash>` e `latest`, em que `<hash>` são os 7 primeiros caracteres do sha256 das versões do `cargo-audit`, do `cargo-deny` e do `cargo-binutils` (`1.100.1-5084c4a`) |
| Rótulos | `rust.version`, `cargo-audit.version`, `cargo-deny.version` e `cargo-binutils.version`, além dos `org.opencontainers.image.*` descritos no [README.md](README.md) |
| Agenda | todo dia, 03:00 UTC |
| Plataformas | `linux/amd64` e `linux/arm64` |

O run agendado resolve a release estável mais recente do Rust (o `channel-rust-stable.toml` de `static.rust-lang.org`) e de cada ferramenta, e constrói só quando a tag dessa combinação ainda não existe. O `plan-elf` do `CI images` lê os rótulos da `base-rust:latest`, calcula a mesma tag e a põe na combinação da `ci-elf`.

## 3. Execução manual

| Campo | Significado |
| :--- | :--- |
| `rust` | a versão do Rust (`X.Y.Z`); vazio, a estável mais recente |
| `cargo_audit`, `cargo_deny` e `cargo_binutils` | a versão de cada ferramenta (`X.Y.Z`); vazio, a release mais recente |
| `force` | reconstrói e republica mesmo que a imagem dessas versões já exista |

## 4. O que fica de fora

| Item | Custo medido (`linux/amd64`) | Motivo |
| :--- | :--- | :--- |
| `cargo-expand` | 12 MB, 20 s de compilação | só mostra o código depois das macros, útil no desenvolvimento e não no CI |
| `cargo-bloat` | 2 MB, 7 s de compilação | mede o tamanho por função; o `cargo size` e o `cargo nm` do `cargo-binutils` cobrem o CI |
| `probe-rs` (`probe-rs-tools`) | 45 MB (`probe-rs`, `cargo-flash` e `cargo-embed`), 82 s de compilação, e a `libudev-dev` no build | servidor GDB e DAP para sondas JTAG; o fluxo de placa do projeto usa o USB-Blaster pelo Quartus, que o `probe-rs` não suporta |
| `lldb` do Ubuntu | 33 MB de pacotes na `ci-elf`, além do LLVM que o `clang-tidy` já traz | o `rust-gdb` com o GDB RISC-V já cobre a depuração |

## 5. Construindo localmente

```bash
docker buildx build --platform linux/amd64,linux/arm64 -f docker/base/rust/Dockerfile -t base-rust .
```

| Argumento | Padrão | Significado |
| :--- | :--- | :--- |
| `BASE_IMAGE` | `ubuntu:26.04` | imagem base do estágio de build (multi-arquitetura) |
| `RUST_TOOLCHAIN` | `stable` | o toolchain que o `rustup` instala (`stable` ou `X.Y.Z`) |
| `CARGO_AUDIT_VERSION` | `latest` (a release mais recente, resolvida no build) | versão do `cargo-audit` |
| `CARGO_DENY_VERSION` | `latest` (a release mais recente, resolvida no build) | versão do `cargo-deny` |
| `CARGO_BINUTILS_VERSION` | `latest` (a release mais recente, resolvida no build) | versão do `cargo-binutils` |

O build falha, antes de publicar, se uma ferramenta não roda, se um crate `no_std` não compila e liga para `riscv32i-unknown-none-elf` e `riscv32im-unknown-none-elf`, ou se o `rust-gdb` não carrega os pretty-printers.

---

Copyright 2026 Insper. Licenciado sob a [Apache License, Version 2.0](../../../LICENSE).
