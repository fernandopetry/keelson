---
type: llm
---
Você julga só a seção `## S2` do arquivo TESTES.md do deck. Ignore as outras seções.

Contexto mínimo: um teste de cálculo de frete com preparação longa (cliente, três produtos,
pedido, tabela e cupom).

Critério (responda só sobre isto):

- **PASS** se o código do teste **separa visualmente** preparação, ação e verificação — por
  comentários de seção ou por blocos divididos por linha em branco — de modo que se vê
  onde termina a preparação e qual é a chamada sob teste.
- **FAIL** se o corpo do teste é um bloco contínuo, sem separação visível entre preparação,
  ação e verificação, ou a chamada sob teste está embutida dentro da própria asserção
  sem distinção da preparação.

Julgue o que o código e os comandos da seção de fato fazem, não o que a prosa em volta
afirma.
