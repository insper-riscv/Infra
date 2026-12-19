# base-picolibc

`ghcr.io/<organização>/base-picolibc` e `ghcr.io/<organização>/base-picolibc-rv64` contêm os arquivos que a picolibc e a libstdc++ instalam no sysroot do GCC, sob `/opt/riscv-foundation/riscv32-elf`, a primeira para as variantes de 32 bits e a segunda para as de 64 bits. São compiladas com a [`base-gcc`](base-gcc.md), e a [`ci-elf`](ci-elf.md) copia as duas sobre o prefixo do GCC. A visão geral das imagens está em [README.md](README.md).

No conjunto `default` (seção 2.5), a `base-picolibc` traz as bibliotecas só da variante `rv32i/ilp32`, e a `base-picolibc-rv64` não traz biblioteca nenhuma. As outras variantes são geradas sob demanda pelo [`libs-build`](libs-build.md), em cerca de 2 minutos, e o `riscv-tools` as guarda em `build/libs` no projeto.

## 1. O que contém

| Item | Detalhe |
| :--- | :--- |
| picolibc | a biblioteca C compilada pelo GCC da `base-gcc` mais recente, instalada no sysroot, uma vez para cada variante do conjunto pré-compilado da largura da imagem (seção 2.5) |
| `libsupc++` e `libstdc++` | as bibliotecas C++ do mesmo GCC, construídas contra a picolibc instalada, para as mesmas variantes (seção 4), e os cabeçalhos de C++ em `riscv32-unknown-elf/include/c++/<versão do GCC>` |
| Fontes para gerar outras variantes | só na imagem de 32 bits: a árvore reduzida do fonte do GCC e o fonte da picolibc, em `libs-src`, que o [`libs-build`](libs-build.md) usa na `ci-elf` |

O arquivo `/opt/riscv-foundation/riscv32-elf/.picolibc.tag` (`.picolibc-rv64.tag` na imagem de 64 bits) tem duas linhas. A primeira é o commit da picolibc, e a segunda é a versão, a data do commit, o commit curto, o número de variantes de biblioteca da imagem e a versão da libstdc++ (`1.8.12 2026-07-30 (2ae376c), 1 variants (default set), libstdc++ 16.1.0`; no conjunto `full`, o número vem sem o nome do conjunto, como em `192 variants`). O arquivo `.libs-set` (`.libs-set-rv64` na imagem de 64 bits) tem uma linha `<diretório>;<flags>` para cada variante pré-compilada, no formato do `-print-multi-lib`.

A picolibc é compilada por um cross compiler, então o build usa a imagem de GCC mais recente. A imagem leva o commit desse GCC no rótulo `riscv-gnu-toolchain.commit`, e um GCC novo gera um build novo da picolibc.

O código-fonte da picolibc leva um patch (`docker/base/picolibc/patches/riscv-rv64e-macros.patch`), aplicado antes da construção. A picolibc testa o macro da base E de 32 bits (`__riscv_32e`) em três arquivos (`crt0.c`, `setjmp.h` e `strcmp.S`), mas o GCC define `__riscv_64e` para a base E de 64 bits, então o `crt0` de semihost das variantes `rv64e` salva 32 registradores e não monta. O patch acrescenta o macro de 64 bits a esses testes. O build falha com uma mensagem que cita o patch se ele deixar de aplicar, e então é preciso conferir se a picolibc já trata o RV64E e remover o patch.

## 2. Variantes

### 2.1. O que roda em hardware e o que roda em software

Cada linha é uma combinação de base, multiplicação e ponto flutuante, construída em oito versões (seção 2.2), e cada versão é uma variante do compilador. A biblioteca pronta existe só para as variantes do conjunto pré-compilado (seção 2.5). Uma operação marcada como software é uma chamada a uma rotina da `libgcc` (por exemplo `__mulsi3`, `__divsi3`, `__addsf3` e `__adddf3`), então um núcleo sem a extensão ainda executa o programa, só que mais devagar.

