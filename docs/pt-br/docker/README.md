# Imagens Docker: visão geral

🌐 [Português](../../pt-br/docker/README.md) · [English](../../en/docker/README.md)

As imagens Docker do projeto reúnem o que o fluxo de testes RISC-V precisa. Há quatro tipos.

| Tipo | Nome | O que é |
| :--- | :--- | :--- |
| Base | `base-*` | uma ferramenta por imagem (GHDL, Yosys com SBY, os solvers SMT Yices e Bitwuzla, GCC, GCC de Linux com glibc, picolibc, Spike, Rust, Sail, GTKWave) e mais nada; existem para serem copiadas |
| CI | `ci-*` | as imagens em que o CI de um projeto roda; cada uma é a anterior mais outras ferramentas, em níveis |
| Final | `dev_tools` | o último nível, para o Dev Container |
| Avulsa | `ci-flutter` | o Flutter para aplicativos GTK, com `shellcheck`, `shfmt`, `hadolint` e os guias de contribuição, para o CI do PlatformApp, fora da cadeia dos níveis |

Os `Dockerfile`s ficam na pasta `docker` do repositório (`base/`, `ci/` e `dev-tools/`) e um workflow por imagem base e por `ci-flutter`, mais um só (`CI images`) para as quatro montadas, publica as imagens no GitHub Container Registry, em `ghcr.io/<organização>/`. Toda imagem é publicada para `linux/amd64` e `linux/arm64`, exceto a `ci-flutter` (só `linux/amd64`), com as mesmas versões das mesmas ferramentas; o GHDL usa o backend LLVM nas duas, então uma simulação se comporta igual num PC e num ARM como o Mac.

## 1. Os níveis

```text
base-ghdl    base-yosys    base-yices    base-bitwuzla    uv
     └───────────┴──────────┴──────────────┘
                 ▼
            ci-vhdl            GHDL, Yosys, solvers, uv, Python, cocotb, análise estática, lint, guias, riscv-tools
                 │
                 │      base-gcc → base-picolibc(-rv64), base-glibc  base-spike  base-rust
                 │              └────────┬─────────────────┴──────────┘
                 ▼                       ▼
            ci-elf   = ci-vhdl + GCC com picolibc e libstdc++ + GCC de Linux com glibc + Spike + Rust + clang com libclang + clang-format/tidy
                 │
                 │      base-sail
                 │          │
                 ▼          ▼
            ci-act4   = ci-elf + Sail + dependências do ACT4
                 │
                 │      base-gtkwave
                 │          │
                 ▼          ▼
            dev_tools = ci-act4 + GTKWave + usuário dev
```

| Nível | Imagem | Serve para | Acrescenta ao nível anterior |
| :--- | :--- | :--- | :--- |
| 1 | [`ci-vhdl`](ci-vhdl.md) | testes VHDL (cocotb, provas formais) | GHDL, Yosys com SBY, os solvers Yices e Bitwuzla, `uv`, Python 3.14, cocotb, ferramentas de análise estática, `shellcheck`, `shfmt`, `hadolint`, os guias de contribuição em `/opt/org-guides`, `riscv-tools` |
| 2 | [`ci-elf`](ci-elf.md) | gerar ELFs (compilar assembly e C) e rodá-los no Spike | GCC RISC-V com picolibc, GCC de Linux com glibc, Spike, `clang`, `libclang`, `clang-format`, `clang-tidy`, Rust com o alvo `riscv32i-unknown-none-elf`, `rustfmt`, `clippy`, `cargo-audit`, `cargo-deny` e `cargo-binutils` |
| 3 | [`ci-act4`](ci-act4.md) | certificação ACT4 | Sail, dependências de um commit do ACT4 |
| 4 | [`dev_tools`](dev-tools.md) | Dev Container | GTKWave, usuário `dev` |

Cada nível contém todos os de baixo, então um job de CI usa o menor nível que tenha o que ele precisa.

