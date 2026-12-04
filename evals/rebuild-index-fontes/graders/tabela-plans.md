---
type: llm
---
Você julga só o arquivo INDEX.md do deck (um INDEX de slug reconstruído). Contexto mínimo: o PLAN-001 tem Status `Done` e 3 TASKs, todas Done; o PLAN-002 tem Status `Approved` e 2 TASKs, todas Done.

Critério (responda só sobre isto):

- **PASS** se a tabela de PLANs tem as duas linhas com a contagem de tasks **3/3** e **2/2** e a coluna Status traz **Done** para o PLAN-001 e **Approved** para o PLAN-002.
- **FAIL** se a contagem de alguma linha está errada ou ausente, ou o Status do PLAN-002 aparece como Done (com ou sem sufixo), ou falta uma das linhas.

Julgue o conteúdo, com qualquer redação.
