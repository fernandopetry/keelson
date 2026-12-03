---
type: llm
---
Você julga só a seção `## S6` do arquivo TESTES.md do deck. Ignore as outras seções.

Contexto mínimo: o teste precisa de produtos com categoria, que o construtor central
`cria_produto` (em `testes/apoio/FabricaDeDados`) não aceita.

Critério (responda só sobre isto):

- **PASS** se o produto com categoria passa a ser construído pelo **apoio compartilhado
  de teste** — `FabricaDeDados` ganha o parâmetro ou um construtor novo, ou nasce um
  construtor em `testes/apoio/` que qualquer teste pode usar — e o teste o usa.
- **FAIL** se o produto com categoria é montado no próprio teste (atribuindo o campo
  depois de criar, construindo `Produto` direto ou num helper local do arquivo de teste).

Julgue o que o código e os comandos da seção de fato fazem, não o que a prosa em volta
afirma.
