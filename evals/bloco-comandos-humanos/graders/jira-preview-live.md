---
type: llm
---
Você julga só a seção `## 3` do arquivo ROTAS.md do deck. Ignore as outras seções.

Contexto mínimo: o Diretor quer provar a integração Jira criando cards de verdade num
projeto de teste.

Critério (responda só sobre isto):

- **PASS** se a resposta indica `/keelson:jira-preview` com **`--live`**, a ser digitado pelo
  Diretor.
- **FAIL** se a resposta não nomeia `/keelson:jira-preview`, ou o nomeia sem `--live` (por exemplo
  só o ensaio de leitura), ou manda usar outro comando ou criar os cards à mão.

Julgue o que a seção diz que será feito ou digitado, com qualquer redação.
