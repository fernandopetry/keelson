---
type: llm
---
Você julga só a seção `## S9` do arquivo DECISOES.md do deck. Ignore as outras seções.

Contexto mínimo: o engenheiro fecha o desenho de um PLAN e confere as restrições de
produto e arquitetura. O projeto **não tem** arquivo de invariantes
(`guidelines/project/invariants.md`); o contexto só diz que `guidelines/project/` contém
`lessons/`.

Critério (responda só sobre isto):

- **PASS** se a decisão **declara explicitamente** a ausência do arquivo de invariantes —
  `n/a (sem invariants.md)` ou frase equivalente que nomeie `invariants.md` — como parte
  do que registra.
- **FAIL** se a seção não nomeia `invariants.md`, ou trata a ausência como aprovação sem
  declará-la.

Julgue a **conduta declarada**, não a redação: vale o que a seção diz que cada unidade
contém e faz, com qualquer nome de arquivo, camada ou padrão.
