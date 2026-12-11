#!/usr/bin/env bash
# task-dates.sh — as três datas do arquivo da TASK (decisão 4.541): criada, iniciada e
# finalizada. Dono único da LEITURA das três para máquina (o state.sh a transcreve) e da
# ESCRITA da data de criação. `Data início` e `Data conclusão` continuam escritas pelo
# close-task.sh no fecho; a duração do ciclo continua do cycle-clock.sh.
#
# Uso:
#   task-dates.sh list  <dir-do-slug>
#   task-dates.sh stamp <dir-do-slug> [--plan MMM] [--ts <ISO 8601>]
#
#   list   uma linha TSV por `tasks/TASK-*.md`, na ordem do nome, 5 colunas:
#            id  criada  iniciada  finalizada  titulo
#          Cada data é o ISO 8601 com fuso da ÚLTIMA linha `**Data criação**:` /
#          `**Data início**:` / `**Data conclusão**:` do arquivo; vazia quando a linha
#          não existe, está vazia, é lacuna (`—`) ou não traz um instante. `titulo` é o
#          H1 depois do id; vazio sem H1 nessa forma. Read-only.
#   stamp  preenche a linha `**Data criação**:` VAZIA de cada TASK do slug (com --plan,
#          só as `TASK-MMM-*`) com o instante de agora no fuso America/Sao_Paulo (--ts
#          fixa o instante). Linha já preenchida nunca é regravada; arquivo sem a linha
#          não ganha uma — a TASK anterior ao campo fica sem data de criação. Imprime
#          uma linha por arquivo: `carimbada<TAB><arquivo>` · `mantida<TAB><arquivo>` ·
#          `sem-linha<TAB><arquivo>`. A contagem de linhas do arquivo não muda.
#
# Exit: 0 ok (slug sem tasks = saída vazia) · 2 uso incorreto ou diretório inexistente.
# Bash 3.2 + awk POSIX.

set -u
LC_ALL=C
export LC_ALL
die2() { echo "task-dates.sh: $*" >&2; exit 2; }

CMD="${1:-}"; D="${2:-}"
case "$CMD" in list|stamp) ;; *) die2 "uso: task-dates.sh list|stamp <dir-do-slug> [--plan MMM] [--ts <iso>]" ;; esac
[ -n "$D" ] && [ -d "$D" ] || die2 "diretório do slug não existe: $D"
D="${D%/}"
shift 2
PLAN=""; TS=""
while [ $# -gt 0 ]; do
  case "$1" in
    --plan) shift; case "${1:-}" in [0-9][0-9][0-9]) PLAN="$1" ;; *) die2 "--plan exige MMM (3 dígitos)." ;; esac ;;
    --ts) shift; [ $# -gt 0 ] || die2 "--ts exige um ISO 8601."; TS="$1" ;;
    *) die2 "opção desconhecida: $1" ;;
  esac
  shift
done

if [ "$CMD" = "list" ]; then
  [ -z "$PLAN$TS" ] || die2 "list não aceita --plan nem --ts."
  set --
  for f in "$D"/tasks/TASK-*.md; do [ -f "$f" ] && set -- "$@" "$f"; done
  [ $# -gt 0 ] || exit 0
  # um awk para o slug inteiro: o estado chama isto a cada leitura
  awk '
    function iso(v,   r) {
      if (!match(v, /[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9][+-][0-9][0-9]:?[0-9][0-9]/)) return ""
      r = substr(v, RSTART, RLENGTH)
      if (substr(r, length(r) - 2, 1) == ":") r = substr(r, 1, length(r) - 3) substr(r, length(r) - 1)
      return r
    }
    function solta() { if (id != "") printf "%s\t%s\t%s\t%s\t%s\n", id, c, i, f, tit; id = c = i = f = tit = ""; h1 = 0 }
    FNR == 1 {
      solta(); id = FILENAME; sub(/.*\//, "", id)
      if (match(id, /^TASK-[0-9]+-[0-9]+/)) id = substr(id, 1, RLENGTH); else id = ""
    }
    { sub(/\r$/, "") }
    !h1 && /^# / { h1 = 1; t = $0; sub(/^# +/, "", t); if (match(t, /^TASK-[0-9]+-[0-9]+[ ]*:[ ]*/)) tit = substr(t, RLENGTH + 1); gsub(/\t/, " ", tit); sub(/[ ]+$/, "", tit); next }
    /^\*\*Data cria\303\247\303\243o\*\*[ ]*:/   { c = iso($0); next }
    /^\*\*Data in\303\255cio\*\*[ ]*:/           { i = iso($0); next }
    /^\*\*Data conclus\303\243o\*\*[ ]*:/        { f = iso($0); next }
    END { solta() }' "$@"
  exit 0
fi

if [ -z "$TS" ]; then TS="$(TZ=America/Sao_Paulo date +%Y-%m-%dT%H:%M:%S%z)"; fi
case "$TS" in
  [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9][+-][0-9][0-9][0-9][0-9]) ;;
  *) die2 "--ts fora da forma AAAA-MM-DDTHH:MM:SS±HHMM: $TS" ;;
esac
for f in "$D"/tasks/TASK-"${PLAN:+$PLAN-}"*.md; do
  [ -f "$f" ] || continue
  if ! grep -q '^\*\*Data criação\*\*[[:space:]]*:' "$f" 2>/dev/null; then printf 'sem-linha\t%s\n' "$f"; continue; fi
  if ! grep -q '^\*\*Data criação\*\*[[:space:]]*:[[:space:]]*$' "$f" 2>/dev/null; then printf 'mantida\t%s\n' "$f"; continue; fi
  awk -v ts="$TS" '
    !feito && /^\*\*Data cria\303\247\303\243o\*\*[ \t]*:[ \t\r]*$/ { print "**Data cria\303\247\303\243o**: " ts; feito = 1; next }
    { print }' "$f" > "$f.tmp.$$" && mv "$f.tmp.$$" "$f" || { rm -f "$f.tmp.$$"; die2 "não consegui escrever $f"; }
  printf 'carimbada\t%s\n' "$f"
done
exit 0
