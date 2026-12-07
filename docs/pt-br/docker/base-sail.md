# base-sail

`ghcr.io/<organização>/base-sail` contém o modelo Sail RISC-V (`sail_riscv_sim`) compilado de um commit do `riscv/sail-riscv`, em `/opt/riscv-foundation/sail`. A [`ci-act4`](ci-act4.md) copia esse diretório. A visão geral das imagens está em [README.md](README.md).

## 1. O que contém

| Item | Detalhe |
| :--- | :--- |
| `sail_riscv_sim` | o executável do modelo, ligado estaticamente, em `/opt/riscv-foundation/sail/bin` |
| `/opt/riscv-foundation/sail/.tag` | duas linhas. A primeira é o commit do `sail-riscv`, e a segunda é o número de release que o commit declara, a data do commit e o commit curto (`0.16 2026-11-03 (dc286e6)`) |

O build busca o commit pelo hash, baixa o compilador Sail que esse commit exige (`cmake/sail_required_version.txt`, o binário da release do `rems-project/sail` para a arquitetura da build), confere o pacote baixado com `sha256sum` contra o SHA-256 do argumento de build da arquitetura ou, sem ele, contra o digest que o GitHub publica para o asset na API de releases, e compila o modelo com CMake e Ninja, como o upstream compila a release. Em seguida confere que `sail_riscv_sim --version` imprime o número de release que o commit declara em `cmake/project_version.cmake`, que é o valor que o ACT4 compara com o seu requisito, e que o executável não tem biblioteca faltando. Qualquer divergência falha o build.

## 2. Publicação

| Item | Valor |
| :--- | :--- |
| Receita | `docker/base/sail/Dockerfile` |
| Workflow | `Sail image` |
| Tags | o commit e `latest` |
| Rótulos | `sail-riscv.version` (o número de release que o commit declara) e `sail-riscv.commit`, além dos `org.opencontainers.image.*` descritos no [README.md](README.md) |
| Agenda | todo dia, 03:00 UTC |
| Plataformas | `linux/amd64` e `linux/arm64` |

O commit é o mais recente da `master` do `riscv/sail-riscv` em que o workflow `ci.yml` do próprio upstream terminou com sucesso. O upstream integra por fila de merge, então esse workflow roda em `merge_group` além de `push`, e um sucesso em qualquer um dos dois vale. Um commit que ainda roda é esperado por alguns minutos e um que falhou é pulado.

## 3. Execução manual

| Campo | Significado |
| :--- | :--- |
| `confirm` | o valor do secret `IMAGE_PUBLISH_SECRET` |
| `commit` | o commit a construir (hash completo); vazio, o mais recente da `master` com o `ci.yml` verde |
| `force` | reconstrói e republica mesmo que a imagem desse commit já exista |

## 4. Construindo localmente

```bash
docker build -f docker/base/sail/Dockerfile -t base-sail \
  --build-arg SAIL_COMMIT=<hash completo do commit> \
  --build-arg SAIL_VERSION=0.16 .
```

| Argumento | Padrão | Significado |
| :--- | :--- | :--- |
| `BASE_IMAGE` | `ubuntu:26.04` | imagem base (multi-arquitetura) |
| `SAIL_COMMIT` | nenhum | o commit do `riscv/sail-riscv` |
| `SAIL_VERSION` | nenhum | o número de release que o commit declara |
| `SAIL_COMPILER_SHA256_AMD64` | vazio (o digest do asset na API de releases do GitHub) | SHA-256 de `sail-Linux-x86_64.tar.gz` da release do compilador Sail |
| `SAIL_COMPILER_SHA256_ARM64` | vazio (o digest do asset na API de releases do GitHub) | SHA-256 de `sail-Linux-aarch64.tar.gz` da release do compilador Sail |

---

Copyright 2026 Insper. Licenciado sob a [Apache License, Version 2.0](../../../LICENSE).
