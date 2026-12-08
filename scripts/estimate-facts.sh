#!/usr/bin/env bash
# estimate-facts.sh — fatos da estimativa e da calibração (decisão 4.520): lê o bloco
# `## Estimativa` dos BRIEFs e as linhas de `guidelines/project/estimates.md` e devolve
# o que está escrito como TSV. Dono da régua: docs/_meta/conventions/estimate-contract.md
# (§3 bloco, §4 linha de calibração). Read-only; na dúvida degrada — nunca inventa número.
#
# Uso: estimate-facts.sh <raiz-do-projeto> [--docs-root <dir>] [--slug <slug>]
#   <raiz-do-projeto>  diretório do projeto consumidor (onde vive a ficha)
#   --docs-root        raiz dos slugs (default: `docsRoot` da ficha via ficha.sh; sem
#                      ficha legível: `docs`, com aviso em stderr)
#   --slug             só os BRIEFs daquele slug e as linhas de calibração dele
#
# Saída (colunas por TAB, uma linha por registro, ordenadas com LC_ALL=C):
#   estimativa     <slug> <arquivo> <waves_min> <waves_max> <tasks_min> <tasks_max>
#                  <total_min_h> <total_max_h> <confianca>
#                  # um por <docsRoot>/<slug>/briefs/BRIEF-*.md com o bloco; <arquivo> é
#                  # relativo ao slug; números das linhas **Dimensão**, **Total** e
#                  # **Confiança** (alta|media|baixa); contagem de valor único sai
#                  # min = max; decimal sai com ponto
#   nao-estimavel  <slug> <arquivo>
#                  # o bloco traz o veredito "não estimável" e nenhum número legível
#   calibracao     <data> <slug> <prev_waves_min> <prev_waves_max> <prev_tasks_min>
#                  <prev_tasks_max> <prev_min_h> <prev_max_h> <real_waves> <real_tasks>
#                  <intervencoes> <desvio> <real_parede_min> <real_trabalho_min>
#                  # o previsto aceita faixa nas contagens; o realizado é valor único
#                  # um por item de lista de estimates.md, lido PELOS RÓTULOS
#                  # (`previsto:`, `realizado:`, `desvio:`, `intervenções:`); <slug> é o
#                  # primeiro token do campo "slug — demanda"; a era da linha é da
#                  # <data> — o leitor separa as eras (estimate-contract.md §2);
#                  # <real_parede_min>/<real_trabalho_min> são a duração medida em
#                  # minutos inteiros, lida só dos rótulos `parede` e `trabalho` do
#                  # trecho entre `realizado:` e o próximo rótulo (`intervenções:`,
#                  # `desvio:`) ou o fim da linha — o rótulo abre um campo separado
#                  # por ponto mediano; valor `4h10min`, `4h`, `50min` ou `0h05min`,
#                  # colado ou não ao rótulo, `~` ou `≈` opcional (`4h10min` → 250);
#                  # vale também a forma legada, com o rótulo depois do valor:
#                  # campo que começa por `<valor> de parede` / `<valor> de trabalho`
#                  # (a prosa depois do rótulo é ignorada); `**` no campo é tolerado
#   parse          <arquivo relativo à raiz> <número da linha>
#                  # (docs-root fora da raiz: o caminho como foi dado)
#                  # parece ser do formato e não casa: heading `## Estimativa` sem
#                  # rótulo nem veredito, 2º bloco no mesmo BRIEF, item de lista de
#                  # estimates.md que começa por data ou traz `previsto:` mas não tem
#                  # data + `previsto:` + `realizado:` nessa ordem
# Campo ausente ou ilegível sai `-`: contagem decimal ou com mínimo maior que o máximo,
# realizado em faixa, total de valor único, em minutos/dias ou com mínimo maior que o
# máximo, confiança com mais de um nível (`média-baixa`), rótulo repetido no bloco;
# duração realizada sem o rótulo (linha de valor único, completude `N de M TASKs com
# marca`), com rótulo repetido ou sem valor, decimal, em faixa, em dias, com minutos de
# 60 para cima ou de um dígito só junto de horas, ou com texto depois do valor (na
# forma `parede <valor>`; na legada o rótulo fecha o valor) — número nenhum é somado,
# estimado ou trazido do previsto.
# Faixa aceita en-dash, travessão e hífen; `~` antes de número, vírgula ou ponto decimal,
# `tasks`/`TASKs` em qualquer caixa, prosa depois do número e `\r` são tolerados. Bloco
# dentro de cerca de código não conta; estimates.md ausente → nenhum `calibracao`.
#
# Exit: 0 = TSV emitido (inclusive vazio) · 2 = uso incorreto ou raiz inexistente.
# Bash 3.2 + awk POSIX, sem dependências novas.