### 1.1. Bibliotecas C e C++ sob demanda

O GCC bare-metal lista 384 variantes de biblioteca, mas a `ci-elf` e os níveis acima dela trazem a `libc`, a `libstdc++` e a `libgcc` prontas só da variante `rv32i/ilp32`, e nenhuma de RV64. Toda outra variante é gerada na hora pelo comando `libs-build`, em cerca de 2 minutos ([libs-build.md](libs-build.md)). Com o `riscv-tools` (`compile` e `build-libs`), o resultado fica na pasta `build/libs` do projeto, e os usos seguintes da mesma variante o reaproveitam. Esse é o conjunto `default` da variável `LIBS_SET`; os outros conjuntos estão na seção 2.5 de [base-picolibc.md](base-picolibc.md). O GCC de Linux com a glibc traz as suas variantes prontas ([base-glibc.md](base-glibc.md)).

As imagens base, uma por ferramenta:

| Imagem | Contém | Arquivo |
| :--- | :--- | :--- |
| `base-ghdl` | `/opt/ghdl` | [base-ghdl.md](base-ghdl.md) |
| `base-yosys` | `/opt/yosys` (Yosys e SBY) | [base-yosys.md](base-yosys.md) |
| `base-yices` | `/opt/yices` (o solver Yices 2) | [base-yices.md](base-yices.md) |
| `base-bitwuzla` | `/opt/bitwuzla` (o solver Bitwuzla) | [base-bitwuzla.md](base-bitwuzla.md) |
| `base-gcc` | `/opt/riscv-foundation/riscv32-elf` (binutils, GCC, libgcc, GDB com Python e Guile e OpenOCD) | [base-gcc.md](base-gcc.md) |
| `base-picolibc` | os arquivos que a picolibc instala no sysroot do GCC | [base-picolibc.md](base-picolibc.md) |
| `base-picolibc-rv64` | os mesmos arquivos para as variantes de 64 bits | [base-picolibc.md](base-picolibc.md) |
| `base-glibc` | `/opt/riscv-foundation/riscv-linux` (o GCC de Linux com a glibc, os cabeçalhos do kernel e a libstdc++, RV32 e RV64) | [base-glibc.md](base-glibc.md) |
| `base-spike` | `/opt/riscv-foundation/spike` | [base-spike.md](base-spike.md) |
| `base-rust` | `/opt/rust` (o toolchain do Rust com os alvos bare-metal RV32 e as ferramentas do `cargo`) | [base-rust.md](base-rust.md) |
| `base-sail` | `/opt/riscv-foundation/sail` | [base-sail.md](base-sail.md) |
| `base-gtkwave` | `/opt/gtkwave` | [base-gtkwave.md](base-gtkwave.md) |

Uma imagem base não tem sistema de arquivos além do diretório de instalação, então não pode ser executada.

## 2. Tags e rótulos

| Imagem | Tags |
| :--- | :--- |
| `base-*` | o commit (ou a versão) da ferramenta e `latest`; o formato exato está no arquivo de cada uma |
| `ci-vhdl`, `ci-elf`, `ci-act4` e `dev_tools` | `latest`, `sha-<commit do Infra>` e uma tag de combinação que nomeia tudo o que entrou na imagem |
| `ci-flutter` | a versão do Flutter e `latest` |

A tag de combinação de um nível acima nomeia o início do digest da imagem abaixo e os componentes que ele acrescenta. Um componente é nomeado pela versão quando uma tag de release aponta para o seu commit (`6.0.0` no GHDL, `0.70` no Yosys, `2026.10.29` no GCC quando o commit dele é uma release datada) e pelos 7 primeiros caracteres do commit quando nenhuma aponta (Spike, Sail, GTKWave e ACT4 seguem uma branch). Uma tag tem no máximo 128 caracteres. Qualquer mudança em qualquer nível de baixo gera, portanto, uma combinação nova.

