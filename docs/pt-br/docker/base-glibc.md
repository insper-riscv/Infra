# base-glibc

`ghcr.io/<organização>/base-glibc` contém o GCC de Linux do `riscv-gnu-toolchain` (o alvo `make linux`) com a glibc, os cabeçalhos do kernel e a `libstdc++` ligada à glibc, sob `/opt/riscv-foundation/riscv-linux`. É um compilador à parte do GCC bare-metal da [`base-gcc`](base-gcc.md), com prefixo próprio, e não altera a `base-gcc` nem a [`base-picolibc`](base-picolibc.md). A visão geral das imagens está em [README.md](README.md).

## 1. O que contém

| Item | Detalhe |
| :--- | :--- |
| Binutils e GCC | `riscv64-unknown-linux-gnu-*` (`gcc`, `g++`, `as`, `ld`, `readelf` e os demais), com C e C++ |
| glibc | construída pelo GCC do próprio prefixo, uma vez para cada variante (seção 2), instalada no sysroot `/opt/riscv-foundation/riscv-linux/sysroot` |
| Cabeçalhos do kernel | os de `linux-headers/include` do `riscv-gnu-toolchain`, no sysroot, em `usr/include` |
| `libstdc++`, `libsupc++` e `libgcc` | do mesmo GCC, ligadas à glibc, estáticas e compartilhadas, mais os cabeçalhos de C++ em `riscv64-unknown-linux-gnu/include/c++/<versão do GCC>` |

O arquivo `/opt/riscv-foundation/riscv-linux/.glibc.tag` tem duas linhas. A primeira é o commit do `riscv-gnu-toolchain`, e a segunda tem as versões do GCC, da glibc e dos cabeçalhos do kernel e o número de variantes (`gcc 16.1.0, glibc 2.44, linux-headers 6.16, 4 variants`).

O GCC, a glibc e os cabeçalhos saem todos do mesmo commit do `riscv-gnu-toolchain`, o mesmo do rótulo `riscv-gnu-toolchain.commit` da `base-gcc`, então a versão do GCC de Linux é a do GCC bare-metal. Não há patch.

## 2. Variantes

O compilador é um só, multilib, com o triplo `riscv64-unknown-linux-gnu`, e escolhe a variante por `-march` e `-mabi`. Uma variante RV32 usa o mesmo `riscv64-unknown-linux-gnu-gcc` com `-march=rv32...`, e o ELF sai de 32 bits.

| `-march` | `-mabi` | Diretório no sysroot | Interpretador do programa dinâmico | Kernel mínimo da glibc |
| :--- | :--- | :--- | :--- | :--- |
| `rv32imac` | `ilp32` | `lib32/ilp32` | `/lib/ld-linux-riscv32-ilp32.so.1` | 5.4 |
| `rv32imafdc` (`rv32gc`) | `ilp32d` | `lib32/ilp32d` | `/lib/ld-linux-riscv32-ilp32d.so.1` | 5.4 |
| `rv64imac` | `lp64` | `lib64/lp64` | `/lib/ld-linux-riscv64-lp64.so.1` | 4.15 |
| `rv64imafdc` (`rv64gc`) | `lp64d` | `lib64/lp64d` | `/lib/ld-linux-riscv64-lp64d.so.1` | 4.15 |

O conjunto é o do próprio `riscv-gnu-toolchain`. O GCC de Linux não aceita `--with-multilib-generator` (só o de ELF aceita), então não há como escolher outras variantes sem mudar o fonte. A glibc de RV32 só tem os ABIs `ilp32` e `ilp32d` (os `LIBC_SLIBDIR_RTLDDIR` de `sysdeps/unix/sysv/linux/riscv/configure.ac` listam só esses dois), e a de RV64 só `lp64` e `lp64d`. O padrão do compilador é `rv64gc` com `lp64d`.

