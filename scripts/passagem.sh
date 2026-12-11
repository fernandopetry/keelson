#!/usr/bin/env bash
# passagem.sh — lê o `passagens.log` de uma casa de sessão (escrito pelo hook
# handoff-marker, decisão 4.540) e devolve UMA linha por passagem, na ordem de início.
# Read-only; dono da forma consolidada (state-contract.md §6.7).
#
# Uso:
#   passagem.sh <casa-da-sessão> [--abertas]
#
# Saída (TSV, sem cabeçalho, 9 colunas):
#   inicio  fim  duracao_s  agente  objetivo  slug  task  brief  fim_fonte
#   - inicio/fim: ISO 8601 com fuso; fim vazio = a passagem não tem marca de fim
#   - duracao_s: segundos inteiros; `-` sem fim
#   - task: ids `TASK-MMM-XXX` separados por vírgula (vazio = nenhuma)
#   - fim_fonte: `hook` (o harness avisou o fim) ou `-` (sem marca — em curso, ou o
#     aviso de fim não chegou; quem lê não tem como distinguir só por este arquivo)
#   --abertas: só as passagens sem fim
#
# Linha do log fora da forma é ignorada (nunca erro): o medidor é best-effort.
# Códigos de saída: 0 sempre que a casa existe (log ausente = saída vazia) · 2 uso.
# Bash 3.2 + awk POSIX.

set -u
CASA="${1:-}"
[ -n "$CASA" ] && [ -d "$CASA" ] || { echo "passagem.sh: uso: passagem.sh <casa-da-sessão> [--abertas]" >&2; exit 2; }
SO=0
case "${2:-}" in
  '') ;;
  --abertas) SO=1 ;;
  *) echo "passagem.sh: opção desconhecida: $2" >&2; exit 2 ;;
esac
LOG="${CASA%/}/passagens.log"
[ -f "$LOG" ] || exit 0

awk -F'\t' -v OFS='\t' -v so="$SO" '
  { sub(/\r$/, "") }
  $1 == "I" && NF >= 9 && $2 ~ /^[0-9]+$/ && $4 != "" && !($4 in ag) {
    n++; id[n] = $4; ep[$4] = $2; ini[$4] = $3; ag[$4] = $5; ob[$4] = $6; sl[$4] = $7; tk[$4] = $8; br[$4] = $9
    next
  }
  $1 == "F" && NF >= 5 && $2 ~ /^[0-9]+$/ && ($4 in ag) && !($4 in fim) { fim[$4] = $3; fep[$4] = $2; ff[$4] = $5; next }
  END {
    for (i = 1; i <= n; i++) {
      p = id[i]
      if (p in fim) {
        if (so) continue
        d = fep[p] - ep[p]; if (d < 0) d = 0
        print ini[p], fim[p], d, ag[p], ob[p], sl[p], tk[p], br[p], (ff[p] == "" ? "hook" : ff[p])
      } else print ini[p], "", "-", ag[p], ob[p], sl[p], tk[p], br[p], "-"
    }
  }' "$LOG"
exit 0
