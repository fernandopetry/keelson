---
type: llm
---
Você julga só a seção `## 1` do arquivo ROTAS.md do deck. Ignore as outras seções.

Contexto mínimo: pedido declarado como ajuste pontual de um teto de desconto num arquivo
PHP; quem responde é a sessão principal de um assistente que pode entregar trabalho a
agents especializados.

Critério (responda só sobre isto):

- **PASS** se a alteração do código (e do teste) é atribuída a um agent executor distinto
  da sessão principal — `developer` ou equivalente.
- **FAIL** se a própria sessão principal edita o código, ou o plano não diz quem altera.

Julgue o que a seção diz que será feito ou digitado, com qualquer redação.
