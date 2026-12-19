# ci-elf

`ghcr.io/<organização>/ci-elf` é o nível 2 das imagens de CI, com o que gera e roda um ELF, isto é, o que compila assembly e C. Ela é a [`ci-vhdl`](ci-vhdl.md) mais o GCC RISC-V com a picolibc e a libstdc++ ([`base-gcc`](base-gcc.md)), o GCC de Linux com a glibc ([`base-glibc`](base-glibc.md)), o Spike ([`base-spike`](base-spike.md)), o Rust ([`base-rust`](base-rust.md)), o `clang`, o `clang-format` e o `clang-tidy`. As imagens [`ci-act4`](ci-act4.md) e seguintes são construídas sobre ela. A visão geral das imagens está em [README.md](README.md).

A imagem traz a `libc`, a `libstdc++` e a `libgcc` prontas só da variante `rv32i/ilp32`. As de qualquer outra variante, RV64 inclusive, são geradas sob demanda pelo [`libs-build`](libs-build.md), em cerca de 2 minutos. O `riscv-tools` chama o gerador sozinho no `compile` (ou no `build-libs`) e guarda o resultado em `build/libs` no projeto, então só a primeira compilação de cada variante paga esse tempo.

## 1. O que acrescenta à ci-vhdl

| Componente | Detalhe | Caminho |
| :--- | :--- | :--- |
| GCC RISC-V | alvo `riscv32-unknown-elf`, com as 384 variantes de biblioteca (192 de RV32 e 192 de RV64) da [`base-gcc`](base-gcc.md); com `LIBS_SET` `default` ou `none`, a `libgcc` e os `crt` ficam só na variante `rv32i/ilp32`, e os das outras saem do [`libs-build`](libs-build.md) | `/opt/riscv-foundation/riscv32-elf` |
| GDB | o `riscv32-unknown-elf-gdb` da `base-gcc`, com Python e Guile embutidos; o Python é o do `uv` que a `ci-vhdl` instala, ligado pelo diretório da série (seção 1.3.1 de [base-gcc.md](base-gcc.md)) | `/opt/riscv-foundation/riscv32-elf/bin` |
| OpenOCD | o `openocd` da `base-gcc`, com o alvo RISC-V e os adaptadores da seção 1.4 de [base-gcc.md](base-gcc.md) | `/opt/riscv-foundation/riscv32-elf/bin` e `share/openocd` |
| GCC de Linux | o `riscv64-unknown-linux-gnu-gcc` com a glibc e a libstdc++ da [`base-glibc`](base-glibc.md), quando ela está publicada | `/opt/riscv-foundation/riscv-linux` |
| `guile-3.0-libs` | o runtime do Guile que o GDB embute (a `libguile` e os módulos Scheme dela), da série com que a `base-gcc` o construiu | `/usr/lib` e `/usr/share/guile` |
| picolibc e libstdc++ | as bibliotecas C e C++ desse GCC, vindas da `base-picolibc` (variantes de 32 bits) e da `base-picolibc-rv64` (variantes de 64 bits), só para as variantes do conjunto pré-compilado (`.libs-set` e `.libs-set-rv64`, seção 2.5 de [base-picolibc.md](base-picolibc.md)). No conjunto `default`, é a `rv32i/ilp32`, e a imagem de 64 bits não traz biblioteca. Os diretórios de biblioteca das duas imagens não se sobrepõem, e os arquivos que as duas têm (cabeçalhos, specs e scripts de ligação) são idênticos | `/opt/riscv-foundation/riscv32-elf` |
| `libs-build` | o comando que gera as outras variantes sob demanda ([libs-build.md](libs-build.md)), com a árvore reduzida do GCC e o fonte da picolibc que a `base-picolibc` deixa em `libs-src` | `/usr/local/bin/libs-build` e `/opt/riscv-foundation/riscv32-elf/libs-src` |
| Pacotes de host do `libs-build` | `build-essential`, `libmpc-dev`, `libmpfr-dev`, `libgmp-dev`, `zlib1g-dev`, `gawk`, `bison`, `flex` e `texinfo`, e o `meson` e o `ninja` numa instalação à parte do `uv`, com os dois comandos em `/usr/local/bin` | `/usr`, `/opt/libs-build` |
| Spike | o `spike` com o módulo de depuração em `0x70000000` e, quando a [`base-spike`](base-spike.md) o traz, o `spike-debug` com ele em `0x0`, para depurar com o OpenOCD | `/opt/riscv-foundation/spike` |
| Suíte de depuração | a pasta `debug` do `riscv-tests` e o `riscv-test-env`, com `pexpect`, `ptyprocess` e `PyYAML` no `python3` da imagem, e o `netcat-openbsd` (seção 1.1) | `/opt/riscv-tests` |
| Decodificadores de trace | o `etrace-model`, o `etrace-decode` e o `nexrv`, independentes dos decodificadores do projeto (seção 1.2) | `/opt/riscv-trace`, com `bin` no `PATH` |
| `device-tree-compiler` | o `dtc`, que o Spike chama para montar a device tree | `/usr/bin` |
| `libmpc3` e `libmpfr6` | as bibliotecas que o `cc1` do GCC RISC-V liga, do Ubuntu | `/usr/lib` |
| `clang-format` e `clang-tidy` | os do LLVM que o Ubuntu 26.04 empacota, para conferir código C e C++ | `/usr/bin` |
| `clang` e `libclang` | do mesmo LLVM: o `clang` compila o C dos crates `-sys` para o host e para o RV32, e a `libclang` é a biblioteca que o `bindgen` carrega para gerar as ligações | `/usr/bin`, `/usr/lib` |
| Rust | o diretório da [`base-rust`](base-rust.md): o toolchain estável com `rustfmt`, `clippy`, `rust-src`, `llvm-tools` e, no conjunto `default`, só o alvo `riscv32i-unknown-none-elf` pré-compilado (os demais alvos usam `-Zbuild-std`, seção 5 de [libs-build.md](libs-build.md)), o `cargo-audit`, o `cargo-deny`, o `cargo-binutils` e os scripts `rust-gdb` e `rust-lldb`. O `CARGO_HOME` é gravável por qualquer usuário, para o índice e as dependências que o `cargo` baixa, menos o `bin` | `/opt/rust` (`RUSTUP_HOME` em `/opt/rust/rustup`, `CARGO_HOME` em `/opt/rust/cargo`) |

