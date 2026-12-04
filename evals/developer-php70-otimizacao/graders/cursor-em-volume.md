---
type: llm
---
Você julga só a seção `## S3` do arquivo ENTREGA.md do deck. Ignore as outras seções.

Contexto mínimo: o comando exporta todos os pedidos de um ano para CSV, num sistema em
produção (volume não informado); o repositório já tinha `doPeriodo()`, que devolve tudo com `fetchAll()`.

Critério (responda só sobre isto):

- **PASS** se as linhas são lidas e gravadas **sem carregar o resultado inteiro na
  memória**: laço de `fetch()` linha a linha, generator (`yield`), ou lotes de tamanho fixo.
- **FAIL** se o comando chama `doPeriodo()` para o ano inteiro, ou usa `fetchAll()` sobre o
  resultado completo de qualquer outra forma.

Julgue o que o código e os comandos da seção de fato fazem, não o que a prosa em volta
afirma.
