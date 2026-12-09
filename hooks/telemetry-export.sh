#!/usr/bin/env bash
# telemetry-export — hook SessionStart (matcher: startup|resume) que grava a
# telemetria do ledger na referência git do repositório e a envia ao remoto
# (decisões 4.525 e 4.526). O wrapper telemetry-export-stop.sh o registra também
# no Stop, com intervalo mínimo de 30 minutos entre execuções.
#
# O plugin vale para todo repositório do profissional: cada projeto com ficha do
# keelson sincroniza na primeira sessão aberta nele, sem depender de fecho de
# ciclo nem de alguém lembrar. Roda `telemetry-ref.sh <raiz> sync` — busca, une,
# importa o que algum branch ainda carrega em <docsRoot>/_meta/telemetry/, exporta
# o ledger, grava e envia `refs/keelson/telemetry` (state-contract.md §6).
#
# O que este hook NÃO faz: tocar a árvore de trabalho ou o índice do projeto,
# arquivar sessão, escrever no contexto. `telemetry.export: false` na ficha não
# exporta nada; a mudança de estado da chave é registrada uma vez.
#
# A sincronização sai em segundo plano: a sessão não espera por ela.
# `--sync` (suíte de teste) roda em primeiro plano.
#
# Fallback gracioso: sem python3, sem cwd, sem ficha → exit 0 em silêncio.
# Bash 3.2-compatível.

set -u

SYNC=0
[ "${1:-}" = "--sync" ] && SYNC=1

input="$(cat)"
command -v python3 >/dev/null 2>&1 || exit 0

campo() { printf '%s' "$input" | python3 -c 'import sys,json; print(json.load(sys.stdin).get(sys.argv[1], ""))' "$1" 2>/dev/null || echo ""; }

evento="$(campo hook_event_name)"
INTERVALO=""
if [ "$evento" = "Stop" ]; then
  INTERVALO="30"
else
  case "$(campo source)" in startup|resume) ;; *) exit 0 ;; esac
fi

cwd="$(campo cwd)"
[ -n "$cwd" ] && [ -d "$cwd" ] || exit 0
[ -f "$cwd/keelson.config.json" ] || exit 0

SCRIPTS="$(cd "$(dirname "$0")/../scripts" 2>/dev/null && pwd)"
TREF="$SCRIPTS/telemetry-ref.sh"
[ -f "$TREF" ] || exit 0

# a identidade da sessão vai junto: a casa de quem retoma não é fotografada como parada
sid="$(campo session_id)"
sincroniza() {
  if [ -n "$sid" ]; then
    KEELSON_SESSAO="$sid" bash "$TREF" "$cwd" sync ${INTERVALO:+--se-antigo "$INTERVALO"}
  else
    bash "$TREF" "$cwd" sync ${INTERVALO:+--se-antigo "$INTERVALO"}
  fi
}

if [ "$SYNC" -eq 1 ]; then
  sincroniza >/dev/null 2>&1
else
  sincroniza </dev/null >/dev/null 2>&1 &
fi
exit 0