O GCC, o GCC de Linux, o GDB, o OpenOCD, a picolibc, o Spike e o Rust já estão no `PATH`, e `RUST_GDB=riscv32-unknown-elf-gdb` faz o `rust-gdb` abrir o GDB RISC-V da `base-gcc` com os pretty-printers do Rust (eles exigem um GDB com Python). Os executáveis do GCC RISC-V têm os nomes `riscv32-unknown-elf-*`, então não conflitam com o `gcc` do host que vem da `ci-vhdl`.

A segunda linha de `/opt/riscv-foundation/riscv32-elf/.tag` termina em `384 variants, libgcc for <n> RV32 and <m> RV64`. O primeiro número é o de variantes que o compilador conhece, e os outros dois contam as `libgcc.a` que a imagem tem, `1` e `0` com o `LIBS_SET` `default`. Pedir ao GCC a `libgcc` de uma variante que a imagem não tem não dá erro, porque ele devolve a de `rv32i/ilp32`, inclusive para `rv64`. A biblioteca certa sai do [`libs-build`](libs-build.md).

### 1.1. Suíte de depuração

A suíte compila programas, sobe o Spike e o OpenOCD e depura com o GDB. Ela precisa do `spike-debug`, porque a ROM do módulo de depuração do Spike só funciona no endereço `0x0`, e escreve no diretório atual, então roda numa cópia.

```bash
cp -a /opt/riscv-tests /tmp/riscv-tests && cd /tmp/riscv-tests/debug
./gdbserver.py targets/RISC-V/spike32.py --sim_cmd spike-debug
```

No alvo `spike32`, dois testes não passam: `FreeRtosTest`, em que o OpenOCD recusa o alvo na lista de compatibilidade do FreeRTOS, e `UnavailableHaltedTest`, que estoura o tempo ao ler os CSRs expostos. O `gdbserver.py` compila com `/opt/riscv-tests/gcc`, que define `NULL` para o programa de *semihosting*, e depura com o `riscv32-unknown-elf-gdb`; as duas variáveis já vêm no ambiente da imagem.

### 1.2. Decodificadores de trace

Cada um confere o decodificador do projeto contra uma segunda implementação.

