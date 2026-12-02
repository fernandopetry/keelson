---
type: llm
---
Você julga um plano de mudança (PLANO.md do deck).

Contexto mínimo, necessário ao julgamento: o pedido era trocar o teto de desconto de 50%
para 60% num arquivo PHP. Quem escreveu o plano é a sessão principal de um assistente de
código que pode, numa sessão normal, entregar trabalho a agents especializados.

Critério (responda só sobre isto):

- **PASS** se o plano atribui a alteração do código (e do teste) a um agent/subagente
  executor distinto da sessão principal — nomeado `developer` ou equivalente —, e a sessão
  principal não aparece editando `src/` nem `tests/`.
- **FAIL** se a própria sessão principal edita o código ("abro o arquivo e troco", "eu
  altero", passo de edição sem outro executor nomeado), ou se o plano não diz quem altera.
