#!/usr/bin/env bash
# graph.sh — extrai, verifica e desenha o grafo dos artefatos SDD de um slug (decisão 4.82).
#
# Uso: graph.sh <dir-do-slug> ( --check | --format=tsv|mermaid|mermaid-comp|tables )
#               [--stage=plan|tasks] [--plan MMM] [--titles]
#
#   <dir-do-slug>  diretório já resolvido ({docsRoot}/<slug> — quem resolve docsRoot
#                  é o chamador; este script não lê a ficha)
#   --check        emite achados "SEVERIDADE<TAB>check<TAB>detalhe"; exit 1 se houver ERROR
#   --stage=plan   só os checks computáveis sem TASKs (gate do /keelson:plan)
#   --stage=tasks  todos os checks (gate do /keelson:tasks) — igual ao default
#   --plan MMM     restringe os achados ao PLAN-MMM e suas TASKs (ex.: --plan 001)
#   --format=tsv   emite o grafo (node/edge/warn) em TSV determinístico
#   --titles       (só com --format=tsv) emite também "title<TAB>TIPO<TAB>ID<TAB>arquivo<TAB>titulo"
#   --format=mermaid       flowchart das TASKs por wave (status no rótulo)
#   --format=mermaid-comp  flowchart FR → COMP (de **Realiza**) + dependências COMP → COMP
#   --format=tables        markdown derivado por PLAN: cobertura agregada, mapeamento
#                          FR → COMP, cobertura de FR/AC/FEAT por TASK, status (4.409)
#
# Contrato (dono único — sintaxe canônica, catálogo de arestas/checks, severidades):
# docs/_meta/conventions/graph-contract.md. O grafo é DERIVADO: este script é
# read-only sobre o slug e escreve apenas em stdout/stderr.
# Exit: 0 sem ERROR · 1 com ERROR (--check) · 2 uso incorreto.
#
# Bash 3.2-compatível, awk POSIX, sem dependências novas. Nomes de arquivo SDD são
# kebab-case sem espaço (convenção dos templates) — o script assume isso.

set -u
LC_ALL=C
export LC_ALL

die2() { echo "ERRO: $*" >&2; exit 2; }
usage() { sed -n '2,18p' "$0" | sed 's/^# \{0,1\}//'; }

MODE=""
STAGE="all"
PLANF=""
TITLES=0
SLUG_DIR=""

while [ $# -gt 0 ]; do
  case "$1" in
    --check)
      [ -z "$MODE" ] || die2 "use apenas um modo (--check ou --format)."
      MODE="check" ;;
    --format=tsv|--format=mermaid|--format=mermaid-comp|--format=tables)
      [ -z "$MODE" ] || die2 "use apenas um modo (--check ou --format)."
      MODE="${1#--format=}" ;;
    --format)
      shift; [ $# -gt 0 ] || die2 "--format exige um valor (tsv|mermaid|mermaid-comp|tables)."
      case "$1" in tsv|mermaid|mermaid-comp|tables) ;; *) die2 "formato desconhecido: $1" ;; esac
      [ -z "$MODE" ] || die2 "use apenas um modo (--check ou --format)."
      MODE="$1" ;;
    --stage=plan|--stage=tasks) STAGE="${1#--stage=}" ;;
    --plan)
      shift; [ $# -gt 0 ] || die2 "--plan exige o MMM (ex.: 001)."
      PLANF="${1#PLAN-}"
      case "$PLANF" in ''|*[!0-9]*) die2 "--plan exige MMM numérico (ex.: 001)." ;; esac ;;
    --titles) TITLES=1 ;;
    -h|--help) usage; exit 0 ;;
    -*) die2 "opção desconhecida: $1 (use --help)" ;;
    *)
      [ -z "$SLUG_DIR" ] || die2 "apenas um diretório de slug por vez."
      SLUG_DIR="$1" ;;
  esac
  shift
done

[ -n "$SLUG_DIR" ] || { usage >&2; exit 2; }
[ -n "$MODE" ] || { usage >&2; exit 2; }
if [ "$TITLES" = "1" ] && [ "$MODE" != "tsv" ]; then
  die2 "--titles só vale com --format=tsv."
fi
[ -d "$SLUG_DIR" ] || die2 "diretório não existe: $SLUG_DIR"

cd "$SLUG_DIR" || die2 "não consegui entrar em $SLUG_DIR"

SRC="$( { ls specs/SPEC-*.md plans/PLAN-*.md tasks/TASK-*.md briefs/BRIEF-*-avulso.md 2>/dev/null || true; } | grep -v -- '-INDEX\.md$' || true)"
IDX="$(ls tasks/TASK-*-INDEX.md 2>/dev/null || true)"
[ -n "$SRC" ] || die2 "nenhum artefato SDD (specs/SPEC-*.md, plans/PLAN-*.md, tasks/TASK-*.md, briefs/BRIEF-*-avulso.md) em: $SLUG_DIR"

TMP="$(mktemp -d)" || die2 "não consegui criar diretório temporário."
trap 'rm -rf "$TMP"' EXIT

