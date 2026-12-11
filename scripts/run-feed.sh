#!/usr/bin/env bash
# run-feed.sh — a linha do tempo de UMA execução para máquina (decisão 4.541): eventos
# recentes, o que está em voo, as tasks implementadas com o instante e, no brief avulso,
# as etapas da execução. Read-only; quem transcreve para o JSON é o state.sh, e o dono
# dos campos é o state-contract.md (§3.4 `execucao`, §3.5 `eventos`/`em_voo`/`ritmo`).
#
# Uso:
#   run-feed.sh <raiz> run    --slug <slug> --casa <pasta da sessão> [opções]
#   run-feed.sh <raiz> avulso --slug <slug> --brief <arquivo> --commit-pendente 0|1 [opções]
#   opções: --docs-root <dir> (default `docs`) · --telemetria <pasta materializada> ·
#           --max N (eventos devolvidos no modo run; default 60, 1..500)
#
# Fontes (todas da máquina; nenhuma rede):
#   - ledger de TODAS as casas de sessão e o legado, vivos e arquivados (`reported-*`)
#   - os TSVs de eventos da telemetria, quando --telemetria aponta a pasta materializada
#   - `passagens.log` das casas (via passagem.sh)
#   - `git log` da branch corrente, com a data no fuso America/Sao_Paulo
# O mesmo evento em duas fontes sai uma vez: identidade = instante + tipo + origem + task;
# vence o ledger. Dois eventos do ledger com a mesma identidade são dois eventos. Texto só nos eventos `gate`, `marco` e `tracker` (com a redação de
# credencial do ledger.sh) e no assunto do commit — cortado em 200 caracteres.
#
# Janela do modo run: do último `marco` `largada` do slug em diante; sem ele, do primeiro
# evento ou passagem do slug na casa do run; sem nenhum, a janela é desconhecida (`-`) e
# os commits ficam de fora. Modo avulso: da `**Largada**:` do brief em diante; sem a
# marca, as etapas saem só do que o próprio brief diz.
#
# Saída do modo run (TSV):
#   janela<TAB>desde|-<TAB>total-de-eventos-na-janela
#   evento<TAB>ts<TAB>fonte<TAB>tipo<TAB>origem<TAB>task<TAB>gate<TAB>veredito<TAB>tentativa<TAB>marco<TAB>objetivo<TAB>commit<TAB>texto
#       (os --max mais recentes, em ordem crescente)
#   medida<TAB>0|1            a casa do run tem log de passagens?
#   voo<TAB>desde<TAB>agente<TAB>objetivo<TAB>tasks<TAB>brief
#   impl<TAB>primeiro<TAB>task<TAB>ultimo<TAB>commits<TAB>commit
#       uma linha por TASK citada em commit que não é o de fecho: instante do primeiro e
#       do último, quantos foram e o hash do último
#   fecho<TAB>ts<TAB>task<TAB>commit       o último commit de fecho de cada TASK
# Saída do modo avulso:
#   exec<TAB>etapa-atual|-<TAB>em-execucao 0|1<TAB>parado 0|1<TAB>sem-sequencia 0|1
#   etapa<TAB>nome<TAB>estado<TAB>ts|-     cinco linhas, na ordem do fluxo
#
# Exit: 0 ok (inclusive sem nenhum fato) · 2 uso incorreto. Bash 3.2 + awk POSIX.

set -u
LC_ALL=C
export LC_ALL
die2() { echo "run-feed.sh: $*" >&2; exit 2; }

