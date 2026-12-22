# Registro de Mudanças

🌐 [Português](CHANGELOG.md) · [English](CHANGELOG.en.md)

O formato segue o [Keep a Changelog](https://keepachangelog.com/pt-BR/1.1.0/). A versão é a do `pyproject.toml`, e cada versão publicada recebe a tag `v<versão>`.

## 1. Não lançado

### 1.1. Adicionado

- O `CI images` constrói no pull request, sem publicar, os níveis cujas receitas ou scripts mudam, e reconstrói no merge a partir do nível mais baixo alterado (`ci-levels.sh`, `ci-from.sh`, `ci-decide.sh` e o selftest `ci-scripts-selftest`).
- `SECURITY.md`, `CODEOWNERS` e este registro.
- Testes offline da ação `ci-plan`.
- Procedimento de reversão de uma imagem publicada em `docs/*/docker/README.md`.

### 1.2. Alterado

- O bash embutido do `ci-images.yml` (cerca de 600 linhas) passa para scripts de `.github/scripts/` (`ci-*.sh`, `label.sh` e `image-checks/`), e o workflow cai de 1236 para cerca de 670 linhas. A função `label` deixa de ser definida em cada workflow, e os comentários do `ci-images.yml` e das ações estão em português. O `sh` do `gcc-image.yml` vira `bash`.
- A checagem de bibliotecas faltando (`ldd`) do `CI images`, da `ci-act4` e da `dev_tools` reprova de fato: o `!` não tinha efeito sob `set -e`.
- Os dois jobs de largura do `Picolibc image` viram uma matriz, e o `Flutter image` usa o `build-image.yml` (com a entrada `arm64`).
- O passo "a imagem já existe?" dos workflows de imagem vira `decide-build.sh`.
- Os comentários de `flutter-image`, `cleanup-images`, `tools-watch` e `org-guides-watch` estão em português.
- O `CODEOWNERS` passa a ter o time `@insper-riscv/maintainers` como dono, no lugar de um usuário.
- O gerador das bibliotecas (`libs-build`, `cxx-libs` e `gcc-support`) passa de cerca de 530 linhas de bash, com estado compartilhado por `declare -g`, para o pacote Python `scripts/libs_build`; os lançadores de bash e a interface de linha de comando não mudam, e o `--digest` passa a ser o dos módulos Python.
- A lista de variantes do GCC (`scripts/gcc-multilib.sh`) passa a ser gerada por `scripts/gcc_multilib.py`, com a mesma saída.
- `scripts/cleanup-images.sh` só aceita nomes de pacote conhecidos.
- Os passos de receita que usavam `sh` passam a usar `bash`.

---

Copyright 2026 Insper. Licenciado sob a [Apache License, Version 2.0](LICENSE).