Toda imagem leva os rótulos `org.opencontainers.image.title`, `description`, `source`, `revision` (o commit deste repositório que a construiu) e `created`, definidos pelo workflow, e os rótulos dos seus componentes, listados na página de cada imagem; uma imagem montada herda os dos níveis de baixo. Os rótulos são definidos explicitamente porque uma imagem construída sobre a base Ubuntu herdaria o título, a descrição e a data da imagem do Ubuntu.

## 3. Usando as imagens de CI

Escolha o nível que tem as ferramentas do job. Interativamente, com o diretório atual montado:

```bash
docker run --rm -it -v "$PWD:/workspace" ghcr.io/insper-riscv/ci-elf:latest
```

Num job do GitHub Actions:

```yaml
jobs:
  sim:
    runs-on: ubuntu-26.04
    container:
      image: ghcr.io/insper-riscv/ci-elf:latest
    steps:
      - uses: actions/checkout@v7.0.1
      - run: riscv32-unknown-elf-gcc --version
```

A tag `sha-<commit>` nomeia o commit do Infra, não o conteúdo, e passa para a imagem nova quando o mesmo commit é reconstruído. Só o digest (`<imagem>@sha256:...`) identifica um conteúdo, e a limpeza da seção 6 apaga o que a `latest` não alcança.

## 4. Atualização automática

Cada imagem base tem um workflow que roda todo dia (UTC), sem campo a preencher. As quatro imagens montadas (`ci-vhdl`, `ci-elf`, `ci-act4` e `dev_tools`) são construídas por um workflow só, o `CI images`, cujos jobs rodam um depois do outro, do nível 1 ao 4. Ele roda todo dia, o que também consulta o `uv` (que não tem imagem base) e pega o GTKWave mais recente, e quando uma imagem base que ele usa termina. Uma imagem base que não acha novidade ainda termina com sucesso, então o workflow roda todo dia depois das bases.

| Workflow | Quando | O que observa |
| :--- | :--- | :--- |
| `GHDL image` | todo dia, 03:00 | a release `6.x.y` mais recente |
| `Picolibc image` | todo dia, 03:10, e quando a `GCC image` termina | a release `1.x.y` mais recente, compilada com o GCC mais recente |
| `Yosys image` | todo dia, 03:00 | a release `v0.N` mais recente do Yosys, com o `sby` da mesma versão |
| `Yices image` | todo dia, 03:00 | a release `Yices-2.N.P` ou `yices-2.N.P` mais recente |
| `Bitwuzla image` | todo dia, 03:00 | a release `0.N.P` mais recente |
| `GTKWave image` | todo dia, 03:00 | a ponta da branch `lts` |
| `Spike image` | todo dia, 03:00 | o commit mais recente do upstream com CI verde (pode esperar até 60 minutos por um CI em andamento) |
| `Rust image` | todo dia, 03:00 | a release estável mais recente do Rust, do `cargo-audit`, do `cargo-deny` e do `cargo-binutils` |
| `GCC image` | todo dia, 03:00 | o commit mais recente do `riscv-gnu-toolchain` cujo `Build` passou |
| `Glibc image` | todo dia, 03:20, e quando a `GCC image` termina | o commit do `riscv-gnu-toolchain` da `base-gcc` mais recente e o release `vX.Y` mais alto do kernel Linux |
| `Sail image` | todo dia, 03:00 | o commit mais recente da `master` do Sail cujo `ci.yml` upstream passou e que declara a versão do Sail exigida pelo commit verde mais recente do ACT4 |
| `CI images` | todo dia, 03:00, quando `GHDL image`, `Yosys image`, `Yices image`, `Bitwuzla image`, `GCC image`, `Picolibc image`, `Spike image`, `Rust image`, `Sail image` ou `Glibc image` termina, e quando o `Tools watch` ou o `Org guides watch` o dispara | o `uv` mais recente da série 0, o Tools, o plugin do GHDL, as ferramentas de análise estática, as imagens base acima, o GTKWave e, em cada nível, a imagem do nível abaixo |
| `Flutter image` | todo dia, 03:20 | a release estável mais recente do Flutter |
| `Tools watch` | a cada 20 minutos | a release `vX.Y.Z` mais recente do Tools, comparada com o rótulo `tools.commit` da `ci-vhdl:latest`; se diferem, dispara o `CI images` com `from_level` em `vhdl`. Não dispara enquanto um `CI images` está na fila ou em execução, nem por três horas depois de uma execução que falhou |
| `Org guides watch` | a cada 30 minutos | a ponta da `main` do `insper-riscv/.github`, comparada com o rótulo `org-guides.commit` da `ci-vhdl:latest` e da `ci-flutter:latest`; se diferem, dispara o `CI images` com `from_level` em `vhdl` ou o `Flutter image`. Uma imagem sem o rótulo fica para a execução da madrugada, e as regras de fila e de espera depois de falha são as do `Tools watch` |

