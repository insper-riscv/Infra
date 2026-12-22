# Registro de Mudanças

🌐 [Português](CHANGELOG.md) · [English](CHANGELOG.en.md)

O formato segue o [Keep a Changelog](https://keepachangelog.com/pt-BR/1.1.0/). A versão é a do `pyproject.toml`, e cada versão publicada recebe a tag `v<versão>`.

## 1. Não lançado

### 1.1. Adicionado

- `.github/dependabot.yml` para `github-actions`, `docker` e `uv`.
- Assinatura com `cosign` sem chave, SBOM e atestações de proveniência em toda imagem publicada (`sign-image`), e a verificação em `docs/*/docker/README.md`.
- Workflow `Recipes`: constrói a receita alterada no pull request (dry-run) e a publica no merge; `.github/scripts/recipe-workflows.table` diz que arquivo afeta que imagem.
- Publicação em duas etapas (`candidate`, checagem da imagem publicada, `latest`) e a tag `previous` para o rollback.
- Workflow `Failure alert`, que abre um Issue quando um workflow agendado falha.
- A `Glibc image` falhou em 21/12 porque a tag `v7.4` do kernel já existia mas o `sha256sums.asc` assinado ainda não listava o tarball; a regra de `kernel-tag.sh` evita isso.
- `kernel-tag.sh`, `pick-image.sh`, `image-publish.sh`, `failure-alert.sh` e `recipe-workflows.sh`, cada um com autoteste, e o workflow `selftests`.
- O `CI images` constrói no pull request, sem publicar, os níveis cujas receitas ou scripts mudam, e reconstrói no merge a partir do nível mais baixo alterado (`ci-levels.sh`, `ci-from.sh`, `ci-decide.sh` e o selftest `ci-scripts-selftest`).
- `SECURITY.md`, `CODEOWNERS` e este registro.
- Testes offline da ação `ci-plan`.
- Workflow `selftests`, que roda no pull request todo `test-*.sh` de `.github/scripts` (os autotestes do `green-commit` e do Sail e os que vierem), e os testes `libs-build-threads.sh` e `libs-set-act4.sh` no `libs-build-test`.
- Entrada `workflows` da ação `ci-plan` e a seção do job agregador `CI: Gate` em `docs/*/REPOSITORY.md`.
- Procedimento de reversão de uma imagem publicada em `docs/*/docker/README.md`.

### 1.2. Alterado

- As dependências de Python das imagens entram com `--require-hashes`; o `riscv-tools` fica num ambiente em `/opt/riscv-tools/venv`.
- O OpenOCD segue o commit mais novo do `master` com o workflow `snapshot` verde, e o GTKWave o mais novo da `lts` com 7 dias.
- O checkout do `riscv-arch-test` da `ci-act4` fica só legível (diretórios `1777`).
- A limpeza de pacotes poupa assinaturas, SBOMs e atestações das imagens mantidas.
- O bash embutido do `ci-images.yml` (cerca de 600 linhas) passa para scripts de `.github/scripts/` (`ci-*.sh`, `label.sh` e `image-checks/`), e o workflow cai de 1236 para cerca de 670 linhas. A função `label` deixa de ser definida em cada workflow, e os comentários do `ci-images.yml` e das ações estão em português. O `sh` do `gcc-image.yml` vira `bash`.
- O gate do `lint` e do `tree` roda na `latest` da `ci-vhdl` ou, se ela está quebrada, na `previous`; o `actionlint` e o `yamllint` vêm do `uv.lock`, com versão fixada.
- A `Glibc image` só aceita a tag do kernel cujo tarball consta na lista assinada `sha256sums.asc`.
- A limpeza de pacotes mantém também o que a tag `previous` alcança.
- A checagem de bibliotecas faltando (`ldd`) do `CI images`, da `ci-act4` e da `dev_tools` reprova de fato: o `!` não tinha efeito sob `set -e`.
- Os dois jobs de largura do `Picolibc image` viram uma matriz, e o `Flutter image` usa o `build-image.yml` (com a entrada `arm64`).
- O passo "a imagem já existe?" dos workflows de imagem vira `decide-build.sh`.
- Os comentários de `flutter-image`, `cleanup-images`, `tools-watch` e `org-guides-watch` estão em português.
- O `CODEOWNERS` passa a ter o time `@insper-riscv/maintainers` como dono, no lugar de um usuário.
- O gerador das bibliotecas (`libs-build`, `cxx-libs` e `gcc-support`) passa de cerca de 530 linhas de bash, com estado compartilhado por `declare -g`, para o pacote Python `scripts/libs_build`; os lançadores de bash e a interface de linha de comando não mudam, e o `--digest` passa a ser o dos módulos Python.
- A lista de variantes do GCC (`scripts/gcc-multilib.sh`) passa a ser gerada por `scripts/gcc_multilib.py`, com a mesma saída.
- `scripts/cleanup-images.sh` só aceita nomes de pacote conhecidos.
- Os passos de receita que usavam `sh` passam a usar `bash`.
- A `ci-plan` só aceita o artefato de aprovação de um run do workflow `ci` com `success` e o mesmo arquivo de workflow da `main`.

---

Copyright 2026 Insper. Licenciado sob a [Apache License, Version 2.0](LICENSE).