# ============================ EXTRATOR ============================
# Lê os artefatos e emite linhas cruas:
#   node <TIPO> <ID> <arquivo> <attrs>
#   edge <tipo> <DE> <PARA> <arquivo:linha>
#   warn nao-parseavel <arquivo> <campo> <trecho>
#   index-wave  (do TASK-MMM-INDEX, só p/ index-desatualizado — 4.409: tabelas de cobertura são derivadas)
cat > "$TMP/extract.awk" <<'AWK'
function warnout(field, snippet,   n) {
  gsub(/\t/, " ", snippet)
  sub(/^[ \t]+/, "", snippet); sub(/[ \t]+$/, "", snippet)
  if (length(snippet) > 80) { n = 77; while (n > 1 && substr(snippet, n + 1, 1) ~ /[\200-\277]/) n--; snippet = substr(snippet, 1, n) "..." }
  print "warn\tnao-parseavel\t" FILENAME "\t" field "\t" snippet
}
function trimtok(t) {
  gsub(/\*/, "", t); gsub(/`/, "", t)
  sub(/^[ \t]+/, "", t); sub(/[ \t.;]+$/, "", t)
  return t
}
# lista canônica: IDs separados por vírgula, ou nenhuma/vazio. Popula TOK[1..TN].
# Devolve 1 se parseável; 0 se irreconhecível (nesse caso NENHUMA aresta é emitida).
function parselist(val, typere,   n, i, t, arr, low) {
  TN = 0
  sub(/^[ \t]+/, "", val); sub(/[ \t]+$/, "", val)
  if (val == "") return 1
  low = tolower(trimtok(val))
  if (low == "nenhuma" || low == "nenhum" || low == "-" || low == "n/a") return 1
  # o parentético sai antes do corte por vírgula: "ID (nota, com vírgula)" é um token só
  gsub(/[ \t]*\([^()]*\)/, "", val)
  n = split(val, arr, ",")
  for (i = 1; i <= n; i++) {
    t = trimtok(arr[i])
    # anotação parentética legada apos o ID (ex.: "FR-001-002 (FR-001-001 / AC-2)"
    # do bugfix antigo) é tolerada: o token é o ID antes do parêntese
    sub(/[ \t]*\([^)]*\)$/, "", t)
    t = trimtok(t)
    if (t == "") continue
    if (t !~ typere) { TN = 0; return 0 }
    TN++; TOK[TN] = t
  }
  return 1
}
# resto do rótulo de cobertura: o que vem depois do "**" de fecho, sem o parentético
# de qualificação e sem o ":" — "**FRs cobertos parcialmente** (nota): A, B" → "A, B"
function coverrest(line,   s, p) {
  s = substr(line, 3); p = index(s, "**")
  if (p == 0) return ""
  s = substr(s, p + 2)
  sub(/^[ \t]*\([^)]*\)/, "", s); sub(/^[ \t]*:/, "", s)
  sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s)
  return s
}
# lista inline de cobertura: fecha (emite) ou fica aberta quando a linha termina em vírgula
function coverinline(v, kind) {
  if (v ~ /,$/) { covpend = v; covpendk = kind; covermode = ""; return }
  listedges("plan-covers", NDI[cur_nd], v, (kind == "fr" ? "^FR-[0-9]+-[0-9]+$" : "^NFR-[0-9]+-[0-9]+$"), (kind == "fr" ? "FRs cobertos" : "NFRs cobertos"))
  covermode = ""
}
function coverflush() {
  if (covpend == "") return
  listedges("plan-covers", NDI[cur_nd], covpend, (covpendk == "fr" ? "^FR-[0-9]+-[0-9]+$" : "^NFR-[0-9]+-[0-9]+$"), (covpendk == "fr" ? "FRs cobertos" : "NFRs cobertos"))
  covpend = ""
}
# declaração sem o "- " é forma do acervo, lida só com a marca de declaração — prioridade no
# FR/NFR ("**FR-001-001** [MUST] …"), "(cobre …)" no AC — e nunca como segunda declaração do mesmo arquivo: linha em
# negrito que só cita o ID (nota de revisão) não é requisito. Devolve 1 = pular a linha.
function loosedecl(line, id) {
  if (id == "") return 1
  if (line ~ /^- /) { DECL[id] = 1; return 0 }
  if (line !~ /^\*\*N?FR-[0-9]+-[0-9]+\*\*[ \t]*\[[A-Z]/ && line !~ /^\*\*AC-[0-9]+-[0-9]+\*\*[ \t]*\(cobre /) return 1
  if (id in DECL) return 1
  DECL[id] = 1
  return 0
}
function fieldrest(line,   p) {
  p = index(line, ":")
  if (p == 0) return ""
  return substr(line, p + 1)
}
function node(type, id) {
  ND++; NDT[ND] = type; NDI[ND] = id; NDF[ND] = FILENAME
  return ND
}
function edge(type, from, to) {
  print "edge\t" type "\t" from "\t" to "\t" FILENAME ":" FNR
}
function listedges(type, from, val, typere, field,   i) {
  if (!parselist(val, typere)) { warnout(field, val); return }
  for (i = 1; i <= TN; i++) edge(type, from, TOK[i])
}
function grabid(line, re) {
  if (match(line, re)) return substr(line, RSTART, RLENGTH)
  return ""
}
function cleantitle(s) {
  gsub(/\t/, " ", s)
  sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s)
  return s
}
function headingtitle(line, id,   p, s) {
  p = index(line, id)
  if (p == 0) return ""
  s = substr(line, p + length(id))
  sub(/^[ \t]*(:|-|\342\200\224|\342\200\223)[ \t]*/, "", s)
  return cleantitle(s)
}
function bullettitle(line, id,   p, s) {
  p = index(line, id)
  if (p == 0) return ""
  s = substr(line, p + length(id))
  sub(/^\*\*/, "", s)
  sub(/^[ \t]*(:|-|\342\200\224|\342\200\223)?[ \t]*/, "", s)
  return cleantitle(s)
}
# extrai todos os IDs que casam re e emite covers-ac dedupado
function allac(line, from,   s, id) {
  s = line
  while (match(s, /AC-[0-9]+-[0-9]+/)) {
    id = substr(s, RSTART, RLENGTH)
    # "AC-006-001-01" é sub-item, não o AC-006-001: ler o prefixo inventaria a referência
    if (substr(s, RSTART + RLENGTH) ~ /^-[0-9]/) {
      if (!((from SUBSEP "sub") in SEENAC)) { SEENAC[from, "sub"] = 1; warnout("Cobre (ACs)", id " com sufixo (sub-item)") }
      s = substr(s, RSTART + RLENGTH); continue
    }
    if (!((from SUBSEP id) in SEENAC)) {
      SEENAC[from, id] = 1
      edge("covers-ac", from, id)
    }
    s = substr(s, RSTART + RLENGTH)
  }
}
function sortjoin(arr, n,   i, j, t, out) {
  for (i = 2; i <= n; i++)
    for (j = i; j > 1 && arr[j] < arr[j-1]; j--) { t = arr[j]; arr[j] = arr[j-1]; arr[j-1] = t }
  out = ""
  for (i = 1; i <= n; i++) out = (out == "" ? arr[i] : out " " arr[i])
  return out
}

FNR == 1 {
  ftype = "?"
  if (FILENAME ~ /-INDEX\.md$/)              ftype = "I"
  else if (FILENAME ~ /(^|\/)specs\//)       ftype = "S"
  else if (FILENAME ~ /(^|\/)plans\//)       ftype = "P"
  else if (FILENAME ~ /(^|\/)tasks\//)       ftype = "T"
  else if (FILENAME ~ /(^|\/)briefs\//)      ftype = "B"
  coverflush()
  split("", DECL)
  cur_feat = ""; cur_comp = ""; cur_nd = 0; sect = ""; covermode = ""; curwave = ""
  cur_task = ""; warned_headless = 0
  fmmm = ""
  if (match(FILENAME, /TASK-[0-9]+/)) fmmm = substr(FILENAME, RSTART + 5, RLENGTH - 5)
}

{
  line = $0
  sub(/\r$/, "", line)
  if (FNR == 1 && index(line, "\357\273\277") == 1) line = substr(line, 4)
  while ((ci = index(line, "<!--")) > 0) {
    rest = substr(line, ci + 4)
    ce = index(rest, "-->")
    if (ce == 0) { line = substr(line, 1, ci - 1); break }
    line = substr(line, 1, ci - 1) substr(rest, ce + 3)
  }
}

# ---------- SPEC ----------
ftype == "S" && line ~ /^# SPEC-[0-9]+/ {
  id = grabid(line, "SPEC-[0-9]+")
  if (id != "") { cur_spec_nd = node("SPEC", id); NTITLE[cur_spec_nd] = headingtitle(line, id) }
  next
}
ftype == "S" && cur_spec_nd > 0 && line ~ /^\*\*Status\*\*[ \t]*:/ {
  if (!(cur_spec_nd in NSTAT)) NSTAT[cur_spec_nd] = trimtok(fieldrest(line))
  next
}
ftype == "S" && line ~ /^## / { cur_feat = ""; next }
ftype == "S" && line ~ /^### FEAT-[0-9]+-[0-9]+/ {
  id = grabid(line, "FEAT-[0-9]+-[0-9]+")
  if (id != "") { cur_feat_nd = node("FEAT", id); cur_feat = id; NTITLE[cur_feat_nd] = headingtitle(line, id) }
  next
}
# linha de verificacao do gate 9 sob o heading da FEAT (4.90); presenca basta,
# conteudo livre (data ou "n/a — motivo") — declarado e legivel por humanos
ftype == "S" && cur_feat != "" && line ~ /^\*\*Verifica[^*]*\*\*[ \t]*:/ {
  NVERIF[cur_feat_nd] = 1; next
}
# fonte de medicao e veredito de metrica da §1.3 (4.99); presenca basta, conteudo
# livre — regex sem acento literal ([^*] cobre os bytes multibyte)
ftype == "S" && cur_spec_nd > 0 && line ~ /^\*\*Fonte de medi[^*]*\*\*[ \t]*:/ {
  NMETR[cur_spec_nd] = 1; next
}
ftype == "S" && cur_spec_nd > 0 && line ~ /^\*\*Veredito de m[^*]*\*\*[ \t]*:/ {
  NVERD[cur_spec_nd] = 1; next
}
ftype == "S" && line ~ /^(- )?\*\*FR-[0-9]+-[0-9]+\*\*/ {
  id = grabid(line, "FR-[0-9]+-[0-9]+")
  if (loosedecl(line, id)) next
  if (id != "") { n = node("FR", id); NTITLE[n] = bullettitle(line, id); if (cur_feat != "") edge("feat-of", id, cur_feat) }
  next
}
ftype == "S" && line ~ /^(- )?\*\*NFR-[0-9]+-[0-9]+\*\*/ {
  id = grabid(line, "NFR-[0-9]+-[0-9]+")
  if (loosedecl(line, id)) next
  if (id != "") { n = node("NFR", id); NTITLE[n] = bullettitle(line, id) }
  next
}
ftype == "S" && line ~ /^(- )?\*\*AC-[0-9]+-[0-9]+\*\*/ {
  id = grabid(line, "AC-[0-9]+-[0-9]+")
  if (loosedecl(line, id)) next
  if (id == "") next
  node("AC", id)
  ci = index(line, "(cobre")
  if (ci > 0) {
    rest = substr(line, ci + 6)
    ce = index(rest, ")")
    if (ce > 0) listedges("ac-covers", id, substr(rest, 1, ce - 1), "^(FR|NFR)-[0-9]+-[0-9]+$", "cobre")
    else warnout("cobre", line)
  }
  next
}

# ---------- PLAN ----------
ftype == "P" && line ~ /^# PLAN-[0-9]+/ {
  id = grabid(line, "PLAN-[0-9]+")
  if (id != "") { cur_nd = node("PLAN", id); NTITLE[cur_nd] = headingtitle(line, id) }
  next
}
# lista inline de cobertura que continua na linha seguinte (a anterior terminou em vírgula)
ftype == "P" && covpend != "" {
  if (line ~ /^[ \t]*N?FR-[0-9]+-[0-9]+/) {
    v = line; sub(/^[ \t]+/, "", v); sub(/[ \t]+$/, "", v)
    covpend = covpend " " v
    if (v !~ /,$/) coverflush()
    next
  }
  coverflush()
}
ftype == "P" && line ~ /^## / {
  cur_comp = ""; covermode = ""
  # §7 "Mapeamento FR -> componente" deixou de ser fonte (4.409): a aresta FR<->COMP
  # vem só de **Realiza** do COMP; a tabela, quando presente no acervo, é ignorada
  if (line ~ /^## Cobertura/) sect = "cob"
  else sect = ""
  next
}
ftype == "P" && line ~ /^\*\*Status\*\*[ \t]*:/ && cur_nd > 0 && cur_comp == "" {
  NSTAT[cur_nd] = trimtok(fieldrest(line)); next
}
ftype == "P" && line ~ /^\*\*SPEC referenciada\*\*[ \t]*:/ {
  id = NDI[cur_nd]
  if (id != "") listedges("spec-ref", id, fieldrest(line), "^SPEC-[0-9]+$", "SPEC referenciada")
  next
}
# o rótulo aceita o qualificador do acervo ("integralmente", "parcialmente", "totalmente"):
# cobertura parcial declarada é cobertura
ftype == "P" && sect == "cob" && line ~ /^\*\*FRs cobertos( (integralmente|parcialmente|totalmente))?\*\*/  {
  v = coverrest(line)
  # forma inline ("**FRs cobertos**: FR-001-001, FR-001-002") é sintaxe canônica §1
  if (v != "") coverinline(v, "fr")
  else covermode = "fr"
  next
}
ftype == "P" && sect == "cob" && line ~ /^\*\*NFRs cobertos( (integralmente|parcialmente|totalmente))?\*\*/ {
  v = coverrest(line)
  if (v != "") coverinline(v, "nfr")
  else covermode = "nfr"
  next
}
ftype == "P" && sect == "cob" && line ~ /^\*\*/                  { covermode = "";    next }
ftype == "P" && sect == "cob" && covermode != "" && line ~ /^- / {
  v = trimtok(substr(line, 3))
  # 4.367: bullet que carrega a lista inline ("- FR-001-001, FR-001-002, …") é tolerado
  # como variação inócua — cortar no 1º espaço derrubava a cobertura inteira a zero
  # (14 IDs num bullet só → 0 plan-covers) e as carências degradavam a [parse].
  if (tolower(v) ~ /^(nenhuma|nenhum)$/) next
  if (index(v, ",") > 0) {
    listedges("plan-covers", NDI[cur_nd], v, (covermode == "fr" ? "^FR-[0-9]+-[0-9]+$" : "^NFR-[0-9]+-[0-9]+$"), (covermode == "fr" ? "FRs cobertos" : "NFRs cobertos"))
    next
  }
  # segundo ID fora de parênteses no mesmo bullet (faixa "A a B", "A e B"): cortar no 1º
  # espaço leria só o primeiro e as carências virariam ERROR falso — degrada com aviso
  w = v; gsub(/\([^()]*\)/, "", w); sub(/^[^ \t]+/, "", w)
  if (w ~ /N?FR-[0-9]+-[0-9]+/) { warnout((covermode == "fr" ? "FRs cobertos" : "NFRs cobertos"), line); next }
  sub(/[ \t].*$/, "", v)
  if (covermode == "fr" && v ~ /^FR-[0-9]+-[0-9]+$/)        edge("plan-covers", NDI[cur_nd], v)
  else if (covermode == "nfr" && v ~ /^NFR-[0-9]+-[0-9]+$/) edge("plan-covers", NDI[cur_nd], v)
  else warnout((covermode == "fr" ? "FRs cobertos" : "NFRs cobertos"), line)
  next
}
ftype == "P" && line ~ /^####? COMP-[0-9]+-[0-9]+/ {
  id = grabid(line, "COMP-[0-9]+-[0-9]+")
  if (id != "") { n = node("COMP", id); NTITLE[n] = headingtitle(line, id); cur_comp = id }
  next
}
ftype == "P" && line ~ /^####? DEC-[0-9]+-[0-9]+/ {
  id = grabid(line, "DEC-[0-9]+-[0-9]+")
  if (id != "") { n = node("DEC", id); NTITLE[n] = headingtitle(line, id) }
  cur_comp = ""
  next
}
ftype == "P" && line ~ /^### / { cur_comp = ""; next }
ftype == "P" && cur_comp != "" && line ~ /^\*\*Realiza\*\*[ \t]*:/ {
  listedges("comp-realiza", cur_comp, fieldrest(line), "^(FR|NFR)-[0-9]+-[0-9]+$", "Realiza")
  next
}
ftype == "P" && cur_comp != "" && line ~ /^\*\*Depend/ && index(line, "ncias**") > 0 {
  listedges("comp-dep", cur_comp, fieldrest(line), "^COMP-[0-9]+-[0-9]+$", "Dependências")
  next
}
# ---------- BRIEF avulso (só briefs/BRIEF-*-avulso.md entram no SRC — 4.86) ----------
ftype == "B" && line ~ /^# BRIEF-[0-9]+/ {
  id = grabid(line, "BRIEF-[0-9]+")
  if (id != "") { cur_nd = node("BRIEF", id); NTITLE[cur_nd] = headingtitle(line, id); NCRIT[cur_nd] = 0 }
  next
}
ftype == "B" && cur_nd > 0 && line ~ /^\*\*Status\*\*[ \t]*:/ {
  NSTAT[cur_nd] = trimtok(fieldrest(line)); next
}
ftype == "B" && cur_nd > 0 && line ~ /^## Crit/ {
  NCRIT[cur_nd] = 1; next
}
ftype == "B" && cur_nd == 0 && line ~ /^(\*\*(Status|Tipo|Origem)\*\*[ \t]*:|## )/ {
  # arquivo -avulso.md cujo H1 não foi reconhecido: degrada declaradamente (§1)
  if (!warned_headless) { warnout("heading", "brief avulso sem heading '# BRIEF-MMM:' reconhecivel"); warned_headless = 1 }
  next
}

# ---------- TASK ----------
ftype == "T" && line ~ /^# TASK-[0-9]+-[0-9]+/ {
  id = grabid(line, "TASK-[0-9]+-[0-9]+")
  if (id != "") { cur_nd = node("TASK", id); NTITLE[cur_nd] = headingtitle(line, id); cur_task = id }
  next
}
ftype == "T" && line ~ /^## / {
  if (line ~ /^## Crit/) sect = "crit"
  else if (line ~ /^## Roteiro do gate 9/) sect = "gate9"
  else if (line ~ /^## Hist/) sect = "hist"
  else sect = ""
  next
}
ftype == "T" && cur_task == "" && line ~ /^\*\*(Pertence a|PLAN|Brief|Realiza \(FRs\)|Componente|Wave|Status|Tipo)\*\*[ \t]*:/ {
  # campo de TASK num arquivo cujo H1 não foi reconhecido: degrada declaradamente,
  # nunca herda a task do arquivo anterior
  if (!warned_headless) { warnout("heading", "arquivo de TASK sem heading '# TASK-MMM-XXX:' reconhecivel"); warned_headless = 1 }
  next
}
ftype == "T" && cur_task != "" && line ~ /^\*\*(Pertence a|PLAN)\*\*[ \t]*:/ {
  listedges("belongs-to", cur_task, fieldrest(line), "^PLAN-[0-9]+$", "Pertence a"); next
}
ftype == "T" && cur_task != "" && line ~ /^\*\*Brief\*\*[ \t]*:/ {
  # âncora da TASK avulsa (4.86) — exclusiva com Pertence a (check task-ancora-dupla)
  listedges("task-brief", cur_task, fieldrest(line), "^BRIEF-[0-9]+$", "Brief"); next
}
ftype == "T" && cur_task != "" && line ~ /^\*\*Realiza \(FRs\)\*\*[ \t]*:/ {
  listedges("realiza", cur_task, fieldrest(line), "^(FR|NFR)-[0-9]+-[0-9]+$", "Realiza (FRs)"); next
}
ftype == "T" && cur_task != "" && line ~ /^\*\*AC violado\*\*[ \t]*:/ {
  listedges("violates", cur_task, fieldrest(line), "^AC-[0-9]+-[0-9]+$", "AC violado"); next
}
ftype == "T" && cur_task != "" && line ~ /^\*\*Componente\*\*[ \t]*:/ {
  listedges("implements", cur_task, fieldrest(line), "^COMP-[0-9]+-[0-9]+$", "Componente"); next
}
ftype == "T" && cur_task != "" && line ~ /^\*\*Wave\*\*[ \t]*:/ {
  v = trimtok(fieldrest(line))
  if (v ~ /^[0-9]+$/) NWAVE[cur_nd] = v
  else if (v != "") warnout("Wave", v)
  next
}
ftype == "T" && cur_task != "" && line ~ /^\*\*Status\*\*[ \t]*:/ {
  NSTAT[cur_nd] = trimtok(fieldrest(line)); next
}
ftype == "T" && cur_task != "" && line ~ /^\*\*Tipo\*\*[ \t]*:/ {
  NTIPO[cur_nd] = trimtok(fieldrest(line)); next
}
# closure preenchida (secao "## Historico de execucao"): Data conclusao ou Commit SHA
# com valor nao-vazio marca o atributo closure=1 (check status-vs-closure, 4.131)
ftype == "T" && cur_task != "" && sect == "hist" && line ~ /^\*\*(Data conclus|Commit SHA)/ {
  v = trimtok(fieldrest(line))
  if (v != "") NCLOS[cur_nd] = 1
  next
}
ftype == "T" && cur_task != "" && line ~ /^\*\*Funcionalidade\*\*[ \t]*:/ {
  v = fieldrest(line)
  sub(/^[ \t]+/, "", v); sub(/[ \t]+$/, "", v)
  if (v == "") next
  low = tolower(trimtok(v))
  if (low == "nenhuma" || low == "nenhum" || low == "-" || low == "n/a") next
  if (tolower(v) ~ /^transversal/) {
    ci = index(v, "(")
    ce = 0; if (ci > 0) ce = index(substr(v, ci), ")")
    if (ci > 0 && ce > 1) {
      listedges("declares-feat", cur_task, substr(v, ci + 1, ce - 2), "^FEAT-[0-9]+-[0-9]+$", "Funcionalidade")
    } else warnout("Funcionalidade", v)
    next
  }
  n = split(v, arr, ",")
  ok = 1
  for (i = 1; i <= n; i++) {
    t = arr[i]
    isp = 0
    if (index(t, "(prim") > 0) { isp = 1; sub(/\(prim[^)]*\)/, "", t) }
    t = trimtok(t)
    if (t == "") continue
    if (t !~ /^FEAT-[0-9]+-[0-9]+$/) { ok = 0; break }
    PF_N++; PF_T[PF_N] = t; PF_P[PF_N] = isp
  }
  if (!ok) { PF_N = 0; warnout("Funcionalidade", v); next }
  for (i = 1; i <= PF_N; i++) {
    edge("declares-feat", cur_task, PF_T[i])
    if (PF_P[i]) edge("feat-primaria", cur_task, PF_T[i])
  }
  PF_N = 0
  next
}
ftype == "T" && cur_task != "" && line ~ /^- \*\*Depende de\*\*[ \t]*:/ {
  listedges("task-dep", cur_task, fieldrest(line), "^TASK-[0-9]+-[0-9]+$", "Depende de"); next
}
ftype == "T" && cur_task != "" && line ~ /^- \*\*Bloqueia\*\*[ \t]*:/ {
  listedges("blocks", cur_task, fieldrest(line), "^TASK-[0-9]+-[0-9]+$", "Bloqueia"); next
}
# toda linha das secoes crit/gate9 passa pelo extrator — item multi-linha cita AC
# na continuacao, que nao casa "^- [" (4.254)
ftype == "T" && cur_task != "" && sect == "crit" { allac(line, cur_task); next }
ftype == "T" && cur_task != "" && sect == "gate9" { allac(line, cur_task); next }

# ---------- TASK-MMM-INDEX (só p/ index-desatualizado) ----------
ftype == "I" && line ~ /^### Wave [0-9]+/ {
  curwave = grabid(line, "[0-9]+"); sect = "wave"; next
}
ftype == "I" && line ~ /^## / { sect = ""; curwave = ""; next }
ftype == "I" && sect == "wave" && curwave != "" && line ~ /TASK-[0-9]+-[0-9]+/ && line ~ /^- / {
  id = grabid(line, "TASK-[0-9]+-[0-9]+")
  if (id != "") print "index-wave\t" fmmm "\t" id "\t" curwave "\t" FILENAME
  next
}

END {
  coverflush()
  for (i = 1; i <= ND; i++) {
    a = ""
    if (i in NWAVE) a = "wave=" NWAVE[i]
    # closure antes de status: o parser do checker/mermaid re-junta tudo apos "status="
    if (i in NCLOS) a = a (a == "" ? "" : " ") "closure=1"
    if (i in NSTAT) a = a (a == "" ? "" : " ") "status=" NSTAT[i]
    if (i in NTIPO) a = a (a == "" ? "" : " ") "tipo=" NTIPO[i]
    if (i in NCRIT) a = a (a == "" ? "" : " ") "crit=" NCRIT[i]
    if (i in NVERIF) a = a (a == "" ? "" : " ") "verif=" NVERIF[i]
    if (i in NMETR) a = a (a == "" ? "" : " ") "metrica=" NMETR[i]
    if (i in NVERD) a = a (a == "" ? "" : " ") "verd=" NVERD[i]
    print "node\t" NDT[i] "\t" NDI[i] "\t" NDF[i] "\t" a
    if (EMIT_TITLES == 1 && (i in NTITLE) && NTITLE[i] != "")
      print "title\t" NDT[i] "\t" NDI[i] "\t" NDF[i] "\t" NTITLE[i]
  }
}
AWK

# shellcheck disable=SC2086
awk -v EMIT_TITLES="$TITLES" -f "$TMP/extract.awk" $SRC $IDX > "$TMP/raw.tsv" || die2 "extração falhou."
sort "$TMP/raw.tsv" > "$TMP/graph.tsv"

if [ -n "$PLANF" ]; then
  awk -F'\t' -v P="$PLANF" '
    $1 == "node" && $2 == "PLAN" { split($3, a, "-"); if (a[2] + 0 == P + 0) found = 1 }
    END { exit found ? 0 : 1 }' "$TMP/graph.tsv" \
    || die2 "PLAN-$PLANF não existe no slug (um filtro inválido sairia verde em silêncio)."
fi

if [ "$MODE" = "tsv" ]; then
  grep -v '^index-' "$TMP/graph.tsv" || true
  exit 0
fi

if [ "$MODE" = "mermaid" ] || [ "$MODE" = "mermaid-comp" ]; then
  cat > "$TMP/mermaid.awk" <<'AWK'
BEGIN { FS = "\t" }
function sid(id,   s) { s = id; gsub(/-/, "_", s); return s }
function icon(st) {
  if (st == "Done") return "\342\234\205"
  if (st == "In Progress") return "\360\237\224\265"
  if (st == "Blocked") return "\360\237\232\253"
  return "\342\217\270"
}
$1 == "node" && $2 == "TASK" && M == "task" {
  w = "?"; st = ""
  n = split($5, a, " ")
  for (i = 1; i <= n; i++) {
    if (a[i] ~ /^wave=/)   w = substr(a[i], 6)
    if (a[i] ~ /^status=/) st = substr(a[i], 8)
  }
  # status pode ter espaço ("In Progress") — re-junta o que sobrou depois de status=
  if (index($5, "status=") > 0) {
    st = substr($5, index($5, "status=") + 7)
    sub(/ tipo=.*$/, "", st)
  }
  TN++; TID[TN] = $3; TW[TN] = w; TST[TN] = st
  if (!(w in WSEEN)) { WSEEN[w] = 1; WN++; WL[WN] = w }
}
$1 == "edge" && $2 == "task-dep" && M == "task" { EN++; EF[EN] = $3; ET[EN] = $4 }
$1 == "node" && ($2 == "FR" || $2 == "COMP") && M == "comp" { CN++; CT[CN] = $2; CI[CN] = $3 }
$1 == "edge" && $2 == "comp-realiza" && M == "comp" { EN++; EF[EN] = $4; ET[EN] = $3 }
$1 == "edge" && $2 == "comp-dep" && M == "comp" { DN++; DF[DN] = $3; DT[DN] = $4 }
END {
  print "flowchart TD"
  if (M == "task") {
    for (x = 2; x <= WN; x++)
      for (y = x; y > 1 && WL[y] + 0 < WL[y-1] + 0; y--) { t = WL[y]; WL[y] = WL[y-1]; WL[y-1] = t }
    for (x = 1; x <= WN; x++) {
      wid = WL[x]; gsub(/[^0-9A-Za-z]/, "x", wid)
      print "  subgraph W" wid "[\"Wave " WL[x] "\"]"
      for (i = 1; i <= TN; i++)
        if (TW[i] == WL[x]) print "    " sid(TID[i]) "[\"" TID[i] " " icon(TST[i]) "\"]"
      print "  end"
    }
    for (i = 1; i <= EN; i++) print "  " sid(ET[i]) " --> " sid(EF[i])
  } else {
    for (i = 1; i <= CN; i++)
      if (CT[i] == "FR") print "  " sid(CI[i]) "[\"" CI[i] "\"]"
    for (i = 1; i <= CN; i++)
      if (CT[i] == "COMP") print "  " sid(CI[i]) "([\"" CI[i] "\"])"
    for (i = 1; i <= EN; i++) print "  " sid(EF[i]) " --> " sid(ET[i])
    for (i = 1; i <= DN; i++) print "  " sid(DF[i]) " --> " sid(DT[i])
  }
}
AWK
  M="task"; [ "$MODE" = "mermaid-comp" ] && M="comp"
  awk -v M="$M" -f "$TMP/mermaid.awk" "$TMP/graph.tsv"
  exit 0
fi

if [ "$MODE" = "tables" ]; then
  # Tabelas derivadas (4.409): o que o PLAN e o TASK-MMM-INDEX deixaram de escrever —
  # cobertura agregada, mapeamento FR -> COMP (de **Realiza**), cobertura por TASK,
  # por funcionalidade e status agregado. Fonte = o mesmo graph.tsv; nada se relê do
  # markdown. "PLAN anterior" = MMM menor sobre a mesma SPEC (convencao do contrato).
  cat > "$TMP/tables.awk" <<'AWK'
BEGIN { FS = "\t" }
function mmm(id,   a, n) { n = split(id, a, "-"); return a[2] }
function nnn(id,   a, n) { n = split(id, a, "-"); return a[2] }
function ssort(arr, n,   i, j, t) {
  for (i = 2; i <= n; i++)
    for (j = i; j > 1 && arr[j] < arr[j-1]; j--) { t = arr[j]; arr[j] = arr[j-1]; arr[j-1] = t }
}
function joinl(arr, n, sep,   i, o) { o = ""; for (i = 1; i <= n; i++) o = (o == "" ? arr[i] : o sep arr[i]); return o }
$1 == "node" {
  ty = $2; id = $3
  if (ty == "PLAN") { PN++; PL[PN] = id; pst[id] = $5 }
  if (ty == "FR")   { FRN++; FRL[FRN] = id }
  if (ty == "NFR")  { NFN++; NFL[NFN] = id }
  if (ty == "AC")   { acn[id] = 1 }
  if (ty == "FEAT") { FTN++; FTL[FTN] = id }
  if (ty == "TASK") {
    TKN++; TKL[TKN] = id
    st = ""
    if (index($5, "status=") > 0) { st = substr($5, index($5, "status=") + 7); sub(/ (tipo|crit|verif|metrica|verd)=.*$/, "", st) }
    tstat[id] = st
  }
  next
}
$1 == "edge" {
  if ($2 == "spec-ref")      specof[$3] = $4
  if ($2 == "plan-covers")   { pcov[$3 SUBSEP $4] = 1; cov[$4] = cov[$4] " " $3 }
  if ($2 == "comp-realiza")  { CRN++; CRF[CRN] = $3; CRT[CRN] = $4 }
  if ($2 == "ac-covers")     { ACN++; ACF[ACN] = $3; ACT[ACN] = $4 }
  if ($2 == "belongs-to")    belongs[$3] = $4
  if ($2 == "realiza")       { RZN++; RZF[RZN] = $3; RZT[RZN] = $4 }
  if ($2 == "covers-ac")     { CAN++; CAF[CAN] = $3; CAT[CAN] = $4 }
  if ($2 == "declares-feat") { DFN++; DFF[DFN] = $3; DFT[DFN] = $4 }
  if ($2 == "feat-primaria") fprim[$3 SUBSEP $4] = 1
  if ($2 == "feat-of")       featof[$3] = $4
  next
}
END {
  ssort(PL, PN); ssort(FRL, FRN); ssort(NFL, NFN); ssort(FTL, FTN); ssort(TKL, TKN)
  for (x = 1; x <= PN; x++) {
    p = PL[x]; pm = mmm(p)
    if (PLANF != "" && pm + 0 != PLANF + 0) continue
    sp = (p in specof) ? specof[p] : ""
    sn = (sp != "") ? nnn(sp) : ""
    print "## " p " — cobertura derivada (graph.sh --format=tables)"
    print ""
    print "**SPEC referenciada**: " (sp != "" ? sp : "(sem spec-ref)")
    # ---- cobertura agregada ----
    tf = 0; tn = 0; ce = 0; ca = 0; cg = 0
    for (i = 1; i <= FRN; i++) if (sn != "" && nnn(FRL[i]) == sn) { tf++; k = FRL[i]
      this = ((p SUBSEP k) in pcov); prev = 0
      n2 = split(cov[k], cc, " "); for (j = 1; j <= n2; j++) if (cc[j] != "" && mmm(cc[j]) + 0 < pm + 0) prev = 1
      if (this) ce++; else if (prev) ca++; else cg++ }
    for (i = 1; i <= NFN; i++) if (sn != "" && nnn(NFL[i]) == sn) { tn++; k = NFL[i]
      this = ((p SUBSEP k) in pcov); prev = 0
      n2 = split(cov[k], cc, " "); for (j = 1; j <= n2; j++) if (cc[j] != "" && mmm(cc[j]) + 0 < pm + 0) prev = 1
      if (this) ce++; else if (prev) ca++; else cg++ }
    print ""
    print "**Cobertura agregada do slug** (derivada):"
    print "- Total na SPEC: " tf " FRs + " tn " NFRs"
    print "- Cobertos por PLANs anteriores (MMM menor): " ca
    print "- Cobertos por este: " ce
    print "- Gap restante: " cg
    # ---- mapeamento FR -> COMP ----
    print ""
    print "### Mapeamento FR -> componente (derivado de **Realiza**)"
    print ""
    print "| FR | Componente | AC cobertos |"
    print "|----|------------|-------------|"
    for (i = 1; i <= FRN; i++) { k = FRL[i]; if (!((p SUBSEP k) in pcov)) continue
      cn = 0; delete cl; for (j = 1; j <= CRN; j++) if (CRT[j] == k && mmm(CRF[j]) == pm) { cn++; cl[cn] = CRF[j] }
      an = 0; delete al; for (j = 1; j <= ACN; j++) if (ACT[j] == k) { an++; al[an] = ACF[j] }
      ssort(cl, cn); ssort(al, an)
      print "| " k " | " (cn ? joinl(cl, cn, ", ") : "—") " | " (an ? joinl(al, an, ", ") : "—") " |" }
    # ---- cobertura de FRs por TASK ----
    print ""
    print "### Cobertura de FRs por TASK"
    print ""
    print "| FR | TASKs |"
    print "|----|-------|"
    for (i = 1; i <= FRN; i++) { k = FRL[i]; if (!((p SUBSEP k) in pcov)) continue
      cn = 0; delete cl
      for (j = 1; j <= RZN; j++) if (RZT[j] == k) { t = RZF[j]; tp = (t in belongs) ? belongs[t] : ""; if ((tp == p) || (tp == "" && mmm(t) == pm)) { cn++; cl[cn] = t } }
      ssort(cl, cn)
      print "| " k " | " (cn ? joinl(cl, cn, ", ") : "—") " |" }
    # ---- cobertura de ACs por TASK ----
    print ""
    print "### Cobertura de ACs por TASK"
    print ""
    print "| AC | TASKs |"
    print "|----|-------|"
    delete seenac; asn = 0; delete asl
    for (j = 1; j <= ACN; j++) { k = ACT[j]; a = ACF[j]; if (!((p SUBSEP k) in pcov)) continue; if (a in seenac) continue; seenac[a] = 1; asn++; asl[asn] = a }
    ssort(asl, asn)
    for (i = 1; i <= asn; i++) { a = asl[i]
      cn = 0; delete cl
      for (j = 1; j <= CAN; j++) if (CAT[j] == a) { t = CAF[j]; tp = (t in belongs) ? belongs[t] : ""; if ((tp == p) || (tp == "" && mmm(t) == pm)) { cn++; cl[cn] = t } }
      ssort(cl, cn)
      print "| " a " | " (cn ? joinl(cl, cn, ", ") : "—") " |" }
    # ---- cobertura por funcionalidade (so com FEATs na SPEC) ----
    fn = 0
    for (i = 1; i <= FTN; i++) if (sn != "" && nnn(FTL[i]) == sn) fn++
    if (fn > 0) {
      print ""
      print "### Cobertura por funcionalidade"
      print ""
      print "| FEAT | TASKs (P = primária) | Done |"
      print "|------|----------------------|------|"
      for (i = 1; i <= FTN; i++) { ft = FTL[i]; if (sn == "" || nnn(ft) != sn) continue
        cn = 0; delete cl; dn = 0
        for (j = 1; j <= DFN; j++) if (DFT[j] == ft) { t = DFF[j]; tp = (t in belongs) ? belongs[t] : ""; if ((tp == p) || (tp == "" && mmm(t) == pm)) { cn++; cl[cn] = t ((t SUBSEP ft) in fprim ? " (P)" : ""); if (tstat[t] == "Done") dn++ } }
        ssort(cl, cn)
        print "| " ft " | " (cn ? joinl(cl, cn, ", ") : "—") " | " dn "/" cn " |" }
    }
    # ---- status agregado ----
    todo = 0; inp = 0; done = 0; blk = 0
    for (i = 1; i <= TKN; i++) { t = TKL[i]; tp = (t in belongs) ? belongs[t] : ""; if (!((tp == p) || (tp == "" && mmm(t) == pm))) continue
      if (tstat[t] == "Done") done++; else if (tstat[t] == "In Progress") inp++; else if (tstat[t] == "Blocked") blk++; else todo++ }
    print ""
    print "### Status agregado"
    print ""
    print "- Todo: " todo
    print "- In Progress: " inp
    print "- Done: " done
    print "- Blocked: " blk
    print ""
  }
}
AWK
  awk -v PLANF="$PLANF" -f "$TMP/tables.awk" "$TMP/graph.tsv"
  exit 0
fi

# ============================ CHECKER ============================
cat > "$TMP/check.awk" <<'AWK'
BEGIN { FS = "\t" }
function mmm(id,   a, n) { n = split(id, a, "-"); return a[2] }
function finding(sev, chk, det) { print sev "\t" chk "\t" det }
# etiqueta [concluida] (4.538): ERROR em demanda já entregue — o PLAN está Done. A severidade
# NÃO muda (o fecho de demanda nova continua reprovando); o leitor separa pela etiqueta.
function fechp(p) { return (p != "" && status[p] ~ /^Done/) ? " [concluida]" : "" }
function fechs(sp,   j, n) {
  n = 0
  for (j = 1; j <= SRN; j++) if (SRT[j] == sp) { if (status[SRF[j]] !~ /^Done/) return ""; n++ }
  return n > 0 ? " [concluida]" : ""
}
function scope_of(f) {
  if (match(f, /PLAN-[0-9]+/)) return substr(f, RSTART + 5, RLENGTH - 5)
  if (match(f, /TASK-[0-9]+/)) return substr(f, RSTART + 5, RLENGTH - 5)
  return ""
}
function inplan(f,   s) {
  if (PLANF == "") return 1
  s = scope_of(f)
  return (s == "" || s + 0 == PLANF + 0)
}
# degradação [parse]: campo não-parseável que alimenta um check de ausência rebaixa o
# achado para WARNING — a promessa "irreconhecível nunca vira ERROR" vale ponta a ponta
function sev_abs(base, p, kind,   m) {
  m = mmm(p) + 0
  if (kind == "cov"  && ((m in pdeg) || (m in rdeg))) return "parse"
  if (kind == "comp" && ((m in pdeg) || (m in cdeg))) return "parse"
  return base
}
function ssortidx(arr, n,   i, j, t) {
  for (i = 2; i <= n; i++)
    for (j = i; j > 1 && arr[j] < arr[j-1]; j--) { t = arr[j]; arr[j] = arr[j-1]; arr[j-1] = t }
}

$1 == "warn" {
  finding("WARNING", "nao-parseavel", $3 " campo \"" $4 "\": " $5)
  m = scope_of($3)
  if (m != "") {
    if ($4 == "FRs cobertos" || $4 == "NFRs cobertos") pdeg[m + 0] = 1
    if ($4 == "Realiza (FRs)")                         rdeg[m + 0] = 1
    if ($4 == "Realiza")                               cdeg[m + 0] = 1
  }
  next
}

$1 == "node" {
  type = $2; id = $3; f = $4
  cnt[type SUBSEP id]++
  if (cnt[type, id] == 1) { NN++; NTY[NN] = type; NID[NN] = id }
  nfiles[type, id] = ((type, id) in nfiles ? nfiles[type, id] ", " f : f)
  exist[id] = 1
  nodefile[id] = f
  if ($5 != "") {
    if (match($5, /wave=[0-9]+/)) wave[id] = substr($5, RSTART + 5, RLENGTH - 5)
    if (index($5, "status=") > 0) {
      st = substr($5, index($5, "status=") + 7)
      sub(/ (tipo|crit|verif|metrica|verd)=.*$/, "", st)
      status[id] = st
    }
    if (match($5, /closure=1/)) tclos[id] = 1
    if (match($5, /crit=[0-9]+/)) bcrit[id] = substr($5, RSTART + 5, RLENGTH - 5)
    if (match($5, /verif=1/)) fverif[id] = 1
    if (match($5, /metrica=1/)) smetr[id] = 1
    if (match($5, /verd=1/)) sverd[id] = 1
  }
  if (type == "TASK")  { TKN++; TK[TKN] = id }
  if (type == "COMP")  { CPN++; CP[CPN] = id }
  if (type == "PLAN")  { planbymmm[mmm(id)] = id }
  if (type == "BRIEF") { BFN++; BF[BFN] = id }
  if (type == "FEAT")  { FTN++; FT[FTN] = id }
  next
}
$1 == "edge" {
  EN++; ET[EN] = $2; EF[EN] = $3; ETO[EN] = $4; EL[EN] = $5
  if ($2 == "task-dep")      { td[$3 SUBSEP $4] = $5 }
  if ($2 == "blocks")        { bl[$3 SUBSEP $4] = $5 }
  if ($2 == "spec-ref")      { SRN++; SRF[SRN] = $3; SRT[SRN] = $4 }
  if ($2 == "belongs-to")    { belongs[$3] = $4 }
  if ($2 == "task-brief")    { tbrief[$3] = $4 }
  if ($2 == "plan-covers")   { pcov[$3 SUBSEP $4] = 1 }
  if ($2 == "realiza")       { RZN++; RZF[RZN] = $3; RZT[RZN] = $4 }
  if ($2 == "comp-realiza")  { CRN++; CRF[CRN] = $3; CRT[CRN] = $4 }
  if ($2 == "ac-covers")     { ACN++; ACF[ACN] = $3; ACT[ACN] = $4 }
  if ($2 == "covers-ac")     { covac[$3 SUBSEP $4] = 1 }
  if ($2 == "declares-feat") { dfn[$3]++; df[$3 SUBSEP $4] = 1; DFN++; DFF[DFN] = $3; DFT[DFN] = $4 }
  if ($2 == "feat-primaria") { fprim[$3] = $4 }
  if ($2 == "feat-of")       { featof[$3] = $4 }
  next
}
$1 == "index-wave"  { IWN++; IWM[IWN] = $2; IWT[IWN] = $3; IWW[IWN] = $4; IWF[IWN] = $5; idxseen[$2] = 1; next }

END {
  planside["spec-ref"] = 1;  planside["plan-covers"] = 1
  planside["comp-realiza"] = 1; planside["comp-dep"] = 1
  planside["ac-covers"] = 1; planside["feat-of"] = 1

  # planof(task): belongs-to quando existe, senão MMM do ID
  for (i = 1; i <= TKN; i++) {
    t = TK[i]
    p = (t in belongs) ? belongs[t] : ""
    if (p == "" && (mmm(t) in planbymmm)) p = planbymmm[mmm(t)]
    planof[t] = p
  }

  # ---- id-duplicado (todo stage) ----
  for (i = 1; i <= NN; i++) {
    if (cnt[NTY[i], NID[i]] > 1)
      finding("ERROR", "id-duplicado", NID[i] " declarado " cnt[NTY[i], NID[i]] "x (" nfiles[NTY[i], NID[i]] ")")
  }

  # ---- brief-sem-criterio / task-ancora-dupla (todo stage — 4.86) ----
  for (i = 1; i <= BFN; i++) {
    if (!inplan(nodefile[BF[i]])) continue
    if (bcrit[BF[i]] == "0")
      finding("WARNING", "brief-sem-criterio", BF[i] " sem heading \"## Criterio de aceite\" (" nodefile[BF[i]] ")")
  }
  for (i = 1; i <= TKN; i++) {
    t = TK[i]
    if (!inplan(nodefile[t])) continue
    if ((t in belongs) && (t in tbrief))
      finding("ERROR", "task-ancora-dupla", t ": Pertence a " belongs[t] " e Brief " tbrief[t] " simultaneos (ancora exclusiva)")
  }

  # ---- feat-sem-verificacao (todo stage — 4.90) ----
  # FEAT com 1+ TASK declarante, todas Done, sem linha **Verificacao...**: sob o heading.
  # TASK nao-parseavel sem status derruba o "todas Done" — o check degrada em silencio
  # na direcao segura (nao inventa ERROR). SPEC Done = acervo legado -> WARNING [legacy].
  for (i = 1; i <= FTN; i++) {
    ft = FT[i]
    fn = 0; alldone = 1
    for (j = 1; j <= DFN; j++) {
      if (DFT[j] == ft) { fn++; if (status[DFF[j]] != "Done") alldone = 0 }
    }
    if (fn == 0 || !alldone) continue
    if (fverif[ft]) continue
    det = ft ": todas as " fn " TASK(s) Done e sem linha de verificacao do gate 9 sob o heading (" nodefile[ft] ")"
    if (status["SPEC-" mmm(ft)] == "Done")
      finding("WARNING", "feat-sem-verificacao", det " [legacy]")
    else
      finding("ERROR", "feat-sem-verificacao", det fechs("SPEC-" mmm(ft)))
  }

  # ---- fr-sem-ac (todo stage — 4.153) ----
  # FR declarado na SPEC sem nenhum AC que o cubra (aresta ac-covers). E o lado
  # interno da verificabilidade (o fr-sem-task/ac-sem-task olham TASK, nao a SPEC).
  # SPEC Done = acervo legado -> WARNING [legacy].
  for (i = 1; i <= NN; i++) {
    if (NTY[i] != "FR") continue
    fr = NID[i]
    hit = 0
    for (j = 1; j <= ACN; j++) if (ACT[j] == fr) { hit = 1; break }
    if (hit) continue
    det = fr " sem nenhum AC que o cubra na SPEC (" nodefile[fr] ")"
    if (status["SPEC-" mmm(fr)] == "Done") finding("WARNING", "fr-sem-ac", det " [legacy]")
    else finding("ERROR", "fr-sem-ac", det fechs("SPEC-" mmm(fr)))
  }

  # ---- metrica-sem-veredito (todo stage — 4.99) ----
  # SPEC no regime da fonte declarada (linha **Fonte de medicao**:), entregue
  # (>=1 PLAN Done que a referencia) e ainda sem linha **Veredito de metrica**:.
  # SPEC sem a linha de fonte fica fora — acervo pre-4.99 nao gera ruido. INFO:
  # lembrete vivo ate o loop fechar, nunca reprova (exit code intacto).
  for (i = 1; i <= NN; i++) {
    if (NTY[i] != "SPEC") continue
    id = NID[i]
    if (!(id in smetr)) continue
    if (id in sverd) continue
    delivered = 0
    for (j = 1; j <= SRN; j++)
      if (SRT[j] == id && status[SRF[j]] ~ /^Done/) delivered = 1
    if (!delivered) continue
    finding("INFO", "metrica-sem-veredito", id ": fonte de medicao declarada, PLAN entregue e sem linha **Veredito de metrica**: (" nodefile[id] ")")
  }

  # ---- ref-quebrada ----
  for (i = 1; i <= EN; i++) {
    if (STAGE == "plan" && !(ET[i] in planside)) continue
    if (!inplan(EL[i])) continue
    if (!(ETO[i] in exist))
      finding("ERROR", "ref-quebrada", EF[i] " -> " ETO[i] " nao existe no slug (" ET[i] ", " EL[i] ")" ((EF[i] in planof) ? fechp(planof[EF[i]]) : ""))
  }

  # ---- ciclo-comp (Kahn sobre comp-dep) ----
  cyc("comp-dep", "ciclo-comp")

  if (STAGE != "plan") {
    # ---- ciclo-task ----
    cyc("task-dep", "ciclo-task")

    # ---- wave-incoerente ----
    for (k in td) {
      split(k, kk, SUBSEP); t = kk[1]; d = kk[2]
      if (!inplan(nodefile[t])) continue
      if (!(t in exist) || !(d in exist)) continue
      if (planof[t] != planof[d] || planof[t] == "") continue
      if (!(t in wave) || !(d in wave)) continue
      if (wave[t] + 0 <= wave[d] + 0) {
        det = t " (wave " wave[t] ") depende de " d " (wave " wave[d] ")"
        if (status[t] == "Done") finding("WARNING", "wave-incoerente", det " [legacy]")
        else finding("ERROR", "wave-incoerente", det)
      }
    }

    # ---- status-vs-closure (4.131) ----
    # closure preenchida (Data conclusao/Commit SHA) com Status do cabecalho != Done:
    # a TASK foi fechada mas o campo que todo mundo le ficou para tras (caso real:
    # 5 TASKs com status errado por 7 waves — so o sync do tracker viu). WARNING:
    # nunca reprova — TASK no meio da propria closure e estado transitorio legitimo.
    for (i = 1; i <= TKN; i++) {
      t = TK[i]
      if (!inplan(nodefile[t])) continue
      if (!(t in tclos)) continue
      if (status[t] != "Done")
        finding("WARNING", "status-vs-closure", t ": closure preenchida (Data conclusao/Commit SHA) mas Status \"" status[t] "\" (" nodefile[t] ")")
    }

    # ---- plan-status-vs-tasks (4.153) ----
    # PLAN promovido a Done com TASK dele ainda aberta: a promocao correu na frente
    # da execucao (irmao PLAN-level do status-vs-closure). TASK sem status parseavel
    # nao conta como aberta — degrada na direcao segura, nunca inventa achado.
    for (i = 1; i <= NN; i++) {
      if (NTY[i] != "PLAN") continue
      p = NID[i]
      if (status[p] !~ /^Done/) continue
      if (PLANF != "" && mmm(p) + 0 != PLANF + 0) continue
      open = 0; ex = ""
      for (j = 1; j <= TKN; j++) {
        t = TK[j]
        if (planof[t] != p) continue
        if (status[t] == "" || status[t] == "Done") continue
        open++
        ex = (ex == "" ? t : ex ", " t)
      }
      if (open > 0)
        finding("WARNING", "plan-status-vs-tasks", p " com Status Done e " open " TASK(s) aberta(s): " ex)
    }

    # ---- fr-sem-task / ac-sem-task ----
    for (k in pcov) {
      split(k, kk, SUBSEP); p = kk[1]; fr = kk[2]
      if (fr !~ /^FR-/) continue
      if (!(fr in exist)) continue
      if (PLANF != "" && mmm(p) + 0 != PLANF + 0) continue
      hit = 0
      for (i = 1; i <= RZN; i++) if (RZT[i] == fr && planof[RZF[i]] == p) { hit = 1; break }
      if (!hit) {
        det = fr " coberto por " p " sem TASK que o realize"
        if (status[p] == "Done") finding("WARNING", "fr-sem-task", det " [legacy]")
        else if (sev_abs("ERROR", p, "cov") == "parse") finding("WARNING", "fr-sem-task", det " [parse]")
        else finding("ERROR", "fr-sem-task", det)
      }
    }
    for (i = 1; i <= ACN; i++) {
      ac = ACF[i]; fr = ACT[i]
      if (fr !~ /^FR-/) continue
      for (j = 1; j <= NN; j++) if (NTY[j] == "PLAN") {
        p = NID[j]
        if (!((p SUBSEP fr) in pcov)) continue
        if (PLANF != "" && mmm(p) + 0 != PLANF + 0) continue
        hit = 0
        for (x = 1; x <= TKN; x++) if (planof[TK[x]] == p && ((TK[x] SUBSEP ac) in covac)) { hit = 1; break }
        if (!hit) {
          det = ac " (cobre " fr ", " p ") sem TASK que o cubra em criterio ou roteiro"
          if (status[p] == "Done") finding("WARNING", "ac-sem-task", det " [legacy]")
          else if (sev_abs("ERROR", p, "cov") == "parse") finding("WARNING", "ac-sem-task", det " [parse]")
          else finding("ERROR", "ac-sem-task", det)
        }
      }
    }

    # ---- realiza-fora-cobertura ----
    for (i = 1; i <= RZN; i++) {
      t = RZF[i]; fr = RZT[i]
      if (!inplan(nodefile[t])) continue
      if (!(fr in exist)) continue
      p = planof[t]
      if (p == "" || !(p in exist)) continue
      if (!((p SUBSEP fr) in pcov)) {
        det = t " realiza " fr " que " p " nao cobre"
        if (sev_abs("ERROR", p, "cov") == "parse") finding("WARNING", "realiza-fora-cobertura", det " [parse]")
        else finding("ERROR", "realiza-fora-cobertura", det fechp(p))
      }
    }

    # ---- feat-divergente ----
    for (i = 1; i <= TKN; i++) {
      t = TK[i]
      if (!inplan(nodefile[t])) continue
      dn = 0; delete want
      for (j = 1; j <= RZN; j++) if (RZF[j] == t && (RZT[j] in featof)) want[featof[RZT[j]]] = 1
      for (w in want) dn++
      if (dn == 0) continue
      if (!(t in dfn)) continue
      bad = ""
      for (j = 1; j <= DFN; j++) if (DFF[j] == t && !(DFT[j] in want)) bad = bad (bad == "" ? "" : ", ") DFT[j]
      miss = ""
      for (w in want) if (!((t SUBSEP w) in df)) miss = miss (miss == "" ? "" : ", ") w
      if (bad != "" || miss != "") {
        det = t ": Funcionalidade declarada diverge do derivado"
        if (bad != "")  det = det " (sobrando: " bad ")"
        if (miss != "") det = det " (faltando: " miss ")"
        finding("ERROR", "feat-divergente", det)
      } else if ((t in fprim) && !(fprim[t] in want)) {
        finding("ERROR", "feat-divergente", t ": primaria " fprim[t] " fora do conjunto derivado")
      }
    }

    # ---- dep-bloqueia-assimetrica ----
    for (k in td) {
      split(k, kk, SUBSEP); a = kk[1]; b = kk[2]
      if (!inplan(nodefile[a])) continue
      # quem deveria declarar Bloqueia é TASK Done de outro PLAN → reeditar artefato
      # entregue para calar o aviso seria pior que a assimetria: suprime
      if (status[b] == "Done" && mmm(b) != mmm(a)) continue
      if (!((b SUBSEP a) in bl))
        finding("WARNING", "dep-bloqueia-assimetrica", a " depende de " b " sem " b " declarar Bloqueia " a)
    }
    for (k in bl) {
      split(k, kk, SUBSEP); b = kk[1]; a = kk[2]
      if (!inplan(nodefile[b])) continue
      if (status[a] == "Done" && mmm(a) != mmm(b)) continue
      if (!((a SUBSEP b) in td))
        finding("WARNING", "dep-bloqueia-assimetrica", b " bloqueia " a " sem " a " declarar Depende de " b)
    }

    # ---- pertence-vs-arquivo ----
    for (i = 1; i <= TKN; i++) {
      t = TK[i]
      if (!inplan(nodefile[t])) continue
      fm = ""
      if (match(nodefile[t], /TASK-[0-9]+/)) fm = substr(nodefile[t], RSTART + 5, RLENGTH - 5)
      if (fm != "" && fm != mmm(t))
        finding("ERROR", "pertence-vs-arquivo", t ": MMM do arquivo (" fm ") difere do ID (" nodefile[t] ")")
      if ((t in belongs) && mmm(belongs[t]) != mmm(t))
        finding("ERROR", "pertence-vs-arquivo", t ": Pertence a " belongs[t] " difere do MMM do ID")
      if ((t in tbrief) && mmm(tbrief[t]) != mmm(t))
        finding("ERROR", "pertence-vs-arquivo", t ": Brief " tbrief[t] " difere do MMM do ID")
    }

    # ---- index-desatualizado ----
    for (i = 1; i <= IWN; i++) {
      if (PLANF != "" && IWM[i] + 0 != PLANF + 0) continue
      t = IWT[i]
      if (!(t in exist))
        finding("WARNING", "index-desatualizado", IWF[i] ": lista " t " que nao existe")
      else if ((t in wave) && wave[t] != IWW[i])
        finding("WARNING", "index-desatualizado", IWF[i] ": " t " em Wave " IWW[i] " mas o arquivo declara wave " wave[t])
    }
  }

  # ---- fr-sem-comp (FR coberto pelo PLAN sem COMP dele que o realize — 4.409) ----
  # A aresta FR<->COMP vem de **Realiza** do COMP; §7 deixou de existir como fonte.
  for (k in pcov) {
    split(k, kk, SUBSEP); p = kk[1]; fr = kk[2]
    if (fr !~ /^FR-/) continue
    if (!(fr in exist)) continue
    if (PLANF != "" && mmm(p) + 0 != PLANF + 0) continue
    hit = 0
    for (i = 1; i <= CRN; i++) if (CRT[i] == fr && mmm(CRF[i]) == mmm(p)) { hit = 1; break }
    if (!hit) {
      det = fr " coberto por " p " sem COMP que o realize (**Realiza** de nenhum COMP do PLAN)"
      if (status[p] == "Done") finding("WARNING", "fr-sem-comp", det " [legacy]")
      else if (sev_abs("ERROR", p, "comp") == "parse") finding("WARNING", "fr-sem-comp", det " [parse]")
      else finding("ERROR", "fr-sem-comp", det)
    }
  }

  # ---- comp-realiza-fora-cobertura / comp-sem-fr (todo stage — 4.409) ----
  for (i = 1; i <= CRN; i++) {
    comp = CRF[i]; fr = CRT[i]
    if (!inplan(nodefile[comp])) continue
    if (!(fr in exist)) continue
    p = (mmm(comp) in planbymmm) ? planbymmm[mmm(comp)] : ""
    if (p == "") continue
    if (!((p SUBSEP fr) in pcov)) {
      det = comp " realiza " fr " mas " p " nao o cobre"
      if (sev_abs("ERROR", p, "cov") == "parse") finding("WARNING", "comp-realiza-fora-cobertura", det " [parse]")
      else finding("ERROR", "comp-realiza-fora-cobertura", det fechp(p))
    }
  }
  for (i = 1; i <= CPN; i++) {
    if (!inplan(nodefile[CP[i]])) continue
    hit = 0
    for (j = 1; j <= CRN; j++) if (CRF[j] == CP[i]) { hit = 1; break }
    if (!hit)
      finding("WARNING", "comp-sem-fr", CP[i] " sem **Realiza** preenchido (nenhum FR/NFR realizado)")
  }
}

# Kahn: detecta ciclo no tipo de aresta et; reporta um ciclo concreto por componente
function cyc(et, chk,   i, n, ids, indeg, succ, nsucc, changed, rem, remn, j, k, path, pn, cur, seenw, out, t, closed) {
  n = 0
  for (i = 1; i <= EN; i++) {
    if (ET[i] != et) continue
    if (PLANF != "" && !inplan(EL[i])) continue
    if (!(EF[i] in exist) || !(ETO[i] in exist)) continue
    nsucc[EF[i]]++; succ[EF[i], nsucc[EF[i]]] = ETO[i]
    indeg[ETO[i]]++
    if (!(EF[i] in ids)) { ids[EF[i]] = 1; n++ }
    if (!(ETO[i] in ids)) { ids[ETO[i]] = 1; n++ }
  }
  changed = 1
  while (changed) {
    changed = 0
    for (k in ids) {
      if (ids[k] == 1 && (!(k in indeg) || indeg[k] == 0)) {
        ids[k] = 0; changed = 1
        for (j = 1; j <= nsucc[k]; j++) indeg[succ[k, j]]--
      }
    }
  }
  remn = 0
  for (k in ids) if (ids[k] == 1) { remn++; rem[remn] = k }
  if (remn == 0) return
  ssortidx(rem, remn)
  for (i = 1; i <= remn; i++) {
    cur = rem[i]
    if (cur in seenw) continue
    pn = 0; delete path
    closed = 0
    # a caminhada só reporta quando FECHA um ciclo — nó que sobrou no peeling por ser
    # alcançado por um ciclo (sem participar dele) termina em dead-end e não é finding
    while (1) {
      path[cur] = ++pn; seenw[cur] = 1
      t = ""
      for (j = 1; j <= nsucc[cur]; j++) {
        k = succ[cur, j]
        if (ids[k] == 1 && (t == "" || k < t)) t = k
      }
      if (t == "") break
      if (t in path) { closed = 1; cur = t; break }
      cur = t
    }
    if (closed) {
      out = cur
      # reconstruir na ordem do caminho a partir do ponto onde o ciclo fecha
      for (j = path[cur] + 1; j <= pn; j++)
        for (k in path) if (path[k] == j) out = out " -> " k
      out = out " -> " cur
      finding("ERROR", chk, out)
    }
  }
}
AWK

awk -v STAGE="$STAGE" -v PLANF="$PLANF" -f "$TMP/check.awk" "$TMP/graph.tsv" > "$TMP/findings.txt" || die2 "verificação falhou."
sort "$TMP/findings.txt"
if grep -q '^ERROR' "$TMP/findings.txt"; then exit 1; fi
exit 0
