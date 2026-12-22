# libs-build

`libs-build` é o comando da [`ci-elf`](ci-elf.md) que gera, para uma variante de `-march` e `-mabi`, as bibliotecas C e C++ que a imagem não traz pré-compiladas. A imagem traz prontas só as da variante `rv32i/ilp32`, então toda outra é gerada na hora, em cerca de 2 minutos. O código e os dados da saída são iguais aos da biblioteca pré-compilada da mesma variante. A visão geral das imagens está em [README.md](README.md).

O `libs-build` não tem cache, então cada chamada direta gera tudo de novo. Quem guarda o resultado é o `riscv-tools`, nos comandos `compile` e `build-libs`, que chamam o `libs-build` só quando falta a variante e a guardam na pasta `build/libs` do projeto, numa chave formada por `march`, `mabi`, largura, commits da picolibc e do GCC e o resumo do `--digest`.

```bash
riscv-tools build-libs --march rv32imc --mabi ilp32
```

## 1. Interface

```bash
libs-build --march <string> --mabi <abi> --width 32|64 --out <dir>
libs-build --check
libs-build --digest
```

| Opção | Significado |
| :--- | :--- |
| `--march` | o `-march` da variante, como `rv32imc_zmmul_zca`; tem de começar por `rv` e a largura |
| `--mabi` | `ilp32`, `ilp32f`, `ilp32d`, `ilp32e`, `lp64`, `lp64f`, `lp64d` ou `lp64e`; tem de ser da largura de `--march` |
| `--width` | `32` ou `64` |
| `--out` | a pasta da saída, criada se faltar |
| `--threads` | `single` (padrão) ou `posix`, o modelo de threads da `libstdc++`; `posix` pede `LIBS_PTHREAD_INCLUDE`, a pasta do `pthread.h`, e o programa é compilado com ela e com `-D_GLIBCXX_GTHREAD_USE_WEAK=0`. O `pthread.h` não precisa ter rwlock: o `std::shared_mutex` usa mutex e condição. A biblioteca e o `bits/c++config.h` saem com `_GLIBCXX_USE_SCHED_YIELD`, então o `std::this_thread::yield()` chama o `sched_yield` do porte |
| `--check` | configura a `libstdc++` contra a árvore reduzida do GCC e não grava nada; prova que a árvore serve ao GCC instalado |
| `--digest` | usado sozinho, imprime o SHA-256 dos módulos Python da geração e não grava nada; o `riscv-tools` o põe na chave do cache, e assim uma imagem com o gerador mudado gera as bibliotecas de novo |

O comando termina com status diferente de zero em qualquer falha, e a causa vai para o `stderr`. O status 2 é de argumento fora das listas permitidas, antes de qualquer compilação.

| Variável | Padrão | Significado |
| :--- | :--- | :--- |
| `LIBS_PREFIX` | `/opt/riscv-foundation/riscv32-elf` | o prefixo do GCC |
| `LIBS_SRC` | `<prefixo>/libs-src` | a pasta com `gcc` e `picolibc` (seção 2) |
| `LIBS_JOBS` | `nproc` | processos paralelos do `ninja` e do `make` |
| `LIBS_KEEP_WORK` | vazia | quando definida, a pasta temporária não é apagada, para depurar |
| `LIBS_PTHREAD_INCLUDE` | vazia | a pasta do `pthread.h`, obrigatória com `--threads posix` |

## 2. O que a imagem traz para gerar

Os fontes ficam em `/opt/riscv-foundation/riscv32-elf/libs-src`, deixados pela [`base-picolibc`](base-picolibc.md) de 32 bits.

| Pasta | Conteúdo | Tamanho |
| :--- | :--- | ---: |
| `libs-src/gcc` | o fonte do GCC reduzido ao que a `libstdc++` precisa: `libstdc++-v3` (sem o `testsuite`), `libgcc`, `config`, `include`, `libiberty`, `libbacktrace`, os arquivos da raiz, `gcc/configure`, `gcc/configure.tgt`, `gcc/BASE-VER`, `contrib/relpath.sh`, os `.h` e `.def` de `gcc/` e o `config-lang.in` de cada linguagem | 120 MB |
| `libs-src/picolibc` | o fonte da picolibc no commit da imagem, já com o patch da RV64E e sem o `.git` | 68 MB |
| `libs-src/gcc-support` | os cabeçalhos e o `libgcc.mvars` que o `make` do GCC cria antes da `libgcc`, gerados no build da imagem por `scripts/gcc-support.sh` | 18 MB |

