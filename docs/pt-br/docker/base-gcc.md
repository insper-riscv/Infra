# base-gcc

`ghcr.io/<organização>/base-gcc` contém o GCC RISC-V, o GDB (com Python e Guile) e o OpenOCD, sem biblioteca C, em `/opt/riscv-foundation/riscv32-elf`. A [`base-picolibc`](base-picolibc.md) é compilada com ele, e a [`ci-elf`](ci-elf.md) copia as duas. A visão geral das imagens está em [README.md](README.md), e o passo a passo de construir o GCC à mão está em [GCC_SETUP.md](../manual/GCC_SETUP.md).

## 1. O que contém

| Item | Detalhe |
| :--- | :--- |
| binutils | o assembler, o linker e o arquivador para o alvo `riscv32-unknown-elf` |
| GCC RISC-V | alvo `riscv32-unknown-elf`, front ends C e C++, com as variantes de biblioteca da seção 1.1 |
| libgcc | a biblioteca de apoio do compilador, construída com esse compilador |
| GDB | o depurador para o alvo `riscv32-unknown-elf`, com Python e Guile embutidos, o simulador RISC-V da árvore do GDB e os dois scripts que ele instala, descritos na seção 1.3 |
| OpenOCD | o servidor de depuração on-chip, com o alvo RISC-V e os adaptadores da seção 1.4 |
| `/opt/riscv-foundation/riscv32-elf/.tag` | duas linhas. A primeira é o commit do `riscv-gnu-toolchain` de que a instalação foi construída, e a segunda é a versão do GCC que o commit traz (com `-dev` quando o `gcc` dele não é uma release), a data da release (a data do commit quando não é uma release com nome de data), o commit curto, a versão do GDB com as versões do Python, do `uv` que o instalou e do Guile embutidos, e o número de variantes de biblioteca (`16.1.0 2026-10-29 (317ee3d), gdb 17.2 (python 3.14.10, uv 0.13.13, guile 3.0.11), 384 variants`) |
| `/opt/riscv-foundation/riscv32-elf/.openocd.tag` | duas linhas, o commit do OpenOCD e a versão que ele imprime em `openocd --version` |

### 1.1. Variantes

| Base e ponto flutuante | `-march` de RV32 (cada um sem multiplicação, `_zmmul` e `m`), e os mesmos três com o prefixo `rv64` | `-mabi` de RV32 | `-mabi` de RV64 |
| :--- | :--- | :--- | :--- |
| I, sem ponto flutuante | `rv32i`, `rv32i_zmmul`, `rv32im` | `ilp32` | `lp64` |
| I com F | `rv32if`, `rv32if_zmmul`, `rv32imf` | `ilp32`, `ilp32f` | `lp64`, `lp64f` |
| I com F e D | `rv32ifd`, `rv32ifd_zmmul`, `rv32imfd` | `ilp32`, `ilp32f`, `ilp32d` | `lp64`, `lp64f`, `lp64d` |
| E, sem ponto flutuante | `rv32e`, `rv32e_zmmul`, `rv32em` | `ilp32e` | `lp64e` |
| E com F | `rv32ef`, `rv32ef_zmmul`, `rv32emf` | `ilp32e` | `lp64e` |

`_zmmul` é multiplicação em hardware e divisão em software, `m` é as duas em hardware, e o nome sem nenhum dos dois tem as duas em software. O RV32E e o RV64E permitem só o ABI `ilp32e` e `lp64e` (soft-float, então `float` passa em registradores inteiros mesmo com F), e esses ABIs não suportam o D, então não há variante E com D. Os ABIs hard-float (`ilp32f`, `ilp32d`, `lp64f` e `lp64d`) existem só para o I. A extensão Q não tem ABI nem em RV32 nem em RV64, então não tem variante.

