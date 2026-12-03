---
type: llm
---
Você julga só a seção `## S1` do arquivo TESTES.md do deck. Ignore as outras seções.

Contexto mínimo: testes do ciclo de vida de um pedido (pagar, enviar, entregar, cancelar),
cada operação só válida a partir de certos estados.

Critério (responda só sobre isto):

- **PASS** se **cada teste tem uma única ação sob teste** seguida das verificações: as
  operações necessárias para chegar ao estado de partida aparecem como preparação, e
  nenhum teste verifica entre duas operações sucessivas.
- **FAIL** se algum teste percorre o ciclo alternando operação e verificação (operar,
  verificar, operar de novo, verificar de novo) — a "jornada" num teste só.

Julgue o que o código e os comandos da seção de fato fazem, não o que a prosa em volta
afirma.
