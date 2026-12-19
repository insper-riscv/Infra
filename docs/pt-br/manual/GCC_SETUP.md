# Compilando o GCC RISC-V

Como compilar o GCC RISC-V a partir do código-fonte e instalá-lo no cache
compartilhado `/opt/riscv-foundation`, em distros Debian-like (`apt`) e
RHEL-like (`dnf`/`yum`). O build gera estes binários (todos com o prefixo
`riscv32-unknown-elf-`, omitido abaixo) e bibliotecas:

| Componente | Papel |
| :--- | :--- |
| `as` | Montador (assembler) |
| `ld`, `ld.bfd` | Linkador |
| `ar`, `ranlib` | Cria e indexa bibliotecas estáticas (`.a`) |
| `objcopy` | Copia/converte um binário entre formatos (ex: ELF para binário puro) |
| `objdump` | Desmonta um binário em assembly, lista seções e símbolos |
| `nm` | Lista os símbolos de um binário |
| `readelf` | Inspeciona a estrutura interna de um ELF |
| `addr2line` | Traduz endereço de memória em arquivo/linha de origem |
| `elfedit` | Edita campos do cabeçalho de um ELF |
| `size` | Mostra o tamanho de cada seção de um binário |
| `strings` | Lista sequências de texto legível dentro de um binário |
| `strip` | Remove símbolos/debug info de um binário |
| `gcc`, `cpp` | Compilador C e pré-processador |
| `g++`, `c++` | Compilador C++ |
| `gcc-ar`, `gcc-nm`, `gcc-ranlib` | Variantes de `ar`/`nm`/`ranlib` cientes de LTO |
| `gcov`, `gcov-dump`, `gcov-tool` | Cobertura de código |
| `lto-dump` | Inspeciona informação de LTO dentro de um objeto |
| `gdb` | Depurador: executa passo a passo, breakpoints, leitura de registrador e memória, contra um alvo remoto (simulador ou hardware via JTAG/debug module) |
| `gdb-add-index` | Gera um índice de símbolos para o `gdb` carregar mais rápido |
| `gstack` | Imprime o stack trace de um processo em execução, via `gdb` |
| `run` | Simulador RISC-V da árvore do GDB: executa um binário RISC-V compilado no host |
| picolibc (`libc.a` + headers) | Biblioteca C para bare-metal, compilada para a variante `rv32i/ilp32` (as demais saem pelo `libs-build`, seção 3.3): cobre `printf`, `scanf`, `malloc` e `free` sem depender de um sistema operacional |
| `libstdc++` e `libsupc++` | Biblioteca C++, compilada para a variante `rv32i/ilp32` (as demais saem pelo `libs-build`) |

## 1. Dependências

Os submódulos do toolchain (binutils, gcc e gdb) e a picolibc são baixados na seção 2. O `meson` e o `ninja` compilam a picolibc, e o `jq` é usado pelo `libs-build`. O `libncurses-dev`, o `python3-dev`, o `guile-3.0-dev` e o `pkg-config` (`ncurses-devel`, `python3-devel`, `guile30-devel` e `pkgconf-pkg-config` nas RHEL-like) são usados só pelo GDB, que embute o Python e o Guile do sistema. Numa distribuição sem o Guile 3.0 empacotado, omita o pacote dele e troque `--with-guile=guile-3.0` por `--with-guile=no` na seção 3.

### 1.1. Debian-like (`apt`)

```bash
sudo apt-get install -y autoconf automake autotools-dev curl python3 \
  libmpc-dev libmpfr-dev libgmp-dev gawk build-essential bison flex texinfo \
  gperf libtool patchutils bc zlib1g-dev libexpat1-dev meson ninja-build git \
  ca-certificates libncurses-dev python3-dev guile-3.0-dev pkg-config jq
```

Verificar o que já está instalado:
```bash
dpkg -s autoconf automake autotools-dev curl python3 libmpc-dev libmpfr-dev \
  libgmp-dev gawk build-essential bison flex texinfo gperf libtool \
  patchutils bc zlib1g-dev libexpat1-dev meson ninja-build git ca-certificates \
  libncurses-dev python3-dev guile-3.0-dev pkg-config jq
```

### 1.2. RHEL-like (`dnf`/`yum`)

Em RHEL 8 ou mais novo, `yum` é um alias de `dnf`; os dois comandos são
equivalentes.

