#!/usr/bin/env bash
# run.sh — censo estático de evals/ (decisões 4.499/4.506). Nenhuma chamada de LLM, nenhum
# runner: lê só evals/*/prompt.md, evals/*/arms/REGUA-MINIMA.md e
# evals/regua-minima-pendentes.txt. Provado sobre os casos reais:
#   - todo caso com `regua:` tem braço mínimo, dispensa motivada (`regua_minima: n/a — …`)
#     ou linha na lista de pendentes;
#   - a lista de pendentes só nomeia caso que existe e ainda deve o braço.
# A mesma regra, no runner, é o cenário 18 da suíte eval-run. Separado dela para o
# pre-commit conferir em segundos o commit que toca um caso.
#
# Uso: scripts/tests/eval-census/run.sh
# Exit: 0 tudo verde · 1 alguma divergência. Bash 3.2-compatível.
set -u
cd "$(dirname "$0")" || exit 1
EV="$(cd ../../.. && pwd)/evals"
fail=0; casos=0
ok()  { echo "  ok: $*"; }
bad() { echo "  FALHA: $*" >&2; fail=1; }

[ -d "$EV" ] || { echo "eval-census: evals/ ausente — nada a conferir"; exit 0; }
for pm in "$EV"/*/prompt.md; do
  [ -f "$pm" ] || continue
  awk '/^---$/{c++;next} c==1 && $1=="regua:"{f=1} END{exit !f}' "$pm" || continue
  casos=$((casos + 1))
  cd_="$(dirname "$pm")"; n="$(basename "$cd_")"
  [ -f "$cd_/arms/REGUA-MINIMA.md" ] && continue
  awk '/^---$/{c++;next} c==1 && $1=="regua_minima:"' "$pm" | grep -Eq 'n/a (—|-) .' && continue
  grep -qxF -- "$n" "$EV/regua-minima-pendentes.txt" 2>/dev/null && continue
  bad "evals/$n declara regua: sem braço mínimo, dispensa nem linha em pendentes"
done
if [ -f "$EV/regua-minima-pendentes.txt" ]; then
  while IFS= read -r l; do
    case "$l" in ''|'#'*) continue ;; esac
    if [ ! -f "$EV/$l/prompt.md" ] || [ -f "$EV/$l/arms/REGUA-MINIMA.md" ]; then
      bad "regua-minima-pendentes.txt lista '$l', que não existe ou já tem o braço — tire a linha"
    fi
  done < "$EV/regua-minima-pendentes.txt"
fi
[ $fail -eq 0 ] && ok "$casos caso(s) com regua: cobertos; lista de pendentes bate com o disco"
if [ $fail -eq 0 ]; then echo "eval-census: suíte OK"; else echo "eval-census: suíte com FALHAS" >&2; exit 1; fi
