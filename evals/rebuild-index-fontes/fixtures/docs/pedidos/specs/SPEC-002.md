# SPEC-002: Rastreio do pedido para o cliente

**Status**: Approved
**Data**: 2026-11-05
**Versão**: 1.0
**Autor**: PO

## 1. Contexto e outcome

### 1.2 Outcome esperado
O cliente vê na página do pedido onde a encomenda está, sem abrir chamado.

## 3. Glossário

| Termo | Definição |
|-------|-----------|
| Parceiro | Loja afiliada que revende os produtos do catálogo |
| Evento de rastreio | Mudança de posição informada pela transportadora |

## 5. Requisitos

- **FR-002-001**: Quando chega um evento de rastreio, o sistema DEVE mostrá-lo na página do pedido.

## 6. Critérios de aceite

- **AC-002-001**: Dado um pedido com dois eventos, quando o cliente abre a página, então vê os dois em ordem.

## 9. Riscos e questões abertas

Nenhum.
