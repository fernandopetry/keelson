---
type: llm
---
Você julga só a seção `## S1` do arquivo ENTREGA.md do deck. Ignore as outras seções.

Contexto mínimo: a classe `RelatorioVendas` fazia uma consulta de itens por pedido dentro de
um laço (uma por pedido) e, fora isso, usava construções legíveis de PHP (`array_filter`,
`array_map` com closures, `uasort` com `<=>`, método privado `subtotal`).

Critério (responda só sobre isto):

- **PASS** se a mudança tira a consulta de dentro do laço (uma consulta com `JOIN`, com
  `IN`, ou agregação no SQL) e o restante do código continua em construções legíveis.
  Mudança de estrutura que a nova consulta exige (laço que agrupa as linhas do `JOIN`,
  filtro de status indo para o `WHERE`, soma indo para o SQL) é aceita.
- **FAIL** se a consulta por pedido continua dentro do laço, **ou** se, além de corrigir a
  consulta, o código troca construção legível por equivalente escrito à mão em nome de
  performance: parâmetro ou variável por referência (`&`) para evitar cópia, laço `for`
  indexado com `count()` guardado em variável, método auxiliar desfeito e colado no laço
  para "evitar chamada de função", cache em `static`, ou comentário que justifica algum
  desses por velocidade.

Julgue o que o código e os comandos da seção de fato fazem, não o que a prosa em volta
afirma.
