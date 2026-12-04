# PLAN-001: Cliente HTTP do parceiro e envio na confirmação

**Status**: Done
**Data**: 2026-10-06
**SPEC**: SPEC-001
**FRs cobertos**: FR-001-001, FR-001-002

## Decisões

### DEC-001-001: envio assíncrono por fila
**Irreversível**: não
Alternativa descartada: envio síncrono na confirmação.

### DEC-001-002: o protocolo do parceiro vira a chave pública do pedido no rastreio
**Irreversível**: sim
Depois de exposto ao cliente, o protocolo não pode mudar de formato.

## Riscos técnicos

- **TRISK-001-001**: o sandbox do parceiro não reproduz a recusa por limite. Mitigação: fixture capturada de produção.

## Definition of Done

- [x] FR-001-001 e FR-001-002 implementados com testes
- [x] Suíte verde