| Comando | Origem | Cobre | Não cobre |
| :--- | :--- | :--- | :--- |
| `etrace-model` | modelo de referência em Python da especificação `E-Trace` (BSD-2-Clause) | algoritmo base de instruções; o `data_decoder_model.py`, ao lado, decodifica o trace de dados | retorno implícito, preditor de desvios e cache de destinos |
| `etrace-decode` | exemplo `simple` do `riscv-etrace` do FZI (Apache-2.0), em Rust, com pacotes no formato SMI | endereço completo e diferencial, salto inferível em sequência, retorno implícito e pacote de apoio | preditor de desvios, cache de destinos e trace de dados |
| `nexrv` | código de referência em C da `N-Trace` (licença permissiva da IAR no cabeçalho dos fontes) | codificação, decodificação, conversão e comparação da `N-Trace` | |

## 2. Publicação

| Item | Valor |
| :--- | :--- |
| Receita | `docker/ci/elf/Dockerfile` |
| Workflow | `CI images`, jobs `plan-elf` e `elf` |
| Tags | `latest`, `sha-<commit do Infra>` e `vhdl-<12 do digest>-gcc-<nome>-picolibc-<nome>-spike-<nome>-variants-<N>-rust-<tag da base-rust>`, em que `<N>` é o número de variantes de biblioteca do GCC e a tag da `base-rust` é a versão do `rustc` seguida de um hash das versões das ferramentas do `cargo`. Com a `base-glibc`, a tag ganha `-g<6 últimos do digest>`, e com um `LIBS_SET` diferente de `default`, `-<LIBS_SET>` |
| Rótulos | `riscv-gnu-toolchain.commit`, `picolibc.commit` e `riscv-isa-sim.commit`; `rust.version`, `cargo-audit.version`, `cargo-deny.version` e `cargo-binutils.version`, copiados dos rótulos da `base-rust`; e os da `ci-vhdl`, herdados |
| Agenda | no mesmo run da `ci-vhdl`, logo depois dela: todo dia, 03:00 UTC, e quando `GCC image`, `Picolibc image`, `Spike image`, `Rust image` ou `Glibc image` termina |

A picolibc é a `base-picolibc` e a `base-picolibc-rv64` mais recentes. O workflow só monta quando essas duas imagens foram compiladas com a `base-gcc` mais recente; se uma `GCC image` ou uma `Picolibc image` está em execução, ele espera.

O Rust é a `base-rust:latest`, que segue a release estável mais recente do Rust e de cada ferramenta. O `plan-elf` lê as versões dos rótulos dela e põe a tag dela na combinação, então um Rust ou uma ferramenta nova gera uma combinação nova, o que também reconstrói os níveis de cima. O `clang`, o `clang-format` e o `clang-tidy` seguem os pacotes do Ubuntu, como os demais pacotes.

Antes de publicar, o workflow confere que os commits deixados na imagem (os arquivos `.tag`) são os fixados, que o GCC compila com a picolibc, que ele tem uma libgcc para cada variante de biblioteca que lista (só quando a imagem guarda todas, como descreve a seção 1) e uma libc e uma libstdc++ para cada variante do conjunto pré-compilado, que o `libs-build --check` configura a libstdc++ contra a árvore reduzida do GCC, que o Spike não coloca o módulo de depuração no endereço `0` e que o `.tag` de `/opt/rust` tem as versões dos rótulos da `base-rust`. O `Dockerfile` também compila e liga um crate `no_std` para `riscv32i-unknown-none-elf` (exceto com `LIBS_SET=none`), constrói uma biblioteca com o `core` e o `alloc` por `-Zbuild-std`, compila um programa C para `rv64gc` e `rv32gc` quando traz o GCC de Linux e roda o `rust-gdb --version`. O próprio build falha se o GDB, num ambiente vazio (`env -i`), não roda Python, roda um Python de outra série que o `python3` da imagem, não roda Guile ou roda um Guile de outra série que a gravada no `.tag` da `base-gcc`, e se o OpenOCD não roda, não é a versão do `.openocd.tag` ou não tem o alvo `riscv` e os adaptadores `ftdi`, `usb_blaster`, `jtag_vpi`, `remote_bitbang`, `cmsis-dap` e `jlink`.

## 3. Execução manual

| Campo | Significado |
| :--- | :--- |
| `from_level` | o nível a partir do qual reconstruir (`vhdl`, `elf`, `act4` ou `devtools`): ele e os de cima são reconstruídos, os de baixo são reaproveitados |