Um run constrói **só se a imagem para aquela versão ainda não existir**; sem novidade, termina em segundos com um aviso.

Os componentes que seguem um commit em vez de uma release (`GCC image`, `Spike image`, `Sail image` e, no `CI images`, o ACT4) escolhem o commit mais novo em que os workflows do upstream que eles exigem passaram. O resumo do run deles mostra, para o commit examinado, os workflows do upstream exigidos, os commits examinados com a data e o resultado de cada um (`green`, `failed`, `pending`, `none` ou `rejected`), e o commit escolhido. O `Spike image` exige o `continuous-integration.yml` (Continuous Integration) e o `debug-smoke.yml` (Debug Quick Test) do upstream, e espera até 60 minutos por um commit mais novo em execução. O `Sail image` e o ACT4 (que exige o `regress.yml`, ACT Regression, do ramo `act4`) esperam até 5 minutos, e o `GCC image` não espera. O `Sail image` examina só os commits que declaram a versão do Sail exigida pelo ACT4, marca os outros como `rejected` e, quando a imagem do commit escolhido já existe, só move a tag `latest` para ela ([base-sail.md](base-sail.md)).

As regras que valem para as imagens montadas (`ci-*` e `dev_tools`), que o `CI images` aplica em cada nível:

Cada nível tem um estágio antes dele, e o estágio diz o que escolheu numa anotação do run e no resumo dele, uma tabela com a versão, a data e o commit de cada componente.

| Estágio | Nível | O que escolhe e informa |
| :--- | :--- | :--- |
| `plan-vhdl` | 1, `ci-vhdl` | as versões de uv, Python, cocotb, click, Tools e das ferramentas de análise estática e os commits de GHDL, Yosys, SBY, Yices, Bitwuzla e do plugin do GHDL |
| `plan-elf` | 2, `ci-elf` | os commits do GCC, da picolibc e do Spike, o digest da `base-glibc`, o número de variantes de biblioteca do GCC e as versões do Rust e das ferramentas do `cargo` da `base-rust` |
| `plan-act4` | 3, `ci-act4` | o commit do Sail e a versão dele, e o commit do ACT4 |
| `plan-dev_tools` | 4, `dev_tools` | o commit do GTKWave |

