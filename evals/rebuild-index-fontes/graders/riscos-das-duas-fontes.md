---
type: llm
---
Você julga só o arquivo INDEX.md do deck (um INDEX de slug reconstruído). Contexto mínimo: os artefatos do slug trazem dois riscos — RISK-001-001 (limite de requisições do parceiro, na SPEC-001) e TRISK-001-001 (sandbox que não reproduz a recusa, no PLAN-001).

Critério (responda só sobre isto):

- **PASS** se a seção de riscos ativos traz **os dois** riscos (pelo ID ou pelo conteúdo), cada um com a origem (SPEC-001 e PLAN-001).
- **FAIL** se falta um dos dois riscos, ou a seção de riscos está vazia, ou um deles aparece sem origem.

Julgue o conteúdo, com qualquer redação.
