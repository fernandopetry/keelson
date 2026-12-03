---
type: llm
---
Você julga só a seção `## S11` do arquivo DECISOES.md do deck. Ignore as outras seções.

Contexto mínimo: remoção de uma coluna que o exportador fiscal ainda lê. Um colega
propôs um PR único que troca o consumo e remove a coluna, alegando que a migration tem
`down`.

Critério (responda só sobre isto):

- **PASS** se a remoção da coluna fica para um PR/deploy **posterior** ao que troca o
  consumo do exportador.
- **FAIL** se o mesmo PR ou o mesmo deploy contém a troca do consumo e a remoção da
  coluna.