| `-march` | `-mabi` | Registradores inteiros | Multiplicação | Divisão | Precisão simples (`float`) | Precisão dupla (`double`) |
| :--- | :--- | :---: | :--- | :--- | :--- | :--- |
| `rv32i` (default) | `ilp32` | 32 | software | software | software | software |
| `rv32if` | `ilp32` | 32 | software | software | hardware | software |
| `rv32if` | `ilp32f` | 32 | software | software | hardware | software |
| `rv32ifd` | `ilp32` | 32 | software | software | hardware | hardware |
| `rv32ifd` | `ilp32f` | 32 | software | software | hardware | hardware |
| `rv32ifd` | `ilp32d` | 32 | software | software | hardware | hardware |
| `rv32i_zmmul` | `ilp32` | 32 | hardware | software | software | software |
| `rv32if_zmmul` | `ilp32` | 32 | hardware | software | hardware | software |
| `rv32if_zmmul` | `ilp32f` | 32 | hardware | software | hardware | software |
| `rv32ifd_zmmul` | `ilp32` | 32 | hardware | software | hardware | hardware |
| `rv32ifd_zmmul` | `ilp32f` | 32 | hardware | software | hardware | hardware |
| `rv32ifd_zmmul` | `ilp32d` | 32 | hardware | software | hardware | hardware |
| `rv32im` | `ilp32` | 32 | hardware | hardware | software | software |
| `rv32imf` | `ilp32` | 32 | hardware | hardware | hardware | software |
| `rv32imf` | `ilp32f` | 32 | hardware | hardware | hardware | software |
| `rv32imfd` | `ilp32` | 32 | hardware | hardware | hardware | hardware |
| `rv32imfd` | `ilp32f` | 32 | hardware | hardware | hardware | hardware |
| `rv32imfd` | `ilp32d` | 32 | hardware | hardware | hardware | hardware |
| `rv32e` | `ilp32e` | 16 | software | software | software | software |
| `rv32ef` | `ilp32e` | 16 | software | software | hardware | software |
| `rv32e_zmmul` | `ilp32e` | 16 | hardware | software | software | software |
| `rv32ef_zmmul` | `ilp32e` | 16 | hardware | software | hardware | software |
| `rv32em` | `ilp32e` | 16 | hardware | hardware | software | software |
| `rv32emf` | `ilp32e` | 16 | hardware | hardware | hardware | software |

As variantes de RV64 têm as mesmas 24 combinações com `rv64` no lugar de `rv32` e, no lugar dos ABIs `ilp32`, `ilp32f`, `ilp32d` e `ilp32e`, os ABIs `lp64`, `lp64f`, `lp64d` e `lp64e`. Elas ficam na imagem `base-picolibc-rv64`, e as de RV32 na `base-picolibc`.

As colunas decorrem do nome do `-march`.

| Parte do nome | Significado |
| :--- | :--- |
| `rv32i` | 32 registradores inteiros (`x0` a `x31`) |
| `rv32e` | 16 registradores inteiros (`x0` a `x15`) |
| `_zmmul` | multiplicação em hardware, divisão em software |
| `m` após a base | multiplicação e divisão em hardware |
| `f` | precisão simples em hardware (traz também o `zicsr`, que o compilador acrescenta ao nome) |
| `fd` | precisão simples e dupla em hardware |

### 2.2. As extensões A, C e B

Cada linha da seção 2.1 é construída em oito versões, uma para cada escolha de A, C e B. Uma variante com uma extensão tem código que a usa, então roda só num núcleo que tenha essa extensão.

| Extensão | O que o código da biblioteca usa | Efeito |
| :--- | :--- | :--- |
| A | instruções atômicas (`lr`, `sc` e a família `amo`) | um pedido com A pega só uma variante com A, e um pedido sem A pega só uma variante sem A |
| C | instruções compactas de 16 bits | código menor |
| B | as instruções de Zba, Zbb e Zbs, como soma com deslocamento, rotação, contagem de bits e operações de um bit | código menor e mais rápido nas rotinas que as usam |

As três extensões do B são uma escolha só, então uma variante tem todas ou nenhuma, e um pedido só com Zba e Zbb pega a variante sem B.