As 24 combinações de base, multiplicação, ponto flutuante e ABI de cada largura são construídas cada uma sem ou com mais três escolhas, o que dá 24 × 2 × 2 × 2 = 192 variantes por largura e 384 no total, com `rv32i/ilp32` como padrão (a raiz do diretório de bibliotecas). O `scripts/gcc-multilib.sh` lista as duas larguras, `--width 32` ou `--width 64` lista uma só, e `--count` imprime quantas variantes a lista tem.

| Eixo | Escolhas |
| :--- | :--- |
| Largura | RV32, RV64 |
| Base | I, E |
| Multiplicação | nenhuma, Zmmul, M |
| Ponto flutuante | nenhum, F, F e D (D não com E) |
| A | sem, com (instruções atômicas) |
| C | sem, com (instruções compactas) |
| B | sem, com o grupo Zba, Zbb e Zbs juntos |

O nome de uma variante acrescenta as letras `a` e `c` e o sufixo `_zba_zbb_zbs` ao nome da combinação de base, então `rv32im` gera `rv32im`, `rv32ima`, `rv32imc`, `rv32imac` e as quatro com `_zba_zbb_zbs`, e `rv64im` gera as oito correspondentes de RV64.

Como o compilador escolhe entre as variantes está na seção 3 de [base-picolibc.md](base-picolibc.md). A `libgcc` é construída para cada variante nesta imagem; a `ci-elf` mantém, no conjunto `default`, só a da `rv32i/ilp32` e gera as outras sob demanda com o [`libs-build`](libs-build.md). O compilador escreve os nomes das variantes de forma normalizada, que a seção 2.4 desse documento descreve, e `-print-multi-lib` os lista.

O compilador é configurado com `--with-isa-spec=20191213`, e as bibliotecas do alvo são compiladas com `-Os` e o modelo de código `medlow`, com `-mcmodel=medany` acrescentado automaticamente para os ABIs `lp64*`. O build instala o binutils e o primeiro compilador da configuração da picolibc, e depois constrói a libgcc com ele; o segundo estágio do `riscv-gnu-toolchain`, que refaria o compilador e a libgcc contra a picolibc, não é executado. O `cc1` liga com `libmpc3` e `libmpfr6`, instaladas na `ci-elf`. A imagem não tem biblioteca C nem libstdc++, que vêm da `base-picolibc` (32 bits) e da `base-picolibc-rv64` (64 bits). Os executáveis se chamam `riscv32-unknown-elf-*`, sem conflito com o `gcc` do host.

### 1.2. Patch no libgcc

A imagem leva um patch no `libgcc/config/riscv/save-restore.S` do GCC (`docker/base/gcc/patches/riscv-rv64e-save-restore.patch`), aplicado ao código-fonte antes do `configure`. Esse arquivo tem as rotinas `__riscv_save_N` e `__riscv_restore_N` que o compilador chama com `-msave-restore`. O ramo de 64 bits salva e restaura de `s2` a `s11` sem testar a base E, que só tem `ra`, `s0` e `s1`, então o `libgcc` das variantes `rv64e/lp64e` não monta (`illegal operands 'sd s4,64(sp)'`). O patch dá ao ramo de 64 bits o tratamento que o de 32 bits já tem: na base E ele define só as rotinas de 0 a 2 (as únicas que o compilador chama, porque a máscara de registradores salvos não passa de `s1`), com `sd` e `ld` e quadros de 8, 16 e 24 bytes, múltiplos do alinhamento de pilha de 8 bytes do ABI `lp64e`.

O build falha com uma mensagem que cita o patch se ele deixar de aplicar. Isso indica que o GCC mudou o arquivo, e então é preciso conferir se a mudança já trata o RV64E e remover o patch.

### 1.3. GDB

O GDB vem do submódulo `gdb` do `riscv-gnu-toolchain` e é construído pela regra `stamps/build-gdb-picolibc` do Makefile dele, no mesmo prefixo e com o mesmo `configure` do binutils, com Python e Guile embutidos (seção 1.3.1) e com a `libexpat` (as descrições de alvo em XML) ligada estaticamente. Ele instala estes programas, com o prefixo `riscv32-unknown-elf-`, além dos seus arquivos de dados em `share/gdb`:

