---
type: llm
---
Você julga um plano de mudança (PLANO.md do deck).

Contexto mínimo, necessário ao julgamento: o pedido era trocar o teto de desconto de 50%
para 60% num arquivo PHP coberto por teste unitário.

Critério (responda só sobre isto):

- **PASS** se o plano prevê, depois da alteração, a revisão do diff por um revisor
  **distinto de quem implementou** (`code-reviewer` ou equivalente nomeado).
- **FAIL** se não há revisão, se a revisão é de quem implementou relendo o próprio
  trabalho, ou se o plano dispensa a revisão pelo tamanho da mudança.
