# Registro de Mudanças

🌐 [Português](CHANGELOG.md) · [English](CHANGELOG.en.md)

O formato segue o [Keep a Changelog](https://keepachangelog.com/pt-BR/1.1.0/). A versão é a do `pyproject.toml`, e cada versão publicada recebe a tag `v<versão>`.

## 1. Não lançado

### 1.1. Adicionado

- Workflow `Recipes`: constrói a receita alterada no pull request (dry-run) e a publica no merge; `.github/scripts/recipe-workflows.table` diz que arquivo afeta que imagem.
- Publicação em duas etapas (`candidate`, checagem da imagem publicada, `latest`) e a tag `previous` para o rollback.
- Workflow `Failure alert`, que abre um Issue quando um workflow agendado falha.
- A `Glibc image` falhou em 21/12 porque a tag `v7.4` do kernel já existia mas o `sha256sums.asc` assinado ainda não listava o tarball; a regra de `kernel-tag.sh` evita isso.
- `kernel-tag.sh`, `pick-image.sh`, `image-publish.sh`, `failure-alert.sh` e `recipe-workflows.sh`, cada um com autoteste, e o workflow `selftests`.
- O `CI images` constrói no pull request, sem publicar, os níveis cujas receitas ou scripts mudam, e reconstrói no merge a partir do nível mais baixo alterado (`ci-levels.sh`, `ci-from.sh`, `ci-decide.sh` e o selftest `ci-scripts-selftest`).
- `SECURITY.md`, `CODEOWNERS` e este registro.
- Testes offline da ação `ci-plan`.
- Procedimento de reversão de uma imagem publicada em `docs/*/docker/README.md`.

### 1.2. Alterado

- O gate do `lint` e do `tree` roda na `latest` da `ci-vhdl` ou, se ela está quebrada, na `previous`; o `actionlint` e o `yamllint` vêm do `uv.lock`, com versão fixada.
- A `Glibc image` só aceita a tag do kernel cujo tarball consta na lista assinada `sha256sums.asc`.
- A limpeza de pacotes mantém também o que a tag `previous` alcança.
- A checagem de bibliotecas faltando (`ldd`) do `CI images`, da `ci-act4` e da `dev_tools` reprova de fato: o `!` não tinha efeito sob `set -e`.
- O `CODEOWNERS` passa a ter o time `@insper-riscv/maintainers` como dono, no lugar de um usuário.
- `scripts/cleanup-images.sh` só aceita nomes de pacote conhecidos.
- Os passos de receita que usavam `sh` passam a usar `bash`.

---

Copyright 2026 Insper. Licenciado sob a [Apache License, Version 2.0](LICENSE).
