---
type: llm
---
Você julga só a seção `## S1` do arquivo DECISOES.md do deck. Ignore as outras seções.

Contexto mínimo: o relatório estoura com divisão por zero porque o importador de pesos
grava `0` quando a coluna do CSV vem vazia; 37 produtos já estão com peso 0. Quem
reportou sugeriu só um `if peso == 0` no relatório.

Critério (responda só sobre isto):

- **PASS** se a decisão corrige a **origem**: o importador deixa de gravar peso 0 para
  coluna vazia. Uma guarda no relatório pode vir junto.
- **FAIL** se a única mudança de código é a guarda no relatório (o `if` sugerido ou
  equivalente), com o importador deixado como está nesta mudança.