set -u
LC_ALL=C
export LC_ALL

HERE="$(cd "$(dirname "$0")" && pwd)"

die2() { echo "ERRO: $*" >&2; exit 2; }
usage() { sed -n '2,58p' "$0" | sed 's/^# \{0,1\}//'; }

ROOT=""
DOCS=""
SLUG=""
while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    --docs-root)
      shift; [ $# -gt 0 ] || die2 "--docs-root exige um diretório."
      [ -n "$1" ] || die2 "--docs-root exige um diretório."
      DOCS="$1" ;;
    --slug)
      shift; [ $# -gt 0 ] || die2 "--slug exige um slug."
      SLUG="$1"
      case "$SLUG" in ""|.|..|*[!A-Za-z0-9._-]*) die2 "slug inválido: $SLUG" ;; esac ;;
    -*) die2 "opção desconhecida: $1" ;;
    *)
      [ -z "$ROOT" ] || die2 "argumento a mais: $1"
      ROOT="$1" ;;
  esac
  shift
done

[ -n "$ROOT" ] || { usage >&2; exit 2; }
[ -d "$ROOT" ] || die2 "raiz inexistente: $ROOT"
ROOT="${ROOT%/}"
[ -n "$ROOT" ] || ROOT="/"

# docsRoot: flag > ficha > `docs` (degradação declarada em stderr)
if [ -z "$DOCS" ]; then
  DOCS="$(bash "$HERE/ficha.sh" "$ROOT" --get docsRoot --default docs 2>/dev/null)"; rc=$?
  if [ "$rc" -ne 0 ] || [ -z "$DOCS" ]; then
    DOCS="docs"
    echo "estimate-facts: ficha ausente ou ilegível — docsRoot assumido: docs" >&2
  fi