```bash
sudo dnf install -y autoconf automake curl git python3 libmpc-devel \
  mpfr-devel gmp-devel gawk bison flex texinfo patchutils gcc gcc-c++ \
  zlib-devel expat-devel meson ninja-build ca-certificates ncurses-devel \
  python3-devel guile30-devel pkgconf-pkg-config jq
```

Se algum pacote `-devel`, `texinfo`, `meson` ou `ninja-build` não for
encontrado, habilite o `crb` (RHEL, Rocky, Alma 9) ou o `powertools` (8),
e o EPEL para o `ninja-build`, e repita:
```bash
sudo dnf config-manager --set-enabled crb   # ou powertools
```

Verificar o que já está instalado:
```bash
rpm -q autoconf automake curl git python3 libmpc-devel mpfr-devel gmp-devel \
  gawk bison flex texinfo patchutils gcc gcc-c++ zlib-devel expat-devel \
  meson ninja-build ca-certificates ncurses-devel \
  python3-devel guile30-devel pkgconf-pkg-config jq
```

## 2. Criar o diretório do cache e o código-fonte

`/opt/riscv-foundation` é o diretório de cache compartilhado das ferramentas RISC-V; ajuste o nome à sua máquina. O GCC fica em `/opt/riscv-foundation/riscv32-elf`, e o arquivo `.tag` dentro dele guarda o hash do commit do
[riscv-collab/riscv-gnu-toolchain](https://github.com/riscv-collab/riscv-gnu-toolchain)
que gerou o conteúdo.

Numa workstation com o usuário `runner` (ver [RUNNER_SETUP.md](../RUNNER_SETUP.md),
seção 3), siga a seção 2.1; numa máquina de teste, sem esse usuário, siga a seção 2.2.

### 2.1. Workstation com runner

O diretório pertence a `runner:runner` e tem setgid. Numa máquina que já tem o runner configurado ele já existe; caso contrário:

```bash
sudo mkdir -p /opt/riscv-foundation
sudo chown runner:runner /opt/riscv-foundation
sudo chmod 2775 /opt/riscv-foundation
```

### 2.2. Máquina de teste, sem o usuário `runner`

O build roda via `sudo`, e o diretório fica com dono `root:root` e modo `755`:

```bash
sudo mkdir -p /opt/riscv-foundation
sudo chmod 755 /opt/riscv-foundation
```

### 2.3. Clonar ou atualizar o código-fonte

Este script e o da seção 3 rodam de acordo com o dono escolhido nas seções
2.1/2.2:

- Numa **workstation (seção 2.1)**, rode como o usuário `runner` (ou alguém do grupo
  dele):
  ```bash
  sudo -u runner bash -c '<script>'
  ```
- Numa **máquina de teste (seção 2.2)**, rode via `sudo`:
  ```bash
  sudo bash -c '<script>'
  ```

O código-fonte fica em `/opt/riscv-foundation/riscv-gnu-toolchain` e em
`/opt/riscv-foundation/picolibc`, ao lado do `riscv32-elf` do cache. A picolibc é a tag de release `1.x.y`
mais recente. Se `SRC_DIR` ainda não existir, o script clona o
branch padrão do repositório; se já existir de uma execução anterior, dá um
`pull` para trazer os commits novos, sem precisar reclonar. Antes do `pull` ele
reverte os patches da seção 3.2, para não conflitarem com o upstream:

```bash
set -euo pipefail
SRC_DIR=/opt/riscv-foundation/riscv-gnu-toolchain
PICO_DIR=/opt/riscv-foundation/picolibc

if [ -d "$SRC_DIR/.git" ]; then
  git -C "$SRC_DIR" submodule foreach git checkout -- .
  git -C "$SRC_DIR" pull --ff-only
else
  git clone https://github.com/riscv-collab/riscv-gnu-toolchain "$SRC_DIR"
fi
git -C "$SRC_DIR" submodule sync --recursive
git -C "$SRC_DIR" submodule update --init --depth 1 binutils gcc gdb

# picolibc: a tag de release 1.x.y mais recente
PICO_TAG=$(git ls-remote --tags --refs https://github.com/picolibc/picolibc '1.*' | sed 's|.*refs/tags/||' \
           | grep -E '^1\.[0-9]+\.[0-9]+$' | sort -V | tail -n 1)
rm -rf "$PICO_DIR"
git clone --depth 1 --branch "$PICO_TAG" https://github.com/picolibc/picolibc "$PICO_DIR"
```

Só os três submódulos usados no build são baixados, cada um com
`--depth 1`, e ficam em disco em `SRC_DIR`.

## 3. Compilar e instalar no cache

### 3.1. Variantes

O compilador conhece cada uma destas variantes, e este procedimento constrói a `libgcc` de todas, como a
[`base-gcc`](../docker/base-gcc.md). A [`ci-elf`](../docker/ci-elf.md) e as imagens acima dela ficam só com a de
`rv32i/ilp32`. A picolibc e a
`libstdc++` são pré-compiladas só para `rv32i/ilp32`, e o `libs-build` (seção 3.3) gera as de outra variante.
Uma biblioteca feita para menos extensões roda num núcleo com mais extensões, e o contrário não vale; o
compilador escolhe a variante pelo `-march` e `-mabi` informados (seção 3 do
[base-picolibc.md](../docker/base-picolibc.md)).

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

### 3.2. Build

Rode com o mesmo dono da seção 2.3. Com o `SRC_DIR` já atualizado, este passo confere se o cache precisa de
atualização e, se precisar, compila e instala:

```bash
set -euo pipefail
CACHE_DIR=/opt/riscv-foundation/riscv32-elf
SRC_DIR=/opt/riscv-foundation/riscv-gnu-toolchain
INFRA_DIR=/path/to/Infra
PICO_DIR=/opt/riscv-foundation/picolibc
MULTILIB="$(bash "$INFRA_DIR/scripts/gcc-multilib.sh")"
COMMIT=$(git -C "$SRC_DIR" rev-parse HEAD)

if [ "$(cat "$CACHE_DIR/.tag" 2>/dev/null)" = "$COMMIT" ] \
  && [ "$(cat "$CACHE_DIR/.picolibc.tag" 2>/dev/null)" = "$(git -C "$PICO_DIR" rev-parse HEAD)" ]; then
  echo "O cache já está em $COMMIT, nada a fazer"
  exit 0
fi

BUILD_DIR=$(mktemp -d -p /var/tmp riscv-gcc-build.XXXXXX)
trap "rm -rf \"$BUILD_DIR\"" EXIT
cd "$BUILD_DIR"

rm -rf "$CACHE_DIR" && mkdir -p "$CACHE_DIR"

# patch da libgcc para RV64E, aplicado uma vez ao código-fonte (git apply --check indica se já foi aplicado)
git -C "$SRC_DIR/gcc" apply --check "$INFRA_DIR/docker/base/gcc/patches/riscv-rv64e-save-restore.patch" && git -C "$SRC_DIR/gcc" apply "$INFRA_DIR/docker/base/gcc/patches/riscv-rv64e-save-restore.patch" || true

# binutils e GDB, com o Makefile do riscv-gnu-toolchain
"$SRC_DIR/configure" --prefix="$CACHE_DIR" --with-arch=rv32i --with-abi=ilp32 --enable-picolibc
make -j"$(nproc)" stamps/build-binutils-picolibc
make -j"$(nproc)" stamps/build-gdb-picolibc \
  GDB_TARGET_FLAGS_EXTRA="--with-python=python3 --with-guile=guile-3.0 --with-libexpat-type=static"

# o compilador e a libgcc de cada variante
mkdir gcc && cd gcc
"$SRC_DIR/gcc/configure" --target=riscv32-unknown-elf --prefix="$CACHE_DIR" \
  --disable-shared --disable-threads --with-system-zlib --enable-tls \
  --with-newlib --with-picolibc --with-sysroot="$CACHE_DIR/riscv32-unknown-elf" \
  --disable-libmudflap --disable-libssp --disable-libquadmath --disable-libgomp \
  --disable-nls --disable-tm-clone-registry --src="$SRC_DIR/gcc" \
  --with-multilib-generator="$MULTILIB" \
  --with-arch=rv32i --with-abi=ilp32 --with-isa-spec=20191213 \
  --enable-languages=c,c++ \
  --with-specs='%{mabi=lp64*:%{!mcmodel=*:-mcmodel=medany}}' \
  CFLAGS_FOR_TARGET="-Os" CXXFLAGS_FOR_TARGET="-Os"
make -j"$(nproc)" all-gcc
make install-gcc
make -j"$(nproc)" all-target-libgcc
make install-target-libgcc
cd ..

# picolibc, compilada com esse compilador para a variante rv32i/ilp32
export PATH="$CACHE_DIR/bin:$PATH"
tool=riscv32-unknown-elf
git -C "$PICO_DIR" apply --check "$INFRA_DIR/docker/base/picolibc/patches/riscv-rv64e-macros.patch" && git -C "$PICO_DIR" apply "$INFRA_DIR/docker/base/picolibc/patches/riscv-rv64e-macros.patch"
list="$(bash "$INFRA_DIR/scripts/libs-set.sh" 32 default | cut -d';' -f1 | paste -sd,)"
cat > cross.txt <<EOF
[binaries]
c = ['$tool-gcc', '-nostdlib']
cpp = ['$tool-g++', '-nostdlib']
ar = '$tool-ar'
as = '$tool-as'
nm = '$tool-nm'
strip = '$tool-strip'
[host_machine]
system = 'unknown'
cpu_family = 'riscv32'
cpu = 'riscv32'
endian = 'little'
[properties]
c_args = ['-msave-restore', '-fno-common', '-mcmodel=medlow']
cpp_args = ['-msave-restore', '-fno-common', '-mcmodel=medlow']
skip_sanity_check = true
EOF
meson setup picolibc-build "$PICO_DIR" --cross-file cross.txt --buildtype=minsize \
  --prefix="$CACHE_DIR/$tool" -Dincludedir=include -Dlibdir=lib \
  -Dsysroot-install=true -Dsystem-libc=true -Dtests=false "-Dmultilib-list=$list"
ninja -C picolibc-build install
git -C "$PICO_DIR" rev-parse HEAD > "$CACHE_DIR/.picolibc.tag"

# libsupc++ e libstdc++ da variante rv32i/ilp32, contra essa picolibc
LIBS_SET=default bash "$INFRA_DIR/scripts/cxx-libs.sh" 32 "$SRC_DIR/gcc" "$CACHE_DIR" / 12

# fontes e suporte que o libs-build usa para gerar as demais variantes
mkdir -p "$CACHE_DIR/libs-src/picolibc"
bash "$INFRA_DIR/scripts/gcc-min-tree.sh" "$SRC_DIR/gcc" "$CACHE_DIR/libs-src/gcc" "$($tool-gcc -dumpfullversion)"
LIBS_PREFIX="$CACHE_DIR" bash "$INFRA_DIR/scripts/gcc-support.sh" "$SRC_DIR/gcc" "$CACHE_DIR/libs-src/gcc-support"
tar -C "$PICO_DIR" --exclude=.git -cf - . | tar -C "$CACHE_DIR/libs-src/picolibc" -xf -
LIBS_PREFIX="$CACHE_DIR" bash "$INFRA_DIR/scripts/libs-build.sh" --check

echo "$COMMIT" > "$CACHE_DIR/.tag"
```

O script tem seis etapas.

| Etapa | O que faz |
| :--- | :--- |
| binutils e GDB | O Makefile do riscv-gnu-toolchain os compila e instala para o alvo `riscv32-unknown-elf`; `--with-arch=rv32i` seleciona esse alvo e o ABI `ilp32`, e o GDB é construído com o Python e o Guile do sistema embutidos e com a `libexpat` estática |
| compilador | O `gcc/configure` é executado diretamente; `--with-multilib-generator` recebe as variantes como `<arch>-<abi>--` separadas por `;` e implica multilib, e `--with-arch`/`--with-abi` definem a variante padrão |
| `libgcc` | Compilada com o compilador da etapa anterior, uma vez para cada variante |
| picolibc | Compilada pelo `meson` com esse compilador para a variante `rv32i/ilp32` e instalada no sysroot |
| `libsupc++` e `libstdc++` | Construídas pelo `scripts/cxx-libs.sh` com o compilador instalado, contra a picolibc, para a variante `rv32i/ilp32` |
| fontes do `libs-build` | O fonte reduzido do GCC, o suporte da `libgcc` e o fonte da picolibc ficam em `libs-src`, dentro do cache; o `--check` confere que a árvore reduzida configura a `libstdc++` |

- O build roda fora da árvore do código-fonte, em `/var/tmp`.
- O `.tag` é gravado por último.
- O modelo de código `medlow` é o padrão do compilador para as variantes de RV32, e o `--with-specs` põe `-mcmodel=medany` nas de RV64 (ABIs `lp64*`); a picolibc e a libstdc++ usam os mesmos modelos.

O build acrescenta a árvore de compilação, apagada ao final em `/var/tmp`. Para adotar uma release nova do
riscv-gnu-toolchain, rode de novo os comandos das seções 2.3 e 3.2.

### 3.3. Gerar as bibliotecas de outra variante

O `libs-build` compila a `libgcc`, a picolibc e a `libstdc++` de uma variante fora de `rv32i/ilp32`, em cerca de
2 minutos numa máquina de 28 núcleos. Ele grava só em `--out` e em `/tmp`, então roda como qualquer usuário:

```bash
INFRA_DIR=/path/to/Infra
export PATH=/opt/riscv-foundation/riscv32-elf/bin:$PATH
bash "$INFRA_DIR/scripts/libs-build.sh" --march rv32imc --mabi ilp32 --width 32 --out "$HOME/libs/rv32imc"
```

Para usar o resultado, passe ao compilador `-isystem <out>/include -B <out>/ -L <out>`, além do
`--specs=picolibc.specs`. A interface completa está em [libs-build.md](../docker/libs-build.md).

### 3.4. Reduzir o tamanho (opcional)

Este comando remove os símbolos dos programas do host na instalação (compilador, linker e o resto), o que não muda o que o toolchain
produz:

```bash
CACHE_DIR=/opt/riscv-foundation/riscv32-elf
find "$CACHE_DIR/bin" "$CACHE_DIR/libexec" "$CACHE_DIR/riscv32-unknown-elf/bin" -type f -perm /111 \
  -exec sh -c 'for f; do [ "$(head -c 4 "$f" | tail -c 3)" = ELF ] && strip --strip-unneeded "$f"; done; true' sh {} +
```

## 4. Verificar

```bash
CACHE=/opt/riscv-foundation/riscv32-elf
cat "$CACHE/.tag"
"$CACHE/bin/riscv32-unknown-elf-gcc" --version
"$CACHE/bin/riscv32-unknown-elf-gdb" --version
"$CACHE/bin/riscv32-unknown-elf-gcc" -print-multi-lib
```

O último comando deve imprimir uma linha para cada variante da seção 3.1 (384), e a primeira é a raiz, `.`, que é a `rv32i/ilp32`.
Para ver qual biblioteca um `-march` pega:

```bash
"$CACHE/bin/riscv32-unknown-elf-gcc" -march=rv32i -mabi=ilp32 --specs=picolibc.specs -print-file-name=libc.a
```

Para conferir que nenhum código da picolibc da variante padrão usa instruções que um core RV32I não implementa
(CSR, atômicas), o `objdump` do próprio toolchain lê o `crt0.o` (o runtime de inicialização) e a `libc.a`:

```bash
"$CACHE/bin/riscv32-unknown-elf-objdump" -d "$CACHE/riscv32-unknown-elf/lib/crt0.o" \
  | grep -E 'csrr|csrw|lr\.w|sc\.w|amo'
"$CACHE/bin/riscv32-unknown-elf-objdump" -d "$CACHE/riscv32-unknown-elf/lib/libc.a" \
  | grep -E 'csrr|csrw|lr\.w|sc\.w|amo'
```

Nenhuma das duas buscas deve retornar nada: um `rv32i` simples não exige nem o Zicsr nem a extensão A
(atômicas).

## 5. PATH global

Adiciona os binários do GCC ao `PATH` global, criando um wrapper
para cada um em `/usr/local/bin`:

```bash
for f in /opt/riscv-foundation/riscv32-elf/bin/riscv32-unknown-elf-*; do
  [ -f "$f" ] || continue
  name=$(basename "$f")
  sudo rm -f "/usr/local/bin/$name"
  sudo tee "/usr/local/bin/$name" >/dev/null <<EOF
#!/bin/sh
exec "$f" "\$@"
EOF
  sudo chmod 755 "/usr/local/bin/$name"
done
```

Verificar:
```bash
which riscv32-unknown-elf-gcc
```

Precisa rodar de novo só se uma release nova adicionar um binário com nome
novo; os já existentes continuam apontando para o mesmo caminho.

---

Copyright 2026 Insper. Licenciado sob a [Apache License, Version 2.0](../../../LICENSE).
