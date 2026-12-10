#!/usr/bin/env bash
# repair-artifacts.sh — saneia a FORMA de artefatos SDD escritos fora do contrato (decisão 4.530).
#
# Conserta só o que tem resposta única; o resto sai listado, nunca adivinhado. As réguas
# têm dono e este script só as aplica: sintaxe de campo de aresta — graph-contract.md §1;
# vocabulário de Status por artefato e por sabor de BRIEF — index-contract.md.
#
# Uso: repair-artifacts.sh <dir-do-slug> [--apply] [--force] [--allow-dirty] [--summary]
#      repair-artifacts.sh --all <dir-do-docsRoot> [--apply] [--force] [--allow-dirty] [--summary]
#      repair-artifacts.sh [--all] <dir> [--apply] --close-stale [--stale-days N]
#      repair-artifacts.sh [--all] <dir> --count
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
#   --summary      acrescenta no STDERR um resumo em português (o stdout segue só TSV)
#   --count        só imprime quantos Status o reparador consertaria (sem grafo — rápido;
#                  não conta campo de aresta). Zero depois de um --apply que gravou
#   --close-stale  encerra (`Concluído`) o BRIEF avulso `Aberto` sem mudança de conteúdo há N dias —
#                  decisão do Diretor, nunca default; sem a flag eles saem em LEFT
#   --stale-days   o N acima (default 30)
#
# Classes (coluna 2 das linhas FIX):
#   aresta-lista    campo de aresta com faixa (`FR-001-001..005`, `FR-001-001 a FR-001-005`),
#                   barra (`COMP-001-001/002`), `;` ou ` e ` no lugar da vírgula, ponto final
#                   ou travessão sozinho → lista de IDs por vírgula (ou `nenhuma`). Só quando
#                   TODO token é ID (anotação entre parênteses depois do ID fica) e todo ID
#                   que a expansão cria existe no slug. Vale também para o bullet de
#                   cobertura do PLAN (`- FR-001-001 a FR-001-012 (todos)`)
#   status-negrito  `Status:` sem negrito no cabeçalho → `**Status**:`
#   status-sufixo   `**Status**: <valor do enum> (…)` ou `— …` → valor nu; o sufixo vai para a
#                   linha `**Observação do status**:` logo abaixo. `Done (…)` de SPEC/PLAN não
#                   é tocado: tirar o sufixo seria promover (ato do Diretor)
#   status-sabor    BRIEF avulso com vocabulário do pareado: `Aceito` (e `Implementado`,
#                   `Entregue`, `Finalizado`, `Done`) → `Concluído`;
#                   `Emitido` → `Concluído` quando há prova de fecho (SHA do commit no
#                   `## Execução`, ou 1+ TASK ancorada no brief e todas Done), senão
#                   `Aberto`. TASK `Concluída`/`Concluído` → `Done`
#   status-cabecalho  BRIEF com o cabeçalho em frontmatter YAML → campos `**Campo**: valor`
#                   do esqueleto. Só quando toda chave é conhecida; senão LEFT
#   status-parado   só com --close-stale: avulso `Aberto` sem mudança de conteúdo há N dias → `Concluído`,
#                   com o motivo em `**Observação do status**:`
#   index-status    célula Status do INDEX.md (tabelas SPECs, PLANs, Avulsas) do artefato cujo
#                   Status foi consertado — só quando a célula traz o valor antigo do arquivo;
#                   `Done (sugerido)` não é tocado
#   index-tasks     célula Tasks (X/Y) do PLAN cuja TASK teve o Status consertado; nos demais
#                   PLANs, só o negrito (`**7/7 ✅**`) ou a palavra de estado repetida (`9/9 ✅ Done`) —
#                   contagem que diverge fica com o index-check
#
# Saída (TSV, ordem estável):
#   FIX<TAB>classe<TAB>arquivo:linha<TAB>antes<TAB>depois     (WOULD no lugar de FIX sem --apply)
#   LEFT<TAB>check<TAB>detalhe          o que o grafo/lint ainda acusa de forma — pede juízo
#                                       (`status-frontmatter`: frontmatter com chave desconhecida;
#                                       `avulso-parado`: avulso `Aberto` sem mudança de conteúdo há N dias;
#                                       `index-status`: célula ou linha do INDEX que não bate)
#   DELTA<TAB>slug<TAB>grafo antes E/W/I<TAB>depois E/W/I
#   REVEALED<TAB>slug<TAB>check<TAB>detalhe   ERROR que o campo ilegível escondia
#   HOLD<TAB>slug<TAB>motivo            --apply recusado neste slug
#   NEXT<TAB>slug<TAB>comando           só quando o INDEX não pôde ser alinhado pelo script
# Exit: 0 ok · 2 uso incorreto · 3 algum slug ficou em HOLD.
# Lê e escreve specs/ plans/ tasks/ briefs/ do slug e, no INDEX.md, só as células acima —
# gravadas apenas se o `index-check.sh` não acusar nada novo; legacy/ e origin/ nunca.
# Bash 3.2 + awk POSIX.

