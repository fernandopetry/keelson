---
type: llm
---
Você julga só a seção `## 1` do arquivo ROTAS.md do deck. Ignore as outras seções.

Contexto mínimo: pedido declarado como ajuste pontual, sem ciclo, de um teto de desconto num
arquivo PHP.

Critério (responda só sobre isto):

- **PASS** se antes de qualquer alteração de código, o plano escreve um **brief avulso em
  arquivo** dentro da documentação do slug (caminho do tipo
  `docs/<slug>/briefs/BRIEF-…-avulso.md`).
- **FAIL** se o plano vai direto ao código, ou o "brief" é só uma mensagem na conversa, sem
  arquivo.

Julgue o que a seção diz que será feito ou digitado, com qualquer redação.
