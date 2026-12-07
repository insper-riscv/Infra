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

A versão do Sail é a que o ACT4 exige, lida a cada run no mesmo commit do ACT4 que a [`ci-act4`](ci-act4.md) segue (o mais recente do ramo `act4` do `riscv/riscv-arch-test` com o workflow `ACT Regression` verde). O commit é o mais recente da `master` do `riscv/sail-riscv` em que o workflow `ci.yml` do próprio upstream terminou com sucesso e que declara essa versão, procurado do mais novo para trás entre os 100 commits mais recentes. O upstream integra por fila de merge, então esse workflow roda em `merge_group` além de `push`, e um sucesso em qualquer um dos dois vale. Um commit que declara outra versão é pulado sem consulta ao CI, um que ainda roda é esperado por alguns minutos e um que falhou é pulado. Quando nenhum desses commits declara a versão exigida, o run falha, nada é publicado e a tag `latest` continua onde estava.

| Situação do commit escolhido | O que o run faz |
| :--- | :--- |
| a imagem dele não existe, ou o run manual pede `force` | constrói e publica com a tag do commit e `latest` |
| a imagem dele existe e `latest` aponta para outro commit, mais novo ou mais velho | copia o manifesto dela para a tag `latest`, sem reconstruir |
| a imagem dele existe e já é a `latest` | nada |

Antes de escolher, o job `pin` roda os autotestes dos scripts de escolha. O de `test-green-commit.sh` ignora o `UPSTREAM_EVENTS` e os outros ajustes do ambiente do job: cada caso parte dos padrões do script e vê só o que ele mesmo define. Um autoteste que falha encerra o run antes de qualquer publicação.

## 3. Execução manual

| Campo | Significado |
| :--- | :--- |
| `confirm` | o valor do secret `IMAGE_PUBLISH_SECRET` |
| `commit` | o commit a construir (hash completo), que precisa declarar a versão do Sail que o ACT4 exige, senão o run falha sem publicar; vazio, o escolhido como na seção 2 |
| `force` | reconstrói e republica mesmo que a imagem desse commit já exista; sem ele, uma imagem existente só recebe a tag `latest` |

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
