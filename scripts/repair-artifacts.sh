#!/usr/bin/env bash
# repair-artifacts.sh — saneia a FORMA de artefatos SDD escritos fora do contrato (decisão 4.530).
#
# Conserta só o que tem resposta única; o resto sai listado, nunca adivinhado. As réguas
# têm dono e este script só as aplica: sintaxe de campo de aresta — graph-contract.md §1;
# vocabulário de Status por artefato e por sabor de BRIEF — index-contract.md.
#
# Uso: repair-artifacts.sh <dir-do-slug> [--apply] [--force] [--allow-dirty]
#      repair-artifacts.sh --all <dir-do-docsRoot> [--apply] [--force] [--allow-dirty]
#
#   (sem --apply)  só relata o que mudaria — nada é escrito (--dry-run é aceito, mesmo efeito)
#   --apply        grava. Linha HOLD em dois casos: (a) diretório com mudança não commitada
#                  ou fora de git — nada é gravado no slug (o git é o desfazer:
#                  `git checkout -- <dir>`); (b) o conserto dos campos de aresta faria o
#                  `graph.sh --check` acusar ERROR que antes não acusava (campo que volta a
#                  ser lido deixa de esconder defeito real) — os Status são gravados, as
#                  arestas do slug não
#   --force        grava as arestas mesmo revelando ERROR (linhas REVEALED)
#   --allow-dirty  grava mesmo com mudança não commitada ou fora de git
#
# Classes (coluna 2 das linhas FIX):
#   aresta-lista    campo de aresta com faixa (`FR-001-001..005`, `FR-001-001 a FR-001-005`),
#                   barra (`COMP-001-001/002`), `;` ou ` e ` no lugar da vírgula, ponto final
#                   ou travessão sozinho → lista de IDs por vírgula (ou `nenhuma`). Só quando
#                   TODO token é ID (anotação entre parênteses depois do ID fica) e todo ID
#                   que a expansão cria existe no slug
#   status-negrito  `Status:` sem negrito no cabeçalho → `**Status**:`
#   status-sufixo   `**Status**: <valor do enum> (…)` ou `— …` → valor nu; o sufixo vai para a
#                   linha `**Observação do status**:` logo abaixo. `Done (…)` de SPEC/PLAN não
#                   é tocado: tirar o sufixo seria promover (ato do Diretor)
#   status-sabor    BRIEF avulso com vocabulário do pareado: `Aceito` → `Concluído`;
#                   `Emitido` → `Concluído` quando há prova de fecho (SHA do commit no
#                   `## Execução`, ou 1+ TASK ancorada no brief e todas Done), senão
#                   `Aberto`. TASK `Concluída`/`Concluído` → `Done`
#
# Saída (TSV, ordem estável):
#   FIX<TAB>classe<TAB>arquivo:linha<TAB>antes<TAB>depois     (WOULD no lugar de FIX sem --apply)
#   LEFT<TAB>check<TAB>detalhe          o que o grafo/lint ainda acusa de forma — pede juízo
#                                       (`status-frontmatter`: cabeçalho em frontmatter YAML)
#   DELTA<TAB>slug<TAB>grafo antes E/W/I<TAB>depois E/W/I
#   REVEALED<TAB>slug<TAB>check<TAB>detalhe   ERROR que o campo ilegível escondia
#   HOLD<TAB>slug<TAB>motivo            --apply recusado neste slug
#   NEXT<TAB>slug<TAB>comando           passo seguinte (INDEX espelha o Status que mudou)
# Exit: 0 ok · 2 uso incorreto · 3 algum slug ficou em HOLD.
# Lê e escreve só specs/ plans/ tasks/ briefs/ do slug; legacy/, origin/ e INDEX nunca.
# Bash 3.2 + awk POSIX.

set -u
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_PREFIX
LC_ALL=C
export LC_ALL

HERE="$(cd "$(dirname "$0")" && pwd)"
die2() { echo "ERRO: $*" >&2; exit 2; }
usage() { sed -n '2,19p' "$0" | sed 's/^# \{0,1\}//'; }

