# base-glibc

`ghcr.io/<organização>/base-glibc` contém o GCC de Linux do `riscv-gnu-toolchain` (o alvo `make linux`) com a glibc, os cabeçalhos do último release do kernel Linux e a `libstdc++` ligada à glibc, sob `/opt/riscv-foundation/riscv-linux`. É um compilador à parte do GCC bare-metal da [`base-gcc`](base-gcc.md), com prefixo próprio, e não altera a `base-gcc` nem a [`base-picolibc`](base-picolibc.md). A visão geral das imagens está em [README.md](README.md).

## 1. O que contém

| Item | Detalhe |
| :--- | :--- |
| Binutils e GCC | `riscv64-unknown-linux-gnu-*` (`gcc`, `g++`, `as`, `ld`, `readelf` e os demais), com C e C++ |
| glibc | construída pelo GCC do próprio prefixo, uma vez para cada variante (seção 2), instalada no sysroot `/opt/riscv-foundation/riscv-linux/sysroot` |
| Cabeçalhos do kernel | os do release de mainline `vX.Y` mais alto do kernel Linux, e não os `linux-headers` do `riscv-gnu-toolchain`, instalados para RISC-V no sysroot, em `usr/include` (seção 2.1) |
| `libstdc++`, `libsupc++` e `libgcc` | do mesmo GCC, ligadas à glibc, estáticas e compartilhadas, mais os cabeçalhos de C++ em `riscv64-unknown-linux-gnu/include/c++/<versão do GCC>` |

O arquivo `/opt/riscv-foundation/riscv-linux/.glibc.tag` tem três linhas. A primeira é o commit do `riscv-gnu-toolchain`, a segunda o commit da tag do kernel, e a terceira tem as versões do GCC, da glibc e dos cabeçalhos do kernel e o número de variantes (`gcc 16.1.0, glibc 2.44, linux-headers 7.3, 4 variants`).

O GCC e a glibc saem do mesmo commit do `riscv-gnu-toolchain`, o do rótulo `riscv-gnu-toolchain.commit` da `base-gcc`, então a versão do GCC de Linux é a do GCC bare-metal. Os cabeçalhos do kernel vêm do próprio kernel. Não há patch.

As bibliotecas das variantes da seção 2 vêm prontas na imagem. O [`libs-build`](libs-build.md) gera só as do GCC bare-metal.

## 2. Variantes

O compilador é um só, multilib, com o triplo `riscv64-unknown-linux-gnu`, e escolhe a variante por `-march` e `-mabi`. Uma variante RV32 usa o mesmo `riscv64-unknown-linux-gnu-gcc` com `-march=rv32...`, e o ELF sai de 32 bits.

| `-march` | `-mabi` | Diretório no sysroot | Interpretador do programa dinâmico | Kernel mínimo da glibc |
| :--- | :--- | :--- | :--- | :--- |
| `rv32imac` | `ilp32` | `lib32/ilp32` | `/lib/ld-linux-riscv32-ilp32.so.1` | 5.4 |
| `rv32imafdc` (`rv32gc`) | `ilp32d` | `lib32/ilp32d` | `/lib/ld-linux-riscv32-ilp32d.so.1` | 5.4 |
| `rv64imac` | `lp64` | `lib64/lp64` | `/lib/ld-linux-riscv64-lp64.so.1` | 4.15 |
| `rv64imafdc` (`rv64gc`) | `lp64d` | `lib64/lp64d` | `/lib/ld-linux-riscv64-lp64d.so.1` | 4.15 |

O conjunto é o do próprio `riscv-gnu-toolchain`. O GCC de Linux não aceita `--with-multilib-generator` (só o de ELF aceita), então não há como escolher outras variantes sem mudar o fonte. A glibc de RV32 só tem os ABIs `ilp32` e `ilp32d` (os `LIBC_SLIBDIR_RTLDDIR` de `sysdeps/unix/sysv/linux/riscv/configure.ac` listam só esses dois), e a de RV64 só `lp64` e `lp64d`. O padrão do compilador é `rv64gc` com `lp64d`.

A versão da glibc vem de `version.h` do submódulo `glibc`. O kernel mínimo de cada largura é o `arch_minimum_kernel` do `configure.ac` da glibc, que ela grava na nota `ABI-tag` do `libc.so.6` (5.4.0 em RV32 e 4.15.0 em RV64). O build usa `--enable-kernel=3.0.0`, abaixo desses mínimos, então vale o da arquitetura, também com cabeçalhos mais novos.

### 2.1. Cabeçalhos do kernel

O release é a tag de mainline `vX.Y` mais alta do repositório de Linus Torvalds, sem `-rc` e sem pontos estáveis `X.Y.Z`, nunca uma branch em movimento, entre as que já têm o tarball `linux-X.Y.tar.xz` na lista `sha256sums.asc` do cdn.kernel.org (`.github/scripts/kernel-tag.sh`): uma tag que o Linus acabou de criar, e cujo tarball ainda não foi publicado, deixa a imagem na versão anterior em vez de falhar o build. O `Dockerfile` baixa o `linux-X.Y.tar.xz` do cdn.kernel.org, confere a assinatura PGP do `sha256sums.asc` do mesmo diretório (a chave tem de ser a de `KERNEL_KEY`), o sha256 contra ele e o commit que o `git archive` grava no tarball contra `KERNEL_COMMIT`, instala com `make headers_install ARCH=riscv` e entrega o resultado ao `configure` do `riscv-gnu-toolchain` em `--with-linux-headers-src`, que o usa no lugar dos `linux-headers` dele. Um release novo do kernel dá outra tag de imagem, e o workflow o constrói.