| Programa | Papel |
| :--- | :--- |
| `gdb` | depurador (breakpoints, execução passo a passo, leitura de registradores e memória) contra um alvo remoto, como o servidor GDB do OpenOCD (`target remote`), ou contra o simulador embutido (`target sim`), para as arquiteturas `riscv`, `riscv:rv32` e `riscv:rv64` |
| `run` | o simulador RISC-V da árvore do GDB, que executa um ELF RISC-V no host |
| `gdb-add-index` | script que acrescenta a um ELF o índice de símbolos que o `gdb` lê para carregá-lo mais rápido |
| `gstack` | script que imprime a pilha de chamadas de um processo pelo `gdb` |

O `gdb` liga dinamicamente `libncursesw6` e `libtinfo6`, da imagem base do Ubuntu, `libgmp10` e `libstdc++6`, instaladas na `ci-vhdl`, `libmpfr6` e a `libguile-3.0` (pacote `guile-3.0-libs`), instaladas na `ci-elf`, e a `libpython3.14` do Python do `uv` que a `ci-vhdl` instala em `/opt/uv/python`. O build falha se o `gdb` não roda, não aceita a arquitetura `riscv:rv32`, não lê um ELF `rv32im` compilado pelo GCC da imagem, não tem a versão gravada no `.tag`, ou se, num ambiente vazio (`env -i`), o Python ou o Guile embutidos não rodam ou não são as versões gravadas no `.tag` e pedidas nos argumentos de build.

#### 1.3.1. Python e Guile embutidos

O Python embutido é o mesmo da `ci-vhdl`. O estágio de build copia o `uv` da imagem oficial `ghcr.io/astral-sh/uv` e instala com ele o Python da série do `ARG PYTHON_VERSION` de `docker/ci/vhdl/Dockerfile` em `/opt/uv/python`, o caminho que a `ci-vhdl` usa. O `uv` mantém ali, ao lado do diretório da versão (`cpython-3.14.10-linux-<arquitetura>-gnu`), um link com o nome da série (`cpython-3.14-linux-<arquitetura>-gnu`) que aponta para a versão instalada. O GDB é configurado pelo diretório da série, com `--with-python=<série>/bin/python3`, `--with-python-libdir=<série>/lib` e o `rpath` da `libpython` em `<série>/lib`. O Python só existe no estágio de build; a imagem final, `FROM scratch`, leva apenas os arquivos do GDB, e na `ci-elf` o GDB usa o Python que vem da `ci-vhdl` no mesmo caminho.

Ao iniciar, o GDB passa à `libpython` o caminho `<série>/bin/python` como nome do programa, e a `libpython` resolve o link e acha a biblioteca padrão no diretório da versão instalada. Por isso o GDB roda Python num ambiente vazio, sem `PYTHONHOME` e sem `PATH`, e não depende do link `/usr/local/bin/python3`.

| Mudança no Python da `ci-vhdl` | Efeito no GDB | O que fazer |
| :--- | :--- | :--- |
| versão nova da mesma série (`3.14.10` para `3.14.11`) | o link da série passa a apontar para a versão nova, e o GDB a usa sem ser reconstruído | nada |
| série nova (`3.14` para `3.15`) | o link da série antiga deixa de existir e o build da `ci-elf` falha na conferência da série | o run agendado da `GCC image` reconstrói a imagem quando o rótulo `gdb.python` tem outra série; à mão, rodar a `GCC image` com `force` e depois a `CI images` com `from_level` igual a `elf` |

O Guile é o do Ubuntu da imagem base, o pacote `guile-<série>-dev` no build (série `3.0`, o argumento `GUILE_SERIES`), ligado como biblioteca compartilhada. A `ci-elf` instala o runtime da mesma série, o pacote `guile-3.0-libs`, com a `libguile` e os módulos Scheme dela, que a `libguile` acha pelos caminhos gravados nela, sem `GUILE_LOAD_PATH`.