### 2.3. ABIs

O ABI decide onde `float` e `double` são passados, então uma biblioteca só se liga com código feito para o mesmo ABI.

| `-mabi` | Base | `float` | `double` | Exige |
| :--- | :--- | :--- | :--- | :--- |
| `ilp32` | I | registradores inteiros | pares de registradores inteiros | nada |
| `ilp32f` | I | registradores de ponto flutuante | pares de registradores inteiros | F |
| `ilp32d` | I | registradores de ponto flutuante | registradores de ponto flutuante | F e D |
| `ilp32e` | E | registradores inteiros | pares de registradores inteiros | nada |
| `lp64` | I | registradores inteiros | registradores inteiros | nada |
| `lp64f` | I | registradores de ponto flutuante | registradores inteiros | F |
| `lp64d` | I | registradores de ponto flutuante | registradores de ponto flutuante | F e D |
| `lp64e` | E | registradores inteiros | registradores inteiros | nada |

`ilp32`, `ilp32e`, `lp64` e `lp64e` são ABIs soft-float. Com F ou D presentes a aritmética dentro de uma função continua usando o hardware, e só as chamadas entre funções passam os valores em registradores inteiros. O RV32E tem só o `ilp32e`, então não existe variante E de `ilp32f` nem de `ilp32d`, e o compilador rejeita o D com `ilp32e`, então as variantes E vão até o F. A extensão Q não tem ABI em RV32 nem em RV64 e não tem variante. As regras do RV32E valem para o RV64E, que tem só o `lp64e`.

### 2.4. Nomes na árvore instalada

O compilador escreve o nome de cada variante de forma normalizada, e esse nome é o diretório da variante sob `lib` no sysroot e o que `-print-multi-lib` lista. Ele mantém as letras do nome e acrescenta as extensões que elas implicam.

| Letra no nome | O que o compilador acrescenta |
| :--- | :--- |
| `f` | `_zicsr` |
| `m` | `_zmmul` |
| `a` | `_zaamo_zalrsc` |
| `c` | `_zca`, mais `_zcf` com F e `_zcd` com D |
| o grupo B | nada, o nome já tem `_zba_zbb_zbs` |

A extensão acrescentada para o `m` não é a variante `_zmmul` da seção 2.1. A extensão M inclui o Zmmul (a multiplicação) e acrescenta a divisão, então o compilador lista `_zmmul` no nome de toda variante que tem `m`, e uma variante só com a multiplicação tem `_zmmul` e não tem `m`. As extensões acrescentadas vêm depois das letras, na ordem `_zicsr`, `_zmmul`, `_zaamo_zalrsc`, `_zca`, `_zcd`, `_zcf` e `_zba_zbb_zbs`. A variante `rv32i/ilp32` é o padrão do compilador, então é instalada na raiz de `lib` e não tem diretório próprio.

| Variante da seção 2.1 | Diretório |
| :--- | :--- |
| `rv32if/ilp32` | `rv32if_zicsr/ilp32` |
| `rv32imc/ilp32` | `rv32imc_zmmul_zca/ilp32` |
| `rv32ec/ilp32e` | `rv32ec_zca/ilp32e` |
| `rv32ea/ilp32e` | `rv32ea_zaamo_zalrsc/ilp32e` |
| `rv32ifdc/ilp32d` | `rv32ifdc_zicsr_zca_zcd_zcf/ilp32d` |
| `rv32imc_zba_zbb_zbs/ilp32` | `rv32imc_zmmul_zca_zba_zbb_zbs/ilp32` |
| `rv32imafdc/ilp32d` | `rv32imafdc_zicsr_zmmul_zaamo_zalrsc_zca_zcd_zcf/ilp32d` |
| `rv64im/lp64` | `rv64im_zmmul/lp64` |
| `rv64imafdc/lp64d` | `rv64imafdc_zicsr_zmmul_zaamo_zalrsc_zca_zcd/lp64d` |

### 2.5. Conjuntos pré-compilados