## 3. Verificação do build

O `Dockerfile` falha antes de publicar se os cabeçalhos do sysroot não são os de `KERNEL_TAG`, se o compilador não lista as quatro variantes, se o kernel mínimo da glibc de uma variante não é o da seção 2, ou se um programa C e um C++ (com `std::vector`, `std::map` e uma exceção) não compilam e ligam, estáticos e dinâmicos, para cada uma. O script é `docker/base/glibc/smoke.sh`, que usa as funções de `smoke-lib.sh`, escreve os programas com `programs.sh` e confere também a classe, a máquina, o ABI de ponto flutuante e o interpretador de cada ELF. Nenhum programa é executado, porque a execução depende do Linux em RV32 e RV64.

## 4. Tamanho e tempo

Medidos com o commit `317ee3d` do `riscv-gnu-toolchain` e os cabeçalhos do kernel `v7.3`, num build limitado a 12 núcleos.

| Item | Valor |
| :--- | :--- |
| Tempo do build do toolchain | 1409 s (cerca de 23 minutos) |
| `make headers_install` | 13 s |
| Disco da árvore de construção | 13 GB |
| Prefixo, sem remover símbolos | 2,7 GB |
| Prefixo, com os programas do host sem símbolos | 744 MB |
| Sysroot (glibc e cabeçalhos) | 214 MB |
| `libexec` (`cc1`, `cc1plus` e o `lto`) | 204 MB |
| `bin` | 108 MB |
| `riscv64-unknown-linux-gnu` (`libstdc++` e cabeçalhos C++) | 120 MB |
| `lib` (`libgcc` e cabeçalhos do GCC) | 85 MB |

Um programa C++ estático com contêiner e exceção tem cerca de 2 MB em RV64.

## 5. Publicação

| Item | Valor |
| :--- | :--- |
| Receita | `docker/base/glibc/Dockerfile` |
| Workflow | `Glibc image` |
| Imagem | `base-glibc` |
| Tags | `<commit do riscv-gnu-toolchain>-<commit do kernel>` e `latest` |
| Rótulos | `riscv-gnu-toolchain.commit`, `kernel.tag`, `kernel.commit`, `glibc.gcc`, `glibc.version` e `glibc.linux-headers`, além dos `org.opencontainers.image.*` descritos no [README.md](README.md) |
| Agenda | todo dia, 03:20 UTC, e quando a `GCC image` termina com sucesso na `main` |
| Plataformas | `linux/amd64` e `linux/arm64`, cada uma construída no runner nativo, porque o resultado inclui o compilador, que é um programa do host |

## 6. Execução manual

| Campo | Significado |
| :--- | :--- |
| `commit` | o commit do `riscv-gnu-toolchain`; vazio, o da `base-gcc` mais recente |
| `kernel_tag` | a tag `vX.Y` do kernel; vazio, a mais alta |
| `force` | reconstrói e republica mesmo que a imagem desses commits já exista |

## 7. Construindo localmente

```bash
docker build -f docker/base/glibc/Dockerfile -t base-glibc \
  --build-arg RISCV_GNU_TOOLCHAIN_COMMIT="$(docker image inspect base-gcc --format '{{index .Config.Labels "riscv-gnu-toolchain.commit"}}')" \
  --build-arg KERNEL_TAG="$(git ls-remote --tags --refs https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git 'v*' | sed 's|.*refs/tags/||' | grep -E '^v[0-9]+\.[0-9]+$' | sort -V | tail -n 1)" .
```

| Argumento | Padrão | Significado |
| :--- | :--- | :--- |
| `BASE_IMAGE` | `ubuntu:26.04` | imagem base |
| `RISCV_GNU_TOOLCHAIN_COMMIT` | nenhum | o commit do `riscv-gnu-toolchain` a compilar |
| `KERNEL_TAG` | nenhum | a tag `vX.Y` do kernel de que saem os cabeçalhos |
| `KERNEL_COMMIT` | vazio | quando dado, o build falha se o commit do tarball é outro |
| `PREFIX` | `/opt/riscv-foundation/riscv-linux` | o prefixo da instalação, que o sysroot grava |
| `GCC_VERSION`, `GLIBC_VERSION` e `LINUX_HEADERS_VERSION` | vazios | quando dados, o build falha se a versão construída é outra, e vão nos rótulos |

## 8. Uso

```bash
export PATH=/opt/riscv-foundation/riscv-linux/bin:$PATH
riscv64-unknown-linux-gnu-g++ -march=rv32gc -mabi=ilp32d -static -o app app.cpp   # RV32, estático
riscv64-unknown-linux-gnu-g++ -march=rv64gc -mabi=lp64d -o app app.cpp            # RV64, dinâmico
```

Um programa dinâmico precisa, no destino, da glibc da variante em `/lib` (o interpretador da seção 2) e de `libstdc++.so.6`, `libgcc_s.so.1`, `libm.so.6` e `libc.so.6`, que estão no sysroot.

---

Copyright 2026 Insper. Licenciado sob a [Apache License, Version 2.0](../../../LICENSE).