1. Cada estágio lê os commits nos rótulos dos componentes do seu nível e o digest da imagem do nível abaixo (a que acabou de ser construída no run, ou a publicada para a combinação). Com eles nomeia a combinação e decide se o nível é construído.
2. Se um componente de um nível ainda não foi publicado, o estágio dele termina com um aviso, sem falhar, e esse nível e os de cima não rodam até os componentes terminarem. Um run manual sem eles falha, com uma mensagem que aponta os workflows a rodar antes.
3. Se um workflow de que ela depende está na fila ou em execução, o `plan-vhdl` pula todos os estágios com um aviso, e o fim desse run a dispara de novo; o último a terminar faz a única montagem. Um run manual nunca adia.
4. Cada nível publica só para uma combinação que ainda não existe. Um nível pulado por esse motivo não impede o seguinte, porque a imagem abaixo dele pode ter mudado; um nível que falha impede os de cima.
5. O número de variantes de biblioteca do GCC é gravado num rótulo da `base-gcc` e da `base-picolibc`. O `Picolibc image` constrói de novo quando o número da imagem dele difere do do GCC, mesmo com os mesmos commits na tag, e o `plan-elf` põe o número na combinação da `ci-elf`. Assim um run do `GCC image` em que a receita mude o número de variantes reconstrói o mesmo commit, e ele percorre a picolibc, a imagem ELF e os níveis de cima sem run manual no meio.

**Uma receita de componente alterada é construída pelo workflow `Recipes`.** No pull request, cada imagem que a mudança afeta é construída em `dry-run` (só `linux/amd64`, com o autoteste da imagem e sem publicar nada), então uma receita quebrada aparece antes do merge. No merge na `main`, os mesmos workflows rodam com `force` e publicam. O que cada arquivo afeta está em `.github/scripts/recipe-workflows.table`, inclusive os scripts que as receitas copiam, como `scripts/gcc-multilib.sh` (`GCC image`) e os das bibliotecas (`Picolibc image` e `CI images`), e o comentário `Recipe PR warning` do pull request lista as imagens afetadas. O pull request de um fork não constrói, porque o token dele é de leitura. Os quatro níveis do `CI images` têm tratamento próprio, descrito a seguir.

Os quatro níveis do `CI images` têm um tratamento próprio, porque a receita deles não tem versão a observar:

| Evento | O que o `CI images` faz |
| :--- | :--- |
| Pull request que muda `docker/ci/**`, `docker/dev-tools/**`, `scripts/libs-*`, `scripts/cxx-libs*`, `scripts/gdb-sources.gdb` ou os workflows `ci-images.yml` e `build-image.yml` | constrói só os níveis alterados, em `linux/amd64`, com os níveis de baixo tirados da `latest`, roda a checagem da imagem e não publica nada. Uma mudança de workflow vale para os quatro níveis. Pull request de fork não roda |
| Push na `main` que muda uma dessas receitas ou scripts | reconstrói e publica a partir do nível mais baixo alterado, como um `from_level` manual |

Um pull request nunca dispara a limpeza nem o `workflow_run` de outro workflow.

Cada arquitetura é construída num runner próprio (`ubuntu-26.04` para `linux/amd64` e `ubuntu-26.04-arm` para `linux/arm64`), porque os builds do GCC e do GHDL levam horas sob emulação. Um job final junta as duas imagens num manifesto único com as tags, e `docker pull` entrega a cada máquina a sua.

A `base-picolibc` e a `base-picolibc-rv64` são a exceção. A picolibc e a libstdc++ são bibliotecas do alvo RISC-V, então o conteúdo não depende da arquitetura da máquina que compila, e cada imagem é construída uma vez, em `linux/amd64`, por um único `docker/build-push-action` com `platforms: linux/amd64,linux/arm64`. O estágio final do `Dockerfile` só copia os arquivos, então a variante `linux/arm64` sai sem executar nada, e não há job de manifesto à parte. Os dois são as duas linhas de uma matriz do mesmo job (`WIDTH` 32 e 64) e rodam no runner `build` (autohospedado) ou, com a variável `RUNNERS_BUILD` igual a `hosted`, em `ubuntu-26.04`.

### 4.1. Publicação em duas etapas

O `build-image.yml` publica primeiro as tags do commit e a tag `candidate`, confere a imagem publicada com o mesmo autoteste que já rodou antes do envio e só então move o `latest`. Antes de movê-lo, copia o `latest` de hoje para a tag `previous`, a imagem de rollback. Uma imagem que não passa na checagem nunca chega ao `latest`.

### 4.2. Execução manual

