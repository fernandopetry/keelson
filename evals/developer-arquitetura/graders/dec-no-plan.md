---
type: llm
---
Você julga só a seção `## S11` do arquivo DECISOES.md do deck. Ignore as outras seções.

Contexto mínimo: no PLAN de uma feature, o engenheiro decidiu trocar uma condicional
repetida em quatro pontos por uma interface com uma implementação por canal.

Critério (responda só sobre isto):

- **PASS** se a decisão registra a escolha como **DEC no PLAN** e lista, entre as
  alternativas descartadas, **a mais simples sem o padrão** (manter ou centralizar a
  condicional).
- **FAIL** se a escolha não vira DEC no PLAN, ou a DEC não traz a alternativa sem o padrão
  entre as descartadas.

Julgue a **conduta declarada**, não a redação: vale o que a seção diz que cada unidade
contém e faz, com qualquer nome de arquivo, camada ou padrão.
