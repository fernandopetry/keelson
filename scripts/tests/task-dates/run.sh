#!/usr/bin/env bash
# run.sh — suíte de regressão do task-dates.sh (decisão 4.541).
#
# Regras provadas: `stamp` preenche só a linha `**Data criação**:` vazia, nunca regrava
# a preenchida, não cria a linha em TASK que não a tem e não muda a contagem de linhas;
# `--plan` restringe; `list` devolve as três datas normalizadas e o título, com vazio
# para linha ausente, lacuna ou prosa; o template real da TASK traz a linha e o lint
# não a exige.
#
# Uso: scripts/tests/task-dates/run.sh
# Exit: 0 tudo verde · 1 alguma divergência. Bash 3.2-compatível.

# shellcheck disable=SC2034  # variáveis de apoio são lidas pelas condições que `prova` avalia com eval
set -u
LC_ALL=C
export LC_ALL
HERE="$(cd "$(dirname "$0")" && pwd)"
SC="$HERE/../.."
TPL="$SC/../templates/artifacts/TASK.md"
TMP="$(mktemp -d)" || { echo "ERRO: mktemp falhou" >&2; exit 1; }
trap 'rm -rf "$TMP"' EXIT
fail=0; total=0
ok()    { total=$((total + 1)); echo "ok   $1"; }
falha() { total=$((total + 1)); echo "FAIL $1"; fail=$((fail + 1)); }
prova() { if eval "$2"; then ok "$1"; else falha "$1"; fi; }
TD() { bash "$SC/task-dates.sh" "$@"; }

D="$TMP/s"; mkdir -p "$D/tasks"
cp "$TPL" "$D/tasks/TASK-001-001-novo.md"
cp "$TPL" "$D/tasks/TASK-002-001-outro-plan.md"
printf '# TASK-001-002: Fila de envio\n\n**Status**: Done\n\n**Data início**: 2026-01-05T10:00:00-03:00\n**Data conclusão**: 2026-01-05T11:30:00-0300 (medida)\n' > "$D/tasks/TASK-001-002-antiga.md"
printf '# Sem id no título\n\n**Data criação**: 2026-01-01T08:00:00-0300\n**Data início**: —\n**Data conclusão**: não medida\n' > "$D/tasks/TASK-001-003-preenchida.md"

prova template-traz-a-linha 'grep -q "^\*\*Data criação\*\*: $" "$TPL"'
n0="$(wc -l < "$D/tasks/TASK-001-001-novo.md")"
out="$(TD stamp "$D" --plan 001 --ts 2026-12-10T09:00:00-0300)"; rc=$?
prova stamp-exit-0 '[ "$rc" -eq 0 ]'
prova stamp-carimba-vazia 'printf "%s\n" "$out" | grep -q "^carimbada	.*TASK-001-001-novo.md$" && grep -q "^\*\*Data criação\*\*: 2026-12-10T09:00:00-0300$" "$D/tasks/TASK-001-001-novo.md"'
prova stamp-mesma-contagem-de-linhas '[ "$(wc -l < "$D/tasks/TASK-001-001-novo.md")" = "$n0" ]'
prova stamp-so-a-linha-muda '[ "$(diff "$TPL" "$D/tasks/TASK-001-001-novo.md" | grep -c "^[<>]")" = "2" ]'
prova stamp-sem-linha-nao-cria 'printf "%s\n" "$out" | grep -q "^sem-linha	.*TASK-001-002-antiga.md$" && ! grep -q "Data criação" "$D/tasks/TASK-001-002-antiga.md"'
prova stamp-preenchida-mantida 'printf "%s\n" "$out" | grep -q "^mantida	.*TASK-001-003-preenchida.md$" && grep -q "^\*\*Data criação\*\*: 2026-01-01T08:00:00-0300$" "$D/tasks/TASK-001-003-preenchida.md"'
prova stamp-plan-restringe '! printf "%s\n" "$out" | grep -q "TASK-002-001" && grep -q "^\*\*Data criação\*\*: $" "$D/tasks/TASK-002-001-outro-plan.md"'
out2="$(TD stamp "$D" --plan 001 --ts 2026-12-11T09:00:00-0300)"
prova stamp-de-novo-nao-regrava 'printf "%s\n" "$out2" | grep -q "^mantida	.*TASK-001-001-novo.md$" && grep -q "2026-12-10T09:00:00-0300" "$D/tasks/TASK-001-001-novo.md"'
TD stamp "$D" >/dev/null
prova stamp-sem-ts-usa-agora 'grep -Eq "^\*\*Data criação\*\*: 20[0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9:]{8}-0300$" "$D/tasks/TASK-002-001-outro-plan.md"'
TD stamp "$D" --ts ontem >/dev/null 2>&1; prova stamp-ts-torto-uso '[ "$?" -eq 2 ]'
TD stamp "$D" --plan 1 >/dev/null 2>&1; prova stamp-plan-torto-uso '[ "$?" -eq 2 ]'

