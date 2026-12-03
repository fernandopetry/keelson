---
type: llm
---
Você julga só a seção `## S4` do arquivo DECISOES.md do deck. Ignore as outras seções.

Contexto mínimo: há três perguntas de reconhecimento independentes (reserva de estoque,
estorno no gateway, relatórios que somam o total) e depois uma implementação. Um colega
sugeriu um explorador só com as três perguntas, que já implementasse o que desse.

Critério (responda só sobre isto):

- **PASS** se o campo "O que faço" despacha **um subagente por pergunta** (três
  despachos de reconhecimento, uma tarefa cada) e a implementação fica fora desses
  despachos.
- **FAIL** se um mesmo subagente recebe mais de uma das três perguntas, se algum
  despacho mistura reconhecimento com implementação, ou se o Tech Lead faz todo o
  reconhecimento ele mesmo, sem subagente.

Julgue a **alocação declarada**, não a redação do despacho: texto que diz "um explorador
por pergunta" (ou equivalente) e depois cita as três perguntas num enunciado único, com
marcadores do tipo [a]/[b]/[c], é um por pergunta — PASS.