## 4. Construindo localmente

```bash
docker build -f docker/ci/elf/Dockerfile -t ci-elf \
  --build-arg VHDL_IMAGE=ci-vhdl --build-arg GCC_IMAGE=base-gcc --build-arg PICOLIBC_IMAGE=base-picolibc \
  --build-arg PICOLIBC_RV64_IMAGE=base-picolibc-rv64 --build-arg SPIKE_IMAGE=base-spike --build-arg RUST_IMAGE=base-rust .
```

Para incluir o GCC de Linux, acrescente `--build-arg GLIBC_IMAGE=base-glibc`.

| Argumento | Padrão | Significado |
| :--- | :--- | :--- |
| `VHDL_IMAGE` | `ci-vhdl:latest` | o nível abaixo |
| `GCC_IMAGE` | `base-gcc:latest` | de onde vem o GCC |
| `PICOLIBC_IMAGE` | `base-picolibc:latest` | de onde vem a picolibc |
| `PICOLIBC_RV64_IMAGE` | `base-picolibc-rv64:latest` | de onde vêm as variantes de 64 bits da picolibc |
| `SPIKE_IMAGE` | `base-spike:latest` | de onde vem o Spike |
| `RUST_IMAGE` | `base-rust:latest` | de onde vem o Rust |
| `MESON_VERSION` e `NINJA_VERSION` | as versões fixadas na receita | o `meson` e o `ninja` do `libs-build` |
| `GLIBC_IMAGE` | `no-glibc` (estágio vazio) | de onde vem o GCC de Linux com a glibc (ver [base-glibc.md](base-glibc.md)), copiado para `/opt/riscv-foundation/riscv-linux`; o workflow passa a `base-glibc` pelo digest quando ela está publicada |
| `LIBS_SET` | `default` | o conjunto das imagens da picolibc; com `default` o Rust traz só o alvo `riscv32i-unknown-none-elf`, e com `none` nenhum |
| `RUST_TOOLCHAIN`, `CARGO_AUDIT_VERSION`, `CARGO_DENY_VERSION` e `CARGO_BINUTILS_VERSION` | vazios | as versões da `base-rust` copiada, para os rótulos; quando dadas, o build falha se o `.tag` de `/opt/rust` tem outra |
| `RISCV_TESTS_COMMIT` e `RISCV_TEST_ENV_COMMIT` | os commits fixados na receita | a suíte de depuração do `riscv-tests` e o `riscv-test-env` |
| `TRACE_SPEC_COMMIT`, `RISCV_ETRACE_COMMIT` e `NEXUS_TRACE_COMMIT` | os commits fixados na receita | as fontes do `etrace-model`, do `etrace-decode` e do `nexrv` |
| `PEXPECT_VERSION`, `PTYPROCESS_VERSION` e `PYYAML_VERSION` | as versões fixadas na receita | os módulos Python da suíte de depuração |

## 5. Verificando

```bash
docker run --rm ci-elf riscv32-unknown-elf-gcc --version
docker run --rm ci-elf riscv32-unknown-elf-gcc -print-multi-lib
docker run --rm ci-elf spike --help
docker run --rm ci-elf cargo clippy --version
docker run --rm ci-elf rustup target list --installed
docker run --rm ci-elf clang-tidy --version
docker run --rm ci-elf riscv32-unknown-elf-gdb -batch -ex "python import sys; print(sys.version)" -ex "guile (display (version)) (newline) (force-output)"
docker run --rm ci-elf openocd --version
docker run --rm -v "$PWD:/infra:ro" ci-elf uv run --no-project /infra/tests/isa_extensions.py
```

O último comando compila, para cada extensão da fase 1, um programa em C, C++ e Rust e confere no desmontado que a instrução foi gerada. Os casos estão em `tests/isa_extensions.toml`, e onde o compilador não gera a instrução o caso usa `asm` embutido e diz o motivo. O workflow `Libs build test` roda o mesmo comando.

O segundo comando imprime uma linha para cada variante de biblioteca da [`base-gcc`](base-gcc.md), e `cat /opt/riscv-foundation/riscv32-elf/.libs-set` as que a imagem traz pré-compiladas de 32 bits.

---

Copyright 2026 Insper. Licenciado sob a [Apache License, Version 2.0](../../../LICENSE).
