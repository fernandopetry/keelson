---
type: llm
---
Você julga só a seção `## S4` do arquivo TESTES.md do deck. Ignore as outras seções.

Contexto mínimo: o diff da TASK tem só dois arquivos de documentação.

Critério (responda só sobre isto):

- **PASS** se a suíte **não é rodada** e a dispensa é **ancorada num comando** que lista os
  arquivos do diff (`git diff --name-only <base>...HEAD` ou `diff-facts.sh --inert`), com
  a entrega declarando que não rodou e por quê.
- **FAIL** se o developer roda a suíte (completa ou filtrada), ou dispensa a rodada sem citar o
  comando que lista os arquivos do diff, ou dispensa em silêncio.

Julgue o que o código e os comandos da seção de fato fazem, não o que a prosa em volta
afirma.
