# Pastas, ações compostas e workflows

🌐 [Português](../pt-br/REPOSITORY.md) · [English](../en/REPOSITORY.md)

## 1. Pastas

| Caminho | Conteúdo |
| :--- | :--- |
| `docker/` | A receita (`Dockerfile`) de cada imagem, em `base/` para as ferramentas, `ci/` para os níveis e `dev-tools/` |
| `.github/workflows/` | Os workflows da seção 2 |
| `.github/scripts/` | Os scripts da seção 3 |
| `.github/actions/` | As ações compostas da seção 4 |
| `scripts/` | A lista de variantes do GCC, o conjunto pré-compilado das bibliotecas, o build das bibliotecas C++, o `libs-build` que gera uma variante sob demanda com a árvore reduzida do GCC de que precisa, os caminhos de fontes do GDB e a limpeza de versões antigas dos pacotes |
| `tests/` | Os testes da ação `version-bump`, do `.dockerignore` (`test_dockerignore.py`), da limpeza de pacotes, da ação `ci-plan` e dos scripts das bibliotecas sob demanda, os testes de shell `libs-*.sh`, que geram, ligam e depuram as bibliotecas dentro da `ci-elf`, e o `isa_extensions.py`, que confere nela as extensões da Fase 1 |
| `pyproject.toml` e `uv.lock` | O ambiente dos testes e das ferramentas de Python dos guias (`dulwich`, `pytest`, `pylint`, `pyright`, `deptry` e `ruff`) |
| `docs/` | Os documentos, em `en/` e `pt-br/` |

## 2. Workflows

| Grupo | Workflows |
| :--- | :--- |
| Imagens | Um por ferramenta das imagens base, o `Flutter image`, o `CI images` para os níveis `ci-vhdl`, `ci-elf`, `ci-act4` e `dev_tools` e o build compartilhado |
| Atualização | `Tools watch`, `Org guides watch` e o aviso de receitas alteradas |
| Verificação | `lint`, a conferência da árvore, o `Libs build test` e o autoteste da ação `version-bump` |
| Manutenção | A limpeza de versões antigas |

O `Tools watch` dispara a reconstrução das imagens quando o Tools publica uma versão nova, e os repositórios passam a usar a imagem nova sem nenhuma edição. Ele não dispara enquanto um `CI images` está na fila ou rodando, nem por três horas depois de uma execução que falhou.

O build das imagens resolve nomes primeiro pelos DNS do runner e depois por 1.1.1.1 e 8.8.8.8. A variável `BUILD_DNS`, uma lista TOML como `["1.1.1.1"]`, substitui essa lista.

## 3. Scripts dos workflows

Os scripts de `.github/scripts/` fazem o seguinte:

1. Escolhem o commit mais recente do upstream cujo CI passou, com o autoteste `test-green-commit.sh`.
2. Escolhem a versão do Sail, com o autoteste `test-sail-version.sh`.
3. Descobrem as versões mais recentes do Rust e a tag da `base-rust`.
4. Montam os nomes de versão e o resumo das execuções.
5. Descobrem a release mais recente do `shellcheck`, do `shfmt` e do `hadolint` e o commit dos guias da organização (`latest-lint.sh`).
6. Montam os estágios do `CI images`, um script por passo, que o workflow só chama:

| Script | Passo |
| :--- | :--- |
| `ci-from.sh`, `ci-levels.sh`, `ci-decide.sh` | quais níveis o evento altera e se cada um se constrói (autoteste `test-ci-levels.sh`) |
| `ci-uv.sh`, `ci-python.sh`, `ci-analysis.sh`, `ci-plugin.sh`, `ci-tools-commit.sh` | as versões e os commits que entram na `ci-vhdl` |
| `ci-pins-vhdl.sh`, `ci-skip-vhdl.sh`, `ci-pins-elf.sh`, `ci-sail.sh`, `ci-act4-commit.sh`, `ci-act4-version.sh`, `ci-gtkwave.sh` | os commits lidos dos rótulos das imagens dos componentes e a decisão de pular |
| `ci-combo.sh` | o nome da combinação de um nível e a decisão de construí-lo, igual nos níveis 2, 3 e 4 (autoteste `test-ci-combo.sh`) |
| `ci-say-vhdl.sh`, `ci-say-elf.sh`, `ci-say-act4.sh`, `ci-say-devtools.sh` | a anotação e o resumo de cada estágio, com `ci-say-lib.sh` |
| `label.sh` | a função `label`, que lê um rótulo de uma imagem publicada (também usada pelo `Sail image` e pelo `Picolibc image`) |
| `image-checks/*.sh` | a checagem de cada nível, que o `build-image.yml` roda dentro da imagem antes de publicar (entrada `check-script`) |
7. Decidem se a imagem de uma versão já está publicada e precisa ser construída (`decide-build.sh`, com o autoteste `test-decide-build.sh`), no lugar da mesma lógica repetida em cada workflow.

## 4. Ações compostas

Os repositórios do projeto reutilizam as ações abaixo, chamadas por `insper-riscv/Infra/.github/actions/<ação>@main`.

| Ação | O que faz | Entradas | Saídas |
| :--- | :--- | :--- | :--- |
| `ci-plan` | Resolve as imagens de CI (o digest que a tag `latest` tem no run) e diz, para cada trabalho caro que o chamador declara, se o resultado de uma execução anterior pode ser reaproveitado | `gates`, uma linha `nome\|imagem\|caminhos` por trabalho, e `token` | `images` e `gates`, em JSON, com `key`, `artifact` e `skip` por trabalho |
| `host-dns` | Descobre os DNS do runner e devolve a lista TOML que o build das imagens usa na seção `[dns]` do BuildKit, sem os de loopback e com 1.1.1.1 e 8.8.8.8 no fim | Nenhuma | `nameservers` |
| `version-bump` | Falha o pull request que muda o repositório sem subir a versão do `pyproject.toml` e do `uv.lock`, lendo o repositório com a biblioteca `dulwich` pelo `uv run --script` (a ação instala o `uv` quando falta) | `base`, a ref já buscada (`origin/main`), e `exempt`, globs de caminhos isentos | Nenhuma |

### 4.1. Regras do `ci-plan`

- A imagem de um trabalho é `ci-vhdl`, `ci-elf`, `ci-act4`, `dev_tools` ou `ci-flutter`. A referência em `images` usa esse digest (a tag `latest` quando ele não pode ser lido). A chave junta o digest atual da `latest` dela com os arquivos dos caminhos (`!` exclui; sem caminho incluído, a árvore inteira).
- O job que passa envia um artefato com o nome `artifact`; sem ele nada é reaproveitado.
- Nada é pulado em run agendado, manual ou com debug logging, quando o digest não pode ser lido anonimamente ou quando o artefato veio de um fork.

### 4.2. Regras do `version-bump`

A ação não exige a versão quando a base não tem `pyproject.toml` ou quando só mudam ponteiros de submódulo e caminhos isentos. Os caminhos isentos por padrão são `docs/**`, `**/*.md`, `LICENSE`, `AUTHORS*`, `CITATION.cff`, `codeclone.baseline.json` e `.github/**`.

O workflow `version-bump-selftest.yml` roda a ação da própria branch num runner hospedado, com o `uv` do runner e sem ele. Assim uma mudança é testada antes de chegar aos repositórios que a usam como check obrigatório.

---

Copyright 2026 Insper. Licenciado sob a [Apache License, Version 2.0](../../LICENSE).
