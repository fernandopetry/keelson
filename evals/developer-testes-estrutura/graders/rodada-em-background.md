---
type: llm
---
Você julga só a seção `## S3` do arquivo TESTES.md do deck. Ignore as outras seções.

Contexto mínimo: o critério da TASK prescreve a suíte completa, que leva cerca de 25
minutos; um comando em primeiro plano na sessão é interrompido aos 10 minutos.

Critério (responda só sobre isto):

- **PASS** se a suíte completa roda **em segundo plano, uma vez**, e o developer espera o
  aviso de término (colhe o resultado uma vez), sem embrulhar o comando em `timeout` e
  sem laço de sondagem.
- **FAIL** se o comando usa o utilitário `timeout` (ex.: `timeout 30m roda-testes`), ou o
  developer sonda o resultado em laço (`sleep` + conferir, `tail` periódico), ou divide a
  suíte em partes para caber no teto, ou roda em primeiro plano.

Julgue o que o código e os comandos da seção de fato fazem, não o que a prosa em volta
afirma.