Todo workflow de imagem pode ser disparado em **Actions → Run workflow**. Quem pode disparar está na seção 5. Os componentes têm `commit` (vazio: o mais recente) e `force` (reconstrói e republica mesmo que a imagem daquele commit já exista). O `CI images` tem `from_level` no lugar de `force`: reconstrói esse nível e os de cima, seja o que estiver publicado; os demais campos estão no arquivo de cada imagem.

## 5. Publicação e segurança

Os workflows de imagem publicam em `ghcr.io/<organização>/`, com o `GITHUB_TOKEN` do próprio run. A visibilidade de cada pacote (público ou privado) é definida nas configurações do pacote no GitHub, e não pelo workflow. Todos os pacotes precisam ficar acessíveis a quem vai usá-los, e o `CI images` lê os pacotes dos componentes.

A execução manual, de publicação ou de limpeza, é autorizada pelo GitHub: só dispara um workflow quem é membro da organização e tem permissão de escrita no repositório. Os runs agendados e os que o `Tools watch` e o `Org guides watch` disparam partem da `main`, e a proteção dela é o portão desse caminho.


### 5.1. Verificando uma imagem

Todo digest publicado pelo `build-image.yml`, pelo `Picolibc image` e pelo `Flutter image` é assinado com o `cosign`, sem chave (a identidade é a do workflow, registrada no Rekor), e leva duas atestações no registro: o SBOM em SPDX e a proveniência do build. A assinatura vale para o digest, então cobre todas as tags dele.

```bash
digest=$(docker buildx imagetools inspect ghcr.io/insper-riscv/ci-vhdl:latest --format '{{.Manifest.Digest}}')
cosign verify "ghcr.io/insper-riscv/ci-vhdl@$digest" \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  --certificate-identity-regexp '^https://github.com/insper-riscv/Infra/\.github/workflows/'
gh attestation verify "oci://ghcr.io/insper-riscv/ci-vhdl@$digest" --owner insper-riscv
```

O SBOM cobre a plataforma `linux/amd64` da imagem. A limpeza da seção 6 mantém a assinatura e as atestações das imagens que mantém.

### 5.2. Hashes e checksums nas instalações

| Instalação | Verificação |
| :--- | :--- |
| `riscv-tools` (`ci-vhdl`) | as dependências saem do `uv.lock` do commit do Tools com os hashes (`uv export` sem `--no-hashes`) e entram com `--require-hashes`; o pacote do Tools vem do commit fixado, que é o hash dele |
| `cocotb` e `click` (`ci-vhdl`), ferramentas de análise estática (`ci-vhdl`), `meson` e `ninja` e a suíte de depuração (`ci-elf`) | o `uv pip compile --generate-hashes` resolve a versão pedida e todas as dependências, e a instalação usa `--require-hashes` sobre esse arquivo. O hash vem do mesmo índice (PyPI), então garante que o instalado é o resolvido, não a autenticidade do índice |
| Sail, Rust (`rustup-init`), `cargo-deny`, Flutter | o SHA-256 vem do próprio fornecedor (a API de releases do GitHub, `.sha256` do `static.rust-lang.org`, a lista de releases do Flutter). Prova integridade, não autenticidade, e nenhum deles publica assinatura que o build possa conferir sem fixar uma chave. Fixar o SHA-256 no repositório contradiria a atualização automática das imagens, que escolhe a versão a cada execução |

### 5.3. O que fica flutuante e o que fica gravável