set -u
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_PREFIX
LC_ALL=C
export LC_ALL

HERE="$(cd "$(dirname "$0")" && pwd)"
die2() { echo "ERRO: $*" >&2; exit 2; }
usage() { sed -n '2,27p' "$0" | sed 's/^# \{0,1\}//'; }

APPLY=0; FORCE=0; DIRTY=0; ALL=0; SUMMARY=0; COUNT=0; CLOSE=0; STALE_DAYS=30; TARGET=""
while [ $# -gt 0 ]; do
  case "$1" in
    --apply) APPLY=1 ;;
    --dry-run) APPLY=0 ;;
    --force) FORCE=1 ;;
    --allow-dirty) DIRTY=1 ;;
    --all) ALL=1 ;;
    --summary) SUMMARY=1 ;;
    --count) COUNT=1 ;;
    --close-stale) CLOSE=1 ;;
    --stale-days) shift; [ $# -gt 0 ] || die2 "--stale-days exige <dias>"; STALE_DAYS="$1"
                  case "$STALE_DAYS" in ''|*[!0-9]*) die2 "--stale-days inválido: $STALE_DAYS" ;; esac ;;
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

# fm.awk — cabeçalho de BRIEF em frontmatter YAML → esqueleto do contrato (status-cabecalho).
# Só quando toda chave é conhecida e o heading "# " vem logo depois; senão o arquivo sai intacto.
cat > "$TMP/fm.awk" <<'AWK'
function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
function flush(   i) { for (i = 1; i <= n; i++) print B[i]; n = 0 }
BEGIN {
  L["status"] = "Status"; L["slug"] = "Slug"; L["spec"] = "SPEC"; L["largada"] = "Largada"
  L["id"] = "Brief"; L["brief"] = "Brief"; L["data"] = "Data"; L["emitido_em"] = "Data"
  L["jira"] = "Jira"; L["origem"] = "Origem"; L["tipo"] = "Tipo"
  S["emitido"] = "Emitido"; S["aceito"] = "Aceito"; S["aberto"] = "Aberto"; S["vetado"] = "Vetado"
  S["conclu\303\255do"] = "Conclu\303\255do"
  st = 0; ok = 1
}
st == 0 { if (NR == 1 && $0 ~ /^---[ \t]*$/) { st = 1; B[++n] = $0; next } st = 9 }
st == 1 {
  B[++n] = $0
  if ($0 ~ /^---[ \t]*$/) { st = 2; next }
  p = index($0, ":")
  if (p < 2) { ok = 0; next }
  k = substr($0, 1, p - 1); gsub(/\*/, "", k); k = tolower(trim(k)); v = trim(substr($0, p + 1))
  if (v ~ /^".*"$/ || v ~ /^'.*'$/) v = substr(v, 2, length(v) - 2)
  if (!(k in L) || v == "") { ok = 0; next }
  if (k == "status") { hasst = 1; stline = NR; stold = $0; if (tolower(v) in S) v = S[tolower(v)] }
  K[++m] = L[k]; V[m] = v
  next
}
st == 2 {
  if ($0 ~ /^[ \t]*$/) { B[++n] = $0; next }
  if (ok && hasst && $0 ~ /^# /) {
    print $0; print ""
    for (i = 1; i <= m; i++) { print "**" K[i] "**: " V[i]; if (K[i] == "Status") stnew = "**Status**: " V[i] }
    printf "FIX\tstatus-cabecalho\t%s:%d\t%s\t%s\n", REL, stline, stold " (frontmatter YAML)", stnew > REPORT
    n = 0; st = 9; next
  }
  if (ok && hasst) {
    for (i = 1; i <= m; i++) { print "**" K[i] "**: " V[i]; if (K[i] == "Status") stnew = "**Status**: " V[i] }
    print ""
    printf "FIX\tstatus-cabecalho\t%s:%d\t%s\t%s\n", REL, stline, stold " (frontmatter YAML)", stnew > REPORT
    n = 0; st = 9
  } else { flush(); st = 9 }
}
st == 9 { print }
END { flush() }
AWK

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
  gsub(/[ \t]*\([^()]*\)/, "", val)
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
    if (KIND == "avulso" && (base == "Aceito" || base == "Implementado" || base == "Entregue" || base == "Finalizado" || base == "Done")) { nb = "Conclu\303\255do"; cls = "status-sabor" }
    else if (KIND == "avulso" && base == "Emitido") { nb = (HASSHA == "1") ? "Conclu\303\255do" : "Aberto"; cls = "status-sabor" }
    # avulso aberto sem commit há STALE dias: só o Diretor encerra (--close-stale); sem ele, listado
    if (KIND == "avulso" && nb == "Aberto" && STALE != "" && STALE != "-") {
      if (CLOSE == "1") { nb = "Conclu\303\255do"; cls = "status-parado"; if (suf == "") suf = "encerrado pelo reparo \342\200\224 sem commit h\303\241 " STALE " dias" }
      else printf "LEFT\tavulso-parado\t%s:%d Aberto sem commit h\303\241 %s dias \342\200\224 se j\303\241 foi entregue, --close-stale encerra\n", REL, FNR, STALE > REPORT
    }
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
  # ---- bullet de cobertura do PLAN com faixa ("- FR-001-001 a FR-001-012 (todos)") ----
  if (line ~ /^\*\*N?FRs cobertos/) covb = (line ~ /^\*\*N/) ? "NFRs cobertos" : "FRs cobertos"
  else if (line ~ /^(\*\*|#)/) covb = ""
  if (MODE != "status" && covb != "" && (covb in WARNF) && line ~ /^- N?FR-[0-9]/) {
    val = substr(line, 3)
    c = canon(val)
    if (c != "\001" && c != trim(val)) {
      new = "- " c
      report("aresta-lista", line, new)
      print new; next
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

# index.awk — alinha as células do INDEX.md aos Status consertados (index-status, index-tasks).
cat > "$TMP/index.awk" <<'AWK'
function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
function bare(s) { gsub(/\*/, "", s); gsub(/`/, "", s); return trim(s) }
BEGIN {
  FS = "\t"
  while ((getline l < MAP) > 0) { split(l, m, "\t"); O[m[1]] = m[2]; OB[m[1]] = m[3]; N[m[1]] = m[4] }
  while ((getline l < CELLS) > 0) { split(l, m, "\t"); CELL[m[1]] = m[2] }
  while ((getline l < CHGF) > 0) CHG["PLAN-" l] = 1
  while ((getline l < STVF) > 0) { split(l, m, "\t"); STV[m[1]] = m[2] }
  FS = "|"
}
/^## / { sec = trim(substr($0, 4)); stcol = 0; tkcol = 0; print; next }
/^\|/ && (sec == "SPECs" || sec == "PLANs" || sec == "Avulsas") {
  n = split($0, c, "|")
  if (!stcol && !tkcol) {
    for (i = 2; i < n; i++) { t = bare(c[i]); if (t == "Status") stcol = i; if (t == "Tasks" || t == "Progresso") tkcol = i }
    if (stcol || tkcol) { if (stcol) HASSEC[sec] = 1; print; next }
  }
  id = ""
  if (match(c[2], /(SPEC|PLAN|BRIEF)-[0-9]+/)) id = substr(c[2], RSTART, RLENGTH)
  ch = 0
  if (id != "" && (id in N) && stcol) {
    SEEN[id] = 1
    cur = bare(c[stcol])
    if (cur == N[id] || cur == "Done (sugerido)") { }
    else if (cur == O[id] || cur == OB[id]) {
      printf "FIX\tindex-status\tINDEX.md:%d\t%s\t%s\n", FNR, cur, N[id] > REPORT
      c[stcol] = " " N[id] " "; ch = 1
    } else printf "LEFT\tindex-status\tINDEX.md:%d %s: c\303\251lula Status \"%s\" n\303\243o \303\251 o valor antigo do arquivo \342\200\224 n\303\243o tocada\n", FNR, id, cur > REPORT
  }
  # negrito na célula Status: só quando, sem ele, a célula é o Status do arquivo
  if (id != "" && !(id in N) && (id in STV) && stcol && trim(c[stcol]) != STV[id] && bare(c[stcol]) == STV[id]) {
    printf "FIX\tindex-status\tINDEX.md:%d\t%s\t%s\n", FNR, trim(c[stcol]), STV[id] > REPORT
    c[stcol] = " " STV[id] " "; ch = 1
  }
  if (id != "" && (id in CELL) && tkcol) {
    cur = c[tkcol]; gsub(/\357\270\217/, "", cur); gsub(/[ \t]+/, " ", cur); cur = trim(cur)
    # PLAN sem TASK consertada: só tira texto a mais ("9/9 ✅ Done"); contagem que diverge
    # é achado do index-check, não conserto
    extra = ""; if (index(cur, CELL[id]) == 1) extra = trim(substr(cur, length(CELL[id]) + 1))
    if (cur != CELL[id] && ((id in CHG) || bare(cur) == CELL[id] || extra ~ /^(Done|Conclu\303\255d[oa]|Concluid[oa]|Completo|OK)$/)) {
      printf "FIX\tindex-tasks\tINDEX.md:%d\t%s\t%s\n", FNR, cur, CELL[id] > REPORT
      c[tkcol] = " " CELL[id] " "; ch = 1
    }
  }
  if (ch) { out = c[1]; for (i = 2; i <= n; i++) out = out "|" c[i]; print out; next }
  print; next
}
{ print }
# tabela ausente do INDEX: nada ali espelha o Status — silêncio; tabela presente sem a linha: LEFT
END { for (id in N) if (!(id in SEEN) && (((id ~ /^SPEC/) ? "SPECs" : ((id ~ /^PLAN/) ? "PLANs" : "Avulsas")) in HASSEC)) printf "LEFT\tindex-status\tINDEX.md %s: sem linha na tabela do INDEX \342\200\224 nada gravado\n", id > REPORT }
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

  ingit=0; git -C "$sdir" rev-parse --is-inside-work-tree >/dev/null 2>&1 && ingit=1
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
      stale=""
      if [ "$kind" = "avulso" ] && [ "$ingit" = 1 ]; then
        # mesma medida do state.sh: commit de até 3 linhas (acerto de Status) não conta
        ct="$(git -C "$sdir" log --format=@%ct --numstat -- "$rel" 2>/dev/null | awk '/^@/ { t = substr($0, 2); next } NF >= 2 && !d { if ($1 + 0 > 3 || $2 + 0 > 3) { print t; d = 1 } } END { if (!d && t != "") print t }')"
        case "$ct" in ''|*[!0-9]*) ;; *) dd=$(( ($(date +%s) - ct) / 86400 )); [ "$dd" -ge "$STALE_DAYS" ] && stale="$dd" ;; esac
      fi
      src="$f"; rm -f "$TMP/fmrep"
      case "$kind" in avulso|epico|formal)
        awk -v REL="$rel" -v REPORT="$TMP/fmrep" -f "$TMP/fm.awk" "$f" > "$TMP/fmnew" && [ -s "$TMP/fmrep" ] && src="$TMP/fmnew" ;;
      esac
      awk -v REL="$rel" -v KIND="$kind" -v HASSHA="$hassha" -v MODE="$1" -v IDFILE="$TMP/ids" \
          -v STALE="$stale" -v CLOSE="$CLOSE" \
          -v WARNFILE="$TMP/warnf" -v REPORT="$TMP/rep1" -f "$TMP/fix.awk" "$src" > "$TMP/new" || continue
      [ -s "$TMP/fmrep" ] && { cat "$TMP/fmrep" "$TMP/rep1" > "$TMP/rep1x" 2>/dev/null; mv "$TMP/rep1x" "$TMP/rep1"; }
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
  # ---- INDEX: células dos Status consertados (só com index-check sem achado novo) ----
  : > "$TMP/irep"; idxwrite=0; idxleft=0
  ictasks=""
  icstv=""
  if [ -f "$work/INDEX.md" ]; then
    icall="$(bash "$HERE/index-check.sh" "$work" 2>/dev/null)"
    ictasks="$(printf '%s\n' "$icall" | grep '	index-tasks-cell	')"
    icstv="$(printf '%s\n' "$icall" | grep '	index-status-verbatim	')"
  fi
  # "PLAN-001: coluna Status "**Done**" difere do Status do arquivo "Done"" → PLAN-001<TAB>Done
  printf '%s\n' "$icstv" | sed -n 's/^[^	]*	[^	]*	\([A-Z]*-[0-9]*\): .* do arquivo "\(.*\)"$/\1	\2/p' > "$TMP/istv"
  if [ -f "$work/INDEX.md" ] && { grep -q '^FIX	status-' "$TMP/report-all" 2>/dev/null || [ -n "$ictasks" ] || [ -s "$TMP/istv" ]; }; then
    awk -F'\t' '
      function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
      function val(l,   v, p) { v = substr(l, index(l, ":") + 1); p = index(v, " \302\267 **"); if (p > 0) v = substr(v, 1, p - 1); return trim(v) }
      $1 == "FIX" && $2 ~ /^status-/ {
        rel = $3; sub(/:[0-9]+$/, "", rel); b = rel; sub(/^.*\//, "", b)
        if (b ~ /^TASK-/) { if (match(b, /^TASK-[0-9]+/)) print substr(b, 6, RLENGTH - 5) > PL; next }
        if (b ~ /^BRIEF-/ && b !~ /-avulso\.md$/) next
        if (!match(b, /^(SPEC|PLAN|BRIEF)-[0-9]+/)) next
        id = substr(b, 1, RLENGTH); o = val($4); ob = o
        if (match(ob, /[ \t]+\(.*\)[ \t]*$/)) ob = trim(substr(ob, 1, RSTART - 1))
        else if (match(ob, /[ \t]+(\342\200\224|\342\200\223|-)[ \t]+/)) ob = trim(substr(ob, 1, RSTART - 1))
        printf "%s\t%s\t%s\t%s\n", id, o, ob, val($5)
      }' PL="$TMP/iplans" "$TMP/report-all" > "$TMP/imap"
    # célula Tasks: o valor é o que o próprio index-check computa (dono da régua da célula)
    [ -f "$TMP/iplans" ] && sort -u "$TMP/iplans" > "$TMP/ichg" || : > "$TMP/ichg"
    rm -f "$TMP/iplans"
    printf '%s\n' "$ictasks" | awk -F'\t' '
      $2 == "index-tasks-cell" && match($3, /^PLAN-[0-9]+/) {
        id = substr($3, RSTART, RLENGTH); p = index($3, "difere do computado \"")
        if (p == 0) next
        v = substr($3, p + 21); q = index(v, "\""); if (q > 0) print id "\t" substr(v, 1, q - 1)
      }' > "$TMP/icells"
    awk -v MAP="$TMP/imap" -v CELLS="$TMP/icells" -v CHGF="$TMP/ichg" -v STVF="$TMP/istv" -v REPORT="$TMP/irep" -f "$TMP/index.awk" "$work/INDEX.md" > "$TMP/index.new"
    [ -f "$TMP/irep" ] || : > "$TMP/irep"
    if grep -q '^FIX' "$TMP/irep"; then
      bash "$HERE/index-check.sh" "$work" 2>/dev/null | sort -u > "$TMP/ic1"
      cp "$work/INDEX.md" "$TMP/index.old"; cp "$TMP/index.new" "$work/INDEX.md"
      bash "$HERE/index-check.sh" "$work" 2>/dev/null | sort -u > "$TMP/ic2"
      if [ -n "$(comm -13 "$TMP/ic1" "$TMP/ic2")" ]; then
        cp "$TMP/index.old" "$work/INDEX.md"
        grep -v '^FIX' "$TMP/irep" > "$TMP/irep2"; mv "$TMP/irep2" "$TMP/irep"
        printf 'LEFT\tindex-status\tINDEX.md: o conserto das c\303\251lulas faria o index-check acusar achado novo \342\200\224 INDEX n\303\243o tocado\n' >> "$TMP/irep"
      elif [ "$APPLY" = 1 ] && { [ -z "$hold" ] || [ "$partial" = 1 ]; }; then
        idxwrite=1
      fi
    fi
    grep -q '^LEFT' "$TMP/irep" && idxleft=1
  fi
  [ "$idxwrite" = 1 ] && cp "$work/INDEX.md" "$sdir/INDEX.md"
  awk -F'\t' -v w="$idxwrite" 'BEGIN{OFS="\t"} $1 == "FIX" { $1 = (w == "1") ? "FIX" : "WOULD" } { print }' "$TMP/irep" >> "$TMP/report"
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
  if [ "$idxleft" = 1 ]; then
    printf 'NEXT\t%s\t/keelson:rebuild-index %s\n' "$slug" "$slug"
  fi
  rm -f "$TMP/changed"
  return 0
}

# --count: só os consertos de Status, sem grafo (aviso barato do init-selfcheck)
count_slug() { # $1 = dir do slug → soma em $TMP/count
  : > "$TMP/empty"
  for sub in specs plans tasks briefs; do
    for f in "$1/$sub"/*.md; do
      [ -f "$f" ] || continue
      b="$(basename "$f")"; kind=""
      case "$sub/$b" in
        specs/SPEC-*) kind="spec" ;; plans/PLAN-*) kind="plan" ;;
        tasks/TASK-*-INDEX.md) continue ;; tasks/TASK-*) kind="task" ;;
        briefs/BRIEF-*-avulso.md) kind="avulso" ;; briefs/BRIEF-*-epic.md) kind="epico" ;;
        briefs/BRIEF-*) kind="formal" ;; *) continue ;;
      esac
      src="$f"; rm -f "$TMP/fmrep"
      case "$kind" in avulso|epico|formal)
        awk -v REL="$sub/$b" -v REPORT="$TMP/fmrep" -f "$TMP/fm.awk" "$f" > "$TMP/fmnew" 2>/dev/null && [ -s "$TMP/fmrep" ] && { src="$TMP/fmnew"; cat "$TMP/fmrep" >> "$TMP/crep"; } ;;
      esac
      awk -v REL="$sub/$b" -v KIND="$kind" -v HASSHA=0 -v MODE=status -v IDFILE="$TMP/empty" \
          -v WARNFILE="$TMP/empty" -v REPORT="$TMP/crep1" -f "$TMP/fix.awk" "$src" > /dev/null 2>&1
      [ -f "$TMP/crep1" ] && { cat "$TMP/crep1" >> "$TMP/crep"; rm -f "$TMP/crep1"; }
    done
  done
}
if [ "$COUNT" = 1 ]; then
  : > "$TMP/crep"
  if [ "$ALL" = 1 ]; then for d in "$TARGET"/*/; do count_slug "${d%/}"; done; else count_slug "$TARGET"; fi
  grep -c '^FIX' "$TMP/crep" || true
  exit 0
fi

{
if [ "$ALL" = 1 ]; then
  for d in "$TARGET"/*/; do
    d="${d%/}"
    [ -d "$d/specs" ] || [ -d "$d/plans" ] || [ -d "$d/tasks" ] || [ -d "$d/briefs" ] || continue
    repair_slug "$d"
  done
else
  repair_slug "$TARGET"
fi
} > "$TMP/out"
cat "$TMP/out"
if [ "$SUMMARY" = 1 ]; then
  awk -F'\t' -v ap="$APPLY" '
    $1 == "FIX" || $1 == "WOULD" { k = ($2 ~ /^aresta/) ? "ar" : (($2 ~ /^index/) ? "ix" : "st"); c[$1, k]++; t[$1]++ }
    $1 == "LEFT" { left++; if ($2 == "avulso-parado") par++ } $1 == "REVEALED" { rev++ } $1 == "HOLD" { hold++; hs = hs "\n  - " $2 ": " $3 } $1 == "NEXT" { nx = nx "\n  - " $3 }
    END {
      print "--- resumo do reparo ---"
      if (ap == "1") printf "Gravado: %d conserto(s) \342\200\224 %d campo(s) de aresta, %d Status, %d c\303\251lula(s) de INDEX.\n", t["FIX"], c["FIX","ar"], c["FIX","st"], c["FIX","ix"]
      else printf "Ensaio (nada gravado): %d conserto(s) poss\303\255veis \342\200\224 %d campo(s) de aresta, %d Status, %d c\303\251lula(s) de INDEX.\n", t["WOULD"], c["WOULD","ar"], c["WOULD","st"], c["WOULD","ix"]
      if (ap == "1" && t["WOULD"] > 0) printf "N\303\243o gravado: %d conserto(s) \342\200\224 veja os slugs segurados abaixo.\n", t["WOULD"]
      if (hold > 0) printf "Slugs segurados (%d):%s\n", hold, hs
      if (rev > 0) printf "Erros que o grafo passaria a acusar com o conserto: %d (linhas REVEALED) \342\200\224 confira antes de for\303\247ar.\n", rev
      if (par > 0) printf "Avulsos abertos sem commit h\303\241 muito tempo: %d (linhas LEFT avulso-parado) \342\200\224 se j\303\241 foram entregues, --close-stale encerra.\n", par
      if (left > 0) printf "Fora do alcance do reparo autom\303\241tico: %d ponto(s) (linhas LEFT) \342\200\224 pedem ju\303\255zo.\n", left
      if (nx != "") printf "INDEX a reconstruir \303\240 m\303\243o:%s\n", nx
      if (t["FIX"] + t["WOULD"] + left + hold == 0) print "Nada a reparar."
    }' "$TMP/out" >&2
fi
[ "$HELD" = 1 ] && exit 3
exit 0