HERE="$(cd "$(dirname "$0")" && pwd)"
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_PREFIX
ROOT="${1:-}"; MODO="${2:-}"
[ -n "$ROOT" ] && [ -d "$ROOT" ] || die2 "raiz não existe: $ROOT"
ROOT="$(cd "$ROOT" && pwd)"
case "$MODO" in run|avulso) ;; *) die2 "modo: run | avulso" ;; esac
shift 2
SLUG=""; CASA=""; DOCS="docs"; TEL=""; MAX=60; BRIEF=""; CP=""
while [ $# -gt 0 ]; do
  case "$1" in
    --slug) shift; SLUG="${1:-}" ;;
    --casa) shift; CASA="${1:-}" ;;
    --docs-root) shift; DOCS="${1:-}" ;;
    --telemetria) shift; TEL="${1:-}" ;;
    --max) shift; MAX="${1:-}" ;;
    --brief) shift; BRIEF="${1:-}" ;;
    --commit-pendente) shift; CP="${1:-}" ;;
    *) die2 "opção desconhecida: $1" ;;
  esac
  [ $# -gt 0 ] || die2 "falta o valor da última opção."
  shift
done
[ -n "$SLUG" ] || die2 "--slug é obrigatório."
case "$SLUG" in */*|*" "*|*"	"*) die2 "slug inválido: $SLUG" ;; esac
case "$MAX" in ''|*[!0-9]*) die2 "--max inválido: $MAX" ;; esac
[ "$MAX" -ge 1 ] && [ "$MAX" -le 500 ] || die2 "--max fora de 1..500: $MAX"
case "$DOCS" in /*) DOCS_ABS="$DOCS" ;; *) DOCS_ABS="$ROOT/$DOCS" ;; esac
if [ "$MODO" = "run" ]; then
  [ -n "$CASA" ] || die2 "modo run exige --casa."
  case "$CASA" in /*) ;; *) CASA="$ROOT/$CASA" ;; esac
  CASA="${CASA%/}"
else
  [ -n "$BRIEF" ] && [ -f "$BRIEF" ] || die2 "modo avulso exige --brief <arquivo existente>."
  case "$CP" in 0|1) ;; *) die2 "modo avulso exige --commit-pendente 0|1." ;; esac
fi

TMP="$(mktemp -d "${TMPDIR:-/tmp}/keelson-feed.XXXXXX")" || die2 "não consegui criar pasta temporária."
trap 'rm -rf "$TMP"' EXIT
SESS="$ROOT/thoughts/local/sessions"
LEG="$ROOT/thoughts/local/session-ledger"

# redação de credencial: a função do ledger.sh (dono único). Sem ela, texto nenhum sai.
REDIGE="$(sed -n "/^AWK_REDIGE='\$/,/^      }'\$/p" "$HERE/ledger.sh" 2>/dev/null | sed '1d; $s/.$//')"
case "$REDIGE" in *"function redige("*"function campo("*) ;; *) REDIGE='function redige(t) { return "" } function campo(h, k,   p, r, q) { p = index(h, k ": "); if (p == 0) return ""; r = substr(h, p + length(k) + 2); q = index(r, SEP); if (q > 0) r = substr(r, 1, q - 1); return r }' ;; esac

# ---- eventos do ledger (vivos e arquivados, todas as casas) -> $TMP/led
# colunas internas: ts fonte tipo origem task gate veredito tentativa marco objetivo commit texto casa
: > "$TMP/led"
{
  for dir in "$SESS"/*/ledger "$LEG"; do
    [ -d "$dir" ] || continue
    for f in "$dir"/*.md "$dir"/reported-*/*.md; do [ -f "$f" ] && printf '%s\n' "$f"; done
  done
} > "$TMP/arqs"
if [ -s "$TMP/arqs" ]; then
  tr '\n' '\0' < "$TMP/arqs" | xargs -0 grep -lF -- "slug: $SLUG" 2>/dev/null > "$TMP/arqs2" || true
  if [ -s "$TMP/arqs2" ]; then
    tr '\n' '\0' < "$TMP/arqs2" | xargs -0 awk -v want="$SLUG" "$REDIGE"'
      function corta(t) { return length(t) > 200 ? substr(t, 1, 200) : t }
      function solta(   c) {
        if (ts != "" && tipo != "" && slug == want) {
          if (tipo != "gate" && tipo != "marco" && tipo != "tracker") txt = ""
          c = arq; sub(/\/ledger\/.*$/, "", c); sub(/.*\//, "", c)
          printf "%s\tledger\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t\t\t%s\t%s\n", ts, tipo, origem, task, gate, ver, tent, marco, corta(redige(txt)), c
        }
        ts = tipo = origem = slug = gate = ver = tent = task = marco = txt = ""
      }
      BEGIN { SEP = " \302\267 " }
      { sub(/\r$/, "") }
      FNR == 1 { solta(); arq = FILENAME; ts = campo($0, "ts"); tipo = campo($0, "tipo"); origem = campo($0, "origem"); slug = campo($0, "slug"); next }
      /^(ref|diff_id|diff_id_nota|aguarda|natureza): / { next }
      /^gate: /      { gate = substr($0, 7); next }
      /^veredito: /  { ver = substr($0, 11); next }
      /^tentativa: / { tent = substr($0, 12); next }
      /^task: /      { task = substr($0, 7); next }
      /^marco: /     { marco = substr($0, 8); next }
      { gsub(/\t/, " "); sub(/^[ ]+/, ""); sub(/[ ]+$/, ""); if ($0 != "") txt = txt (txt == "" ? "" : " ") $0 }
      END { solta() }' >> "$TMP/led" 2>/dev/null || true
  fi
fi

# ---- eventos da telemetria materializada -> $TMP/tel
: > "$TMP/tel"
if [ -n "$TEL" ] && [ -d "$TEL" ]; then
  for f in "$TEL"/*.tsv; do
    [ -f "$f" ] || continue
    case "$f" in *.custo.tsv|*.contato.tsv|*.chave.tsv|*.passagem.tsv) continue ;; esac
    awk -F'\t' -v want="$SLUG" '
      NR == 1 { if ($1 != "# keelson-telemetry" || $2 != "1") exit; next }
      NR == 2 { next }
      NF < 10 || $4 != want || $1 == "" || $2 == "" { next }
      { t = ($2 == "gate" || $2 == "marco" || $2 == "tracker") ? $10 : ""; if (length(t) > 200) t = substr(t, 1, 200)
        printf "%s\ttelemetria\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t\t\t%s\t\n", $1, $2, $3, $8, $5, $6, $7, $9, t }' "$f" >> "$TMP/tel" 2>/dev/null
  done
fi

# ---- passagens de todas as casas -> $TMP/pas: casa inicio fim agente objetivo slug task brief
: > "$TMP/pas"
if [ -f "$HERE/passagem.sh" ]; then
  for c in "$SESS"/*/; do
    c="${c%/}"; [ -f "$c/passagens.log" ] || continue
    bash "$HERE/passagem.sh" "$c" 2>/dev/null | awk -F'\t' -v OFS='\t' -v want="$SLUG" -v casa="$(basename "$c")" \
      'NF >= 9 && $6 == want { print casa, $1, $2, $4, $5, $6, $7, $8 }' >> "$TMP/pas"
  done
fi

if [ "$MODO" = "run" ]; then
  bcasa="$(basename "$CASA")"
  # janela: último marco largada do slug; senão o primeiro fato do slug na casa do run
  T0="$(cat "$TMP/led" "$TMP/tel" | awk -F'\t' '$3 == "marco" && $9 == "largada" && $1 > m { m = $1 } END { print m }')"
  if [ -z "$T0" ]; then
    T0="$( { awk -F'\t' -v c="$bcasa" '$13 == c { print $1 }' "$TMP/led"; awk -F'\t' -v c="$bcasa" '$1 == c { print $2 }' "$TMP/pas"; } | sort | sed -n 1p)"
  fi

  # commits da branch dentro da janela
  : > "$TMP/git"
  if [ -n "$T0" ] && command -v git >/dev/null 2>&1 && git -C "$ROOT" rev-parse --git-dir >/dev/null 2>&1; then
    # shellcheck disable=SC2012
    ls "$DOCS_ABS" 2>/dev/null > "$TMP/slugs" || : > "$TMP/slugs"
    # shellcheck disable=SC2012  # nomes de TASK e de slug não têm espaço nem quebra
    ls "$DOCS_ABS/$SLUG/tasks" 2>/dev/null | sed -n 's/^\(TASK-[0-9][0-9]*-[0-9][0-9]*\).*\.md$/\1/p' | sort -u > "$TMP/tids"
    TZ=America/Sao_Paulo git -C "$ROOT" log -n 400 --since="${T0%T*} 00:00" --date=format-local:%Y-%m-%dT%H:%M:%S%z --format='%h%x09%ad%x09%s' 2>/dev/null \
      | awk -F'\t' -v t0="$T0" -v want="$SLUG" -v fs="$TMP/slugs" -v ft="$TMP/tids" '
        BEGIN { while ((getline l < fs) > 0) S[l] = 1; while ((getline l < ft) > 0) T[l] = 1 }
        $2 < t0 { next }
        {
          s = $3; esc = ""
          if (match(s, /^[a-z]+\([^)]+\)!?:/)) { esc = substr(s, 1, RLENGTH); sub(/^[a-z]+\(/, "", esc); sub(/\)!?:$/, "", esc) }
          if (esc != "" && esc != want && (esc in S)) next
          tk = ""; tipo = ""
          if (match(s, /close TASK-[0-9][0-9][0-9]-[0-9][0-9][0-9]/)) { tk = substr(s, RSTART + 6, 12); tipo = "commit_fecho" }
          else if (match(s, /TASK-[0-9][0-9][0-9]-[0-9][0-9][0-9]/)) { tk = substr(s, RSTART, 12); tipo = "commit_task" }
          if (tk != "" && !(tk in T) && esc != want) next
          if (tk == "") { if (esc != want) next; tipo = "commit" }
          gsub(/\t/, " ", s); if (length(s) > 200) s = substr(s, 1, 200)
          printf "%s\tcommit\t%s\tcommit\t%s\t\t\t\t\t\t%s\t%s\t\n", $2, tipo, tk, $1, s
        }' >> "$TMP/git"
  fi

  # une, tira a repetição entre fontes e aplica a janela
  {
    cat "$TMP/led" "$TMP/tel" "$TMP/git"
    awk -F'\t' '{
      printf "%s\tpassagem\tpassagem\t%s\t%s\t\t\t\t\t%s\t\t\t\n", $2, $4, ($7 != "" ? $7 : $8), $5
      if ($3 != "") printf "%s\tpassagem\tretorno\t%s\t%s\t\t\t\t\t%s\t\t\t\n", $3, $4, ($7 != "" ? $7 : $8), $5
    }' "$TMP/pas"
  } | awk -F'\t' -v OFS='\t' -v t0="$T0" '
      t0 != "" && $1 < t0 { next }
      { o = ($2 == "ledger") ? 0 : (($2 == "telemetria") ? 1 : 2); print $1, o, $0 }' \
    | sort -t "$(printf '\t')" -k1,1 -k2,2n -s \
    | awk -F'\t' -v OFS='\t' '
      {
        k = $3 SUBSEP $5 SUBSEP $6 SUBSEP $7
        # a repetição que se tira é a ENTRE fontes: dois eventos do ledger no mesmo
        # segundo são dois eventos; na telemetria, o mesmo evento pode estar em dois
        # arquivos (provisório e lote) — aí a identidade leva também o texto
        if ($4 == "ledger") L[k] = 1
        else if ($4 == "telemetria") { if (k in L) next; kt = k SUBSEP $14; if (kt in T) next; T[kt] = 1 }
        print $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14
      }' > "$TMP/todos"
  tot="$(wc -l < "$TMP/todos" | tr -d ' ')"
  printf 'janela\t%s\t%d\n' "${T0:--}" "$tot"
  tail -n "$MAX" "$TMP/todos" | sed 's/^/evento	/'

  # em voo: passagens abertas da casa do run, menos a que uma passagem posterior do mesmo
  # agente e alvo substituiu e a que só cobre TASK já Done
  if [ -f "$CASA/passagens.log" ]; then printf 'medida\t1\n'; else printf 'medida\t0\n'; fi
  awk -F'\t' -v c="$bcasa" '$1 == c' "$TMP/pas" | awk -F'\t' -v OFS='\t' -v td="$DOCS_ABS/$SLUG/tasks" '
    function done_(id,   cmd, f, l, r) {
      r = 0; cmd = "ls \"" td "\"/" id "*.md 2>/dev/null"
      while ((cmd | getline f) > 0) { while ((getline l < f) > 0) if (l ~ /^\*\*Status\*\*[ ]*:[ ]*Done[ \r]*$/) { r = 1; break } close(f) }
      close(cmd); return r
    }
    { n++; ini[n] = $2; fim[n] = $3; ag[n] = $4; ob[n] = $5; tk[n] = $7; br[n] = $8; ult[$4 SUBSEP $7 SUBSEP $8] = n }
    END {
      for (i = 1; i <= n; i++) {
        if (fim[i] != "") continue
        if (ult[ag[i] SUBSEP tk[i] SUBSEP br[i]] != i) continue
        if (tk[i] != "") { m = split(tk[i], a, ","); todas = 1; for (j = 1; j <= m; j++) if (!done_(a[j])) { todas = 0; break } if (todas) continue }
        print "voo", ini[i], ag[i], ob[i], tk[i], br[i]
      }
    }'
  # ritmo: uma linha por TASK — do primeiro ao último commit que a cita, e o fecho
  awk -F'\t' -v OFS='\t' '
    $3 == "commit_task"  { t = $5; if (!(t in p)) { n++; o[n] = t; p[t] = $1 } u[t] = $1; c[t]++; h[t] = $11 }
    $3 == "commit_fecho" { t = $5; if (!(t in fu)) { m++; fo[m] = t } fu[t] = $1; fh[t] = $11 }
    END {
      for (i = 1; i <= n; i++) print "impl", p[o[i]], o[i], u[o[i]], c[o[i]], h[o[i]]
      for (i = 1; i <= m; i++) print "fecho", fu[fo[i]], fo[i], fh[fo[i]]
    }' "$TMP/todos"
  exit 0