A redução é de `scripts/gcc-min-tree.sh`, que confere antes que o `gcc/BASE-VER` é a versão do GCC instalado. Se o GCC passar a pedir outro arquivo, o `configure` ou o `make` da `libstdc++` falha com a falta dele, e o `libs-build` diz que a árvore reduzida é a causa. O build da `base-picolibc` roda `libs-build --check` antes de publicar, então essa falha aparece na construção da imagem.

A `ci-elf` acrescenta o que a geração pede ao host: `build-essential`, `libmpc-dev`, `libmpfr-dev`, `libgmp-dev`, `zlib1g-dev`, `gawk`, `bison`, `flex` e `texinfo`, e o `meson` e o `ninja` numa instalação à parte do `uv`, com os dois comandos ligados em `/usr/local/bin`.

## 3. O que o comando faz

1. Valida os argumentos contra as listas permitidas.
2. Constrói a `libgcc` da variante com o `libgcc` do fonte reduzido e o suporte, e a põe na frente da do GCC para os passos seguintes (cerca de 15 s).
3. Compila a picolibc da variante com o `meson`, sem multilib, num diretório temporário.
4. Compila a `libsupc++` e a `libstdc++` com os mesmos wrappers e o mesmo `configure` da construção pré-compilada, em que o wrapper do compilador responde ao `-print-multi-lib` com uma única linha sintética no lugar de filtrar a lista real do GCC, que não tem a variante.
5. Acha, pelo `-print-multi-directory` do GCC para o par `-march` e `-mabi`, o diretório "mais próximo" em que o GCC instalou a `libstdc++`, e copia de lá os arquivos para `--out`.
6. Escreve o `stamp.json`.

Cada passo é um módulo do pacote Python `scripts/libs_build`, que só usa a biblioteca padrão e roda com o `python3` da imagem. Os comandos `libs-build`, `cxx-libs` e `gcc-support` são lançadores de bash de poucas linhas (`scripts/libs-build.sh`, `scripts/cxx-libs.sh` e `scripts/gcc-support.sh`) que põem a pasta do pacote no `PYTHONPATH` e chamam `python3 -m libs_build <ferramenta>`; por isso as receitas copiam a pasta `scripts/libs_build/` para o mesmo diretório do lançador.

| Módulo | Passo |
| :--- | :--- |
| `cli.py` | os argumentos, as listas permitidas, o `--digest` e a ordem dos passos |
| `libgcc.py` | o passo 2 e o `configure` do GCC que o `gcc-support` também usa |
| `picolibc.py` | o passo 3, com o arquivo cross do `meson` |
| `cxx.py`, `batch.py` e `threads.py` | os passos 4 e 5, o `configure` e o `make` de um lote de variantes e o modelo `posix` |
| `stamp.py` | o passo 6 e a cópia da saída |
| `wrappers.py` e `debug_flags.py` | os wrappers de compilador, `ar` e `ranlib` e os flags de depuração |
| `cxx_libs.py` e `gcc_support.py` | os comandos `cxx-libs` (os lotes da imagem `base-picolibc`) e `gcc-support` |
| `scripts/gcc_multilib.py` | a lista de variantes do GCC, chamada por `scripts/gcc-multilib.sh` |

A saída em `--out` tem a `libgcc.a` e os `crt*.o` do GCC da variante, `libc.a`, `libm.a`, `libstdc++.a`, `libsupc++.a`, `libstdc++exp.a`, os `crt0*.o`, o `picolibc.ld` e a pasta `include`, com os cabeçalhos de C++ da variante (`bits/c++config.h` e os demais). Para compilar e ligar com ela, o compilador recebe `-isystem <out>/include`, `-B <out>/` (os `crt0`) e `-L <out>` (as bibliotecas), além do `--specs=picolibc.specs` da imagem (`picolibcpp.specs` e o linker script `picolibcpp.ld` para C++).

