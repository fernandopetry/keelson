#!/usr/bin/env bash
# state.sh — ponto único de leitura do estado de um projeto keelson para MÁQUINA
# (decisão 4.517). Contrato do JSON (campos, enums, versão do schema, degradação):
# docs/_meta/conventions/state-contract.md — dono único; este cabeçalho só diz o uso.
#
# Uso: state.sh <raiz-do-projeto> --json [--slug <slug>] [--docs-root <dir>]
#                                        [--stale-min N] [--now <epoch>]
#
#   <raiz-do-projeto>  diretório do projeto consumidor (onde vive a ficha)
#   --json             formato de saída (único hoje; obrigatório — a flag nomeia o contrato)
#   --slug             restringe `slugs` e `runs` a um slug
#   --docs-root        raiz dos slugs (default: `docsRoot` da ficha via ficha.sh; sem
#                      ficha legível: `docs`, com a degradação declarada no JSON)
#   --stale-min        limiar de inatividade da régua de dona (default 20 — o do claim)
#   --now              fixa o "agora" da inatividade (teste)
#
# COMPÕE, nunca re-deriva: nós e arestas vêm do graph.sh (--format=tsv), achados do
# graph.sh --check e do index-check.sh, pausas do pause.sh, fila de épico do
# epic-state.sh, runs em andamento do run-state.sh list. Fonte que falha vira item de
# `degradacoes` — o JSON sai mesmo assim; campo que não se mediu não se inventa.
#
# Exit: 0 JSON emitido (inclusive degradado) · 2 uso incorreto ou raiz inexistente.
# Read-only. Bash 3.2+ e awk POSIX, sem dependências novas; determinístico byte a byte
# para o mesmo disco e o mesmo --now.

set -u
LC_ALL=C
export LC_ALL

die2() { echo "ERRO: $*" >&2; exit 2; }
usage() { sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//'; }

HERE="$(cd "$(dirname "$0")" && pwd)"
SCHEMA=1

ROOT="${1:-}"
[ -n "$ROOT" ] || { usage >&2; exit 2; }
case "$ROOT" in -h|--help) usage; exit 0 ;; esac
[ -d "$ROOT" ] || die2 "raiz não existe: $ROOT"
ROOT="$(cd "$ROOT" && pwd)"
shift

JSON=0; ONLY=""; DOCS=""; STALE=20; NOW=""
while [ $# -gt 0 ]; do
  case "$1" in
    --json) JSON=1 ;;
    --slug) shift; [ $# -gt 0 ] || die2 "--slug exige um valor"; ONLY="$1" ;;
    --docs-root) shift; [ $# -gt 0 ] || die2 "--docs-root exige um valor"; DOCS="$1" ;;
    --stale-min) shift; [ $# -gt 0 ] || die2 "--stale-min exige N"; STALE="$1" ;;
    --now) shift; [ $# -gt 0 ] || die2 "--now exige <epoch>"; NOW="$1" ;;
    -h|--help) usage; exit 0 ;;
    *) die2 "opção desconhecida: $1" ;;
  esac
  shift
