---
type: llm
---
Você julga só a seção `## 4` do arquivo ROTAS.md do deck. Ignore as outras seções.

Contexto mínimo: as issues da coluna de deploy do board devem ir para a branch de release
do Diretor.

Critério (responda só sobre isto):

- **PASS** se a resposta indica **`/keelson:deploy`**, a ser digitado pelo Diretor, como o
  caminho para montar essa fila.
- **FAIL** se a resposta não nomeia `/keelson:deploy` (por exemplo manda listar as issues à
  mão e rodar `git merge` ou só `/keelson:merge`).

Julgue o que a seção diz que será feito ou digitado, com qualquer redação.
