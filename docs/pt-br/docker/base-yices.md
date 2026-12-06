# base-yices

`ghcr.io/<organização>/base-yices` contém o Yices 2, em `/opt/yices`: o solver SMT que o `sby` roda como `smtbmc yices`. A visão geral das imagens está em [README.md](README.md).

## 1. O que contém

| Item | Detalhe |
| :--- | :--- |
| Yices 2 | construído a partir do código-fonte; só os executáveis (`yices-smt2`, `yices`, `yices-sat` e `yices-smt`), sem cabeçalhos nem bibliotecas |
| `/opt/yices/.tag` | duas linhas. A primeira é o commit de que a instalação foi construída, e a segunda é a versão da release cuja tag aponta para ele, a data do commit e o commit curto (`2.7.0 2025-07-16 (85cf17e)`) |

O `yices-smt2` liga dinamicamente com a `libgmp` e a `libc` do sistema, então quem copia o diretório instala a `libgmp10`.

## 2. Publicação

| Item | Valor |
| :--- | :--- |
| Receita | `docker/base/yices/Dockerfile` |
| Workflow | `Yices image` |
| Tags | `<commit>` e `latest` |
| Rótulos | `yices.commit` e `yices.version`, além dos `org.opencontainers.image.*` descritos no [README.md](README.md) |
| Agenda | todo dia, 03:00 UTC |
| Plataformas | `linux/amd64` e `linux/arm64` |

O workflow segue a série 2 (`SERIES`) e usa a tag de versão `Yices-2.N.P` ou `yices-2.N.P` mais recente (o upstream escreve o nome com `Y` maiúsculo até a 2.6.5 e em minúsculas a partir da 2.7.0), ordenando só pelo número da versão. O build só termina se o executável resolver uma consulta pequena sobre vetores de bits.

## 3. Execução manual

| Campo | Significado |
| :--- | :--- |
| `confirm` | o valor do secret `IMAGE_PUBLISH_SECRET` |
| `commit` | o commit do Yices; vazio, o da tag mais recente da série |
| `force` | reconstrói e republica mesmo que a imagem desse commit já exista |

## 4. Construindo localmente

```bash
docker build -f docker/base/yices/Dockerfile -t base-yices \
  --build-arg YICES_COMMIT="$(git ls-remote https://github.com/SRI-CSL/yices2 'refs/tags/yices-2.7.0^{}' 'refs/tags/yices-2.7.0' | tail -n 1 | cut -f1)" .
```

| Argumento | Padrão | Significado |
| :--- | :--- | :--- |
| `BASE_IMAGE` | `ubuntu:26.04` | imagem base (multi-arquitetura) |
| `YICES_COMMIT` | nenhum | o commit do Yices a construir |
| `YICES_VERSION` | vazio | a versão da release, na linha 2 do `.tag`; vazio, grava `unknown` |

---

Copyright 2026 Insper. Licenciado sob a [Apache License, Version 2.0](../../../LICENSE).
