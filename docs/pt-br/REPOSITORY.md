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
| Atualização | `Tools watch`, `Org guides watch`, o aviso de receitas alteradas e o `Recipes`, que constrói a receita alterada no pull request (dry-run) e a publica no merge |
| Verificação | `lint`, a conferência da árvore, o `Libs build test` e o autoteste da ação `version-bump` |
| Manutenção | A limpeza de versões antigas e o `Failure alert`, que abre um Issue (ou comenta no aberto) quando um workflow agendado falha |

O `Tools watch` dispara a reconstrução das imagens quando o Tools publica uma versão nova, e os repositórios passam a usar a imagem nova sem nenhuma edição. Ele não dispara enquanto um `CI images` está na fila ou rodando, nem por três horas depois de uma execução que falhou.

O build das imagens resolve nomes primeiro pelos DNS do runner e depois por 1.1.1.1 e 8.8.8.8. A variável `BUILD_DNS`, uma lista TOML como `["1.1.1.1"]`, substitui essa lista.

## 3. Scripts dos workflows

Os scripts de `.github/scripts/` fazem o seguinte:

1. Escolhem o commit mais recente do upstream cujo CI passou, com o autoteste `test-green-commit.sh`.
2. Escolhem a versão do Sail, com o autoteste `test-sail-version.sh`.
3. Descobrem as versões mais recentes do Rust e a tag da `base-rust`.
4. Montam os nomes de versão e o resumo das execuções.
5. Descobrem a release mais recente do `shellcheck`, do `shfmt` e do `hadolint` e o commit dos guias da organização (`latest-lint.sh`).
6. Publicam o manifesto em duas etapas, com o candidato, a promoção ao `latest` e a tag `previous` (`image-publish.sh`, com o autoteste `test-image-publish.sh`).
7. Dizem que workflows de imagem um arquivo deixa defasado (`recipe-workflows.sh` e `recipe-workflows.table`, com `test-recipe-workflows.sh`), para o `Recipes` e o `Recipe PR warning`.
8. Escolhem a tag do kernel da `Glibc image` cujo tarball consta na lista assinada (`kernel-tag.sh`, com `test-kernel-tag.sh`).
9. Escolhem a imagem em que o gate do próprio repositório roda, a `latest` ou, se ela está quebrada, a `previous` (`pick-image.sh`, com `test-pick-image.sh`).
10. Abrem um Issue quando um workflow agendado falha (`failure-alert.sh`, com `test-failure-alert.sh`).

O workflow `selftests` roda todo `test-*.sh` de `.github/scripts/` no pull request.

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