A versão da glibc, `2.44`, vem de `version.h` do submódulo `glibc`, e a dos cabeçalhos do kernel, `6.16`, de `linux-headers/include/linux/version.h`. O kernel mínimo de cada largura é o `arch_minimum_kernel` do `configure.ac` da glibc, e o build usa `--enable-kernel=3.0.0`, abaixo desse mínimo, então vale o da arquitetura.

## 3. Verificação do build

O `Dockerfile` falha antes de publicar se o compilador não lista as quatro variantes, ou se um programa C e um C++ (com `std::vector`, `std::map` e uma exceção) não compilam e ligam, estáticos e dinâmicos, para cada uma. O script é `docker/base/glibc/smoke.sh`, e confere também a classe, a máquina, o ABI de ponto flutuante e o interpretador de cada ELF. Nenhum programa é executado, porque a execução depende do Linux em RV32 e RV64.

## 4. Tamanho e tempo

Medidos com o commit `317ee3d` do `riscv-gnu-toolchain`, num build de 28 núcleos (estação compartilhada com outros jobs).

| Item | Valor |
| :--- | :--- |
| Tempo do build | 1128 s (cerca de 19 minutos) |
| Prefixo, sem remover símbolos | 2,7 GB |
| Prefixo, com os programas do host sem símbolos | 744 MB |
| Sysroot (glibc e cabeçalhos) | 213 MB |
| `libexec` (`cc1`, `cc1plus` e o `lto`) | 204 MB |
| `bin` | 108 MB |
| `riscv64-unknown-linux-gnu` (`libstdc++` e cabeçalhos C++) | 120 MB |
| `lib` (`libgcc` e cabeçalhos do GCC) | 85 MB |

Um programa C++ estático com contêiner e exceção tem cerca de 2 MB em RV64.

## 5. Publicação

| Item | Valor |
| :--- | :--- |
| Receita | `docker/base/glibc/Dockerfile` |
| Imagem | `base-glibc` |
| Tags | `<commit do riscv-gnu-toolchain>` e `latest` |
| Rótulos | `riscv-gnu-toolchain.commit`, `glibc.gcc`, `glibc.version` e `glibc.linux-headers`, além dos `org.opencontainers.image.*` descritos no [README.md](README.md) |
| Plataformas | `linux/amd64` e `linux/arm64`, cada uma construída no runner nativo, porque o resultado inclui o compilador, que é um programa do host |

## 6. Construindo localmente

```bash
docker build -f docker/base/glibc/Dockerfile -t base-glibc \
  --build-arg RISCV_GNU_TOOLCHAIN_COMMIT="$(docker image inspect base-gcc --format '{{index .Config.Labels "riscv-gnu-toolchain.commit"}}')" .
```

| Argumento | Padrão | Significado |
| :--- | :--- | :--- |
| `BASE_IMAGE` | `ubuntu:26.04` | imagem base |
| `RISCV_GNU_TOOLCHAIN_COMMIT` | nenhum | o commit do `riscv-gnu-toolchain` a compilar |
| `PREFIX` | `/opt/riscv-foundation/riscv-linux` | o prefixo da instalação, que o sysroot grava |
| `GCC_VERSION`, `GLIBC_VERSION` e `LINUX_HEADERS_VERSION` | vazios | quando dados, o build falha se a versão construída é outra, e vão nos rótulos |

## 7. Uso

```bash
export PATH=/opt/riscv-foundation/riscv-linux/bin:$PATH
riscv64-unknown-linux-gnu-g++ -march=rv32gc -mabi=ilp32d -static -o app app.cpp   # RV32, estático
riscv64-unknown-linux-gnu-g++ -march=rv64gc -mabi=lp64d -o app app.cpp            # RV64, dinâmico
```

Um programa dinâmico precisa, no destino, da glibc da variante em `/lib` (o interpretador da seção 2) e de `libstdc++.so.6`, `libgcc_s.so.1`, `libm.so.6` e `libc.so.6`, que estão no sysroot.

---

Copyright 2026 Insper. Licenciado sob a [Apache License, Version 2.0](../../../LICENSE).