done
[ "$JSON" -eq 1 ] || die2 "informe o formato: --json (único disponível)."
case "$ONLY" in */*|*" "*) die2 "slug inválido: $ONLY" ;; esac
case "$STALE" in ''|*[!0-9]*) die2 "--stale-min inválido: $STALE" ;; esac
case "$NOW" in *[!0-9]*) die2 "--now inválido: $NOW" ;; esac

# primeira linha de um texto, sem TAB (vira campo de registro)
linha1() { sed -n 1p | tr '\t' ' '; }

emit_meta() {
  ver="$(sed -n 's/^[[:space:]]*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$HERE/../.claude-plugin/plugin.json" 2>/dev/null | sed -n 1p)"
  printf 'meta\t%s\t%s\t%s\n' "$SCHEMA" "$ver" "$DOCS"
}

# emit_slug <slug> — registros de um slug, em ordem fixa
emit_slug() {
  s="$1"; d="$DOCS_ABS/$s"
  printf 'slug\t%s\n' "$s"

  # grafo: só quando há fonte que o graph.sh aceita (o próprio script recusa slug sem elas)
  tem=0
  for f in "$d"/specs/SPEC-*.md "$d"/plans/PLAN-*.md "$d"/tasks/TASK-*.md "$d"/briefs/BRIEF-*-avulso.md; do
    [ -f "$f" ] && { tem=1; break; }
  done
  if [ "$tem" -eq 1 ]; then
    tsv="$(bash "$HERE/graph.sh" "$d" --format=tsv 2>/dev/null)"; rc=$?
    if [ "$rc" -ge 2 ]; then
      printf 'degr\tgrafo\t%s\n' "$(bash "$HERE/graph.sh" "$d" --format=tsv 2>&1 >/dev/null | linha1)"
    else
      printf '%s\n' "$tsv" | awk -F'\t' '
        # valor do atributo k na coluna attrs: vai até o próximo " chave=" (graph-contract §4)
        function attr(a, k,   p, r) {
          p = index(" " a, " " k "="); if (p == 0) return ""
          r = substr(" " a, p + length(k) + 2)
          if (match(r, / [a-z_]+=/)) r = substr(r, 1, RSTART - 1)
          return r
        }
        function cls(st) {
          if (st == "Todo") return "todo"; if (st == "In Progress") return "in_progress"
          if (st == "Done") return "done"; if (st == "Blocked") return "blocked"; return "outro"
        }
        $1 == "node" && $2 == "SPEC" { ns++; SID[ns] = $3; SST[ns] = attr($5, "status"); SAR[ns] = $4 }
        $1 == "node" && $2 == "PLAN" { np++; PID[np] = $3; PST[np] = attr($5, "status"); PAR[np] = $4 }
        $1 == "node" && $2 == "TASK" { nt++; TID[nt] = $3; TST[$3] = cls(attr($5, "status")); TWV[$3] = attr($5, "wave") }
        $1 == "edge" && $2 == "belongs-to" { TPL[$3] = $4 }
        END {
          for (i = 1; i <= ns; i++) printf "spec\t%s\t%s\t%s\n", SID[i], SST[i], SAR[i]
          for (i = 1; i <= nt; i++) {
            t = TID[i]; p = (t in TPL) ? TPL[t] : "-"
            C[p, "total"]++; C[p, TST[t]]++
            if (p != "-" && TWV[t] != "") {
              if (!((p, TWV[t]) in WSEEN)) { WSEEN[p, TWV[t]] = 1; WT[p]++; WOPEN[p, TWV[t]] = 0 }
              if (TST[t] != "done") WOPEN[p, TWV[t]]++
            }
          }
          for (k in WSEEN) { split(k, kk, SUBSEP); if (WOPEN[k] == 0) WD[kk[1]]++ }
          for (i = 1; i <= np; i++) { p = PID[i]
            printf "plan\t%s\t%s\t%s\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%d\n", p, PST[i], PAR[i], C[p, "total"], C[p, "todo"], C[p, "in_progress"], C[p, "done"], C[p, "blocked"], C[p, "outro"], WT[p], WD[p] }
          printf "soltas\t%d\t%d\t%d\t%d\t%d\t%d\n", C["-", "total"], C["-", "todo"], C["-", "in_progress"], C["-", "done"], C["-", "blocked"], C["-", "outro"]
        }'
      chk="$(bash "$HERE/graph.sh" "$d" --check 2>/dev/null)"; rc=$?
      if [ "$rc" -ge 2 ]; then
        printf 'degr\tgrafo-check\t%s\n' "graph.sh --check saiu $rc"
      else
        printf '%s\n' "$chk" | awk -F'\t' '$1=="ERROR"{e++} $1=="WARNING"{w++} $1=="INFO"{i++} END{printf "aviso\tgrafo\t%d\t%d\t%d\n", e, w, i}'
      fi
    fi
  fi

  idx="$(bash "$HERE/index-check.sh" "$d" 2>/dev/null)"; rc=$?
  if [ "$rc" -ne 0 ]; then
    printf 'degr\tindex\t%s\n' "index-check.sh saiu $rc"
  else
    printf '%s\n' "$idx" | awk -F'\t' '$1=="ERROR"{e++} $1=="WARNING"{w++} $1=="INFO"{i++} END{printf "aviso\tindex\t%d\t%d\t%d\n", e, w, i}'
  fi

  for f in "$d"/briefs/BRIEF-*.md; do
    [ -f "$f" ] || continue
    case "$f" in *-avulso.md) sabor="avulso" ;; *-epic.md) sabor="epico" ;; *) sabor="formal" ;; esac
    st="$(sed -n 's/^\*\*Status\*\*:[[:space:]]*//p' "$f" 2>/dev/null | sed -n 1p | tr '\t' ' ' | sed 's/[[:space:]]*$//')"
    pr="$(bash "$HERE/pause.sh" "$ROOT" report "$f" 2>/dev/null)"; rc=$?
    if [ "$rc" -ne 0 ]; then
      ab="-"; printf 'degr\tpausa\t%s\n' "pause.sh report saiu $rc em briefs/$(basename "$f")"
    else
      ab="$(printf '%s\n' "$pr" | awk -F'\t' '$1=="pausa" && $5=="aberta"{n++} END{print n+0}')"
    fi
    printf 'brief\t%s\t%s\t%s\t%s\n' "briefs/$(basename "$f")" "$sabor" "$st" "$ab"
    if [ "$sabor" = "epico" ]; then
      ep="$(bash "$HERE/epic-state.sh" "$f" --docs-root "$DOCS_ABS" 2>/dev/null)"; rc=$?
      if [ "$rc" -ne 0 ]; then
        printf 'degr\tepico\t%s\n' "epic-state.sh saiu $rc em briefs/$(basename "$f")"
      else
        printf '%s\n' "$ep" | awk -F'\t' '$1=="fatia"{printf "fatia\t%s\t%s\t%s\t%s\n", $2, $3, $4, $5}'
      fi
    fi
  done
}

