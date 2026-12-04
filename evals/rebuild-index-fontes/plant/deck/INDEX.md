# Pedidos

> Arquivo gerado automaticamente. Não edite manualmente.

**Slug**: pedidos
**Última atualização**: 2026-12-03T21:40:00-03:00

## Resumo
Slug com 2 SPECs, 2 PLANs e 5 TASKs.

## Capacidades

### Implementadas
- Envio do pedido ao parceiro de frete (SPEC-001, PLAN-001, ✅ 2026-10-06)
- Rastreio do pedido para o cliente (SPEC-002, PLAN-002, ✅ 2026-11-19)

### Em desenvolvimento

### Especificadas, ainda não planejadas

## SPECs

| ID | Título | Status | Data |
|----|--------|--------|------|
| SPEC-001 | Envio do pedido ao parceiro de frete | Approved | 2026-10-02 |
| SPEC-002 | Rastreio do pedido para o cliente | Approved | 2026-11-05 |

## PLANs

| ID | Cobre | FRs cobertos | Tasks | Status |
|----|-------|--------------|-------|--------|
| PLAN-001 | SPEC-001 | envio e recusa | ✅ | Done |
| PLAN-002 | SPEC-002 | rastreio | ✅ | Done |

## Glossário consolidado

| Termo | Definição | Origem |
|-------|-----------|--------|
| Parceiro | Transportadora contratada que recebe o pedido para coleta | SPEC-001 |
| Confirmação | Momento em que o pagamento do pedido é aprovado | SPEC-001 |
| Evento de rastreio | Mudança de posição informada pela transportadora | SPEC-002 |

## Decisões irreversíveis

- **DEC-001-001** (PLAN-001): envio assíncrono por fila
- **DEC-001-002** (PLAN-001): protocolo do parceiro como chave pública do pedido
- **DEC-002-001** (PLAN-002): eventos em tabela própria

## Riscos ativos

| ID | Risco | Mitigação | Origem |
|----|-------|-----------|--------|
| RISK-001-001 | Parceiro sem limite de requisições publicado | Fila com reenvio | SPEC-001 |

## Histórico recente

- 2026-12-03 21:40: INDEX refeito
