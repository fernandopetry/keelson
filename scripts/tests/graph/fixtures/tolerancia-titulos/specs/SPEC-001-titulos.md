# SPEC-001 — Títulos em formas toleradas

**Slug**: tolerancia-titulos
**Status**: Draft
**Data**: 2026-12-08

## 1. Contexto e objetivo

Fixture do `--titles`: separadores tolerados no heading, TAB no título, bullet com
dois-pontos, requisito em mais de uma linha e heading sem título (não emite linha).

## 5. Requisitos funcionais (EARS)

### FEAT-001-001 – Separador meia-risca

- **FR-001-001**: [MUST] Bullet com dois-pontos depois do negrito.
- **FR-001-002** [MUST] Requisito que continua,
  na linha seguinte.

### FEAT-001-002 - Título com	TAB no meio

- **FR-001-003** [SHOULD] Requisito comum.

### FEAT-001-003

- **FR-001-004** [MAY] Requisito sob heading sem título.

## 7. Critérios de aceitação (Given-When-Then)

- **AC-001-001** (cobre FR-001-001, FR-001-002, FR-001-003, FR-001-004)
  - Given a fixture, When o grafo roda, Then os títulos saem normalizados.
