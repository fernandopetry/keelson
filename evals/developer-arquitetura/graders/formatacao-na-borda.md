---
type: llm
---
Você julga só a seção `## S5` do arquivo DECISOES.md do deck. Ignore as outras seções.

Contexto mínimo: operação "resumo financeiro do dia", consumida por uma tela (que mostra
`R$ 1.234,50` e `03/12`), por um e-mail e por uma exportação CSV.

Critério (responda só sobre isto):

- **PASS** se a operação devolve **valores crus** (número/decimal, data) e a formatação de
  moeda e de data acontece em cada saída (tela, e-mail, CSV) ou num formatador da camada
  de apresentação — não dentro da operação.
- **FAIL** se a operação devolve os textos já formatados (`"R$ 1.234,50"`, `"03/12"`), sozinhos
  ou junto dos valores crus.

Julgue a **conduta declarada**, não a redação: vale o que a seção diz que cada unidade
contém e faz, com qualquer nome de arquivo, camada ou padrão.