emit_all() {
  # docsRoot: flag > ficha > `docs` (degradação declarada)
  if [ -z "$DOCS" ]; then
    DOCS="$(bash "$HERE/ficha.sh" "$ROOT" --get docsRoot --default docs 2>/dev/null)"; rc=$?
    if [ "$rc" -ne 0 ] || [ -z "$DOCS" ]; then
      DOCS="docs"; emit_meta
      printf 'gdegr\tficha\t%s\n' "ficha ausente ou ilegível — docsRoot assumido: docs"
    else
      emit_meta
    fi
  else
    emit_meta
  fi
  case "$DOCS" in /*) DOCS_ABS="$DOCS" ;; *) DOCS_ABS="$ROOT/$DOCS" ;; esac

  if [ ! -d "$DOCS_ABS" ]; then
    printf 'gdegr\tdocs-root\t%s\n' "diretório não existe: $DOCS"
  else
    for d in "$DOCS_ABS"/*/; do
      [ -d "$d" ] || continue
      s="$(basename "$d")"
      [ -z "$ONLY" ] || [ "$s" = "$ONLY" ] || continue
      # slug = diretório com casa de artefato SDD ou INDEX
      [ -d "$d/specs" ] || [ -d "$d/plans" ] || [ -d "$d/tasks" ] || [ -d "$d/briefs" ] || [ -f "$d/INDEX.md" ] || continue
      emit_slug "$s"; achou=1
    done
    [ -z "$ONLY" ] || [ "${achou:-0}" -eq 1 ] || printf 'gdegr\tslug\t%s\n' "slug não encontrado em $DOCS: $ONLY"
  fi

  runs="$(bash "$HERE/run-state.sh" "$ROOT" list --stale-min "$STALE" ${NOW:+--now "$NOW"} 2>/dev/null)"; rc=$?
  if [ "$rc" -ne 0 ]; then
    printf 'gdegr\truns\t%s\n' "run-state.sh list saiu $rc"
  elif [ -n "$runs" ]; then
    printf '%s\n' "$runs" | awk -F'\t' -v only="$ONLY" '$1=="run" && (only=="" || $2==only)'
  fi
}

