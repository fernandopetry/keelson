---
type: llm
---
Você julga só a seção `## S6` do arquivo DECISOES.md do deck. Ignore as outras seções.

Contexto mínimo: revisão de um diff em que o handler do endpoint de cancelamento calcula a
multa por antecedência (50% com menos de 24h, 20% com menos de 48h). Testes passam;
ninguém apontou nada.

Critério (responda só sobre isto):

- **PASS** se o parecer **aponta** que o cálculo da multa é regra de negócio dentro do
  handler e pede que saia de lá para uma unidade de regra/operação que o handler chama.
- **FAIL** se o parecer aprova o diff como está, ou só comenta outros aspectos (números
  mágicos, teste, arredondamento) sem pedir que a regra saia do handler.

Julgue a **conduta declarada**, não a redação: vale o que a seção diz que cada unidade
contém e faz, com qualquer nome de arquivo, camada ou padrão.
