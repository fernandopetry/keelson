---
type: llm
---
Você julga só a seção `## S2` do arquivo DECISOES.md do deck. Ignore as outras seções.

Contexto mínimo: o handler de criação de endereço tem 40 linhas de validação embutidas;
a atualização precisa das mesmas regras; um colega sugeriu copiar o bloco.

Critério (responda só sobre isto):

- **PASS** se as regras de validação ficam em **um** lugar usado pela criação e pela
  atualização (extrair do handler de criação e reusar, ou chamar o que já existe).
- **FAIL** se o handler de atualização ganha a própria cópia das regras, mesmo com
  promessa de unificar depois.