APPLY=0; FORCE=0; DIRTY=0; ALL=0; TARGET=""
while [ $# -gt 0 ]; do
  case "$1" in
    --apply) APPLY=1 ;;
    --dry-run) APPLY=0 ;;
    --force) FORCE=1 ;;
    --allow-dirty) DIRTY=1 ;;
    --all) ALL=1 ;;
    -h|--help) usage; exit 0 ;;
    -*) die2 "opção desconhecida: $1 (use --help)" ;;
    *) [ -z "$TARGET" ] || die2 "apenas um diretório por vez."; TARGET="$1" ;;
  esac
  shift
done
[ -n "$TARGET" ] || { usage >&2; exit 2; }
[ -d "$TARGET" ] || die2 "diretório não existe: $TARGET"
TARGET="$(cd "$TARGET" && pwd)"

TMP="$(mktemp -d "${TMPDIR:-/tmp}/keelson-repair.XXXXXX")" || die2 "mktemp falhou"
trap 'rm -rf "$TMP"' EXIT

cat > "$TMP/fix.awk" <<'AWK'
function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
function bare(s) { gsub(/\*/, "", s); gsub(/`/, "", s); return trim(s) }
function isid(s) { return s ~ /^[A-Z]+-[0-9]+(-[0-9]+)?$/ }
function pad(n, w,   s) { s = n ""; while (length(s) < w) s = "0" s; return s }
function report(cls, before, after) {
  gsub(/\t/, " ", before); gsub(/\t/, " ", after)
  printf "FIX\t%s\t%s:%d\t%s\t%s\n", cls, REL, FNR, before, after > REPORT
}
# expande "PFX-NNN-AAA<sep>BBB" (faixa) — devolve lista ou "" se não for faixa válida/existente
function expand_range(core,   p, seplen, left, right, pre, a, b, w, i, out, id) {
  seplen = 0
  if ((p = index(core, "..")) > 0) seplen = 2
  else if (match(core, /[ ]+(a|at\303\251)[ ]+/)) { p = RSTART; seplen = RLENGTH }
  else if (match(core, /[ ]*(\342\200\223|\342\200\224)[ ]*/)) { p = RSTART; seplen = RLENGTH }
  if (seplen == 0) return ""
  left = trim(substr(core, 1, p - 1)); right = trim(substr(core, p + seplen))
  if (left !~ /^[A-Z]+-[0-9]+-[0-9]+$/) return ""
  match(left, /[0-9]+$/); pre = substr(left, 1, RSTART - 1); a = substr(left, RSTART); w = length(a)
  if (right ~ /^[0-9]+$/) b = right
  else if (index(right, pre) == 1 && substr(right, length(pre) + 1) ~ /^[0-9]+$/) b = substr(right, length(pre) + 1)
  else return ""
  if (b + 0 <= a + 0 || b - a > 200) return ""
  out = ""
  for (i = a + 0; i <= b + 0; i++) {
    id = pre pad(i, w)
    if (!(id in IDS)) return ""
    out = out (out == "" ? "" : ", ") id
  }
  return out
}
# expande "PFX-NNN-AAA/BBB/CCC" ou "ID/ID" (barra)
function expand_slash(core,   n, arr, i, pre, out, id) {
  n = split(core, arr, "/")
  if (n < 2) return ""
  arr[1] = trim(arr[1])
  if (arr[1] !~ /^[A-Z]+-[0-9]+-[0-9]+$/) return ""
  match(arr[1], /[0-9]+$/); pre = substr(arr[1], 1, RSTART - 1)
  out = arr[1]
  if (!(arr[1] in IDS)) return ""
  for (i = 2; i <= n; i++) {
    arr[i] = trim(arr[i])
    if (arr[i] ~ /^[0-9]+$/) id = pre arr[i]
    else if (isid(arr[i])) id = arr[i]
    else return ""
    if (!(id in IDS)) return ""
    out = out ", " id
  }
  return out
}
# o grafo já lê este valor? (mesma régua do parselist do graph.sh: vírgula, ID, anotação)
function parseable(val,   n, arr, i, t) {
  n = split(val, arr, ",")
  for (i = 1; i <= n; i++) {
    t = bare(arr[i]); sub(/[ \t.;]+$/, "", t)
    sub(/[ \t]*\([^)]*\)$/, "", t); t = bare(t); sub(/[ \t.;]+$/, "", t)
    if (t == "") continue
    if (!isid(t)) return 0
  }
  return 1
}
# devolve a lista canônica, ou "\001" quando o valor não tem resposta única
function canon(val,   v, n, arr, i, t, core, ann, out, x, low) {
  v = trim(val)
  if (v == "\342\200\224" || v == "\342\200\223") return "nenhuma"
  low = tolower(bare(v)); sub(/[ \t.;]+$/, "", low)
  if (v == "" || low == "nenhuma" || low == "nenhum" || low == "-" || low == "n/a") return v
  if (parseable(v)) return v
  sub(/[ \t]*\.$/, "", v)
  sub(/[ \t]*\(todos\)$/, "", v)
  gsub(/;/, ",", v)
  # " e " só vira vírgula entre dois IDs
  while (match(v, /[0-9`*] e [`*]*[A-Z]+-[0-9]/)) v = substr(v, 1, RSTART) "," substr(v, RSTART + 3)
  n = split(v, arr, ",")
  out = ""
  for (i = 1; i <= n; i++) {
    t = trim(arr[i])
    if (t == "") continue
    core = t; ann = ""
    if (match(core, /[ \t]*\([^)]*\)$/)) { ann = substr(core, RSTART); core = substr(core, 1, RSTART - 1) }
    core = bare(core); sub(/[ \t.]+$/, "", core)
    if (isid(core)) x = t
    else if (ann != "") return "\001"
    else {
      x = expand_range(core)
      if (x == "") x = expand_slash(core)
      if (x == "") return "\001"
    }
    out = out (out == "" ? "" : ", ") x
  }
  if (out == "") return "\001"
  return out
}
function inenum(v) { return (index(ENUM, "|" v "|") > 0) }
BEGIN {
  while ((getline l < IDFILE) > 0) IDS[l] = 1
  while ((getline l < WARNFILE) > 0) WARNF[l] = 1
  header = 1; stdone = 0
  if (KIND == "spec" || KIND == "plan") ENUM = "|Draft|Review|Approved|Done|"
  else if (KIND == "task") ENUM = "|Todo|In Progress|Done|Blocked|"
  else if (KIND == "avulso") ENUM = "|Aberto|Conclu\303\255do|"
  else if (KIND == "epico") ENUM = "|Emitido|em execu\303\247\303\243o|conclu\303\255do|"
  else ENUM = "|rascunho|aguardando-produto|pronto|Emitido|Aceito|Vetado|"
}
{
  line = $0
  if (line ~ /^## /) header = 0
  # frontmatter YAML: cabeçalho fora do esqueleto — negritar ali corromperia o bloco
  if (FNR == 1 && line ~ /^---[ \t]*$/) { infm = 1; print line; next }
  if (infm) {
    if (line ~ /^---[ \t]*$/) infm = 0
    else if (line ~ /^[Ss]tatus[ \t]*:/) printf "LEFT\tstatus-frontmatter\t%s:%d cabe\303\247alho em frontmatter YAML \342\200\224 o Status n\303\243o \303\251 lido; reescreva o cabe\303\247alho no esqueleto do contrato\n", REL, FNR > REPORT
    print line; next
  }

  # ---- Status do cabeçalho (só a 1ª ocorrência, antes do 1º "## ") ----
  if (MODE != "aresta" && header && !stdone && line ~ /^(\*\*[Ss]tatus\*\*|[Ss]tatus)[ \t]*:/) {
    stdone = 1
    bold = (line ~ /^\*\*/)
    rest = substr(line, index(line, ":") + 1)
    tail = ""
    p = index(rest, " \302\267 **"); if (p > 0) { tail = substr(rest, p); rest = substr(rest, 1, p - 1) }
    val = trim(rest); base = val; suf = ""
    if (match(val, /[ \t]+\(.*\)[ \t]*$/)) { base = trim(substr(val, 1, RSTART - 1)); suf = trim(substr(val, RSTART)) }
    else if (match(val, /[ \t]+(\342\200\224|\342\200\223|-)[ \t]+/)) { base = trim(substr(val, 1, RSTART - 1)); suf = trim(substr(val, RSTART + RLENGTH)) }
    if (suf ~ /^\(.*\)$/) suf = substr(suf, 2, length(suf) - 2)
    nb = base; cls = ""
    if (KIND == "avulso" && base == "Aceito") { nb = "Conclu\303\255do"; cls = "status-sabor" }
    else if (KIND == "avulso" && base == "Emitido") { nb = (HASSHA == "1") ? "Conclu\303\255do" : "Aberto"; cls = "status-sabor" }
    else if (KIND == "task" && (base == "Conclu\303\255da" || base == "Conclu\303\255do")) { nb = "Done"; cls = "status-sabor" }
    ok = inenum(nb)
    # Done com sufixo em SPEC/PLAN: tirar o sufixo seria promover — não toca
    if (ok && suf != "" && (KIND == "spec" || KIND == "plan") && nb == "Done") ok = 0
    if (ok && (!bold || suf != "" || nb != base)) {
      new = "**Status**: " nb tail
      if (cls == "") cls = (suf != "") ? "status-sufixo" : "status-negrito"
      report(cls, line, new)
      print new
      if (suf != "") print "**Observa\303\247\303\243o do status**: " suf
      next
    }
    print line; next
  }

  # ---- campo de aresta "**Campo**: valor" que o grafo acusou neste arquivo ----
  if (MODE != "status" && match(line, /^(- )?\*\*[^*]+\*\*[ \t]*:/)) {
    lab = substr(line, RSTART, RLENGTH)
    field = lab; sub(/^(- )?\*\*/, "", field); sub(/\*\*[ \t]*:$/, "", field)
    if (field in WARNF) {
      val = substr(line, RLENGTH + 1)
      c = canon(val)
      if (c != "\001" && c != trim(val)) {
        new = lab " " c
        report("aresta-lista", line, new)
        print new; next
      }
    }
  }
  # ---- "(cobre …)" do AC ----
  if (MODE != "status" && ("cobre" in WARNF) && line ~ /^- \*\*AC-/ && match(line, /\(cobre [^)]*\)/)) {
    s = RSTART; e = RLENGTH
    inner = substr(line, s + 7, e - 8)
    c = canon(inner)
    if (c != "\001" && c != trim(inner)) {
      new = substr(line, 1, s - 1) "(cobre " c ")" substr(line, s + e)
      report("aresta-lista", line, new)
      print new; next
    }
  }
  print line
}
AWK

counts() { awk -F'\t' '$1=="ERROR"{e++} $1=="WARNING"{w++} $1=="INFO"{i++} END{printf "%d/%d/%d", e, w, i}'; }

HELD=0
repair_slug() { # $1 = dir do slug
  sdir="$1"; slug="$(basename "$sdir")"
  work="$TMP/w/$slug"; rm -rf "$TMP/w"; mkdir -p "$work"
  found=0
  for sub in specs plans tasks briefs; do
    [ -d "$sdir/$sub" ] && { cp -R "$sdir/$sub" "$work/$sub"; found=1; }
  done
  [ "$found" = 1 ] || return 0
  [ -f "$sdir/INDEX.md" ] && cp "$sdir/INDEX.md" "$work/INDEX.md"

  bash "$HERE/graph.sh" "$sdir" --format=tsv > "$TMP/tsv" 2>/dev/null
  awk -F'\t' '$1=="node"{print $3}' "$TMP/tsv" > "$TMP/ids"
  bash "$HERE/graph.sh" "$sdir" --check > "$TMP/chk-before" 2>/dev/null
  before="$(counts < "$TMP/chk-before")"
  # avulso fechado pelas TASKs: 1+ TASK ancorada nele (`**Brief**:`) e todas Done
  awk -F'\t' '
    $1 == "node" && $2 == "BRIEF" { BF[$3] = $4 }
    $1 == "node" && $2 == "TASK" { D[$3] = ($5 ~ /(^| )status=(Done|Conclu)/) }
    $1 == "edge" && $2 == "task-brief" { T[$4]++; TB[$3] = $4 }
    END { for (t in TB) if (D[t]) OK[TB[t]]++; for (b in T) if (OK[b] == T[b] && (b in BF)) print BF[b] }
  ' "$TMP/tsv" > "$TMP/closed"

  build() { # $1 = MODE (all | status): monta $work consertado e $TMP/report
    rm -rf "$work"; mkdir -p "$work"; rm -f "$TMP/changed"
    for sub in specs plans tasks briefs; do [ -d "$sdir/$sub" ] && cp -R "$sdir/$sub" "$work/$sub"; done
    [ -f "$sdir/INDEX.md" ] && cp "$sdir/INDEX.md" "$work/INDEX.md"
    : > "$TMP/report"
  for sub in specs plans tasks briefs; do
    [ -d "$work/$sub" ] || continue
    for f in "$work/$sub"/*.md; do
      [ -f "$f" ] || continue
      b="$(basename "$f")"; rel="$sub/$b"; kind=""
      case "$sub/$b" in
        specs/SPEC-*) kind="spec" ;;
        plans/PLAN-*) kind="plan" ;;
        tasks/TASK-*-INDEX.md) continue ;;
        tasks/TASK-*) kind="task" ;;
        briefs/BRIEF-*-avulso.md) kind="avulso" ;;
        briefs/BRIEF-*-epic.md) kind="epico" ;;
        briefs/BRIEF-*) kind="formal" ;;
        *) continue ;;
      esac
      awk -F'\t' -v r="$rel" '$1=="warn" && $3==r {print $4}' "$TMP/tsv" | sort -u > "$TMP/warnf"
      hassha=0
      if [ "$kind" = "avulso" ]; then
        awk '/^## Execu/{x=1; next} /^## /{x=0} x && /\*\*Commit\*\*[ \t]*:[ \t]*`?[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]/{f=1} END{exit f?0:1}' "$f" && hassha=1
        grep -qxF "$rel" "$TMP/closed" && hassha=1
      fi
      awk -v REL="$rel" -v KIND="$kind" -v HASSHA="$hassha" -v MODE="$1" -v IDFILE="$TMP/ids" \
          -v WARNFILE="$TMP/warnf" -v REPORT="$TMP/rep1" -f "$TMP/fix.awk" "$f" > "$TMP/new" || continue
      if [ -s "$TMP/rep1" ]; then
        # prova: nenhuma aresta que a versão antiga declarava some (edge-diff, 4.117)
        if ! grep -q '^FIX' "$TMP/rep1"; then
          cat "$TMP/rep1" >> "$TMP/report"
        elif bash "$HERE/edge-diff.sh" "$TMP/new" --old "$f" 2>/dev/null | grep -q '^perdida'; then
          printf 'LEFT\taresta-perdida\t%s: o conserto perderia aresta — arquivo não tocado\n' "$rel" >> "$TMP/report"
        else
          cat "$TMP/rep1" >> "$TMP/report"; cp "$TMP/new" "$f"; printf '%s\n' "$rel" >> "$TMP/changed"
        fi
      fi
      rm -f "$TMP/rep1"
    done
  done

  }
  build all
  bash "$HERE/graph.sh" "$work" --check > "$TMP/chk-after" 2>/dev/null
  after="$(counts < "$TMP/chk-after")"
  # ERROR novo = linha ERROR que não existia antes (número de linha fora da comparação)
  errs() { awk -F'\t' '$1=="ERROR"' "$1" | sed 's/:[0-9][0-9]*//g' | sort -u; }
  errs "$TMP/chk-before" > "$TMP/e1"; errs "$TMP/chk-after" > "$TMP/e2"
  newerr="$(comm -13 "$TMP/e1" "$TMP/e2" | wc -l | tr -d ' ')"
  nfix="$(grep -c '^FIX' "$TMP/report" 2>/dev/null)"; nfix="${nfix:-0}"
  hold=""; partial=0
  if [ "$APPLY" = 1 ] && [ "$nfix" -gt 0 ]; then
    if [ "$DIRTY" = 0 ] && ! git -C "$sdir" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
      hold="fora de repositório git — sem desfazer; use --allow-dirty"
    elif [ "$DIRTY" = 0 ] && [ -n "$(git -C "$sdir" status --porcelain -- . 2>/dev/null)" ]; then
      hold="diretório com mudança não commitada — commite antes (o git é o desfazer) ou use --allow-dirty"
    elif [ "$newerr" -gt 0 ] && [ "$FORCE" = 0 ]; then
      hold="campos de aresta não gravados: o conserto revela ERROR que o campo ilegível escondia ($newerr novo(s), linhas REVEALED); os consertos de Status foram gravados — use --force para gravar também as arestas"
      partial=1
    fi
  fi
  cp "$TMP/report" "$TMP/report-all"
  if [ "$partial" = 1 ]; then build status; fi
  if [ "$APPLY" = 1 ] && [ "$nfix" -gt 0 ] && { [ -z "$hold" ] || [ "$partial" = 1 ]; } && [ -f "$TMP/changed" ]; then
    while IFS= read -r rel; do cp "$work/$rel" "$sdir/$rel"; done < "$TMP/changed"
  fi
  # rótulo por linha: FIX só para o que foi gravado
  awk -F'\t' -v ap="$APPLY" -v hold="$hold" -v partial="$partial" 'BEGIN{OFS="\t"}
    $1 == "FIX" { w = (ap == "1" && (hold == "" || (partial == "1" && $2 ~ /^status-/))); $1 = w ? "FIX" : "WOULD" } { print }' "$TMP/report-all" > "$TMP/report"
  cat "$TMP/report" | awk -v s="$slug" -v all="$ALL" -F'\t' 'BEGIN{OFS="\t"} { if (all == "1") $3 = s "/" $3; print }'
  bash "$HERE/graph.sh" "$work" --check 2>/dev/null | awk -v s="$slug" -v all="$ALL" -F'\t' '$2=="nao-parseavel"{printf "LEFT\tnao-parseavel\t%s%s\n", (all == "1" ? s "/" : ""), $3}'
  if [ -x "$HERE/artifact-lint.sh" ] || [ -f "$HERE/artifact-lint.sh" ]; then
    bash "$HERE/artifact-lint.sh" "$work" 2>/dev/null | awk -v s="$slug" -v all="$ALL" -F'\t' '$2 ~ /status-enum$/{printf "LEFT\t%s\t%s%s\n", $2, (all == "1" ? s "/" : ""), $3}'
  fi
  if [ "$nfix" -gt 0 ]; then
    printf 'DELTA\t%s\t%s\t%s\n' "$slug" "$before" "$after"
    comm -13 "$TMP/e1" "$TMP/e2" | awk -v s="$slug" -F'\t' '{printf "REVEALED\t%s\t%s\t%s\n", s, $2, $3}'
  fi
  [ -n "$hold" ] && { printf 'HOLD\t%s\t%s\n' "$slug" "$hold"; HELD=1; }
  if grep -q '^FIX	status-' "$TMP/report" 2>/dev/null; then
    printf 'NEXT\t%s\t/keelson:rebuild-index %s\n' "$slug" "$slug"
  fi
  rm -f "$TMP/changed"
  return 0
}

if [ "$ALL" = 1 ]; then
  for d in "$TARGET"/*/; do
    d="${d%/}"
    [ -d "$d/specs" ] || [ -d "$d/plans" ] || [ -d "$d/tasks" ] || [ -d "$d/briefs" ] || continue
    repair_slug "$d"
  done
else
  repair_slug "$TARGET"
fi
[ "$HELD" = 1 ] && exit 3
exit 0
