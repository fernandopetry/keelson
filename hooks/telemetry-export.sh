#!/usr/bin/env bash
# telemetry-export — hook SessionStart (matcher: startup|resume) que exporta a
# telemetria pendente do ledger ao abrir a sessão (decisão 4.525).
#
# O plugin vale para todo repositório do profissional: cada projeto com ficha do
# keelson exporta o que falta na primeira sessão aberta nele, sem depender de fecho
# de ciclo nem de alguém lembrar. Roda `ledger.sh <raiz> export --all --ineditos` —
# lotes já arquivados sem TSV, custo do lote e foto de sessão parada
# (state-contract.md §6); arquivo que outra branch já commitou não é recriado.
#
# O que este hook NÃO faz: commitar, arquivar sessão, escrever no contexto. Os
# arquivos novos ficam em <docsRoot>/_meta/telemetry/ à espera do próximo commit.
# `telemetry.export: false` na ficha desliga; ficha ilegível também não exporta.
#
# O export sai em segundo plano: a abertura da sessão não espera por ele.
# `--sync` (suíte de teste) roda em primeiro plano.
#
# Fallback gracioso: sem python3, sem cwd, sem ficha, sem ledger → exit 0 em
# silêncio. Bash 3.2-compatível.

set -u

SYNC=0
[ "${1:-}" = "--sync" ] && SYNC=1

input="$(cat)"
command -v python3 >/dev/null 2>&1 || exit 0

campo() { printf '%s' "$input" | python3 -c 'import sys,json; print(json.load(sys.stdin).get(sys.argv[1], ""))' "$1" 2>/dev/null || echo ""; }

case "$(campo source)" in startup|resume) ;; *) exit 0 ;; esac

cwd="$(campo cwd)"
[ -n "$cwd" ] && [ -d "$cwd" ] || exit 0
# projeto sem keelson, ou que nunca gravou ledger: nada a exportar
[ -f "$cwd/keelson.config.json" ] || exit 0
[ -d "$cwd/thoughts/local/sessions" ] || [ -d "$cwd/thoughts/local/session-ledger" ] || exit 0

SCRIPTS="$(cd "$(dirname "$0")/../scripts" 2>/dev/null && pwd)"
LEDGER="$SCRIPTS/ledger.sh"
[ -f "$LEDGER" ] && [ -f "$SCRIPTS/ficha.sh" ] || exit 0
# ficha ilegível não é "ligado": sem conseguir ler a chave de desligar, não exporta
liga="$(bash "$SCRIPTS/ficha.sh" "$cwd" --get telemetry.export --default true 2>/dev/null)" || exit 0
[ "$liga" != "false" ] || exit 0

# a identidade da sessão vai junto: a casa de quem retoma não é fotografada como parada
sid="$(campo session_id)"
exporta() {
  if [ -n "$sid" ]; then
    KEELSON_SESSAO="$sid" bash "$LEDGER" "$cwd" export --all --ineditos
  else
    bash "$LEDGER" "$cwd" export --all --ineditos
  fi
}

if [ "$SYNC" -eq 1 ]; then
  exporta >/dev/null 2>&1
else
  exporta </dev/null >/dev/null 2>&1 &
fi
exit 0