### 3.1. O `stamp.json`

```json
{
  "picolibc_commit": "2ae376c6cdf4fef90ca2388ecf7a07457fa63cff",
  "gcc_commit": "317ee3dd0f45156fbfbd112db9899e0933fb2911",
  "gcc_version": "16.1.0",
  "march": "rv32imc_zmmul_zca",
  "mabi": "ilp32",
  "width": 32,
  "threads": "single",
  "flags": "-Os -g -mcmodel=medlow -msave-restore -fno-common",
  "sources": {
    "../../src": "/opt/riscv-foundation/riscv32-elf/libs-src/picolibc",
    "/gcc-src/gcc": "/opt/riscv-foundation/riscv32-elf/libs-src/gcc",
    "/src/gcc": "/opt/riscv-foundation/riscv32-elf/libs-src/gcc"
  },
  "sha256": {
    "libc.a": "1027f01a...",
    "libstdc++.a": "d6176c84..."
  }
}
```

Os commits saem de `/opt/riscv-foundation/riscv32-elf/.picolibc.tag` e `.tag`.

### 3.2. Reprodutibilidade

A informação de depuração da picolibc e algumas strings da `libstdc++` guardam caminhos. O comando os iguala aos da construção pré-compilada, e o código e os dados das duas saídas têm o mesmo MD5. As seções de depuração diferem e ficam fora dessa comparação.

| Biblioteca | Caminho na pré-compilada | O que o comando faz |
| :--- | :--- | :--- |
| picolibc | construção em `/build/out`, fonte em `/src` (`../../src` no arquivo objeto) | copia o fonte para `<temp>/src`, constrói em `<temp>/build/out` e troca o diretório de construção por `/build/out` com `-fdebug-prefix-map` |
| `libstdc++` | fonte em `/gcc-src/gcc` | troca o caminho do fonte reduzido por esse com `-ffile-prefix-map` |

O `ar` e o `ranlib` rodam em modo determinístico (`D`), como na construção pré-compilada, então dois runs do comando também dão arquivos idênticos.

## 4. Depuração

As bibliotecas saem com informação de depuração (`-g`), tanto as pré-compiladas quanto as do `libs-build`, e os fontes ficam na imagem, em `libs-src`. O GDB da `ci-elf` carrega, em toda execução, os pares que levam o caminho gravado ao fonte instalado.

| Caminho gravado | Fonte instalado | Biblioteca |
| :--- | :--- | :--- |
| `/build/out/../../src` | `libs-src/picolibc` | picolibc |
| `../../src` | `libs-src/picolibc` | picolibc |
| `/gcc-src/gcc` | `libs-src/gcc` | `libstdc++` e `libsupc++` |
| `/src/gcc` | `libs-src/gcc` | `libgcc` |

Um GDB de fora da imagem usa os mesmos pares, com `set substitute-path <caminho gravado> <cópia do fonte>`. Os cabeçalhos de C++ aparecem já no caminho do sysroot.

No simulador do GDB, a flash e a RAM do `picolibc.ld` têm de ser pedidas, com `target sim --model RV32IMC --memory-region 0x10000000,0x1000000 --memory-region 0x20000000,0x1000000`. Sem o `--model`, o simulador é um RV32I.

## 5. Rust

O Rust constrói as bibliotecas dele com o próprio `cargo`, a partir do `rust-src` da imagem, sem comando à parte.

```bash
RUSTC_BOOTSTRAP=1 CARGO_PROFILE_RELEASE_DEBUG=2 RUSTFLAGS="-Ctarget-feature=+m,+c" \
  cargo build --release -Zbuild-std=core,alloc --target riscv32i-unknown-none-elf
```