fi

# ---- modo avulso: as cinco etapas, do que o disco prova
bid="$(basename "$BRIEF" .md | sed -n 's/^\(BRIEF-[0-9][0-9]*\).*/\1/p')"
st="$(sed -n 's/^\*\*Status\*\*:[[:space:]]*//p' "$BRIEF" 2>/dev/null | sed -n 1p | sed 's/[[:space:]]*$//')"
larg="$(sed -n 's/^[-* ]*\*\*Largada\*\*:[[:space:]]*//p' "$BRIEF" 2>/dev/null | sed -n 1p | sed -n 's/.*\([0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9][+-][0-9][0-9]:\{0,1\}[0-9][0-9]\).*/\1/p' | sed 's/\([+-][0-9][0-9]\):\([0-9][0-9]\)$/\1\2/')"
conc=0; case "$st" in Conclu*) conc=1 ;; esac
emex=0
for rf in "$SESS"/*/run-state-"$SLUG".md "$ROOT/thoughts/local/run-state-$SLUG.md"; do
  [ -f "$rf" ] && grep -q '^status:[[:space:]]*em_andamento' "$rf" 2>/dev/null && { emex=1; break; }
done
{
  cat "$TMP/led" "$TMP/tel" | awk -F'\t' -v OFS='\t' '$3 == "gate" { print "G", $1, $7, $6 }'
  awk -F'\t' -v OFS='\t' -v b="$bid" '$8 == b || ($8 == "" && $7 == "") { print "P", $2, $3, $4 }' "$TMP/pas"
} | sort -t "$(printf '\t')" -k2,2 -s | awk -F'\t' -v OFS='\t' -v t0="$larg" -v conc="$conc" -v cp="$CP" -v emex="$emex" '
  t0 == "" || $2 < t0 { next }
  $1 == "G" { ng++; gts = $2; if (!($4 in gv)) { ngid++; gid[ngid] = $4 } gv[$4] = $3; next }
  $1 == "P" && $4 == "developer" { if ($3 == "") dab = 1; else { dfe = 1; if ($3 > dts) dts = $3 } next }
  $1 == "P" && $4 == "po" { pv = 1; if ($3 != "" && $3 > pts) pts = $3; next }
  $1 == "P" && $4 ~ /^(code-reviewer|qa|security-engineer|performance-engineer|product-designer)$/ { rv = 1; if ($3 == "") rab = 1; next }
  END {
    # revisão: vale o veredito mais recente de CADA gate — um reprovado não some porque
    # outro gate aprovou depois
    gpend = 0; for (i = 1; i <= ngid; i++) if (gv[gid[i]] != "aprovado") gpend = 1
    e["largada"] = (t0 != "" || conc) ? "concluida" : "pendente"; ts["largada"] = t0
    if (conc || dfe || ng || rv || pv) { e["implementacao"] = (dab && !conc) ? "em_andamento" : "concluida"; ts["implementacao"] = dts }
    else e["implementacao"] = dab ? "em_andamento" : "pendente"
    if (conc || (ng && !gpend && !rab)) { e["revisao"] = "concluida"; ts["revisao"] = gts }
    else e["revisao"] = (ng || rv) ? "em_andamento" : "pendente"
    if (conc) { e["aceitacao"] = "concluida"; ts["aceitacao"] = pts } else e["aceitacao"] = pv ? "em_andamento" : "pendente"
    e["commit"] = (conc && cp == 0) ? "concluida" : "pendente"
    n = split("largada implementacao revisao aceitacao commit", ord, " "); atual = "-"
    for (i = 1; i <= n; i++) if (e[ord[i]] != "concluida") { atual = ord[i]; break }
    parado = (!conc && !emex) ? 1 : 0
    semseq = (parado && e["implementacao"] == "pendente" && e["revisao"] == "pendente" && e["aceitacao"] == "pendente") ? 1 : 0
    print "exec", atual, emex, parado, semseq
    for (i = 1; i <= n; i++) print "etapa", ord[i], e[ord[i]], (ts[ord[i]] == "" ? "-" : ts[ord[i]])
  }'
exit 0
