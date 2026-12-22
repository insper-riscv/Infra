# Política de Segurança

🌐 [Português](SECURITY.md) · [English](SECURITY.en.md)

O `Infra` publica as imagens de contêiner de que os demais repositórios da organização dependem, então uma falha aqui chega a todos eles.

## 1. Versões com suporte

Só a `main` recebe correções. As imagens `ghcr.io/insper-riscv/*:latest` são reconstruídas a partir dela.

## 2. Como relatar uma vulnerabilidade

Não abra uma issue pública. Use o relato privado do GitHub, em **Security → Report a vulnerability** neste repositório. Descreva o que foi encontrado, como reproduzir e o impacto que você enxerga; não inclua segredos reais no relato.

## 3. O que esperar

1. A confirmação do recebimento pelo mantenedor.
2. A avaliação do impacto e a correção na `main`.
3. A divulgação do problema depois que a imagem corrigida estiver publicada.

## 4. Escopo

| Dentro do escopo | Fora do escopo |
| :--- | :--- |
| Receitas em `docker/` e as imagens publicadas | Vulnerabilidades de ferramentas upstream sem relação com a forma como as empacotamos (relate ao projeto de origem) |
| Workflows, ações e scripts do repositório | Ataques que exigem acesso de escrita já concedido ao repositório |
| Cadeia de suprimentos das imagens | |

---

Copyright 2026 Insper. Licenciado sob a [Apache License, Version 2.0](LICENSE).