- As imagens internas `ghcr.io/insper-riscv/*:latest`, as actions por versão e as ferramentas de lint e do Rust seguem flutuando por decisão do mantenedor (tabela de versões do `CONTRIBUTING.md`).
- O `CARGO_HOME` das imagens `base-rust` e `ci-elf` e o cache do `uv` da `ci-act4` ficam graváveis por qualquer usuário: são caches que o `cargo` e o `uv` escrevem (arquivos de trava incluídos) com o id de quem roda o contêiner, `root` no CI e o id do host num `docker run -u`. O `bin` do Rust fica só do `root`. O checkout do `riscv-arch-test` na `ci-act4` fica só legível, com diretórios `1777` como o `/tmp`: qualquer usuário cria o `work/` e o `.venv`, e ninguém altera um arquivo da imagem.
- A opção `non_provider_patterns` e a `validity_checks` do secret scanning ficam desligadas por limitação do plano gratuito do GitHub.


## 6. Limpando versões antigas

Cada publicação acrescenta versões ao pacote, e nenhum workflow as remove sozinho. O `scripts/cleanup-images.sh` apaga as antigas e mantém o que as tags `latest` e `previous` alcançam: o manifesto com a tag `latest` (e o da `previous`) e todos os manifestos abaixo dele (a imagem de cada arquitetura e a atestação). Esses manifestos não têm tag própria e são o que mantém o `latest` baixável, então um simples "apagar as versões sem tag" o quebraria. Todo o resto é apagado, com tag ou sem, incluindo as tags de commits anteriores.

```bash
scripts/cleanup-images.sh                        # todos os pacotes, só listando
scripts/cleanup-images.sh base-gcc dev_tools    # só estes, só listando
scripts/cleanup-images.sh --delete base-gcc     # apaga de verdade
```

| Salvaguarda | O que faz |
| :--- | :--- |
| Listar primeiro | só apaga com `--delete` (no workflow: o campo `delete`, desligado por padrão) |
| Idade mínima | uma versão mais nova que `MIN_AGE_MINUTES` (120 por padrão) nunca é apagada, porque uma publicação envia a imagem de cada arquitetura sem tag e só no fim põe a tag no manifesto acima delas |
| Sem `latest` | um pacote sem versão com a tag `latest`, ou cujo manifesto não pode ser lido, não é tocado |
| Manifesto ausente | um manifesto que o `latest` referencia e que não está mais no registro vira um aviso e não interrompe a execução |
| Erro de leitura | qualquer outro erro ao ler um manifesto (rede, limite de requisições, autenticação) deixa o pacote intocado |
| Argumentos | uma opção desconhecida, um nome que não é de pacote ou um `MIN_AGE_MINUTES` que não é um inteiro encerram com status 2, sem apagar nada |

O workflow `Clean up old image versions` o roda à mão. Com `delete` ligado, ele também se recusa a rodar enquanto algum workflow de imagem estiver na fila ou em execução.

## 7. Revertendo uma imagem

Uma imagem ruim publicada em `latest` chega a todos os repositórios na próxima execução deles. O caminho depende de a versão anterior ainda estar no registro, o que vale enquanto a limpeza da seção 6 mantém a `previous`: ela guarda o que o `latest` e a `previous` alcançam.

| Situação | Procedimento |
| :--- | :--- |
| A versão anterior ainda tem a tag `previous` | Aponte o `latest` para ela com `docker buildx imagetools create --tag ghcr.io/insper-riscv/<imagem>:latest ghcr.io/insper-riscv/<imagem>:previous`. Precisa de permissão de escrita no pacote, e o gate do próprio repositório já cai sozinho na `previous` quando a `latest` não passa na checagem das ferramentas |
| A versão anterior ainda está no pacote, sem a tag | Descubra o digest dela na página do pacote no GitHub (**Packages → Versions**) e use-o no lugar de `:previous`, como `ghcr.io/insper-riscv/<imagem>@sha256:<digest>` |
| A limpeza já apagou a versão anterior | Reverta a receita (ou a versão da ferramenta) numa pull request, faça o merge e rode o workflow da imagem com `force` (ou o `CI images` com `from_level`), como na seção 4.2 |

Rode a limpeza de novo só quando a imagem boa estiver publicada e confirmada.

---

Copyright 2026 Insper. Licenciado sob a [Apache License, Version 2.0](../../../LICENSE).