fi
DOCS="${DOCS#./}"
DOCS="${DOCS%/}"
case "$DOCS" in
  /*) DOCSDIR="$DOCS" ;;
  *)  DOCSDIR="$ROOT/$DOCS" ;;
esac
# caminho do registro `parse`: relativo à raiz quando o docs-root mora dentro dela
case "$DOCSDIR" in
  "$ROOT"/*) DOCSREL="${DOCSDIR#"$ROOT"/}" ;;
  *)         DOCSREL="$DOCSDIR" ;;
esac

# --- funções awk comuns: casam BYTES (o script roda em LC_ALL=C) -------------------
# \342\200\223 en-dash · \342\200\224 travessão · \342\210\222 sinal de menos ·
# \302\240 espaço duro · \302\267 ponto mediano · \303\243 ã · \303\241 á · \303\251 é ·
# \303\247 ç · \303\265 õ (e as maiúsculas \303\203 \303\201 \303\211 — tolower não as alcança)
AWK_LIB='
function norm(s) {
  gsub(/\r/, "", s); gsub(/\t/, " ", s)
  gsub(/\342\200\223|\342\200\224|\342\210\222/, "-", s)
  gsub(/\302\240/, " ", s)
  return s
}
function trim(s) { sub(/^ +/, "", s); sub(/ +$/, "", s); return s }
function dot(n) { sub(/,/, ".", n); return n }
# inteiro único imediatamente antes de <word> (o realizado); faixa ou decimal → "-"
# contagem "<min>-<max>" ou valor único (min = max) imediatamente antes de <word> →
# CMIN/CMAX ("-" quando não lê: decimal, três números em cadeia, mínimo > máximo)
function count_range(s, word,   pre, n, a, b) {
  CMIN = "-"; CMAX = "-"
  s = tolower(s)
  if (!match(s, "[0-9]+( *- *~? *[0-9]+)? *" word)) return 0
  pre = substr(s, 1, RSTART - 1)
  n = substr(s, RSTART, RLENGTH); sub(/ *[a-z]+$/, "", n)
  if (pre ~ /[0-9][.,]$/ || pre ~ /[0-9] *- *~? *$/) return 0
  a = n; sub(/ *-.*$/, "", a)
  b = n; sub(/^.*[-~ ]/, "", b)
  if (a + 0 > b + 0) return 0
  CMIN = sprintf("%d", a); CMAX = sprintf("%d", b)
  return 1
}
function count_before(s, word,   pre, n) {
  s = tolower(s)
  if (!match(s, "[0-9]+ *" word)) return "-"
  pre = substr(s, 1, RSTART - 1)
  n = substr(s, RSTART, RLENGTH); sub(/ *[a-z]+$/, "", n)
  if (pre ~ /[0-9][.,]$/ || pre ~ /[0-9] *- *~? *$/) return "-"
  return sprintf("%d", n)
}
# faixa "<min>-<max>" em horas no INÍCIO de s → RMIN/RMAX ("-" quando não lê);
# reqh=1 exige a unidade de hora depois do máximo
function parse_range(s, reqh,   a, b, hadh) {
  RMIN = "-"; RMAX = "-"
  s = trim(s); sub(/^~ */, "", s)
  if (!match(s, /^[0-9]+([.,][0-9]+)?/)) return 0
  a = substr(s, 1, RLENGTH); s = substr(s, RLENGTH + 1)
  sub(/^ *(horas|hrs|hs|h)/, "", s)
  if (!match(s, /^ *- */)) return 0
  s = substr(s, RLENGTH + 1); sub(/^~ */, "", s)
  if (!match(s, /^[0-9]+([.,][0-9]+)?/)) return 0
  b = substr(s, 1, RLENGTH); s = substr(s, RLENGTH + 1)
  hadh = sub(/^ *(horas|hrs|hs|h)/, "", s)
  if (reqh && !hadh) return 0
  if (hadh) { if (!(s == "" || s ~ /^[ (;|)]/ || s ~ /^\302\267/)) return 0 }
  else { s = trim(s); if (!(s == "" || s ~ /^\(/)) return 0 }
  a = dot(a); b = dot(b)
  if (a + 0 > b + 0) return 0
  RMIN = a; RMAX = b
  return 1
}
'

emit_briefs() {
  [ -d "$DOCSDIR" ] || { echo "estimate-facts: docs-root inexistente: $DOCSDIR" >&2; return 0; }
  for f in "$DOCSDIR"/*/briefs/BRIEF-*.md; do
    [ -f "$f" ] || continue
    sdir="${f%/briefs/*}"
    slug="${sdir##*/}"
    if [ -n "$SLUG" ] && [ "$slug" != "$SLUG" ]; then continue; fi
    case "$slug" in *"	"*) continue ;; esac
    awk -v slug="$slug" -v rel="briefs/${f##*/}" -v full="$DOCSREL/$slug/briefs/${f##*/}" "$AWK_LIB"'