| Item | Valor |
| :--- | :--- |
| Alvo base | `riscv32i`, `riscv32e` ou `riscv64imac` (`-unknown-none-elf`); para passar `float` em registradores, `riscv32imafc` (ABI `ilp32f`) ou `riscv64gc` (ABI `lp64d`) |
| Extensões | `-Ctarget-feature`; o `rustc` avisa nas instáveis, como `f`, `d` e `zcmp` |
| Depuração | `CARGO_PROFILE_RELEASE_DEBUG=2`, que vale também para o `core` e o `alloc` |
| Sem rede | as dependências do `std` ficam no cache do `CARGO_HOME` da imagem |

A imagem traz pré-compilado, no conjunto `default`, só o alvo `riscv32i-unknown-none-elf`, e nenhum com `LIBS_SET=none`. O `riscv-tools build-libs --rust` guarda o `core` e o `alloc` de cada alvo e conjunto de extensões em `build/libs` no projeto.

## 6. Testes

| Teste | O que prova | Onde roda |
| :--- | :--- | :--- |
| `tests/test_libs_scripts.py` | a escolha dos conjuntos e o arquivo do `act4`, a redução do fonte do GCC, a validação dos argumentos e o `--digest`, com um compilador falso | `uv run pytest tests`, sem a imagem |
| `tests/test_libs_python.py` | os módulos Python: a lista de variantes do GCC, a macro do `yield` no `c++config.h`, o modelo de threads, os wrappers, os flags de depuração, a poda de um lote, a escolha dos cabeçalhos e o conteúdo do `stamp.json` | `uv run pytest tests`, sem a imagem |
| `tests/libs-build-md5.sh` | gera até três variantes que a imagem traz pré-compiladas e compara o MD5 de cada arquivo com o da pré-compilada, sem as seções de depuração; gera a primeira de novo e compara as duas gerações byte a byte | dentro da `ci-elf` |
| `tests/libs-build-link.sh` | compila e liga um programa C e um C++ com contêiner e exceção para variantes fora do conjunto pré-compilado (uma de RV32 e uma de RV64), só com as bibliotecas e os cabeçalhos gerados | dentro da `ci-elf` |
| `tests/libs-gdb.sh` | para no simulador do GDB dentro de `memcpy`, `printf`, uma função da `libstdc++` e uma da `libgcc` e confere a listagem do fonte | dentro da `ci-elf` |
| `tests/libs-gdb-rust.sh` | constrói uma biblioteca Rust com `-Zbuild-std`, para no simulador do GDB dentro de `core::fmt::write` e confere a listagem do fonte da `libcore` | dentro da `ci-elf` |
| `tests/libs-build-threads.sh` | gera `rv32imac` e `rv32im` com `--threads posix` e liga um programa com `std::thread`, `std::mutex`, `std::shared_mutex` e `std::shared_ptr`, e confere no objeto que o `yield()` chama o `sched_yield`; recebe a pasta do `pthread.h` e não executa o programa | dentro da `ci-elf` |
| `tests/libs-set-act4.sh` | cada linha de `libs-set-act4.txt` está na lista do GCC e pré-compilada | dentro de uma `ci-elf` com o conjunto `act4` |

```bash
docker run --rm -v "$PWD:/work" -w /work ghcr.io/<organização>/ci-elf:latest \
  bash tests/libs-build-md5.sh
```

Cada variante leva cerca de 2 minutos; com 22 núcleos, 123 s em RV32 e 124 s em RV64 (medido). A saída ocupa cerca de 80 MB em RV32 e 120 MB em RV64. Com `LIBS_BUILD=scripts/libs-build.sh` o teste usa a cópia do repositório no lugar do comando da imagem.

## 7. Limitações

| # | Limitação | Consequência |
| ---: | :--- | :--- |
| 1 | O GCC só usa a biblioteca e os cabeçalhos gerados com as opções da seção 3 | Sem elas, numa variante que a imagem não traz, o C++ não compila (falta o `c++config.h`). Um programa C de RV32 com ABI `ilp32` liga, sem aviso, com as bibliotecas `rv32i/ilp32`; com ABI de ponto flutuante ou em RV64, a ligação falha |
| 2 | O `picolibc.specs` não é gerado, porque o build sem multilib não o produz | O `--specs=picolibc.specs` é o da imagem |

---

Copyright 2026 Insper. Licenciado sob a [Apache License, Version 2.0](../../../LICENSE).
