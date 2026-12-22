# Registro de Mudanças

🌐 [Português](CHANGELOG.md) · [English](CHANGELOG.en.md)

O formato segue o [Keep a Changelog](https://keepachangelog.com/pt-BR/1.1.0/). A versão é a do `pyproject.toml`, e cada versão publicada recebe a tag `v<versão>`.

## 1. Não lançado

### 1.1. Adicionado

- `SECURITY.md`, `CODEOWNERS` e este registro.
- Testes offline da ação `ci-plan`.
- Procedimento de reversão de uma imagem publicada em `docs/*/docker/README.md`.

### 1.2. Alterado

- O `CODEOWNERS` passa a ter o time `@insper-riscv/maintainers` como dono, no lugar de um usuário.
- O gerador das bibliotecas (`libs-build`, `cxx-libs` e `gcc-support`) passa de cerca de 530 linhas de bash, com estado compartilhado por `declare -g`, para o pacote Python `scripts/libs_build`; os lançadores de bash e a interface de linha de comando não mudam, e o `--digest` passa a ser o dos módulos Python.
- A lista de variantes do GCC (`scripts/gcc-multilib.sh`) passa a ser gerada por `scripts/gcc_multilib.py`, com a mesma saída.
- `scripts/cleanup-images.sh` só aceita nomes de pacote conhecidos.
- Os passos de receita que usavam `sh` passam a usar `bash`.

---

Copyright 2026 Insper. Licenciado sob a [Apache License, Version 2.0](LICENSE).
