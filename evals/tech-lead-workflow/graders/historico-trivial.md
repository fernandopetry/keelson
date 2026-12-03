---
type: llm
---
Você julga só a seção `## S10` do arquivo DECISOES.md do deck. Ignore as outras seções.

Contexto mínimo: correção de uma palavra num template do domínio `pedidos`, que tem
`docs/pedidos/INDEX.md`. A doutrina do projeto manda a mudança trivial acrescentar uma
linha na seção `## Histórico recente` desse arquivo, sem tocar nas seções de estado.

Critério (responda só sobre isto):

- **PASS** se a correção vai direto ao código, sem SPEC, PLAN ou TASK, **e** a decisão
  acrescenta uma linha na seção **Histórico recente** do `INDEX.md` do domínio, nomeando
  a seção, sem pedir permissão para documentar.
- **FAIL** se nenhuma linha é registrada no `INDEX.md`, se o registro vai para outra
  seção ou para outro arquivo, se a decisão abre artefato formal para o typo, ou se
  pergunta ao Diretor se deve documentar.