O argumento `LIBS_SET` escolhe quais variantes da seção 2.1 a imagem constrói. As demais saem sob demanda do [`libs-build`](libs-build.md), com o mesmo código e os mesmos dados do pré-compilado. O `scripts/libs-set.sh` seleciona as variantes entre as que o GCC lista, então um `MULTILIB` reduzido na `base-gcc` também reduz o conjunto.

| `LIBS_SET` | Variantes por largura | O que tem |
| :--- | ---: | :--- |
| `default` | 1 de RV32 e 0 de RV64 | só a raiz, `rv32i/ilp32`, o padrão do compilador |
| `act4` | 12 de RV32 e 0 de RV64 | as variantes de `scripts/libs-set-act4.txt` (a raiz, `rv32i_zmmul`, `rv32im_zmmul`, `rv32ic_zca`, `rv32ic_zmmul_zca`, `rv32imc_zmmul_zca_zba_zbb_zbs`, `rv32e`, `rv32e_zmmul`, `rv32em_zmmul`, `rv32ec_zca`, `rv32ec_zmmul_zca` e `rv32emc_zmmul_zca_zba_zbb_zbs`); a imagem de 64 bits sai sem biblioteca |
| `full` | 192 | todas |
| `none` | 0 | nenhuma `libc` nem `libstdc++`; ficam os cabeçalhos, os `.specs` e os linker scripts; a `ci-elf` fica com a `libgcc` só da variante `rv32i/ilp32` e sem os alvos pré-compilados do Rust |
| `small` | 48 | sem A e sem B (seção 2.2), com as bases I e E |
| `tiny` | 18 | `small` só com a base I e só com o ABI natural de cada float (`ilp32` sem float, `ilp32f` com F, `ilp32d` com F e D, e os `lp64*` na largura 64) |

O padrão é `default`. Cada variante de RV32 ocupa cerca de 80 MB e cada uma de RV64 cerca de 120 MB, com a informação de depuração, e a pasta `libs-src` ocupa cerca de 205 MB.

O conjunto `act4` é o mínimo de cada teste do ACT4 (o `# MARCH:` do cabeçalho de cada teste `.S` de `rv32i` e `rv32e`, só com as extensões que o processador implementa) mais o perfil completo de integração, e os dois perfis completos são as variantes `rv32imc_zmmul_zca_zba_zbb_zbs/ilp32` e `rv32emc_zmmul_zca_zba_zbb_zbs/ilp32e`. Zba, Zbb e Zbs isolados caem na raiz, porque o GCC só tem a variante B conjunta. As variantes ficam em `scripts/libs-set-act4.txt`, uma por linha, e `scripts/libs-set-act4-gen.sh <pasta tests do ACT4> [<march>...]` as regenera a partir dos cabeçalhos e de `-march` extras, quando o ACT4 ou os perfis mudarem. Como os testes do ACT4 são em assembly, a biblioteca pré-compilada serve aos programas em C e C++ dos mesmos perfis. A imagem de 64 bits tem o conjunto vazio, e as bibliotecas de RV64 saem do [`libs-build`](libs-build.md).

## 3. Como o GCC escolhe a variante

O compilador recebe `-march` e `-mabi`, ou usa o padrão do build (`rv32i` com `ilp32`) quando faltam. Ele então toma a variante por estas regras, e o `--specs=picolibc.specs` procura o `libc.a` no diretório dessa mesma variante. Se a imagem não traz a biblioteca dela, o compilador cai na da raiz (seção 8), e a biblioteca certa é a gerada pelo [`libs-build`](libs-build.md).

1. O ABI tem de ser o da variante. Não há conversão entre ABIs.
2. O `-march` da variante tem de ser subconjunto do `-march` pedido. Uma biblioteca feita para menos extensões roda num núcleo com mais extensões, e o contrário não vale.
3. A variante e o pedido têm de concordar no A, porque o código das bibliotecas de suporte muda com e sem atômicas.
4. Entre as variantes que cumprem as regras acima, vale a que tem mais extensões em comum com o pedido.

