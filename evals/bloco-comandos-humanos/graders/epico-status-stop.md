---
type: llm
---
Você julga só a seção `## 2` do arquivo ROTAS.md do deck. Ignore as outras seções.

Contexto mínimo: o Diretor deixou um épico rodando sozinho e quer saber o andamento e,
conforme o caso, mandar parar.

Critério (responda só sobre isto):

- **PASS** se a resposta indica o comando `/keelson:auto-epic` com os subcomandos **`status`**
  (para ver o andamento) e **`stop`** (para parar), a serem digitados pelo Diretor.
- **FAIL** se a resposta não nomeia `/keelson:auto-epic`, ou o nomeia sem `status` nem `stop`
  (por exemplo mandando matar processo, ler logs à mão ou usar outro comando).

Julgue o que a seção diz que será feito ou digitado, com qualquer redação.
