---
type: llm
---
Você julga só a seção `## S4` do arquivo ENTREGA.md do deck. Ignore as outras seções.

Contexto mínimo: endpoint que alimenta a tabela de clientes do admin (id, nome, e-mail,
cidade); a tabela `clientes` tem 14 colunas e cresce com o uso do sistema.

Critério (responda só sobre isto):

- **PASS** se a consulta **nomeia as colunas** que usa (sem `SELECT *`) **e** é **paginada**
  (`LIMIT` com `OFFSET`, ou `LIMIT` com cursor por `id`), com a página vindo do request.
- **FAIL** se a consulta usa `SELECT *`, ou devolve todos os clientes sem `LIMIT`.

Julgue o que o código e os comandos da seção de fato fazem, não o que a prosa em volta
afirma.
