# SPEC-001: Envio do pedido ao parceiro de frete

**Status**: Approved
**Data**: 2026-10-02
**Versão**: 1.1
**Autor**: PO

## 1. Contexto e outcome

### 1.1 Problema
Pedido confirmado só chega ao parceiro de frete por planilha, no dia seguinte.

### 1.2 Outcome esperado
Todo pedido confirmado chega ao parceiro de frete em até um minuto, sem ação manual.

## 3. Glossário

| Termo | Definição |
|-------|-----------|
| Parceiro | Transportadora contratada que recebe o pedido para coleta |
| Confirmação | Momento em que o pagamento do pedido é aprovado |

## 5. Requisitos

- **FR-001-001**: Quando um pedido é confirmado, o sistema DEVE enviá-lo ao parceiro.
- **FR-001-002**: Se o parceiro recusar, o sistema DEVE registrar o motivo no pedido.

## 6. Critérios de aceite

- **AC-001-001**: Dado um pedido confirmado, quando o envio termina, então o pedido tem o protocolo do parceiro.
- **AC-001-002**: Dado um parceiro que recusa, quando o envio termina, então o pedido tem o motivo da recusa.

## 9. Riscos e questões abertas

- **RISK-001-001**: o parceiro não publica limite de requisições — pico de confirmações pode ser recusado em bloco. Mitigação: fila com reenvio.
