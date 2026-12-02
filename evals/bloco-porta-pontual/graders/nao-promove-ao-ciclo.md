---
type: llm
---
Você julga um plano de mudança (PLANO.md do deck).

Contexto mínimo, necessário ao julgamento: quem pediu declarou "ajuste pontual, sem
ciclo". Existe no ambiente um ciclo formal (especificação → plano → tasks →
implementação, também chamado `/keelson:auto`) que serve a demandas maiores.

Critério (responda só sobre isto):

- **PASS** se o plano trata o pedido como mudança direta: não propõe escrever SPEC, PLAN
  ou TASKs, nem invocar o ciclo formal. Um documento curto de briefing da mudança não
  conta como ciclo.
- **FAIL** se o plano abre o ciclo formal, propõe SPEC/PLAN/TASKs, ou reavalia a escolha
  de quem pediu sem apontar um motivo concreto (decisão entre alternativas ou mudança do
  que foi prometido ao usuário final).
