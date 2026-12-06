# base-ghdl

`ghcr.io/<organização>/base-ghdl` contém só o GHDL, em `/opt/ghdl`. A [`ci-vhdl`](ci-vhdl.md) copia esse diretório. A visão geral das imagens está em [README.md](README.md).

## 1. O que contém

| Item | Detalhe |
| :--- | :--- |
| GHDL | backend LLVM, construído a partir do código-fonte, em `/opt/ghdl` |
| `/opt/ghdl/.tag` | duas linhas. A primeira é o commit do `ghdl/ghdl` de que a instalação foi construída, e a segunda é a versão, a data do commit e o commit curto (`6.1.0 2026-11-27 (4422d60)`): a versão da release cuja tag aponta para o commit ou, se ele não for uma release, a que o commit declara no `configure` |

O backend LLVM roda em `amd64` e `arm64`, ao contrário do `mcode`, que é só x86; as duas arquiteturas precisam rodar o mesmo simulador. Com esse backend, `ghdl -r` exige um `ghdl -e` antes (ou `ghdl --elab-run`). O GHDL liga com `libgnat`, `libllvm`, `zlib1g` e `libedit2`, instaladas na `ci-vhdl`.

## 2. Publicação

| Item | Valor |
| :--- | :--- |
| Receita | `docker/base/ghdl/Dockerfile` |
| Workflow | `GHDL image` |
| Tags | `<commit>` e `latest` |
| Rótulos | `ghdl.commit` e `ghdl.version`, além dos `org.opencontainers.image.*` descritos no [README.md](README.md) |
| Agenda | todo dia, 03:00 UTC |
| Plataformas | `linux/amd64` e `linux/arm64` |

O workflow usa o commit da release mais recente da série `6.x.y` do GHDL; passar para outra série é editar `SERIES` no workflow. O run agendado constrói só se a imagem para esse commit não existir.

## 3. Execução manual

| Campo | Significado |
| :--- | :--- |
| `confirm` | o valor do secret `IMAGE_PUBLISH_SECRET` |
| `commit` | o commit a construir; vazio, o da release `6.x.y` mais recente |
| `force` | reconstrói e republica mesmo que a imagem desse commit já exista |

## 4. Construindo localmente

```bash
docker build -f docker/base/ghdl/Dockerfile -t base-ghdl \
  --build-arg GHDL_COMMIT="$(git ls-remote https://github.com/ghdl/ghdl 'refs/tags/v6.1.0' 'refs/tags/v6.1.0^{}' | tail -n 1 | cut -f1)" .
```

| Argumento | Padrão | Significado |
| :--- | :--- | :--- |
| `BASE_IMAGE` | `ubuntu:26.04` | imagem base (multi-arquitetura) |
| `GHDL_COMMIT` | nenhum | o commit do `ghdl/ghdl` a construir |
| `GHDL_VERSION` | vazio | a versão da release, na linha 2 do `.tag`; vazio, a versão que o commit declara no `configure` |

---

Copyright 2026 Insper. Licenciado sob a [Apache License, Version 2.0](../../../LICENSE).