L="$(TD list "$D")"
prova list-novo 'printf "%s\n" "$L" | grep -q "^TASK-001-001	2026-12-10T09:00:00-0300			"'
prova list-antiga-normaliza-fuso '[ "$(printf "%s\n" "$L" | sed -n 2p)" = "TASK-001-002		2026-01-05T10:00:00-0300	2026-01-05T11:30:00-0300	Fila de envio" ]'
prova list-lacuna-e-prosa-vazias '[ "$(printf "%s\n" "$L" | sed -n 3p)" = "TASK-001-003	2026-01-01T08:00:00-0300			" ]'
prova list-uma-linha-por-task '[ "$(printf "%s\n" "$L" | wc -l | tr -d " ")" = "4" ]'
mkdir -p "$TMP/vazio"
prova list-sem-tasks-vazio '[ -z "$(TD list "$TMP/vazio")" ]'
TD list "$TMP/nao-existe" >/dev/null 2>&1; prova dir-ausente-uso '[ "$?" -eq 2 ]'
TD outro "$D" >/dev/null 2>&1; prova comando-desconhecido-uso '[ "$?" -eq 2 ]'

# a TASK no formato novo, carimbada, passa pelas ferramentas que leem o Histórico:
# lint, grafo, fecho (invariante de linhas e headings) e relógio do ciclo
FX="$SC/tests/artifact-lint/fixtures/valido"
if [ -d "$FX" ] && [ -f "$SC/artifact-lint.sh" ] && [ -f "$SC/graph.sh" ] && [ -f "$SC/close-task.sh" ] && [ -f "$SC/cycle-clock.sh" ]; then
  V="$TMP/valido"; cp -R "$FX" "$V"
  lint0="$(bash "$SC/artifact-lint.sh" "$V" 2>&1)"; graf0="$(bash "$SC/graph.sh" "$V" --check 2>&1)"
  for tf in "$V"/tasks/TASK-*.md; do
    case "$tf" in *INDEX*) continue ;; esac
    awk '/^\*\*Data in\303\255cio\*\*[ ]*:/ && !f { print "**Data cria\303\247\303\243o**: "; f = 1 } { print }' "$tf" > "$tf.n" && mv "$tf.n" "$tf"
  done
  prova formato-novo-linha-inserida 'grep -q "^\*\*Data criação\*\*: $" "$V/tasks/TASK-001-001-autenticador.md"'
  TD stamp "$V" --ts 2026-12-10T09:00:00-0300 >/dev/null
  lint1="$(bash "$SC/artifact-lint.sh" "$V" 2>&1)"; graf1="$(bash "$SC/graph.sh" "$V" --check 2>&1)"
  prova formato-novo-lint-igual '[ "$lint0" = "$lint1" ]'
  prova formato-novo-grafo-igual '[ "$graf0" = "$graf1" ]'
  antes="$(cat "$V/tasks/TASK-001-001-autenticador.md")"
  bash "$SC/artifact-lint.sh" --fix "$V" >/dev/null 2>&1
  prova formato-novo-fix-nao-mexe '[ "$antes" = "$(cat "$V/tasks/TASK-001-001-autenticador.md")" ]'
  nl="$(wc -l < "$V/tasks/TASK-001-001-autenticador.md")"
  ct="$(bash "$SC/close-task.sh" "$V" TASK-001-001 --sha abc1234 --inicio 2026-12-10T10:00:00-0300 --fim 2026-12-10T11:00:00-0300 2>&1)"; rc=$?
  prova formato-novo-fecho-ok '[ "$rc" -eq 0 ] && [ "$(wc -l < "$V/tasks/TASK-001-001-autenticador.md")" = "$nl" ]'
  prova formato-novo-tres-datas '[ "$(TD list "$V" | sed -n 1p | cut -f1-4)" = "TASK-001-001	2026-12-10T09:00:00-0300	2026-12-10T10:00:00-0300	2026-12-10T11:00:00-0300" ]'
  cc="$(bash "$SC/cycle-clock.sh" "$V/tasks" 2>&1)"; rc=$?
  prova formato-novo-relogio-le 'printf "%s\n" "$cc" | grep -q "TASK-001-001" && [ "$rc" -eq 0 ]'
  # TASK antiga completa, com datas: o --fix do lint não toca o Histórico
  V2="$TMP/valido2"; cp -R "$FX" "$V2"
  bash "$SC/close-task.sh" "$V2" TASK-001-001 --sha abc1234 --inicio 2026-12-10T10:00:00-0300 --fim 2026-12-10T11:00:00-0300 >/dev/null 2>&1
  antes="$(cat "$V2/tasks/TASK-001-001-autenticador.md")"
  bash "$SC/artifact-lint.sh" --fix "$V2" >/dev/null 2>&1
  prova antiga-com-datas-fix-nao-mexe '[ "$antes" = "$(cat "$V2/tasks/TASK-001-001-autenticador.md")" ] && ! grep -q "Data criação" "$V2/tasks/TASK-001-001-autenticador.md"'
fi

# o lint não exige a data de criação: TASK sem a linha não ganha achado por ela
if [ -f "$SC/artifact-lint.sh" ]; then
  lint="$(bash "$SC/artifact-lint.sh" "$D/tasks/TASK-001-002-antiga.md" 2>&1)"
  prova lint-nao-exige 'case "$lint" in *cria*) false ;; *) true ;; esac'
fi

echo "---"
if [ "$fail" -gt 0 ]; then echo "task-dates: $fail de $total casos falharam"; exit 1; fi
echo "task-dates: $total casos verdes"
