# Pastas, ações compostas e workflows

🌐 [Português](../pt-br/REPOSITORY.md) · [English](../en/REPOSITORY.md)

## 1. Pastas

| Caminho | Conteúdo |
| :--- | :--- |
| `docker/` | A receita (`Dockerfile`) de cada imagem, em `base/` para as ferramentas, `ci/` para os níveis e `dev-tools/` |
| `.github/workflows/` | Os workflows da seção 2 |
| `.github/scripts/` | Os scripts da seção 3 |
| `.github/actions/` | As ações compostas da seção 4 |
| `.github/dependabot.yml` | As atualizações semanais das actions, das imagens base externas das receitas e do `uv.lock`; as imagens internas `:latest` ficam de fora. O pull request do Dependabot que muda `docker/` ou o `uv.lock` precisa de um commit que suba a versão do `pyproject.toml` |
| `scripts/` | A lista de variantes do GCC, o conjunto pré-compilado das bibliotecas, o build das bibliotecas C++, o `libs-build` que gera uma variante sob demanda com a árvore reduzida do GCC de que precisa, os caminhos de fontes do GDB e a limpeza de versões antigas dos pacotes |
| `tests/` | Os testes da ação `version-bump`, do `.dockerignore` (`test_dockerignore.py`), da limpeza de pacotes, da ação `ci-plan` e dos scripts das bibliotecas sob demanda, os testes de shell `libs-*.sh`, que geram, ligam e depuram as bibliotecas dentro da `ci-elf`, e o `isa_extensions.py`, que confere nela as extensões da Fase 1 |
| `pyproject.toml` e `uv.lock` | O ambiente dos testes e das ferramentas de Python dos guias (`dulwich`, `pytest`, `pylint`, `pyright`, `deptry` e `ruff`) |
| `docs/` | Os documentos, em `en/` e `pt-br/` |

## 2. Workflows

| Grupo | Workflows |
| :--- | :--- |
| Imagens | Um por ferramenta das imagens base, o `Flutter image`, o `CI images` para os níveis `ci-vhdl`, `ci-elf`, `ci-act4` e `dev_tools` e o build compartilhado |
| Atualização | `Tools watch`, `Org guides watch`, o aviso de receitas alteradas e o `Recipes`, que constrói a receita alterada no pull request (dry-run) e a publica no merge |
| Verificação | `lint`, a conferência da árvore, o `Libs build test`, o autoteste da ação `version-bump` e o workflow `selftests`, que roda no pull request os autotestes do `green-commit.sh` e do `sail-version.sh` |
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
8. Publicam o manifesto em duas etapas, com o candidato, a promoção ao `latest` e a tag `previous` (`image-publish.sh`, com o autoteste `test-image-publish.sh`).
9. Dizem que workflows de imagem um arquivo deixa defasado (`recipe-workflows.sh` e `recipe-workflows.table`, com `test-recipe-workflows.sh`), para o `Recipes` e o `Recipe PR warning`.
10. Escolhem a tag do kernel da `Glibc image` cujo tarball consta na lista assinada (`kernel-tag.sh`, com `test-kernel-tag.sh`).
11. Escolhem a imagem em que o gate do próprio repositório roda, a `latest` ou, se ela está quebrada, a `previous` (`pick-image.sh`, com `test-pick-image.sh`).
12. Abrem um Issue quando um workflow agendado falha (`failure-alert.sh`, com `test-failure-alert.sh`).

O workflow `selftests` roda todo `test-*.sh` de `.github/scripts/` no pull request.

## 4. Ações compostas

Os repositórios do projeto reutilizam as ações abaixo, chamadas por `insper-riscv/Infra/.github/actions/<ação>@main`.

| Ação | O que faz | Entradas | Saídas |
| :--- | :--- | :--- | :--- |
| `ci-plan` | Resolve as imagens de CI (o digest que a tag `latest` tem no run) e diz, para cada trabalho caro que o chamador declara, se o resultado de uma execução anterior pode ser reaproveitado | `gates`, uma linha `nome\|imagem\|caminhos` por trabalho, `workflows` e `token` | `images` e `gates`, em JSON, com `key`, `artifact` e `skip` por trabalho |
| `host-dns` | Descobre os DNS do runner e devolve a lista TOML que o build das imagens usa na seção `[dns]` do BuildKit, sem os de loopback e com 1.1.1.1 e 8.8.8.8 no fim | Nenhuma | `nameservers` |
| `version-bump` | Falha o pull request que muda o repositório sem subir a versão do `pyproject.toml` e do `uv.lock`, lendo o repositório com a biblioteca `dulwich` pelo `uv run --script` (a ação instala o `uv` quando falta) | `base`, a ref já buscada (`origin/main`), e `exempt`, globs de caminhos isentos | Nenhuma |

### 4.1. Regras do `ci-plan`

- A imagem de um trabalho é `ci-vhdl`, `ci-elf`, `ci-act4`, `dev_tools` ou `ci-flutter`. A referência em `images` usa esse digest (a tag `latest` quando ele não pode ser lido). A chave junta o digest atual da `latest` dela com os arquivos dos caminhos (`!` exclui; sem caminho incluído, a árvore inteira).
- O job que passa envia um artefato com o nome `artifact`; sem ele nada é reaproveitado.
- Nada é pulado em run agendado, manual ou com debug logging, quando o digest não pode ser lido anonimamente ou quando o artefato veio de um fork.
- O artefato só vale quando o run que o enviou é de um workflow listado em `workflows` (padrão `ci`), terminou com `success` e usou, no commit do run, o mesmo arquivo de workflow que o ramo padrão tem. Uma branch que altere outro workflow, ou o próprio, não produz prova aceita. O repositório cujos gates ficam em outro workflow lista o nome dele em `workflows` (nomes separados por vírgula); sem isso os gates dele nunca são pulados.

### 4.2. Job agregador dos repositórios consumidores

Um job pulado conta como check aprovado no ruleset. Por isso o repositório que usa o `ci-plan` mantém um job agregador, que roda sempre e é o único check exigido no ruleset:

```yaml
gate:
  name: "CI: Gate"
  if: ${{ always() }}
  needs: [reuse, lint, test]
  runs-on: ubuntu-26.04
  steps:
    - name: Fail unless every job passed or was reused
      env:
        NEEDS: ${{ toJSON(needs) }}
        GATES: ${{ needs.reuse.outputs.gates }}
      run: |
        # reuse tem de passar; cada outro job passa, ou fica pulado só quando o plano diz skip=true
        jq -e '.reuse.result == "success"' <<<"$NEEDS"
        jq -e --argjson gates "$GATES" '
          to_entries | map(select(.key != "reuse")) | all(
            .value.result == "success"
            or (.value.result == "skipped" and $gates[.key].skip == "true"))' <<<"$NEEDS"
```

O nome de cada job em `needs` é o nome do gate em `gates`. Um job pulado porque `reuse` falhou não tem `skip=true` e reprova o agregador.

### 4.3. Regras do `version-bump`

A ação não exige a versão quando a base não tem `pyproject.toml` ou quando só mudam ponteiros de submódulo e caminhos isentos. Os caminhos isentos por padrão são `docs/**`, `**/*.md`, `LICENSE`, `AUTHORS*`, `CITATION.cff`, `codeclone.baseline.json` e `.github/**`.

O workflow `version-bump-selftest.yml` roda a ação da própria branch num runner hospedado, com o `uv` do runner e sem ele. Assim uma mudança é testada antes de chegar aos repositórios que a usam como check obrigatório.

---

Copyright 2026 Insper. Licenciado sob a [Apache License, Version 2.0](../../LICENSE).