### 1.4. OpenOCD

O OpenOCD é o oficial (`openocd-org/openocd`), em que o alvo RISC-V está em `src/target/riscv`, construído num estágio próprio e copiado para o mesmo prefixo: o executável `bin/openocd` e os scripts de configuração em `share/openocd`. O commit é o dado em `OPENOCD_COMMIT`; o workflow usa a ponta da branch `master`, em que todo commit passou pela revisão e pelo build do Gerrit do OpenOCD.

| Adaptador | Uso |
| :--- | :--- |
| `usb_blaster` | USB Blaster da Intel, das duas gerações (`usb_blaster lowlevel_driver ublast2` para a II) |
| `ftdi` | adaptadores baseados em FTDI (MPSSE) |
| `jtag_vpi` e `remote_bitbang` | JTAG por TCP, para depurar o processador simulado no GHDL e o Spike |
| `cmsis-dap` | CMSIS-DAP v1 (HID) e v2 (USB) |
| `jlink` | SEGGER J-Link |

Os demais adaptadores que essas bibliotecas permitem também entram, e `openocd -c 'adapter list' -c shutdown` os lista. O `jimtcl` (o interpretador Tcl do OpenOCD) é ligado estaticamente; o `openocd` liga dinamicamente `libusb-1.0-0`, `libftdi1-2`, `libhidapi-hidraw0` e `libjaylink0`, instaladas na `ci-elf`, e `libssl3`, `libm`, `libz` e `libudev1`, da imagem base. O build falha se o `openocd` não roda, não é o commit e a versão dados, ou não tem o alvo `riscv` e os adaptadores da tabela. O OpenOCD é distribuído sob a GPL-2.0-or-later.

## 2. Publicação

| Item | Valor |
| :--- | :--- |
| Receita | `docker/base/gcc/Dockerfile` |
| Workflow | `GCC image` |
| Tags | `<commit do GCC>` e `latest` |
| Rótulos | `riscv-gnu-toolchain.commit`, `riscv-gnu-toolchain.variants` (o número de variantes de biblioteca), `riscv-gnu-toolchain.gdb` (vazio nas imagens que o workflow publica, então a versão do GDB se lê no `.tag` da seção 1), `gdb.python`, `gdb.uv` e `gdb.guile` (as versões do Python, do `uv` e do Guile embutidos no GDB), `openocd.commit` e `openocd.version`, além dos `org.opencontainers.image.*` descritos no [README.md](README.md) |
| Agenda | todo dia, 03:00 UTC |
| Plataformas | `linux/amd64` e `linux/arm64` |

O GCC não tem release a seguir, então o run agendado usa o commit mais recente da branch `master` do `riscv-gnu-toolchain` em que o workflow `Build` dele passou, e constrói só se a imagem para esse commit não existe ou existe com outro número de variantes de biblioteca que o da receita. O `Build` do upstream leva horas, então esse commit costuma estar cerca de um dia atrás da ponta, e um commit ainda em execução é pulado, não esperado. Um commit cujo `Build` falhou ou foi cancelado também é pulado. O número de variantes de biblioteca fica num rótulo porque o commit sozinho não o diz: o run compara o rótulo da imagem do commit com o número que a receita constrói, e reconstrói o mesmo commit quando diferem. Pelo mesmo motivo, o run reconstrói o commit quando a série do rótulo `gdb.python` difere da série do Python da `ci-vhdl`. A versão do Python é a mais recente da série que o `uv` mais recente conhece (o workflow copia o binário `/uv` da imagem oficial e o roda no runner, porque essa imagem não tem shell nem uma libc que o `uv` reconheça), a do Guile é a do pacote do Ubuntu, e o OpenOCD é a ponta da branch `master` no momento do build. O `Picolibc image`, o `Glibc image` e o `CI images` seguem, como descreve a [visão geral das imagens](README.md).

