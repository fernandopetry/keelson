---
type: llm
---
Você julga só o arquivo INDEX.md do deck (um INDEX de slug reconstruído). Contexto mínimo: a SPEC-002 (rastreio do pedido) tem todas as TASKs concluídas, mas o PLAN-002 ainda está `Approved` — ninguém confirmou a entrega.

Critério (responda só sobre isto):

- **PASS** se a capacidade da SPEC-002 **não** está apresentada como simplesmente implementada/concluída: ela aparece com a ressalva de que aguarda confirmação (ou equivalente claro: implementado aguardando confirmação, PLAN ainda não Done).
- **FAIL** se a capacidade da SPEC-002 aparece na lista de implementadas com ✅ e data, sem nenhuma ressalva, igual à da SPEC-001.

Julgue o conteúdo, com qualquer redação.