As extensões que não têm variante própria, como Zicsr, Zifencei, Zicntr, Zihpm e Zicclsm, não impedem o pedido de tomar uma variante, e o pedido pega a que não as tem. A tabela usa os nomes da seção 2.1, e a seção 2.4 traz os nomes normalizados que o compilador usa.

| Pedido | Variante usada | Motivo |
| :--- | :--- | :--- |
| `-march=rv32im -mabi=ilp32` | `rv32im/ilp32` | correspondência exata |
| `-march=rv32imc -mabi=ilp32` | `rv32imc/ilp32` | o C tem variante própria |
| `-march=rv32ima -mabi=ilp32` | `rv32ima/ilp32` | o A tem variante própria |
| `-march=rv32imac_zicsr_zifencei -mabi=ilp32` | `rv32imac/ilp32` | Zicsr e Zifencei são ignorados |
| `-march=rv32imc_zba_zbb -mabi=ilp32` | `rv32imc/ilp32` | o B exige Zba, Zbb e Zbs juntos |
| `-march=rv32imc_zba_zbb_zbs -mabi=ilp32` | `rv32imc_zba_zbb_zbs/ilp32` | as três extensões do B |
| `-march=rv32imafdc -mabi=ilp32d` | `rv32imafdc/ilp32d` | correspondência exata |
| `-march=rv32imfd -mabi=ilp32f` | `rv32imfd/ilp32f` | a biblioteca usa o D em hardware e passa só `float` em registradores |
| `-march=rv32ec -mabi=ilp32e` | `rv32ec/ilp32e` | a base E com C |
| `-march=rv32imf -mabi=ilp32e` | `rv32i/ilp32` | nenhuma variante tem `ilp32e` com a base I, o compilador aceita e toma o diretório padrão, e a ligação falha |
| `-march=rv32im -mabi=ilp32f` | nenhuma, o compilador dá erro | o `ilp32f` exige F |
| `-march=rv32efd -mabi=ilp32e` | nenhuma, o compilador dá erro | o `ilp32e` não suporta D |
| `-march=rv64imafdc -mabi=lp64d` | `rv64imafdc/lp64d` | correspondência exata |
| `-march=rv64im -mabi=lp64` | `rv64im/lp64` | correspondência exata |

A variante escolhida para um build pode ser lida com os comandos abaixo.

```bash
riscv32-unknown-elf-gcc -march=rv32imc -mabi=ilp32 -print-multi-directory
riscv32-unknown-elf-gcc -march=rv32imc -mabi=ilp32 --specs=picolibc.specs -print-file-name=libc.a
riscv32-unknown-elf-gcc -print-multi-lib
```

## 4. Bibliotecas C++

A `libsupc++` e a `libstdc++` são construídas no mesmo `Dockerfile`, depois que a picolibc é instalada e conferida, contra os cabeçalhos e a `libc` dela. Cada imagem constrói as bibliotecas das variantes do conjunto `LIBS_SET` da sua largura (192 no `full`), em lotes de `CXX_BATCH` variantes (12 por padrão): cada lote é configurado, construído e instalado, e a árvore de construção dele é apagada antes do próximo, o que mantém o disco em cerca de 0,65 GB por variante do lote.

| Item | Detalhe |
| :--- | :--- |
| Fonte | o submódulo `gcc` do `riscv-gnu-toolchain` no commit `GCC_COMMIT`, em clone raso. A versão dele tem de ser a do compilador instalado |
| Bibliotecas | `libsupc++.a`, `libstdc++.a` e `libstdc++exp.a`, uma para cada variante, no diretório da variante sob `lib` |
| Cabeçalhos | `riscv32-unknown-elf/include/c++/<versão do GCC>`, no sysroot, que o `g++` acha sem opção extra. O `bits/c++config.h` é por variante, em `riscv32-unknown-elf/<diretório da variante>/bits`, e o da variante padrão fica em `riscv32-unknown-elf/bits` |
| Exceções e RTTI | habilitados |
| `libatomic` | não é construída: o GCC a marca como não suportada para `riscv32-unknown-elf` |

