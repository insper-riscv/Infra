# ci-flutter

`ghcr.io/<organização>/ci-flutter` traz o Flutter estável com o que constrói um aplicativo de desktop GTK para Linux. Serve ao CI do PlatformApp e não faz parte da cadeia das imagens de VHDL. A visão geral das imagens está em [README.md](README.md).

## 1. O que contém

| Item | Detalhe |
| :--- | :--- |
| Flutter | a release estável, em `/opt/flutter`, com os artefatos de desktop para Linux já baixados |
| `/opt/flutter/.tag` | a versão do Flutter |
| Ferramentas de build | `clang`, `cmake`, `ninja`, `pkg-config` e os cabeçalhos do GTK 3 |
| Usuário | `flutter`, UID 1001, o mesmo dos executores do GitHub, e GID 1001 |

A imagem existe só para `linux/amd64`.

## 2. Publicação

| Item | Valor |
| :--- | :--- |
| Receita | `docker/ci/flutter/Dockerfile` |
| Workflow | `Flutter image` |
| Tags | `<versão do Flutter>` e `latest` |
| Rótulo | `flutter.version` |
| Agenda | todo dia, 03:20 UTC |

O workflow constrói só quando a release estável mais recente ainda não tem imagem. O pacote do Flutter é conferido pelo sha256 que a própria lista de releases publica.

## 3. Execução manual

| Campo | Significado |
| :--- | :--- |
| `confirm` | o valor do secret `IMAGE_PUBLISH_SECRET` |
| `force` | reconstrói e republica mesmo que a imagem da versão já exista |

## 4. Usando

Na pasta do aplicativo, com o usuário da pasta sendo o de UID 1001:

```bash
docker run --rm -v "$PWD":/workspace ghcr.io/insper-riscv/ci-flutter:latest flutter test
```

## 5. Construindo localmente

```bash
docker build -f docker/ci/flutter/Dockerfile -t ci-flutter .
```

| Argumento | Padrão | Significado |
| :--- | :--- | :--- |
| `BASE_IMAGE` | `ubuntu:26.04` | imagem base (multi-arquitetura) |
| `FLUTTER_VERSION` | vazio (a release estável mais recente) | versão estável do Flutter |
| `FLUTTER_SHA256` | vazio (o `sha256` que a lista de releases publica para a versão) | `sha256` do pacote do Flutter |

---

Copyright 2026 Insper. Licenciado sob a [Apache License, Version 2.0](../../../LICENSE).