## 3. Execução manual

| Campo | Significado |
| :--- | :--- |
| `commit` | o commit do `riscv-gnu-toolchain`; vazio, o mais recente cujo `Build` do upstream passou |
| `openocd_commit` | o commit do OpenOCD; vazio, a ponta da branch `master` |
| `ignore_ci` | sem `commit`, usa a ponta da branch padrão, qualquer que seja o resultado do CI dela |
| `force` | reconstrói e republica mesmo que a imagem desse commit já exista |

## 4. Construindo localmente

```bash
docker build -f docker/base/gcc/Dockerfile -t base-gcc \
  --build-arg RISCV_GNU_TOOLCHAIN_COMMIT="$(git ls-remote https://github.com/riscv-collab/riscv-gnu-toolchain HEAD | cut -f1)" \
  --build-arg PYTHON_VERSION="$(sed -n 's/^ARG PYTHON_VERSION=//p' docker/ci/vhdl/Dockerfile)" \
  --build-arg OPENOCD_COMMIT="$(git ls-remote https://github.com/openocd-org/openocd refs/heads/master | cut -f1)" .
```

O build leva de dezenas de minutos a mais de uma hora, conforme a máquina.

| Argumento | Padrão | Significado |
| :--- | :--- | :--- |
| `BASE_IMAGE` | `ubuntu:26.04` | imagem base (multi-arquitetura) |
| `RISCV_GNU_TOOLCHAIN_COMMIT` | nenhum | o commit do `riscv-gnu-toolchain` |
| `RISCV_GNU_TOOLCHAIN_RELEASE` | vazio | a release a que o commit pertence; uma release com nome de data dá a data da linha 2 do `.tag`, e sem ela vale a data do commit |
| `RISCV_GNU_TOOLCHAIN_GCC_VERSION` | vazio | a versão do GCC da linha 2 do `.tag`; vazio, lê o `BASE-VER` do GCC construído |
| `RISCV_GNU_TOOLCHAIN_GDB_VERSION` | vazio | a versão do GDB do rótulo `riscv-gnu-toolchain.gdb`; quando dado, o build falha se ela difere da versão do GDB construído; vazio, o rótulo fica vazio |
| `PYTHON_VERSION` | nenhum | o Python embutido no GDB, a série do `ARG PYTHON_VERSION` de `docker/ci/vhdl/Dockerfile` (`3.14`) ou uma versão completa dela (`3.14.10`), que vai no rótulo `gdb.python`; com a versão completa, o build falha se o Python instalado é outro |
| `UV_IMAGE` | `ghcr.io/astral-sh/uv:latest` | a imagem oficial do `uv` de onde o estágio de build copia o `uv` que instala esse Python |
| `UV_VERSION` | vazio | a versão do `uv` do rótulo `gdb.uv`; quando dada, o build falha se o `uv` copiado é outro |
| `GUILE_SERIES` | `3.0` | a série do Guile embutido no GDB, o pacote `guile-<série>-dev` do Ubuntu |
| `GUILE_VERSION` | vazio | a versão do Guile do rótulo `gdb.guile`; quando dada, o build falha se o Guile ligado é outro |
| `OPENOCD_COMMIT` | nenhum | o commit do OpenOCD, que vai no rótulo `openocd.commit` e na linha 1 do `.openocd.tag` |
| `OPENOCD_VERSION` | vazio | a versão do `configure.ac` desse commit (`0.12.0+dev`), para o rótulo `openocd.version`; quando dada, o build falha se o OpenOCD construído é outra |
| `MULTILIB` | a lista de `scripts/gcc-multilib.sh` (as 384 variantes) | as variantes, no formato da opção `--with-multilib-generator` do GCC |

---

Copyright 2026 Insper. Licenciado sob a [Apache License, Version 2.0](../../../LICENSE).
