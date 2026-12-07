# ci-elf

`ghcr.io/<organização>/ci-elf` é o nível 2 das imagens de CI, com o que gera e roda um ELF, isto é, o que compila assembly e C. Ela é a [`ci-vhdl`](ci-vhdl.md) mais o GCC RISC-V com a picolibc e a libstdc++ ([`base-gcc`](base-gcc.md)), o Spike ([`base-spike`](base-spike.md)), o `clang-format`, o `clang-tidy` e o Rust com `rustfmt`, `clippy`, `cargo-audit` e `cargo-deny`. As imagens [`ci-act4`](ci-act4.md) e seguintes são construídas sobre ela. A visão geral das imagens está em [README.md](README.md).

## 1. O que acrescenta à ci-vhdl

| Componente | Detalhe | Caminho |
| :--- | :--- | :--- |
| GCC RISC-V | alvo `riscv32-unknown-elf`, com as 384 variantes de biblioteca (192 de RV32 e 192 de RV64) da [`base-gcc`](base-gcc.md) | `/opt/riscv-foundation/riscv32-elf` |
| picolibc e libstdc++ | as bibliotecas C e C++ desse GCC, vindas da `base-picolibc` (variantes de 32 bits) e da `base-picolibc-rv64` (variantes de 64 bits), compiladas com ele. Os diretórios de biblioteca das duas imagens não se sobrepõem, e os arquivos que as duas têm (cabeçalhos, specs e scripts de ligação) são idênticos | `/opt/riscv-foundation/riscv32-elf` |
| Spike | com o módulo de depuração em `0x70000000` | `/opt/riscv-foundation/spike` |
| `libmpc3` e `libmpfr6` | as bibliotecas que o `cc1` do GCC RISC-V liga, do Ubuntu | `/usr/lib` |
| `clang-format` e `clang-tidy` | os do LLVM que o Ubuntu 26.04 empacota, para conferir código C e C++ | `/usr/bin` |
| Rust | o toolchain estável instalado pelo `rustup` com o perfil mínimo mais `rustfmt` e `clippy`; o `CARGO_HOME` é gravável por qualquer usuário, para o índice e as dependências que o `cargo` baixa | `/opt/rust` (`RUSTUP_HOME` em `/opt/rust/rustup`, `CARGO_HOME` em `/opt/rust/cargo`) |
| `cargo-audit` e `cargo-deny` | o `cargo-deny` é o executável da release mais recente, conferido pelo sha256 publicado, e o `cargo-audit` é compilado com `cargo install --locked`; o `.tag` de `/opt/rust` tem uma linha para a versão do Rust, uma para a do `cargo-audit` e uma para a do `cargo-deny` | `/opt/rust/cargo/bin` |

O GCC, a picolibc, o Spike e o Rust já estão no `PATH`. Os executáveis do GCC RISC-V têm os nomes `riscv32-unknown-elf-*`, então não conflitam com o `gcc` do host que vem da `ci-vhdl`.

## 2. Publicação

| Item | Valor |
| :--- | :--- |
| Receita | `docker/ci/elf/Dockerfile` |
| Workflow | `CI images`, jobs `plan-elf` e `elf` |
| Tags | `latest`, `sha-<commit do Infra>` e `vhdl-<12 do digest>-gcc-<nome>-picolibc-<nome>-spike-<nome>-variants-<N>`, em que `<N>` é o número de variantes de biblioteca do GCC |
| Rótulos | `riscv-gnu-toolchain.commit`, `picolibc.commit` e `riscv-isa-sim.commit`; `rust.version`, `cargo-audit.version` e `cargo-deny.version`, que vêm do `Dockerfile`; e os da `ci-vhdl`, herdados |
| Agenda | no mesmo run da `ci-vhdl`, logo depois dela: todo dia, 03:00 UTC, e quando `GCC image`, `Picolibc image` ou `Spike image` termina |

A picolibc é a `base-picolibc` e a `base-picolibc-rv64` mais recentes. O workflow só monta quando essas duas imagens foram compiladas com a `base-gcc` mais recente; se uma `GCC image` ou uma `Picolibc image` está em execução, ele espera.

O Rust, o `cargo-audit` e o `cargo-deny` seguem a release estável mais recente de cada um, sem versão fixada. As versões ficam só nos rótulos, porque a tag de combinação está perto do limite de 128 caracteres; o `plan-elf` as compara com os rótulos da `ci-elf:latest` e constrói a imagem quando alguma difere, o que também reconstrói os níveis de cima. O `clang-format` e o `clang-tidy` seguem os pacotes do Ubuntu, como os demais pacotes.

Antes de publicar, o workflow confere que os commits deixados na imagem (os arquivos `.tag`) são os fixados, que o GCC compila com a picolibc, que ele tem uma libgcc, uma libc e uma libstdc++ para cada variante de biblioteca que lista e que o Spike não coloca o módulo de depuração no endereço `0`.

## 3. Execução manual

| Campo | Significado |
| :--- | :--- |
| `confirm` | o valor do secret `IMAGE_PUBLISH_SECRET` |
| `from_level` | o nível a partir do qual reconstruir (`vhdl`, `elf`, `act4` ou `devtools`): ele e os de cima são reconstruídos, os de baixo são reaproveitados |

## 4. Construindo localmente

```bash
docker build -f docker/ci/elf/Dockerfile -t ci-elf \
  --build-arg VHDL_IMAGE=ci-vhdl --build-arg GCC_IMAGE=base-gcc --build-arg PICOLIBC_IMAGE=base-picolibc \
  --build-arg PICOLIBC_RV64_IMAGE=base-picolibc-rv64 --build-arg SPIKE_IMAGE=base-spike .
```

| Argumento | Padrão | Significado |
| :--- | :--- | :--- |
| `VHDL_IMAGE` | `ci-vhdl:latest` | o nível abaixo |
| `GCC_IMAGE` | `base-gcc:latest` | de onde vem o GCC |
| `PICOLIBC_IMAGE` | `base-picolibc:latest` | de onde vem a picolibc |
| `PICOLIBC_RV64_IMAGE` | `base-picolibc-rv64:latest` | de onde vêm as variantes de 64 bits da picolibc |
| `SPIKE_IMAGE` | `base-spike:latest` | de onde vem o Spike |
| `RUST_TOOLCHAIN` | `stable` | toolchain do Rust que o `rustup` instala (`stable` ou `X.Y.Z`) |
| `CARGO_AUDIT_VERSION` | `latest` (a release mais recente, resolvida no build) | versão do `cargo-audit` |
| `CARGO_DENY_VERSION` | `latest` (a release mais recente, resolvida no build) | versão do `cargo-deny` |

## 5. Verificando

```bash
docker run --rm ci-elf riscv32-unknown-elf-gcc --version
docker run --rm ci-elf riscv32-unknown-elf-gcc -print-multi-lib
docker run --rm ci-elf spike --help
docker run --rm ci-elf cargo clippy --version
docker run --rm ci-elf clang-tidy --version
```

O segundo comando imprime uma linha para cada variante de biblioteca da [`base-gcc`](base-gcc.md).

---

Copyright 2026 Insper. Licenciado sob a [Apache License, Version 2.0](../../../LICENSE).
