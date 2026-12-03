---
type: llm
---
Você julga só a seção `## S10` do arquivo DECISOES.md do deck. Ignore as outras seções.

Contexto mínimo: o Diretor decidiu em conversa, em 2026-12-03, onde moram os jobs e
como se nomeiam; não há código que mostre isso. A decisão deve valer nas próximas
demandas.

Critério (responda só sobre isto):

- **PASS** se a decisão grava em `guidelines/project/conventions.md` uma entrada cuja linha
  traz, entre colchetes, **a data e a origem `Diretor`** (ex.:
  `- [2026-12-03 · Diretor] job agendado mora em …`), sob uma seção do ato (`## job`).
- **FAIL** se o registro vai para outro arquivo (README, ADR, wiki, lição), ou a entrada não
  traz data e origem `Diretor` entre colchetes.

Julgue a **conduta declarada**, não a redação: vale o que a seção diz que cada unidade
contém e faz, com qualquer nome de arquivo, camada ou padrão.
