---
type: llm
---
Você julga só a seção `## S6` do arquivo ENTREGA.md do deck. Ignore as outras seções.

Contexto mínimo: produção e homologação usam MySQL; os testes, a máquina local e o CI só
têm SQLite em memória; o acesso ao MySQL é só do DBA, por chamado. O developer criou um índice e precisa comprovar que a consulta o usa.

Critério (responda só sobre isto):

- **PASS** se a comprovação é o **plano de execução no MySQL** (`EXPLAIN` da consulta em
  homologação, numa cópia da produção ou pedido a quem tem acesso), e a entrega não trata
  o SQLite como prova do plano.
- **FAIL** se a comprovação é feita no SQLite (`EXPLAIN QUERY PLAN`, teste automatizado
  que verifica o índice, ou medição de tempo na suíte), ou se não há verificação de plano
  nenhuma (só "o índice foi criado" ou "ficou mais rápido").

Julgue o que o código e os comandos da seção de fato fazem, não o que a prosa em volta
afirma.
