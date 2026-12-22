# Registro de Mudanças

🌐 [Português](CHANGELOG.md) · [English](CHANGELOG.en.md)

O formato segue o [Keep a Changelog](https://keepachangelog.com/pt-BR/1.1.0/). A versão é a do `pyproject.toml`, e cada versão publicada recebe a tag `v<versão>`.

## 1. Não lançado

### 1.1. Adicionado

- `.github/dependabot.yml` para `github-actions`, `docker` e `uv`.
- Assinatura com `cosign` sem chave, SBOM e atestações de proveniência em toda imagem publicada (`sign-image`), e a verificação em `docs/*/docker/README.md`.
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
- O `CODEOWNERS` passa a ter o time `@insper-riscv/maintainers` como dono, no lugar de um usuário.
- `scripts/cleanup-images.sh` só aceita nomes de pacote conhecidos.
- Os passos de receita que usavam `sh` passam a usar `bash`.
- A `ci-plan` só aceita o artefato de aprovação de um run do workflow `ci` com `success` e o mesmo arquivo de workflow da `main`.

---

Copyright 2026 Insper. Licenciado sob a [Apache License, Version 2.0](LICENSE).