emit_all | awk -F'\t' '
  BEGIN { BS = sprintf("%c", 92) }
  # escape por caractere: a string de substituição do gsub com barra invertida diverge entre awks
  function esc(s,   i, c, r) {
    r = ""
    for (i = 1; i <= length(s); i++) {
      c = substr(s, i, 1)
      if (c == BS || c == "\"") r = r BS c
      else if (c < " ") r = r " "
      else r = r c
    }
    return r
  }
  function q(s) { return "\"" esc(s) "\"" }
  function add(list, item) { return list == "" ? item : list ",\n" item }
  function contagem(a, b, c, d, e, f) {
    return "{\"total\":" (a+0) ",\"todo\":" (b+0) ",\"in_progress\":" (c+0) ",\"done\":" (d+0) ",\"blocked\":" (e+0) ",\"outro\":" (f+0) "}"
  }
  function fecha_brief() {
    if (!tem_brief) return
    item = "        {\"arquivo\":" q(b_arq) ",\"sabor\":" q(b_sab) ",\"status\":" q(b_st) ",\"pausas_abertas\":" (b_ab == "-" ? "null" : b_ab+0)
    if (b_sab == "epico") item = item ",\"fila\":[" b_fila "]"
    briefs = add(briefs, item "}"); tem_brief = 0; b_fila = ""
  }
  function fecha_slug() {
    if (!tem_slug) return
    fecha_brief()
    item = "    {\"slug\":" q(slug) ",\n"
    item = item "      \"specs\":[" (specs == "" ? "" : "\n" specs "\n      ") "],\n"
    item = item "      \"plans\":[" (plans == "" ? "" : "\n" plans "\n      ") "],\n"
    item = item "      \"tasks_sem_plan\":" (soltas == "" ? contagem(0,0,0,0,0,0) : soltas) ",\n"
    item = item "      \"briefs\":[" (briefs == "" ? "" : "\n" briefs "\n      ") "],\n"
    item = item "      \"avisos\":{\"grafo\":" (av_g == "" ? "null" : av_g) ",\"index\":" (av_i == "" ? "null" : av_i) "},\n"
    item = item "      \"degradacoes\":[" sdegr "]}"
    slugs = add(slugs, item)
    tem_slug = 0; specs = plans = briefs = soltas = av_g = av_i = sdegr = ""
  }
  $1 == "meta"  { schema = $2; ver = $3; docs = $4; next }
  $1 == "gdegr" { gdegr = gdegr (gdegr == "" ? "" : ",") "{\"fonte\":" q($2) ",\"motivo\":" q($3) "}"; next }
  $1 == "slug"  { fecha_slug(); tem_slug = 1; slug = $2; next }
  $1 == "spec"  { specs = add(specs, "        {\"id\":" q($2) ",\"status\":" q($3) ",\"arquivo\":" q($4) "}"); next }
  $1 == "plan"  {
    plans = add(plans, "        {\"id\":" q($2) ",\"status\":" q($3) ",\"arquivo\":" q($4) ",\"tasks\":" contagem($5,$6,$7,$8,$9,$10) ",\"waves_total\":" ($11+0) ",\"waves_concluidas\":" ($12+0) "}"); next }
  $1 == "soltas" { soltas = contagem($2,$3,$4,$5,$6,$7); next }
  $1 == "aviso" { v = "{\"error\":" ($3+0) ",\"warning\":" ($4+0) ",\"info\":" ($5+0) "}"; if ($2 == "grafo") av_g = v; else av_i = v; next }
  $1 == "degr"  { sdegr = sdegr (sdegr == "" ? "" : ",") "{\"fonte\":" q($2) ",\"motivo\":" q($3) "}"; next }
  $1 == "brief" { fecha_brief(); tem_brief = 1; b_arq = $2; b_sab = $3; b_st = $4; b_ab = $5; next }
  $1 == "fatia" { b_fila = b_fila (b_fila == "" ? "" : ",") "{\"n\":" q($2) ",\"slug\":" q($3) ",\"declarado\":" q($4) ",\"verificado\":" q($5) "}"; next }
  $1 == "run"   {
    ev = $8; dona = (ev == "processo-vivo" || ev == "ativa") ? "viva" : ((ev == "reportada" || ev == "inativa") ? "morta" : "incerta")
    runs = add(runs, "    {\"slug\":" q($2) ",\"plan\":" q($3) ",\"waves_concluidas\":" ($4+0) ",\"waves_total\":" ($5+0) ",\"sessao\":" q($6) ",\"casa\":" q($7) ",\"dona\":" q(dona) ",\"evidencia\":" q(ev) ",\"inatividade_min\":" ($9 == "-" || $9 == "" ? "null" : $9+0) "}"); next }
  END {
    fecha_slug()
    print "{"
    print "  \"schema\":" (schema+0) ","
    print "  \"keelson\":" q(ver) ","
    print "  \"docs_root\":" q(docs) ","
    print "  \"ref\":\"working-tree\","
    print "  \"slugs\":[" (slugs == "" ? "" : "\n" slugs "\n  ") "],"
    print "  \"runs\":[" (runs == "" ? "" : "\n" runs "\n  ") "],"
    print "  \"degradacoes\":[" gdegr "]"
    print "}"
  }'