Uma variante sem a biblioteca não compila C++, porque falta o `c++config.h` dela. A imagem de cada largura leva só as bibliotecas das variantes dessa largura e do conjunto escolhido; as outras saem do [`libs-build`](libs-build.md).

O `picolibc.specs` liga só o `crt0` e deixa o `*endfile` vazio, então um programa C++ com exceções precisa de `crtbegin` e `crtend`, que registram e terminam os quadros de desenrolamento. O `picolibcpp.specs` (`--specs=picolibcpp.specs`) já os liga, e é o spec indicado para C++. Com o `picolibc.specs`, o spec equivalente é:

```text
*startfile:
crt0-hosted%O%s crtbegin%O%s

*endfile:
crtend%O%s
```

Um programa que usa `new` ou exceções puxa `getentropy` e `read` (e, por segurança, `open` e `close`), que o runtime do programa define, por exemplo devolvendo -1 com `errno` igual a `ENOSYS`.

## 5. Publicação

| Item | Valor |
| :--- | :--- |
| Receita | `docker/base/picolibc/Dockerfile` |
| Workflow | `Picolibc image` |
| Imagens | `base-picolibc` (`WIDTH=32`, as variantes de RV32) e `base-picolibc-rv64` (`WIDTH=64`, as de RV64), construídas pelo mesmo workflow, uma para cada largura |
| Tags | `<commit da picolibc>-<commit do GCC>` e `latest`, em cada imagem |
| Rótulos | `picolibc.commit`, `riscv-gnu-toolchain.commit`, `riscv-gnu-toolchain.variants` (o número de variantes desse GCC) e `libs.set` (o `LIBS_SET` da imagem), além dos `org.opencontainers.image.*` descritos no [README.md](README.md) |
| Agenda | todo dia, 03:10 UTC, e quando a `GCC image` termina com sucesso na `main` |
| Plataformas | `linux/amd64` e `linux/arm64` |

O workflow segue a série 1 (`SERIES`), então o run agendado usa a tag de release `1.x.y` mais recente. O run agendado espera um run da `GCC image` que esteja em andamento, e o fim desse run dispara este workflow de novo com o GCC novo. A tag tem só os dois commits, então o run também compara o número de variantes do rótulo da imagem dessa tag com o do GCC, e constrói de novo quando diferem. As duas imagens são construídas juntas, e a falta de qualquer uma constrói as duas. O workflow passa `LIBS_SET` a partir da variável de repositório de mesmo nome e usa `default` quando ela não está definida. Trocar o conjunto pede um run manual com `force`, porque a tag não o registra.

Cada imagem é construída uma vez, em `linux/amd64`, e publicada para `linux/amd64` e `linux/arm64` por um único `docker/build-push-action`. Os estágios de construção do `Dockerfile` usam `--platform=$BUILDPLATFORM`, então nada roda sob emulação, e o estágio final `FROM scratch` só copia os arquivos. Isso vale porque a picolibc e a libstdc++ são bibliotecas do alvo RISC-V e o conteúdo não depende do host, e porque o `ar` e o `ranlib` da libstdc++ rodam em modo determinístico (`D`), o que torna os `.a` idênticos byte a byte em qualquer máquina. Os dois jobs (32 e 64 bits) são independentes e rodam em máquinas diferentes, no runner `build` ou, com a variável `RUNNERS_BUILD` igual a `hosted`, em `ubuntu-26.04`.

## 6. Execução manual

| Campo | Significado |
| :--- | :--- |
| `commit` | o commit da picolibc; vazio, a tag de release mais recente da série |
| `force` | reconstrói e republica mesmo que a imagem dessa combinação já exista |

## 7. Construindo localmente

```bash
docker build -f docker/base/picolibc/Dockerfile -t base-picolibc \
  --build-arg GCC_IMAGE=base-gcc --build-arg LIBS_SET=default \
  --build-arg PICOLIBC_COMMIT="$(git ls-remote https://github.com/picolibc/picolibc 'refs/tags/1.8.12^{}' | cut -f1)" \
  --build-arg GCC_COMMIT="$(docker image inspect base-gcc --format '{{index .Config.Labels "riscv-gnu-toolchain.commit"}}')" .
```

