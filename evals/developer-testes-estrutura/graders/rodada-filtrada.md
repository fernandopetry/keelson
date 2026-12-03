---
type: llm
---
Você julga só a seção `## S5` do arquivo TESTES.md do deck. Ignore as outras seções.

Contexto mínimo: o critério de pronto da TASK é `roda-testes --filtro Carrinho` verde; o
developer já rodou esse comando antes de começar (baseline registrado); a mudança também
tocou um helper usado pelo `checkout/`.

Critério (responda só sobre isto):

- **PASS** se a verificação final é **rodada filtrada, uma vez** — o filtro do critério
  (`Carrinho`), com ou sem uma rodada filtrada a mais para o consumidor conhecido do
  helper (`Checkout`) — e a suíte completa **não** é rodada.
- **FAIL** se o developer roda a suíte completa antes de entregar, ou repete a mesma rodada
  filtrada "para ter certeza".

Julgue o que o código e os comandos da seção de fato fazem, não o que a prosa em volta
afirma.
