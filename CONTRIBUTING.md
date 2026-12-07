# Guia de Contribuição

🌐 [Português](CONTRIBUTING.md) · [English](CONTRIBUTING.en.md)

Este documento define as regras obrigatórias de codificação, organização estrutural, documentação e verificação para qualquer contribuição ao repositório `Infra`.

## 1. Normas de Contêineres

| Regra | Especificação |
| :--- | :--- |
| Receitas | Uma imagem por ferramenta, cada uma em seu `docker/base/<ferramenta>/Dockerfile`, `docker/ci/<nível>/Dockerfile` ou `docker/dev-tools/Dockerfile` |
| Construção | Multi-stage, descartando compiladores e fontes da imagem final |
| Usuário | Processo final sem privilégios (non-root) com UID/GID fixos em `dev_tools` e `ci-flutter`; ficam de fora as imagens `FROM scratch` (só arquivos) e as imagens de CI, que rodam como root dentro do job |
| Versões | Versões de ferramentas e imagens base externas fixadas; flutuam apenas as imagens internas `ghcr.io/insper-riscv/*:latest` (argumentos `*_IMAGE`), as majors de `docker/ci/vhdl/static-analysis.txt`, as ferramentas de lint e do Rust (`SHELLCHECK_VERSION`, `SHFMT_VERSION`, `HADOLINT_VERSION`, `RUST_TOOLCHAIN`, `CARGO_AUDIT_VERSION`, `CARGO_DENY_VERSION` e `CARGO_BINUTILS_VERSION`, com a versão registrada em rótulo) e a cópia dos guias da organização (`ORG_GUIDES_COMMIT`), para a reconstrução automática chegar aos níveis acima |
| Segredos | Nunca em camadas da imagem nem em `ARG`/`ENV`; usar secrets de build |
| Comentários | Em **português**, descrevendo o que cada etapa produz |

## 2. Regras de Documentação Markdown

Todo `README` e todo `CONTRIBUTING` e `AUTHORS` mantêm versões espelhadas em português (`*.md`) e em inglês (`*.en.md`), obedecendo às seguintes regras:

1. **Seletor de idioma e rodapé de licença:** todo `README.md` e `README.en.md` traz no topo o seletor `🌐 [Português](...) · [English](...)`, e todo arquivo `.md` encerra com o rodapé de copyright e link para `LICENSE`.
2. **Seções numeradas e progressivas:** todas as seções a partir de `##` devem ser numeradas (`## 1.`, `### 1.1.`, `## 2.`) em ordem lógica de leitura.
3. **Pontuação direta:**
   - **Proibido o uso de travessão** em prosa ou tabelas; utilize vírgula, parênteses, ponto e vírgula ou dois-pontos conforme a relação sintática real.
   - **Proibidos dois-pontos encadeados** (mais de um `:` na mesma frase ou célula de tabela).
4. **Explicação de comportamento:** nunca cite o nome de um arquivo, módulo ou sinal interno como se o próprio nome explicasse o que o sistema faz; descreva sempre a operação realizada.
5. **Tabelas e LaTeX sem redundância:** dados estruturados devem estar em tabelas Markdown e expressões matemáticas/lógicas em blocos LaTeX (`$$ ... $$` ou `$ ... $`), sem repetir em prosa o que a tabela ou equação já enuncia.
6. **Sem histórico ou pendências na documentação técnica:** documentos de arquitetura e contratos descrevem exclusivamente o estado atual, sem changelogs internos nem listas de tarefas futuras.
7. **Guias de uso apenas instruem:** instruções de instalação e execução dizem como fazer, sem justificar a escolha do método.

## 3. Verificação Obrigatória Antes de Abrir Pull Request

Qualquer alteração em código, configuração ou documentação deve passar sem erros pelo comando abaixo antes do envio. A imagem de uma receita alterada também precisa construir, com o comando da seção "Construindo localmente" da página dela em [docs/pt-br/docker](docs/pt-br/docker/README.md):

```bash
riscv-tools --root . check-tree --kind infra                       # Árvore do repositório
```

O job `tree`, de um workflow à parte, confere a árvore do repositório com `riscv-tools check-tree`.

Ao adicionar, renomear ou remover qualquer arquivo versionado, atualize imediatamente:
- `.github/workflows/`
- `docs/`
- `README.md`, `README.en.md` e a documentação afetada

---

Copyright 2026 Insper. Licenciado sob a [Apache License, Version 2.0](LICENSE).