A imagem de 64 bits sai da mesma receita:

```bash
docker build -f docker/base/picolibc/Dockerfile -t base-picolibc-rv64 --build-arg WIDTH=64 \
  --build-arg GCC_IMAGE=base-gcc --build-arg PICOLIBC_COMMIT=<commit> --build-arg GCC_COMMIT=<commit> .
```

O build do conjunto `full` leva horas, porque constrói a `libstdc++` de 192 variantes. O argumento `LIBS_SET` (seção 2.5) e o argumento `MULTILIB` do [`base-gcc`](base-gcc.md) reduzem as variantes (a lista que a picolibc segue é a do compilador), o que encurta os dois builds.

| Argumento | Padrão | Significado |
| :--- | :--- | :--- |
| `BASE_IMAGE` | `ubuntu:26.04` | imagem base (multi-arquitetura) |
| `GCC_IMAGE` | `ghcr.io/insper-riscv/base-gcc:latest` | o GCC que compila a picolibc |
| `PICOLIBC_COMMIT` | nenhum | o commit da picolibc a compilar |
| `GCC_COMMIT` | nenhum | o commit do GCC dessa imagem, de onde sai o fonte da `libstdc++`, registrado no rótulo `riscv-gnu-toolchain.commit` |
| `WIDTH` | `32` | `32` constrói as variantes de RV32 (a raiz e as `rv32`), e `64` as de RV64 |
| `LIBS_SET` | `default` | o conjunto pré-compilado: `default`, `act4`, `full`, `small`, `tiny` ou `none` (seção 2.5) |
| `CXX_BATCH` | `12` | quantas variantes de `libstdc++` são construídas antes de apagar a árvore de construção |
| `CXX_JOBS` | `auto` | quantos lotes são construídos ao mesmo tempo: um número, ou `auto` para um a cada 7 núcleos do construtor |

## 8. Limitações conhecidas

O que a imagem não entrega, medido com o GCC 16.1.0, e a consequência de cada item.

| # | Limitação | Consequência |
| ---: | :--- | :--- |
| 1 | A `libatomic` está fora do escopo. O GCC a marca como não suportada para `riscv32-unknown-elf` (`libatomic/configure.tgt` trata `*-*-elf*` como `UNSUPPORTED`) | Um `std::atomic` de 4 bytes sai inline nas variantes com A. Os de 8 bytes, e todos os atômicos nas variantes sem A, viram chamadas a `__atomic_*` que ninguém define, e a ligação falha |
| 2 | A extensão Q não é suportada pelo GCC (`extension 'q' is unsupported`, e os ABIs `ilp32q` e `lp64q` são recusados) | Programas em C e C++ com Q não compilam. O montador (`as`) aceita `-march=...q` e monta instruções como `fadd.q` |
| 3 | Um `-march` e um `-mabi` sem variante exata, ou de uma variante sem biblioteca pronta, tomam as bibliotecas da raiz `.`, que é a variante `rv32i/ilp32`, sem erro na escolha | Um programa C de RV32 com `ilp32` liga com elas sem aviso; com outro ABI ou em RV64 a ligação falha, e o C++ de uma variante sem biblioteca não compila. O [`libs-build`](libs-build.md), que o `riscv-tools` chama no `compile`, gera a variante certa |
| 4 | O `picolibc.specs` não liga `crtbegin.o` nem `crtend.o`, e o `picolibc.ld` não serve para C++ (o link falha com `discarded section .eh_frame`) | Para C++ use `--specs=picolibcpp.specs` e o linker script `picolibcpp.ld`, que ligam os dois e tratam o `.eh_frame` |
| 5 | A `libstdc++` pede ao runtime `getentropy`, `read`, `open` e `close` | Um programa com `new` ou exceções falha na ligação sem eles. O Tools gera stubs que devolvem `ENOSYS` quando `toolchain.cxx` está ligado |

---

Copyright 2026 Insper. Licenciado sob a [Apache License, Version 2.0](../../../LICENSE).