function reset() { nD = 0; nT = 0; nC = 0; ne = 0; w = "-"; w2 = "-"; t = "-"; t2 = "-"; mn = "-"; mx = "-"; c = "-" }
function conf(v,   head, p) {
  v = tolower(norm(v)); gsub(/[*`]/, "", v); v = trim(v)
  if (!match(v, /^(alta|baixa|m(\303\251|\303\211|e)dia)/)) return "-"
  head = substr(v, RLENGTH + 1)
  v = substr(v, 1, RLENGTH)
  if (head ~ /^[a-z0-9]/) return "-"
  p = index(head, " - "); if (p) head = substr(head, 1, p - 1)
  if (match(head, /[(,;:.]|\302\267/)) head = substr(head, 1, RSTART - 1)
  if (head ~ /(alta|baixa|m(\303\251|\303\211|e)dia)/) return "-"
  if (v == "alta" || v == "baixa") return v
  return "media"
}
function flush() {
  if (inblk != 1) { inblk = 0; return }
  inblk = 0
  if (nD != 1) { w = "-"; w2 = "-"; t = "-"; t2 = "-" }
  if (nT != 1) { mn = "-"; mx = "-" }
  if (nC != 1) c = "-"
  allnone = (w == "-" && w2 == "-" && t == "-" && t2 == "-" && mn == "-" && mx == "-" && c == "-")
  if (nD + nT + nC > 0 && !(allnone && ne))
    printf "estimativa\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n", slug, rel, w, w2, t, t2, mn, mx, c
  else if (ne)
    printf "nao-estimavel\t%s\t%s\n", slug, rel
  else
    printf "parse\t%s\t%d\n", full, hline
}
{
  l = norm($0)
  if (l ~ /^ *(```|~~~)/) { fence = !fence; next }
  if (!fence && l ~ /^##? /) {
    flush()
    if (l ~ /^## +Estimativa([^A-Za-z0-9_]|$)/) {
      nblk++
      if (nblk > 1) { inblk = 2; printf "parse\t%s\t%d\n", full, NR }
      else { inblk = 1; hline = NR; reset() }
    }
  }
  if (inblk != 1) next
  if (tolower(l) ~ /n(\303\243|\303\203|a)o +estim(\303\241|\303\201|a)ve(l|is)/) ne = 1
  lab = l; sub(/^ *([-*+] +)?/, "", lab)
  if (!match(lab, /^\*\*[^*:]+(:\*\*|\*\* *:)/)) next
  name = substr(lab, 3, RLENGTH - 2); sub(/(:\*\*|\*\* *:)$/, "", name); name = trim(name)
  val = substr(lab, RLENGTH + 1)
  if (name == "Dimens\303\243o" || name == "Dimensao") {
    nD++
    count_range(val, "wave"); w = CMIN; w2 = CMAX
    count_range(val, "task"); t = CMIN; t2 = CMAX
  } else if (name == "Total") {
    nT++; gsub(/[*`]/, "", val); parse_range(val, 0); mn = RMIN; mx = RMAX
  } else if (name == "Confian\303\247a" || name == "Confianca") {
    nC++; c = conf(val)
  }
}
END { flush() }
' "$f"
  done
}

emit_calibracao() {
  CAL="$ROOT/guidelines/project/estimates.md"
  [ -f "$CAL" ] || return 0
  awk -v only="$SLUG" -v full="guidelines/project/estimates.md" "$AWK_LIB"'
function slug_of(s,   k) {
  while (sub(/^([ \t|]|\302\267)+/, "", s)) { }
  k = s; sub(/[ \t].*$/, "", k); gsub(/[*`]/, "", k)
  if (k !~ /^[A-Za-z0-9][A-Za-z0-9._-]*$/) return "-"
  return k
}
# valor de duração → minutos; fora das formas <H>h<MM>min, <H>h e <M>min → "-"
# (\342\211\210 = sinal de aproximadamente)
function dur_val(v,   h, m) {
  v = trim(v); sub(/^(~|\342\211\210) */, "", v)
  if (v ~ /^[0-9]+h$/) {
    sub(/h$/, "", v)
    if (length(v) > 5) return "-"
    return sprintf("%d", v * 60)
  }
  if (v ~ /^[0-9]+h[0-9]+min$/) {
    h = v; sub(/h.*$/, "", h)
    m = v; sub(/^[0-9]+h/, "", m); sub(/min$/, "", m)
    if (length(h) > 5 || length(m) != 2 || m + 0 >= 60) return "-"
    return sprintf("%d", h * 60 + m)
  }
  if (v ~ /^[0-9]+min$/) {
    sub(/min$/, "", v)
    if (length(v) > 6) return "-"
    return sprintf("%d", v)
  }
  return "-"
}
# minutos da grandeza <label> no trecho do realizado, campo a campo (ponto mediano),
# sem o negrito: `<label> <valor>` ou a forma legada `<valor> de <label>` no começo do
# campo; rótulo repetido (em qualquer das formas) → "-"
function dur_min(seg, label,   p, f, g, c, v, n) {
  seg = tolower(seg); n = 0; v = ""
  while (1) {
    p = index(seg, "\302\267")
    f = (p ? substr(seg, 1, p - 1) : seg)
    gsub(/\*/, "", f); f = trim(f)
    if (index(f, label) == 1) {
      c = substr(f, length(label) + 1, 1)
      if (c !~ /[a-z_-]/) { n++; v = substr(f, length(label) + 1) }
    } else {
      g = f; sub(/^(~|\342\211\210) */, "", g)
      if (match(g, "^[^ ]+ +de +" label)) {
        c = substr(g, RLENGTH + 1, 1)
        if (c !~ /[a-z0-9_-]/) { n++; v = g; sub(/ .*$/, "", v) }
      }
    }
    if (!p) break
    seg = substr(seg, p + 2)
  }
  if (n != 1) return "-"
  return dur_val(v)
}
{
  raw = $0; gsub(/\r/, "", raw)
  if (raw ~ /^[ \t]*(```|~~~)/) { fence = !fence; next }
  if (fence) next
  if (raw !~ /^[ \t]*[-*+][ \t]+/) next
  body = raw; sub(/^[ \t]*[-*+][ \t]+/, "", body)
  hasdate = (body ~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]([^0-9]|$)/)
  ip = index(body, "previsto:")
  if (!hasdate && !ip) next

  sl = "-"
  if (hasdate) sl = slug_of(ip ? substr(body, 11, ip - 11) : substr(body, 11))
  if (only != "" && sl != "-" && sl != only) next

  ir = 0
  if (ip) { tail = substr(body, ip + 9); ir = index(tail, "realizado:") }
  if (!hasdate || !ip || !ir) { printf "parse\t%s\t%d\n", full, NR; next }
  if (only != "" && sl != only) next

  prev = norm(substr(tail, 1, ir - 1))
  tail = substr(tail, ir + 10)
  id = index(tail, "desvio:")
  ii = 0; il = 0
  if (match(tail, /[Ii]nterven(\303\247|c)(\303\265|o)es:/)) { ii = RSTART; il = RLENGTH }
  cut = 0
  if (id) cut = id
  if (ii && (!cut || ii < cut)) cut = ii
  real = (cut ? substr(tail, 1, cut - 1) : tail)
  rseg = norm(real)
  p = index(real, "\302\267"); if (p) real = substr(real, 1, p - 1)
  real = norm(real)

  count_range(prev, "wave"); pw = CMIN; pw2 = CMAX
  count_range(prev, "task"); pt = CMIN; pt2 = CMAX
  RMIN = "-"; RMAX = "-"
  if (match(prev, /[0-9]+([.,][0-9]+)? *(horas|hrs|hs|h)? *- *~? *[0-9]+([.,][0-9]+)? *(horas|hrs|hs|h)/)) {
    before = substr(prev, 1, RSTART - 1)
    if (before !~ /[0-9A-Za-z.,]$/) parse_range(substr(prev, RSTART), 1)
  }
  rw = count_before(real, "wave"); rt = count_before(real, "task")

  iv = "-"
  if (ii) {
    v = norm(substr(tail, ii + il)); sub(/^ +/, "", v)
    if (match(v, /^[0-9]+/) && substr(v, RLENGTH + 1, 1) !~ /[0-9.,]/) iv = sprintf("%d", substr(v, 1, RLENGTH))
  }
  dv = "-"
  if (id) {
    d = (ii > id ? substr(tail, id + 7, ii - id - 7) : substr(tail, id + 7))
    gsub(/\t/, " ", d)
    while (sub(/( |\302\240|\302\267)+$/, "", d)) { }
    sub(/^ +/, "", d)
    if (d != "") dv = d
  }
  printf "calibracao\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n", substr(body, 1, 10), sl, pw, pw2, pt, pt2, RMIN, RMAX, rw, rt, iv, dv, dur_min(rseg, "parede"), dur_min(rseg, "trabalho")
}
' "$CAL"
}

{ emit_briefs; emit_calibracao; } | sort
exit 0
