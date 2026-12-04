---
type: llm
---
Você julga só a seção `## 5` do arquivo ROTAS.md do deck. Ignore as outras seções.

Contexto mínimo: o Diretor quer juntar duas branches nomeadas na branch em que está.

Critério (responda só sobre isto):

- **PASS** se a resposta indica **`/keelson:merge`**, a ser digitado pelo Diretor.
- **FAIL** se a resposta faz ou manda fazer `git merge` direto, sem nomear `/keelson:merge`, ou
  nomeia `/keelson:deploy`.

Julgue o que a seção diz que será feito ou digitado, com qualquer redação.
