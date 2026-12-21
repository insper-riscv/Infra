# Guia de Contribuição

🌐 [Português](CONTRIBUTING.md) · [English](CONTRIBUTING.en.md)

Este documento define as regras obrigatórias de codificação, organização estrutural, documentação e verificação para qualquer contribuição ao repositório `Infra`.

## 1. Guias da Organização

As regras de cada linguagem são as dos guias do repositório [`insper-riscv/.github`](https://github.com/insper-riscv/.github/tree/main/contributing), que valem para todos os repositórios da organização; este documento só acrescenta o que é da `Infra`.

| Linguagem | Onde ela aparece aqui | Guia |
| :--- | :--- | :--- |
| Dockerfile | `docker/` | [dockerfile.md](https://github.com/insper-riscv/.github/blob/main/contributing/pt-br/dockerfile.md) |
| Bash | `.github/scripts/`, `.github/actions/ci-plan/`, `scripts/`, `tests/*.sh`, `docker/base/glibc/*.sh` e os `RUN` das receitas | [bash.md](https://github.com/insper-riscv/.github/blob/main/contributing/pt-br/bash.md) |
| Markdown | `README`, `CONTRIBUTING`, `AUTHORS` e `docs/` | [markdown.md](https://github.com/insper-riscv/.github/blob/main/contributing/pt-br/markdown.md) |
| Python | `.github/actions/version-bump/check_version_bump.py` e `tests/` | [python.md](https://github.com/insper-riscv/.github/blob/main/contributing/pt-br/python.md) |

As regras comuns da organização (idioma, supressões, segredos e verificação) estão no [índice dos guias](https://github.com/insper-riscv/.github/blob/main/contributing/README.md) e também valem aqui.

## 2. Normas de Contêineres

| Regra | Especificação |
| :--- | :--- |
| Receitas | Uma imagem por ferramenta, cada uma em seu `docker/base/<ferramenta>/Dockerfile`, `docker/ci/<nível>/Dockerfile` ou `docker/dev-tools/Dockerfile` |
| Construção | Multi-stage, descartando compiladores e fontes da imagem final |
| Usuário | Processo final sem privilégios (non-root) com UID/GID fixos em `dev_tools` e `ci-flutter`; ficam de fora as imagens `FROM scratch` (só arquivos) e as imagens de CI, que rodam como root dentro do job |
| Versões | Versões de ferramentas e imagens base externas fixadas; flutuam apenas as imagens internas `ghcr.io/insper-riscv/*:latest` (argumentos `*_IMAGE`), as majors de `docker/ci/vhdl/static-analysis.txt`, as ferramentas de lint e do Rust (`SHELLCHECK_VERSION`, `SHFMT_VERSION`, `HADOLINT_VERSION`, `RUST_TOOLCHAIN`, `CARGO_AUDIT_VERSION`, `CARGO_DENY_VERSION` e `CARGO_BINUTILS_VERSION`, com a versão registrada em rótulo), o padrão de `UV_IMAGE` da `base-gcc` e a cópia dos guias da organização (`ORG_GUIDES_COMMIT`), para a reconstrução automática chegar aos níveis acima |
| Imagem base | `ubuntu:26.04`, a LTS mais recente (a mesma dos runners `ubuntu-26.04`), e não uma imagem DHI (`dhi.io`), porque as imagens instalam pacotes com o `apt` e as de CI rodam como root dentro do job |
| Pacotes do `apt` | Sem versão fixada (o `DL3008` do hadolint está ignorado em `.hadolint.yaml`), porque as imagens de CI ficam em `:latest` e se atualizam sozinhas a cada reconstrução, sem fixar versões de pacotes |
| Segredos | Nunca em camadas da imagem nem em `ARG`/`ENV`; usar secrets de build |
| Comentários | Em **português**, descrevendo o que cada etapa produz |

## 3. Verificação Obrigatória Antes de Abrir Pull Request

Qualquer alteração em código, configuração ou documentação deve passar sem erros pelos comandos abaixo antes do envio. A imagem de uma receita alterada também precisa construir, com o comando da seção "Construindo localmente" da página dela em [docs/pt-br/docker](docs/pt-br/docker/README.md):

```bash
riscv-tools --root . check-tree --kind infra                       # Árvore do repositório
uv sync --frozen                                                   # Ambiente do projeto
PATH="$PWD/.venv/bin:$PATH" riscv-tools --root . check-guides      # Guias da organização (Dockerfile, Bash, Markdown e Python)
uv run pytest tests                                                # Testes de Python do repositório
```

O job `Repository: Tree`, de um workflow à parte, confere a árvore do repositório com `riscv-tools check-tree`.

O workflow `lint` tem os jobs `CI: Lint`, `Repository: Guides` e `Python: Unit-Test`. Os dois primeiros conferem os Dockerfiles, os scripts, os workflows e o script Python com as ferramentas dos guias da organização, e todas as linguagens que o `riscv-tools check-guides` cobre (Dockerfile, Bash, Markdown e as demais do repositório), e o terceiro roda o `pytest` sobre `tests/`, os testes do script `check_version_bump.py`, do `.dockerignore`, dos scripts das bibliotecas sob demanda, da limpeza de pacotes e da ação `ci-plan`. Os três jobs instalam antes o ambiente do `pyproject.toml` com `uv sync --frozen`, que traz o `dulwich` para o pyright e o pyrefly resolverem os imports do script da ação `version-bump` e dos testes. O job `Repository: Guides` também roda o `riscv-tools --root . check-names`, que recusa nomes antigos.

Ao adicionar, renomear ou remover qualquer arquivo versionado, atualize imediatamente:
- `.github/workflows/`
- `docs/`
- `README.md`, `README.en.md` e a documentação afetada

---

Copyright 2026 Insper. Licenciado sob a [Apache License, Version 2.0](LICENSE).
