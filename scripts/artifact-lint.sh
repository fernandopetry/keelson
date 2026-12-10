#!/usr/bin/env bash
# artifact-lint.sh — lint mecânico de forma dos artefatos SDD (decisão 4.152).
# Contrato (catálogo de checks, severidades, régua de rebaixamento):
# docs/_meta/conventions/lint-contract.md. Os validators (spec/plan/task-validator)
# executam este script e citam a saída como FATO (mesma régua do graph.sh, §5 do
# graph-contract.md); a calibração final continua deles.
#
# Uso: artifact-lint.sh [--fix] <caminho> [<caminho>…]
#   <caminho>  arquivo SPEC-*.md, PLAN-*.md, TASK-*.md ou BRIEF-*.md (tipo inferido do
#              caminho), ou diretório de slug ({docsRoot}/<slug>) — linta todos os artefatos
#              (dos BRIEFs em `briefs/`, só o Status: decisão 4.519)
#              e acrescenta os checks cross-arquivo (overlap de FR, colisao de
#              arquivo, consumidora paralela a criadora na mesma wave e simbolo
#              compartilhado sem dona unica).
#   --fix      (decisão 4.478) antes de lintar, corrige nas TASKs as classes puramente
#              mecânicas — `task-criterio-cifrao-aspas-duplas` (segmento em aspas duplas
#              com `$` vira aspas simples; com `'` dentro, `\$`) e `task-secao-ausente`
#              só para as duas seções de conteúdo fixo do template, "Riscos específicos"
#              e "Histórico de execução" (acrescentadas de templates/artifacts/TASK.md) —
#              e imprime `FIXED<TAB>check<TAB>detalhe (arquivo)` antes dos achados. Sem a
#              flag o script é read-only; com ela, idempotente.
#
# Saída: SEVERIDADE<TAB>check<TAB>detalhe, ordenada (LC_ALL=C).
# Exit: 0 sem ERROR · 1 com ERROR · 2 uso incorreto.
#
# Princípios (decisão 4.152):
# - Fato inequívoco (seção ausente, enum inválido, número de ID divergente) herda a
#   severidade do catálogo do validator. Check baseado em PADRÃO (EARS, wordlist de
#   tecnologia, Given-When-Then) sai no máximo como WARNING — quem escala é o
#   validator, com olhos. Falso ERROR em artefato legítimo é o pior defeito.
# - Carência de legado: artefato `Status: Done` rebaixa ERROR → WARNING com sufixo
#   `[legacy]` (mesma régua do graph-contract §3).
# - Julgamento (sujeito vago, FR composto, sinônimo de glossário, cobertura reversa)
#   NÃO entra aqui: continua no validator.
# Read-only. Bash 3.2 + awk POSIX, sem dependências novas.

set -u
LC_ALL=C
export LC_ALL

die2() { echo "ERRO: $*" >&2; exit 2; }
usage() { sed -n '2,25p' "$0" | sed 's/^# \{0,1\}//'; }

[ $# -gt 0 ] || { usage >&2; exit 2; }
case "$1" in -h|--help) usage; exit 0 ;; esac
FIX=0
if [ "$1" = "--fix" ]; then FIX=1; shift; [ $# -gt 0 ] || { usage >&2; exit 2; }; fi

TMP="$(mktemp -d)" || die2 "mktemp falhou."
trap 'rm -rf "$TMP"' EXIT
OUT="$TMP/findings.txt"
FIXES="$TMP/fixes.txt"
: > "$OUT"; : > "$FIXES"
TPL="$(cd "$(dirname "$0")/.." 2>/dev/null && pwd)/templates/artifacts/TASK.md"

# ---------- awk: SPEC ----------
cat > "$TMP/spec.awk" <<'AWK'
function emit(sev, chk, det) {
  if (sev == "ERROR" && STATUS == "Done") { sev = "WARNING"; det = det " [legacy]" }
  printf "%s\t%s\t%s (%s)\n", sev, chk, det, FILE
}
function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
function wordhit(line, w,   p, s, pre, aft) {
  s = line
  while ((p = index(s, w)) > 0) {
    pre = (p > 1) ? substr(s, p - 1, 1) : " "
    aft = substr(s, p + length(w), 1)
    if (pre !~ /[A-Za-z0-9_]/ && aft !~ /[A-Za-z0-9_]/) return 1
    s = substr(s, p + 1)
  }
  return 0
}
BEGIN {
  nhdr = split("Slug Status Vers Autor Data", hdr, " ")
  ntech = split(TECH, tech, "|")
}
{ line = $0; sub(/\r$/, "", line) }

# cabeçalho markdown (antes da primeira secao ##)
sect == "" && line ~ /^\*\*[A-Z]/ {
  if (line ~ /^\*\*Slug\*\*[ \t]*:/)    { hSlug = 1; v = line; sub(/^[^:]*:/, "", v); if (trim(v) == "") hSlug = 0 }
  if (line ~ /^\*\*Status\*\*[ \t]*:/)  { hStatus = 1; v = line; sub(/^[^:]*:/, "", v); STATUS = trim(v) }
  if (line ~ /^\*\*Vers/)               { hVers = 1 }
  if (line ~ /^\*\*Autor\*\*[ \t]*:/)   { hAutor = 1; v = line; sub(/^[^:]*:/, "", v); if (index(v, "<preencher>") > 0) autorPre = 1 }
  if (line ~ /^\*\*Data\*\*[ \t]*:/)    { hData = 1; v = trim(line); sub(/^[^:]*:[ \t]*/, "", v)
    if (v !~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/) dataFmt = 1 }
}

/^## / {
  flushfr(); flushac()
  h = trim(substr(line, 4))
  if (h ~ /^1\./)  { sec[1] = 1;  sect = "1" }
  if (h ~ /^2\./)  { sec[2] = 1;  sect = "2" }
  if (h ~ /^3\./)  { sec[3] = 1;  sect = "3" }
  if (h ~ /^4\./)  { sec[4] = 1;  sect = "4" }
  if (h ~ /^5\./)  { sec[5] = 1;  sect = "5" }
  if (h ~ /^6\./)  { sec[6] = 1;  sect = "6" }
  if (h ~ /^7\./)  { sec[7] = 1;  sect = "7" }
  if (h ~ /^8\./)  { sec[8] = 1;  sect = "8" }
  if (h ~ /^9\./)  { sec[9] = 1;  sect = "9" }
  if (h ~ /^10\./) { sec[10] = 1; sect = "10" }
  if (h !~ /^[0-9]/) sect = "x"
  cur_feat = ""; sub14 = ""
  next
}
/^### / {
  flushfr(); flushac()
  h = trim(substr(line, 5))
  if (sect == "1" && h ~ /^1\.1/) s11 = 1
  if (sect == "1" && h ~ /^1\.2/) s12 = 1
  if (sect == "1" && h ~ /^1\.3/) { s13 = 1; sub14 = "metrica"; next }
  if (sect == "4" && h ~ /^4\.1/) { s41 = 1; sub14 = "in"; next }
  if (sect == "4" && h ~ /^4\.2/) { s42 = 1; sub14 = "out"; next }
  if (h ~ /^FEAT-/) {
    if (match(h, /FEAT-[0-9]+-[0-9]+/)) {
      id = substr(h, RSTART, RLENGTH)
      if (sect != "5") emit("ERROR", "spec-feat-fora-da-5", id " declarada fora da secao 5")
      else { NF9++; FEAT[NF9] = id; FFR[NF9] = 0; FDESC[NF9] = 0; cur_feat = NF9; checkid(id) }
    }
    next
  }
  sub14 = ""
  next
}

sub14 == "metrica" { metrica = metrica " " line
  if (line ~ /^\*\*Fonte de medi/) temFonte = 1
  next
}

# acumulo do corpo das secoes 5-7 (glossario/tecnologia) — ANTES das regras com
# next de FR/NFR/AC, senao os bullets nunca chegam aqui
sect == "5" || sect == "6" || sect == "7" {
  body567 = body567 " " tolower(line)
  for (ti = 1; ti <= ntech; ti++)
    if (wordhit(line, tech[ti]) && !(tech[ti] in techseen)) {
      techseen[tech[ti]] = 1
      emit("WARNING", "spec-tecnologia", "\"" tech[ti] "\" citado na secao " sect " (dominio, nao tecnologia — pode ser falso positivo)")
    }
  if (index(line, "[confirmar]") > 0) nconf++
  # area sensivel (4.427): primeiro termo do gate 8 visto nas secoes 5-7 — so PADRAO,
  # e o check final so dispara sem contraprova (NFR de seguranca / AC de negacao)
  if (sens == "" && match(tolower(line), SENS)) sens = substr(tolower(line), RSTART, RLENGTH)
}
sub14 == "in"  && /^- / { nin++;  inod[nin] = tolower(trim(substr(line, 3))); next }
sub14 == "out" && /^- / { nout++; outod[nout] = tolower(trim(substr(line, 3))); next }

# FEAT: linha de descricao ">" antes do primeiro FR
sect == "5" && cur_feat != "" && /^> / { FDESC[cur_feat] = 1; next }

# FRs (secao 5) — bloco multi-linha no formato de campo (4.156): o texto do FR
# quebra em ~100 colunas e o "DEVE" pode cair na continuacao; acumula e checa o bloco
sect == "5" && line ~ /^- \*\*FR-[0-9]+/ {
  flushfr()
  nfr++
  if (match(line, /FR-[0-9]+-[0-9]+/)) { frid = substr(line, RSTART, RLENGTH); checkid(frid) }
  else frid = "FR-?"
  if (cur_feat != "") FFR[cur_feat]++
  else frFora++
  frbuf = line
  # porte: régua inalterada da 4.151 — mede a 1ª linha do FR (quebra de linha do
  # formato de campo não é porte; mudar a régua seria decisão à parte)
  w1 = line
  sub(/^- \*\*FR-[0-9-]+\*\*[ \t]*/, "", w1)
  sub(/^\[[A-Za-z]+\][ \t]*/, "", w1)
  if (split(w1, wtmp, /[ \t]+/) > 30)
    emit("WARNING", "spec-fr-palavras", frid ": FR com mais de 30 palavras")
  next
}
sect == "5" && frid != "" && line !~ /^[-#>]/ { frbuf = frbuf " " trim(line); next }

# NFRs (secao 6)
sect == "6" && line ~ /^- \*\*NFR-[0-9]+/ {
  if (match(line, /NFR-[0-9]+-[0-9]+/)) { id = substr(line, RSTART, RLENGTH); checkid(id) }
  low = tolower(line)
  if (low ~ /r..?pido|seguro|user-friendly|intuitiv|escal..?vel/)
    emit("WARNING", "spec-nfr-vago", id ": NFR com termo vago (rapido/seguro/user-friendly/intuitivo/escalavel)")
  # o valor e medido no TEXTO do NFR, nunca na linha inteira: o proprio ID (NFR-001-001)
  # carrega digitos e o check nunca disparava (4.384 — inalcancavel, achado por fixture)
  ntxt = line
  sub(/^- \*\*NFR-[0-9-]+\*\*[ \t]*/, "", ntxt)
  sub(/^\[[A-Za-z]+\][ \t]*/, "", ntxt)
  if (ntxt !~ /[0-9]/)
    emit("WARNING", "spec-nfr-sem-numero", id ": NFR sem valor numerico")
  if (low ~ /segur|autoriz|autentic|permiss|criptograf|lgpd|dados pessoais|acesso/) nfrSeg++
  next
}

# ACs (secao 7) — o bloco e multi-linha no formato de campo (4.156): o Dado/Quando/
# Entao vem nas linhas seguintes ao bullet; acumula ate o proximo item e checa o bloco
sect == "7" && line ~ /^- \*\*AC-[0-9]+/ {
  flushac()
  nac++
  if (match(line, /AC-[0-9]+-[0-9]+/)) { acid = substr(line, RSTART, RLENGTH); checkid(acid) }
  else acid = "AC-?"
  acbuf = tolower(line)
  next
}
sect == "7" && acid != "" { acbuf = acbuf " " tolower(trim(line)); next }

# demais IDs numerados
line ~ /^- \*\*(RISK|A|Q)-[0-9]+/ {
  if (match(line, /(RISK|A|Q)-[0-9]+-[0-9]+/)) checkid(substr(line, RSTART, RLENGTH))
}

# premissas (secao 8) e riscos (secao 9)
sect == "8" && /^- / {
  nprem++
  if (index(line, "[confirmar]") > 0) nconf++
  if (index(line, "[assumido]") == 0 && index(line, "[confirmado]") == 0 && index(line, "[confirmar]") == 0)
    emit("WARNING", "spec-premissa-sem-marcador", "linha " FNR ": item da secao 8 sem [assumido]/[confirmado]/[confirmar]")
  else if ((index(line, "[assumido]") > 0 || index(line, "[confirmado]") > 0) && index(line, "[evid") == 0 && STATUS != "Approved" && STATUS != "Done")
    emit("WARNING", "spec-premissa-sem-selo", "linha " FNR ": premissa sem selo [evidencia: crenca|anedota|entrevistas|medido] (4.96)")
  next
}
sect == "9" && /^- / { nrisco++ }

# tecnologia (secoes 5, 6, 7) + glossario (secao 3)
# 4.156: o formato de campo escreve o termo em **negrito** e agrega os termos
# reutilizados numa linha "*(reutilizados, sem redefinição)*" — negrito/backtick
# saem antes da comparacao e a linha agregada nao entra no check de uso.
sect == "3" && /^\|/ {
  n = split(line, c, "|")
  if (n >= 3) {
    t = trim(c[2])
    gsub(/[*`]/, "", t)
    t = trim(t)
    if (t != "" && t !~ /^Termo$/ && t !~ /^[-: ]+$/ && tolower(t) !~ /reutilizad/) { ngl++; gloss[ngl] = t }
  }
  next
}
sect == "1" || sect == "2" || sect == "4" || sect == "8" || sect == "9" || sect == "10" {
  if (index(line, "[confirmar]") > 0) nconf++
}

function checkid(id,   parts, n, nnn, xxx) {
  n = split(id, parts, "-")
  nnn = parts[n-1]; xxx = parts[n]
  if (SPECN != "" && nnn + 0 != SPECN + 0)
    emit("ERROR", "spec-id-fora-do-numero", id ": NNN (" nnn ") difere do numero da SPEC (" SPECN ")")
  if (length(xxx) != 3)
    emit("WARNING", "spec-id-zero-pad", id ": XXX sem zero-padding de 3 digitos")
}

# fecha o bloco acumulado do FR corrente e roda RFC 2119 + EARS + porte (4.156)
function flushfr(   txt, ltxt, wtmp) {
  if (frid == "") return
  txt = frbuf
  sub(/^- \*\*FR-[0-9-]+\*\*[ \t]*/, "", txt)
  # RFC 2119
  if (txt ~ /\[(MUST|SHOULD|MAY)\]/) {
    if (txt ~ /\[MUST\]/) nmust++
    else nsm++
  } else if (txt ~ /\[(must|should|may|obrigat|recomendado|opcional)/) {
    emit("WARNING", "spec-rfc-forma", frid ": marcador RFC 2119 fora da forma canonica [MUST]/[SHOULD]/[MAY]")
    nsm++
  } else {
    emit("ERROR", "spec-fr-sem-rfc", frid ": FR sem [MUST]/[SHOULD]/[MAY]")
  }
  sub(/^\[[A-Za-z]+\][ \t]*/, "", txt)
  # EARS — case-insensitive: o formato de campo usa "DEVE"/"NAO DEVE" maiusculo;
  # o verbo pode vir seguido de pontuacao ("DEVE, uma vez por dia, …")
  ltxt = tolower(txt)
  if (ltxt !~ / devem?[^a-z]/ && ltxt !~ / devem?$/) {
    emit("ERROR", "spec-fr-sem-deve", frid ": FR sem o verbo \"deve\"")
  } else if (ltxt !~ /^o[s]? .+ deve/ && ltxt !~ /^quando .+, [oa]s? .+ deve/ && \
             ltxt !~ /^enquanto .+, [oa]s? .+ deve/ && ltxt !~ /^onde .+, [oa]s? .+ deve/ && \
             ltxt !~ /^se .+ ent..o [oa]s? .+ deve/) {
    emit("WARNING", "spec-ears-nao-casa", frid ": FR fora dos 5 padroes EARS")
  }
  frid = ""; frbuf = ""
}

# fecha o bloco acumulado do AC corrente e roda o check Dado-Quando-Entao (4.156)
function flushac() {
  if (acid == "") return
  if (!(index(acbuf, "dado") > 0 && index(acbuf, "quando") > 0 && (index(acbuf, "ent\303\243o") > 0 || index(acbuf, "entao") > 0)))
    emit("WARNING", "spec-ac-fora-gwt", acid ": AC fora de Dado-Quando-Entao")
  if (acbuf ~ /recus|nega|n(a|ão)o autorizad|sem permiss|403|401|bloque|rejeit|inv(a|á)lid/) acNeg++
  acid = ""; acbuf = ""
}

END {
  flushfr(); flushac()
  for (i = 1; i <= 10; i++)
    if (!(i in sec)) emit("ERROR", "spec-secao-ausente", "secao \"## " i ".\" ausente")
  if ((1 in sec) && !s11) emit("ERROR", "spec-secao-ausente", "subsecao 1.1 ausente")
  if ((1 in sec) && !s12) emit("ERROR", "spec-secao-ausente", "subsecao 1.2 ausente")
  if ((1 in sec) && !s13) emit("ERROR", "spec-secao-ausente", "subsecao 1.3 ausente")
  if ((4 in sec) && !s41) emit("ERROR", "spec-secao-ausente", "subsecao 4.1 ausente")
  if ((4 in sec) && !s42) emit("ERROR", "spec-secao-ausente", "subsecao 4.2 ausente")
  if (!hSlug)   emit("ERROR", "spec-campo-ausente", "campo **Slug**: ausente ou vazio")
  if (!hStatus) emit("ERROR", "spec-campo-ausente", "campo **Status**: ausente")
  else if (STATUS !~ /^(Draft|Review|Approved|Done)$/)
    emit("ERROR", "spec-status-enum", "Status \"" STATUS "\" fora de {Draft, Review, Approved, Done}")
  if (!hVers)  emit("ERROR", "spec-campo-ausente", "campo **Versao**: ausente")
  if (!hAutor) emit("ERROR", "spec-campo-ausente", "campo **Autor**: ausente")
  else if (autorPre) emit("WARNING", "spec-autor-preencher", "Autor ainda como <preencher>")
  if (!hData)  emit("ERROR", "spec-campo-ausente", "campo **Data**: ausente")
  else if (dataFmt) emit("WARNING", "spec-data-formato", "Data fora do formato YYYY-MM-DD")
  # RFC ratio — so com 3+ FRs (SPEC de 1-2 FRs nao e falta de priorizacao)
  if (nfr >= 3) {
    if (nmust * 100 > nfr * 70) emit("WARNING", "spec-must-ratio", nmust " de " nfr " FRs sao MUST (>70% — sem priorizacao real)")
    if (nsm == 0) emit("WARNING", "spec-sem-should-may", "nenhum FR SHOULD ou MAY")
  }
  # area sensivel sem caso negativo (4.427) — padrao, WARNING; a contraprova e qualquer
  # NFR de seguranca ou AC de negacao (recusa/bloqueio/invalido) na propria SPEC
  if (sens != "" && nfrSeg == 0 && acNeg == 0)
    emit("WARNING", "spec-area-sensivel-sem-negacao", "secoes 5-7 tocam area sensivel (\"" sens "\") sem NFR de seguranca nem AC de negacao")
  if (nfr > 30) emit("WARNING", "spec-porte-epico", nfr " FRs na secao 5 (>30 — sugerir /keelson:specify-epic antes de Approved, 4.115)")
  # FEATs
  if (NF9 > 0) {
    if (frFora > 0) emit("ERROR", "spec-feat-particao", frFora " FR(s) fora de qualquer heading FEAT (particao parcial)")
    for (i = 1; i <= NF9; i++) {
      if (FFR[i] == 0) emit("ERROR", "spec-feat-vazia", FEAT[i] " sem nenhum FR sob o heading")
      if (!FDESC[i])   emit("WARNING", "spec-feat-sem-descricao", FEAT[i] " sem a linha de descricao \"> \"")
    }
    if (NF9 == 1) emit("WARNING", "spec-feat-unica", "exatamente 1 FEAT declarada (sugerir colapso: a funcionalidade e a propria SPEC)")
  }
  # metrica (1.3)
  if (s13) {
    if (metrica !~ /[0-9]/) emit("WARNING", "spec-metrica-sem-numero", "metrica de sucesso (1.3) sem numero")
    if (!temFonte && (STATUS == "Draft" || STATUS == "Review"))
      emit("WARNING", "spec-metrica-sem-fonte", "metrica de sucesso (1.3) sem linha **Fonte de medicao**: (4.99)")
  }
  # escopo (4.1/4.2)
  if (s42 && nout == 0) emit("ERROR", "spec-out-of-scope-vazio", "out-of-scope (4.2) vazio")
  else if (s42 && nout < 2) emit("WARNING", "spec-out-of-scope-curto", "out-of-scope (4.2) com menos de 2 itens")
  for (i = 1; i <= nin; i++)
    for (j = 1; j <= nout; j++)
      if (inod[i] != "" && inod[i] == outod[j])
        emit("ERROR", "spec-in-eq-out", "item identico em in-scope e out-of-scope: \"" inod[i] "\"")
  # premissas/riscos
  if ((8 in sec) && nprem == 0)  emit("WARNING", "spec-sem-premissa", "nenhuma premissa listada na secao 8")
  if ((9 in sec) && nrisco == 0) emit("WARNING", "spec-sem-risco", "nenhum risco listado na secao 9")
  if (nconf > 3 && (STATUS == "Draft" || STATUS == "Review"))
    emit("WARNING", "spec-confirmar-teto", nconf " [confirmar] na SPEC (teto 3 — excedente vira [assumido] com default, 4.144)")
  # glossario nao usado — termo com qualificador "(…)" tambem casa pela base (4.156)
  for (i = 1; i <= ngl; i++) {
    g = tolower(gloss[i])
    g2 = g; sub(/ *\(.*\)$/, "", g2); g2 = trim(g2)
    if (index(body567, g) == 0 && (g2 == g || g2 == "" || index(body567, g2) == 0))
      emit("WARNING", "spec-glossario-nao-usado", "termo \"" gloss[i] "\" do glossario nao aparece nas secoes 5-7")
  }
}
AWK

# ---------- awk: PLAN ----------
cat > "$TMP/plan.awk" <<'AWK'
function emit(sev, chk, det) {
  if (sev == "ERROR" && STATUS == "Done") { sev = "WARNING"; det = det " [legacy]" }
  printf "%s\t%s\t%s (%s)\n", sev, chk, det, FILE
}
function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
function flushdec() {
  if (cur_dec == "") return
  if (!dCtx)  emit("ERROR", "plan-dec-campo-ausente", cur_dec " sem **Contexto**:")
  if (!dDec)  emit("ERROR", "plan-dec-campo-ausente", cur_dec " sem **Decisao**:")
  if (!dAlt)  emit("ERROR", "plan-dec-campo-ausente", cur_dec " sem **Alternativas consideradas**:")
  if (!dCons) emit("ERROR", "plan-dec-campo-ausente", cur_dec " sem **Consequencias**:")
  if (!dIrr)  emit("ERROR", "plan-dec-campo-ausente", cur_dec " sem **Irreversivel**:")
  if (dAlt && nAlt == 0) emit("ERROR", "plan-dec-sem-alternativa", cur_dec " sem nenhuma alternativa listada")
  else if (dAlt && nAlt == 1) emit("WARNING", "plan-dec-alternativa-unica", cur_dec " com apenas 1 alternativa (caminho unico?)")
  if (dIrr) {
    v = irrval
    lv = tolower(v); gsub(/\303\243/, "a", lv)  # ã→a
    gsub(/[.:;!]+$/, "", lv)                     # pontuacao terminal e forma, nao enum (4.341): cai na WARNING abaixo
    if (lv != "sim" && lv != "nao")
      emit("ERROR", "plan-dec-irreversivel-enum", cur_dec ": Irreversivel \"" v "\" fora de {sim, nao}")
    else if (v != "sim" && v != "n\303\243o" && v != "nao")
      emit("WARNING", "plan-dec-irreversivel-forma", cur_dec ": Irreversivel \"" v "\" fora da forma canonica minuscula (auto-fix)")
  }
  if (!dReabrir && (STATUS == "Draft" || STATUS == "Review"))
    emit("WARNING", "plan-dec-sem-reabrir", cur_dec " sem linha **Reabrir se**: (4.97)")
  if (dReabrir && reabrirNunca)
    emit("WARNING", "plan-reabrir-nunca-sem-motivo", cur_dec ": **Reabrir se**: nunca sem motivo apos o travessao")
  cur_dec = ""
}
{ line = $0; sub(/\r$/, "", line) }

sect == "" && line ~ /^\*\*[A-Z]/ {
  if (line ~ /^\*\*Slug\*\*[ \t]*:/)   { v = line; sub(/^[^:]*:/, "", v); if (trim(v) != "") hSlug = 1 }
  if (line ~ /^\*\*Status\*\*[ \t]*:/) { hStatus = 1; v = line; sub(/^[^:]*:/, "", v); STATUS = trim(v) }
  if (line ~ /^\*\*Vers/)              { hVers = 1 }
  if (line ~ /^\*\*Autor\*\*[ \t]*:/)  { hAutor = 1 }
  if (line ~ /^\*\*Data\*\*[ \t]*:/)   { hData = 1; v = trim(line); sub(/^[^:]*:[ \t]*/, "", v)
    if (v !~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/) dataFmt = 1 }
}

/^## / {
  flushdec(); flushcomp()
  h = trim(substr(line, 4))
  cur_comp = ""
  if (h ~ /^Ader/)      { sAder = 1; sect = "ader"; next }
  if (h ~ /^Cobertura/) { sCob = 1;  sect = "cob";  next }
  if (h ~ /^[0-9]+\./) {
    n = h + 0
    sec[n] = 1; sect = n
    next
  }
  sect = "x"; next
}
/^### / {
  flushdec(); flushcomp()
  h = trim(substr(line, 5))
  cur_comp = ""
  if (h ~ /^DEC-/ && match(h, /DEC-[0-9]+-[0-9]+/)) {
    cur_dec = substr(h, RSTART, RLENGTH)
    dCtx = dDec = dAlt = dCons = dIrr = dReabrir = 0; nAlt = 0; irrval = ""; reabrirNunca = 0
    altmode = 0
    checkid(cur_dec)
    next
  }
  if (h ~ /^COMP-/ && match(h, /COMP-[0-9]+-[0-9]+/)) { flushcomp(); cur_comp = substr(h, RSTART, RLENGTH); compRealiza = 0; checkid(cur_comp); next }
  if (h ~ /^TRISK-/ && match(h, /TRISK-[0-9]+-[0-9]+/)) { checkid(substr(h, RSTART, RLENGTH)); next }
  next
}

# bloco COMP: **Realiza** e obrigatorio (4.409 — unica fonte da aresta FR<->COMP)
cur_comp != "" && line ~ /^\*\*Realiza\*\*[ \t]*:/ { compRealiza = 1; next }

# bloco DEC
cur_dec != "" {
  if (line ~ /^\*\*Contexto\*\*[ \t]*:/)      { dCtx = 1; altmode = 0 }
  else if (line ~ /^\*\*Decis/)               { dDec = 1; altmode = 0 }
  else if (line ~ /^\*\*Alternativas/)        { dAlt = 1; altmode = 1 }
  else if (line ~ /^\*\*Consequ/)             { dCons = 1; altmode = 0 }
  else if (line ~ /^\*\*Irrevers/)            { dIrr = 1; altmode = 0
    v = line; sub(/^[^:]*:[ \t]*/, "", v); irrval = trim(v) }
  else if (line ~ /^\*\*Reabrir se\*\*[ \t]*:/) { dReabrir = 1; altmode = 0
    v = line; sub(/^[^:]*:[ \t]*/, "", v); v = trim(v)
    if (tolower(v) ~ /^nunca/ && v !~ /nunca[ \t]*\342\200\224[ \t]*[^ \t]/ && v !~ /nunca[ \t]*-[ \t]*[^ \t]/) reabrirNunca = 1 }
  else if (line ~ /^\*\*/)                    { altmode = 0 }
  else if (altmode && line ~ /^[-*] /)        { nAlt++ }
  next
}

# cobertura
sect == "cob" {
  if (line ~ /^\*\*SPEC referenciada\*\*[ \t]*:/) {
    v = line; sub(/^[^:]*:/, "", v)
    if (trim(v) != "") temSpecRef = 1
  }
  if (line ~ /^\*\*FRs cobertos( (integralmente|parcialmente|totalmente))?\*\*/) {
    v = line; sub(/^[^:]*:/, "", v)
    if (trim(v) != "") temFR = 1
    frmode = 1
    next
  }
  if (line ~ /^\*\*/) { frmode = 0; next }
  if (frmode && line ~ /^- /) temFR = 1
  next
}

# secao 9: DoD
sect == 9 {
  if (line ~ /^- /) ndod++
  if (index(line, "<preencher>") > 0) dodPre = 1
  dod = dod " " tolower(line)
  next
}

function flushcomp() {
  if (cur_comp != "" && !compRealiza)
    emit("ERROR", "plan-comp-sem-realiza", cur_comp " sem **Realiza**: (unica fonte do mapeamento FR -> componente, 4.409)")
  cur_comp = ""
}
function checkid(id,   parts, n, mmm, xxx) {
  n = split(id, parts, "-")
  mmm = parts[n-1]; xxx = parts[n]
  if (PLANM != "" && mmm + 0 != PLANM + 0)
    emit("ERROR", "plan-id-fora-do-numero", id ": MMM (" mmm ") difere do numero do PLAN (" PLANM ")")
  if (length(xxx) != 3)
    emit("WARNING", "plan-id-zero-pad", id ": XXX sem zero-padding de 3 digitos")
}

END {
  flushdec(); flushcomp()
  if (!hSlug)   emit("ERROR", "plan-campo-ausente", "campo **Slug**: ausente ou vazio")
  if (!hStatus) emit("ERROR", "plan-campo-ausente", "campo **Status**: ausente")
  else if (STATUS !~ /^(Draft|Review|Approved|Done)$/)
    emit("ERROR", "plan-status-enum", "Status \"" STATUS "\" fora de {Draft, Review, Approved, Done}")
  if (!hVers)  emit("ERROR", "plan-campo-ausente", "campo **Versao**: ausente")
  if (!hAutor) emit("ERROR", "plan-campo-ausente", "campo **Autor**: ausente")
  if (!hData)  emit("ERROR", "plan-campo-ausente", "campo **Data**: ausente")
  else if (dataFmt) emit("WARNING", "plan-data-formato", "Data fora do formato YYYY-MM-DD")
  if (!sAder) emit("ERROR", "plan-secao-ausente", "secao \"## Aderencia a guidelines\" ausente")
  if (!sCob)  emit("ERROR", "plan-secao-ausente", "secao \"## Cobertura\" ausente")
  # §7 (Mapeamento FR -> componente) deixou de existir na 4.409: buraco de numeracao
  # intencional — a lista e explicita, nunca renumerada
  nreq = split("1 2 3 4 5 6 8 9 10", req, " ")
  for (r = 1; r <= nreq; r++) { i = req[r] + 0
    if (!(i in sec)) emit("ERROR", "plan-secao-ausente", "secao \"## " i ".\" ausente") }
  if (sCob) {
    if (!temSpecRef) emit("ERROR", "plan-cobertura-sem-spec", "Cobertura sem **SPEC referenciada**:")
    if (!temFR)      emit("ERROR", "plan-frs-cobertos-vazio", "lista **FRs cobertos**: vazia")
  }
  if (9 in sec) {
    if (ndod == 0)  emit("ERROR", "plan-dod-vazia", "Definition of Done (secao 9) sem itens")
    if (dodPre)     emit("ERROR", "plan-dod-placeholder", "Definition of Done com <preencher>")
    if (ndod > 0 && dod !~ /test|cobertura/)
      emit("WARNING", "plan-dod-sem-teste", "DoD nao menciona cobertura de teste")
    if (ndod > 0 && dod !~ /ficha|perfil|guideline/)
      emit("WARNING", "plan-dod-sem-perfil", "DoD nao menciona aderencia a ficha/perfil")
  }
}
AWK

# ---------- awk: TASK ----------
cat > "$TMP/task.awk" <<'AWK'
function emit(sev, chk, det) {
  if (sev == "ERROR" && STATUS == "Done") { sev = "WARNING"; det = det " [legacy]" }
  printf "%s\t%s\t%s (%s)\n", sev, chk, det, FILE
}
function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
{ line = $0; sub(/\r$/, "", line) }

sect == "" && line ~ /^\*\*[A-Z]/ {
  if (line ~ /^\*\*Slug\*\*[ \t]*:/)     { v = line; sub(/^[^:]*:/, "", v); if (trim(v) != "") hSlug = 1 }
  if (line ~ /^\*\*Status\*\*[ \t]*:/)   { hStatus = 1; v = line; sub(/^[^:]*:/, "", v); STATUS = trim(v) }
  if (line ~ /^\*\*Wave\*\*[ \t]*:/)     { hWave = 1; v = line; sub(/^[^:]*:/, "", v); WAVE = trim(v) }
  if (line ~ /^\*\*Tamanho estimado\*\*[ \t]*:/) { hTam = 1; v = line; sub(/^[^:]*:/, "", v); TAM = trim(v) }
  if (line ~ /^\*\*Tipo\*\*[ \t]*:/)     { hTipo = 1; v = line; sub(/^[^:]*:/, "", v); TIPO = trim(v) }
  if (line ~ /^\*\*AC violado\*\*[ \t]*:/) { v = line; sub(/^[^:]*:/, "", v); if (trim(v) != "") temACV = 1 }
  if (line ~ /^\*\*Funcionalidade\*\*[ \t]*:/) {
    v = line; sub(/^[^:]*:/, "", v); FUNC = trim(v)
  }
  if (line ~ /^\*\*Realiza \(FRs\)\*\*[ \t]*:/) {
    v = line; sub(/^[^:]*:/, "", v); REALIZA = trim(v)
  }
}

/^## / {
  h = trim(substr(line, 4))
  if (h ~ /^Depend/)       { sDep = 1;  sect = "dep";  next }
  if (h ~ /^Contexto/)     { sCtx = 1;  sect = "ctx";  next }
  if (h ~ /^Escopo/)       { sEsc = 1;  sect = "esc";  next }
  if (h ~ /^Crit/)         { sCrit = 1; sect = "crit"; next }
  if (h ~ /^Roteiro do gate 9/) { sect = "gate9"; next }
  if (h ~ /^Riscos/)       { sRisc = 1; sect = "risc"; next }
  if (h ~ /^Hist/)         { sHist = 1; sect = "hist"; next }
  sect = "x"; next
}
/^### / {
  h = trim(substr(line, 5))
  if (sect == "esc" && h ~ /^Inclui/) { sInc = 1; subq = "inc"; next }
  if (sect == "esc" && h ~ /inclui/)  { sNInc = 1; subq = "ninc"; next }
  subq = ""
  next
}

sect == "dep" && line ~ /^- \*\*Depende de\*\*[ \t]*:/ {
  v = line; sub(/^[^:]*:/, "", v); DEP = trim(v); next
}
sect == "crit" && line ~ /(^|[ `|(])(grep|egrep|rg) / {
  # 4.161/4.255: grep de padrao textual em criterio de verificacao casa prosa/docblock
  # mesmo com fronteira de simbolo — \b/::/-> limitam a palavra, nao excluem comentario
  # (2a reincidencia LRN-031: \bSimbolo\b seguia casando docblock e o WARNING ficava
  # inerte onde mais importava). Absolvem so as formas que nao leem comentario:
  # Reflection, exclusao explicita (-v) ou padrao ancorado em inicio de linha ('^ / "^).
  if (line !~ /Reflection/ && line !~ / -[a-zA-Z]*v/ && line !~ /['"]\^/)
    nGrepSolto++
}
sect == "crit" && line ~ /(^|[ `|(])(grep|egrep) / {
  # 4.456: grep RECURSIVO cujo alvo e um diretorio inteiro sem caminho (`backend`, `.`)
  # casa cache/vendor/autoload e o criterio de ausencia nunca converge; `git grep` (so
  # rastreados) e caminho com "/" (subarvore escolhida) ficam fora; `rg` honra .gitignore
  s = line; off = 0
  while (match(s, /(^|[ `|(])(grep|egrep) [^`|]*/)) {
    c = substr(s, RSTART, RLENGTH); pre = substr(line, 1, off + RSTART - 1)
    off += RSTART + RLENGTH - 1; s = substr(s, RSTART + RLENGTH)
    if (pre ~ /git[ \t]*$/) continue
    sub(/^[ `|(]+/, "", c)
    if (c !~ / -[a-zA-Z]*[rR][a-zA-Z]*([ \t]|$)/ && c !~ /--recursive/) continue
    n = split(c, w, /[ \t]+/); npos = 0; last = ""
    for (i = 2; i <= n; i++) if (w[i] != "" && w[i] !~ /^-/) { npos++; last = w[i] }
    sub(/[.,;:)]+$/, "", last)
    if (npos >= 2 && last != "" && last !~ /\// && last !~ /['"]/) nGrepAmplo++
  }
}
sect == "crit" && line ~ /git diff/ {
  # 4.459: `git diff <default>...HEAD` com esperado VAZIO — em branch de feature o range
  # contra a default carrega as waves anteriores e o vazio e insatisfazivel por construcao;
  # "esta TASK nao tocou X" ancora na base da TASK (commit-pai). Range contra SHA/ref que
  # nao e a default fica fora; esperado "nao vazio" (presenca) fica fora.
  s = line; hit = 0
  while (match(s, /git diff[^`|]*/)) {
    c = substr(s, RSTART, RLENGTH); s = substr(s, RSTART + RLENGTH)
    if (c ~ /[ \t](origin\/)?(main|master|develop|development|trunk|<default>|<base>)\.\.\.?HEAD([ \t]|$)/) hit = 1
  }
  if (hit) {
    l = tolower(line)
    gsub(/não[- ]vazi[oa]/, "", l); gsub(/nao[- ]vazi[oa]/, "", l); gsub(/non-?empty/, "", l)
    if (l ~ /vazi[oa]|0 linhas|nenhuma? (arquivo|linha)|sem saída|sem saida/) nDiffBase++
  }
}
sect == "crit" && line ~ /(^|[ `|(])(grep|egrep|rg|sed) /{
  # 4.463: `$` NAO escapado dentro de aspas DUPLAS num grep/rg/sed de criterio — o shell
  # expande `$this`, `$HOME`, `${x}`, `$(…)` antes de a ferramenta ver o padrao, e o
  # comando busca outra coisa (em criterio de ausencia, nada: vazio verde). Absolvem
  # aspas simples (sem segmento duplo), `\$` escapado e `$` de fim de padrao (`"x$"`).
  s = line
  while (match(s, /(^|[ `|(])(grep|egrep|rg|sed) [^`|]*/)) {
    c = substr(s, RSTART, RLENGTH); s = substr(s, RSTART + RLENGTH)
    t = c; hit = 0
    while (match(t, /"[^"]*"/)) {
      q = substr(t, RSTART, RLENGTH); t = substr(t, RSTART + RLENGTH)
      gsub(/\\\$/, "", q)
      if (q ~ /\$[A-Za-z_{(0-9@*#?!]/) hit = 1
    }
    if (hit) nCifrao++
  }
}
sect == "crit" && line ~ /((HTTP[ \/]?|[Ss]tatus(Code|_code)?[ :=`"'*]*)[1-5][0-9][0-9]([^0-9]|$)|success["'`]?[ ]*[:=])/ {
  # 4.467: fato do contrato servidor→tela (status HTTP, envelope `success:`) fixado sem
  # ancora `arquivo:linha` no mesmo item — PLAN/SPEC nao e fonte do que o servidor
  # devolve hoje. Absolve qualquer `nome.ext:NNN` na linha; best-effort por linha.
  if (line !~ /\.[A-Za-z0-9]+:[0-9]+/) nContrato++
}
(sect == "crit" || sect == "gate9") && line ~ /--group[ \t]+[A-Za-z0-9_-]/ {
  # 4.215: lado comando — tag de grupo usada por comando de verificacao (linha sem negacao).
  # Ocorrencia precedida de "sem" ("nasce sem `--group X`") nao e comando e sai da conta
  # — por ocorrencia, as demais tags da linha seguem; "sem" nunca vira proibicao (4.454)
  lline = tolower(line)
  if (lline !~ /nunca|jamais|proib/ && index(lline, "não") == 0 && index(lline, " nao ") == 0) {
    s = line; off = 0
    while (match(s, /--group[ \t]+[A-Za-z0-9_-]+/)) {
      t = substr(s, RSTART, RLENGTH); sub(/^--group[ \t]+/, "", t)
      pre = tolower(substr(line, 1, off + RSTART - 1))
      if (pre !~ /(^|[^a-z])sem[ \t*_`]*$/) cmdGroup[t] = 1
      off += RSTART + RLENGTH - 1
      s = substr(s, RSTART + RLENGTH)
    }
  }
}
subq == "inc" && line ~ /(Permission|Security|Guard)[A-Za-z0-9_]*Test/ {
  # 4.233: arquivo de teste de seguranca citado no Inclui (padrao de NOME, best-effort
  # declarado no lint-contract — ausencia de achado nao prova ausencia de defeito)
  nSecTest++
  if (secName == "") { s = line; if (match(s, /[A-Za-z0-9_\/.-]*(Permission|Security|Guard)[A-Za-z0-9_]*Test[A-Za-z0-9_.]*/)) secName = substr(s, RSTART, RLENGTH) }
}
sect == "crit" { critAll = critAll " " line }
line ~ /(@group|--group)[ \t]+[A-Za-z0-9_-]/ {
  # 4.215: lado proibicao — linha com negacao citando a mesma tag, em qualquer secao
  lline = tolower(line)
  if (lline ~ /nunca|jamais|proib/ || index(lline, "não") > 0 || index(lline, " nao ") > 0) {
    s = line
    while (match(s, /(@group|--group)[ \t]+[A-Za-z0-9_-]+/)) {
      t = substr(s, RSTART, RLENGTH); sub(/^(@group|--group)[ \t]+/, "", t)
      prohGroup[t] = 1
      s = substr(s, RSTART + RLENGTH)
    }
  }
}
sect == "crit" && line ~ /^- \[[ xX]\]/ {
  ncrit++
  crit = crit " " line
  nItem++; items[nItem] = line
  next
}
sect == "crit" && nItem > 0 && line ~ /^[ \t]+[^ \t]/ { items[nItem] = items[nItem] " " line; next }
sect == "gate9" { g9 = g9 " " line; next }
sect == "hist" && line ~ /^\*\*Data (in[ií]+cio|conclus[aã]+o)\*\*[ \t]*:/ {
  # 4.337 (promocao do check adiado da 4.308): marca de relogio e timestamp ou lacuna —
  # prosa ("nao medida — lacuna declarada") ou data sem hora quebram o cycle-clock
  # (4.325) e derrubam a completude da amostra. Nao acusam: vazio, "—" exato (lacuna
  # nomeada canonica) e placeholder angular (template). A lacuna honesta e campo
  # vazio/"—", nunca prosa no lugar da marca. Fronteira com o cycle-clock declarada
  # no lint-contract: mesmo fato, momentos distintos (escrita vs medicao).
  v = line; sub(/^[^:]*:/, "", v); v = trim(v)
  if (v != "" && v != "—" && v !~ /^</ && v !~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]/)
    nMarcaProsa++
}
sect == "hist" {
  if (line ~ /^- \[ \]/) {
    if (index(line, "aprovado (wave") == 0 && index(line, "consolidado (") == 0) nGateAberto++
  }
  next
}

END {
  if (!hSlug)   emit("ERROR", "task-campo-ausente", "campo **Slug**: ausente ou vazio")
  if (!hStatus) emit("ERROR", "task-campo-ausente", "campo **Status**: ausente")
  else if (STATUS !~ /^(Todo|In Progress|Done|Blocked)$/)
    emit("ERROR", "task-status-enum", "Status \"" STATUS "\" fora de {Todo, In Progress, Done, Blocked}")
  if (!hWave) emit("ERROR", "task-campo-ausente", "campo **Wave**: ausente")
  if (!hTam)  emit("ERROR", "task-campo-ausente", "campo **Tamanho estimado**: ausente")
  else if (TAM !~ /^(small|medium)$/)
    emit("ERROR", "task-tamanho-enum", "Tamanho estimado \"" TAM "\" fora de {small, medium}")
  if (!hTipo) emit("WARNING", "task-tipo-ausente", "campo **Tipo**: ausente (auto-fix: feature)")
  else if (TIPO !~ /^(feature|bugfix|refactor|chore)$/)
    emit("ERROR", "task-tipo-enum", "Tipo \"" TIPO "\" fora de {feature, bugfix, refactor, chore}")
  if (!sDep)  emit("ERROR", "task-secao-ausente", "secao \"## Dependencias\" ausente")
  if (!sCtx)  emit("ERROR", "task-secao-ausente", "secao \"## Contexto\" ausente")
  if (!sEsc)  emit("ERROR", "task-secao-ausente", "secao \"## Escopo\" ausente")
  else {
    if (!sInc)  emit("ERROR", "task-secao-ausente", "subsecao \"### Inclui\" ausente")
    if (!sNInc) emit("ERROR", "task-secao-ausente", "subsecao \"### Nao inclui\" ausente")
  }
  if (!sCrit) emit("ERROR", "task-secao-ausente", "secao \"## Criterios de pronto\" ausente")
  if (!sRisc) emit("ERROR", "task-secao-ausente", "secao \"## Riscos especificos\" ausente")
  if (!sHist) emit("ERROR", "task-secao-ausente", "secao \"## Historico de execucao\" ausente")
  # nome do arquivo vs tipo
  if (TIPO == "bugfix" && FILE !~ /-fix-/)
    emit("WARNING", "task-nome-tipo", "Tipo bugfix sem marcador -fix- no nome do arquivo")
  if (TIPO == "refactor" && FILE !~ /-refactor-/)
    emit("WARNING", "task-nome-tipo", "Tipo refactor sem marcador -refactor- no nome do arquivo")
  if (TIPO == "chore" && FILE !~ /-chore-/)
    emit("WARNING", "task-nome-tipo", "Tipo chore sem marcador -chore- no nome do arquivo")
  # wave 2+ sem dependencia
  ldep = tolower(DEP)
  if (WAVE + 0 >= 2 && (DEP == "" || ldep == "nenhuma" || ldep == "nenhum" || ldep == "n/a" || ldep == "-"))
    emit("WARNING", "task-wave2-sem-dep", "Wave " WAVE " sem nenhuma dependencia declarada (suspeito)")
  # funcionalidade: primaria/transversal
  if (FUNC != "" && tolower(FUNC) !~ /^transversal/) {
    nfe = 0
    s = FUNC
    while (match(s, /FEAT-[0-9]+-[0-9]+/)) { nfe++; s = substr(s, RSTART + RLENGTH) }
    if (nfe >= 2 && index(FUNC, "(prim") == 0)
      emit("ERROR", "task-feat-sem-primaria", "2+ FEATs em Funcionalidade sem (primaria) nem forma transversal")
  }
  if (FUNC != "" && tolower(FUNC) ~ /^transversal/) {
    nfe = 0
    s = FUNC
    while (match(s, /FEAT-[0-9]+-[0-9]+/)) { nfe++; s = substr(s, RSTART + RLENGTH) }
    if (nfe < 2)
      emit("ERROR", "task-feat-transversal-uma", "forma transversal com apenas " nfe " FEAT (transversal exige 2+)")
  }
  # criterios de pronto
  if (sCrit && ncrit == 0) emit("ERROR", "task-criterios-vazios", "secao \"Criterios de pronto\" sem itens de checklist")
  else if (sCrit && REALIZA != "" && tolower(REALIZA) !~ /^(nenhuma|nenhum|n\/a|-)$/ && (critAll g9) !~ /AC-[0-9]+-[0-9]+/)
    emit("ERROR", "task-criterio-sem-ac", "nenhum criterio de pronto ou roteiro do gate 9 menciona AC")
  # tipo especifico
  if (TIPO == "bugfix" && !temACV) {
    if (REALIZA ~ /\/ *AC-/ || REALIZA ~ /AC-[0-9]/)
      emit("INFO", "task-bugfix-forma-legada", "AC violado na forma antiga dentro de Realiza (FRs) — nao reprova")
    else
      emit("ERROR", "task-bugfix-sem-ac-violado", "Tipo bugfix sem campo **AC violado**: preenchido")
  }
  if (TIPO == "refactor" && index(tolower(crit), "comportamento observ") == 0)
    emit("ERROR", "task-refactor-sem-identidade", "Tipo refactor sem criterio \"comportamento observavel identico\"")
  # done com gate aberto
  if (STATUS == "Done" && nGateAberto > 0)
    emit("WARNING", "task-done-gate-aberto", nGateAberto " item(ns) de Quality gates desmarcado(s) sem consolidacao declarada (4.90)")
  # criterio com grep de texto sem ancora
  if (nGrepSolto > 0)
    emit("WARNING", "task-criterio-grep-nao-ancorado", nGrepSolto " criterio(s) com grep/rg de padrao textual sem exclusao de comentario nem ancora executavel — fronteira de simbolo (\\b/::/->) limita a palavra mas segue casando docblock/prosa (4.161, 4.255)")
  # criterio de ausencia com grep recursivo sobre diretorio inteiro (raiz do modulo)
  if (nGrepAmplo > 0)
    emit("WARNING", "task-criterio-grep-alvo-amplo", nGrepAmplo " criterio(s) com grep recursivo sobre diretorio inteiro sem caminho fonte — casa cache/vendor/autoload e o criterio de ausencia nunca converge; prefira `git grep -w <simbolo> -- <dir-fonte>` (so rastreados, palavra inteira) (4.456)")
  # criterio de ausencia por diff ancorado na branch default (carrega as waves anteriores)
  if (nDiffBase > 0)
    emit("WARNING", "task-criterio-diff-base-vazio", nDiffBase " criterio(s) com `git diff <default>...HEAD` e esperado vazio — em branch de feature o range contra a default carrega as waves anteriores e o vazio e insatisfazivel; \"esta TASK nao tocou X\" ancora na base da TASK: `git diff <SHA do commit-pai>..HEAD -- <caminho>` (4.459)")
  # `$` nao escapado em aspas duplas: o shell expande antes de grep/rg/sed ver o padrao
  # status HTTP / envelope `success:` fixado sem ancora arquivo:linha da fonte
  if (nContrato > 0)
    emit("WARNING", "task-contrato-sem-ancora", nContrato " criterio(s) fixa(m) status HTTP ou `success:` sem ancora `arquivo:linha` da fonte no mesmo item — PLAN/SPEC nao e fonte do que o servidor devolve hoje; cite a rota/Action/DTO real (4.467)")
  if (nCifrao > 0)
    emit("WARNING", "task-criterio-cifrao-aspas-duplas", nCifrao " criterio(s) com `$` nao escapado dentro de aspas duplas em grep/rg/sed — o shell expande `$nome`/`${…}`/`$(…)` antes de a ferramenta ver o padrao e o comando busca outra coisa; use aspas simples ou `\\$` (4.463)")
  # comando de verificacao contradiz proibicao de tag da mesma TASK
  for (t in cmdGroup) if (t in prohGroup)
    emit("WARNING", "task-comando-contradiz-criterio", "comando de verificacao usa --group " t " e outra linha da mesma TASK proibe a tag " t " (4.215)")
  # teste de seguranca no Inclui + comando com tag de grupo, sem proibicao que o 4.215 pegue
  if (nSecTest > 0)
    for (t in cmdGroup) if (!(t in prohGroup))
      emit("WARNING", "task-prova-seguranca-com-grupo", "teste de seguranca no Inclui (" secName ") e comando de verificacao com --group " t " — confirme que a config default da suite nao exclui a tag (4.233)")
  # criterio de mutacao de escopo sem o par contavel N metodos / N provas — o numero
  # pode vir antes da palavra ("4 metodos") ou depois de rotulo ("metodos: 4"; 4.446);
  # `N` literal e numero por extenso nao contam: o par contavel e o digito (4.232)
  lcAll = tolower(critAll)
  if ((lcAll ~ /tenant|predicado de escopo|escopo de (dono|tenant|agregado)/) && lcAll ~ /muta/) {
    temMet = (lcAll ~ /[0-9]+[ \t]*m[eé]+todos?/ || lcAll ~ /m[eé]+todos?[^0-9:=]*[:=][ \t]*[0-9]+/)
    temProva = (lcAll ~ /[0-9]+[ \t]*provas?/ || lcAll ~ /provas?[^0-9:=]*[:=][ \t]*[0-9]+/)
    if (!(temMet && temProva))
      emit("WARNING", "task-mutacao-sem-contagem", "criterio menciona mutacao de predicado de escopo sem o par contavel \"N metodos ... N provas\" (4.232)")
  }
  # 4.447: esperado com placeholder — "OK (N tests)", "N > 0", "OK (N)" — e o estado honesto
  # da fixacao sem shell; o numero vem do baseline do developer. Conta, nao reprova.
  nPh = 0
  for (i = 1; i <= nItem; i++) {
    li = tolower(items[i])
    if (li ~ /\(n (tests?|testes?|assertions?)\)/ || li ~ /(^|[^a-z0-9_])n[ \t]*>=?[ \t]*[01]([^0-9]|$)/ || li ~ /ok \(n\)/) nPh++
  }
  if (nPh > 0)
    emit("WARNING", "task-criterio-esperado-placeholder", nPh " criterio(s) com placeholder no esperado (\"OK (N tests)\", \"N > 0\") — o numero vem do baseline do developer antes de comecar; a fixacao confere por Grep, nao executa (4.447)")
  # 4.368 (LRN-021, 2a reincidencia da 4.93): criterio que nomeia arquivo de teste como
  # alvo e cita comando de suite sem isolar o alvo — "OK (N tests)" do agregado nao prova
  # que o alvo rodou quando a config exclui por grupo/tag. Absolvem: --filter/--group/
  # grep/-k/-t/--testNamePattern no comando, ou o proprio arquivo citado dentro dele.
  nAlvo = 0; alvoTok = ""
  for (i = 1; i <= nItem; i++) {
    it = items[i]
    if (index(it, "`") == 0) continue
    if (!match(it, /[A-Za-z0-9_]+Test\.php|[A-Za-z0-9_.-]+\.(test|spec)\.[jt]sx?|[A-Za-z0-9_]+_test\.go|test_[A-Za-z0-9_]+\.py/)) continue
    tok = substr(it, RSTART, RLENGTH)
    s = it; iso = 0; hasCmd = 0
    while (match(s, /`[^`]+`/)) {
      seg = substr(s, RSTART + 1, RLENGTH - 2)
      if (seg ~ /(^|[ \t|])(grep|egrep|rg)([ \t]|$)/ || seg ~ /--filter|--group|--testNamePattern|--grep|(^|[ \t])-[kt][ \t]/ || index(seg, tok) > 0 || seg ~ /Test\.php|\.(test|spec)\.[jt]s|_test\.go|test_[A-Za-z0-9_]+\.py/) iso = 1
      if (seg ~ /(^|[ \t\/])(test|tests|phpunit|pest|jest|vitest|pytest|mocha|rspec|cargo|go)([ \t:]|$)/) hasCmd = 1
      s = substr(s, RSTART + RLENGTH)
    }
    if (hasCmd && !iso) { nAlvo++; if (alvoTok == "") alvoTok = tok }
  }
  if (nAlvo > 0)
    emit("WARNING", "task-criterio-alvo-nao-isolado", nAlvo " criterio(s) nomeia(m) arquivo de teste como alvo (" alvoTok ") e o comando de suite nao o isola (--filter/--group/grep/caminho) — agregado nao-vazio nao prova que o alvo rodou sob exclusao por grupo/tag (4.93/4.368)")
  # marca de relogio preenchida com prosa/data-sem-hora no Historico de execucao
  if (nMarcaProsa > 0)
    emit("WARNING", "task-marca-nao-timestamp", nMarcaProsa " campo(s) Data inicio/conclusao preenchido(s) sem timestamp (AAAA-MM-DDTHH:MM) — prosa ou lacuna declarada nao e marca: campo fica vazio ou recebe a marca medida (4.308/4.337)")
}
AWK

# lista de tecnologia da Etapa 5 do spec-validator (dono da lista: o SKILL.md)
TECH='PHP|Python|Java|JavaScript|TypeScript|Ruby|Go|Rust|Node.js|.NET|Vue|React|Angular|Laravel|Symfony|Django|Flask|Spring|Rails|Express|FastAPI|MySQL|PostgreSQL|MongoDB|Redis|Elasticsearch|DynamoDB|BigQuery|REST|GraphQL|gRPC|WebSocket|microservice|monolith|event-sourcing|CQRS|AWS|GCP|Azure|Lambda|S3|EC2|Cloud Run|Kubernetes|Docker|jQuery|Axios|Lodash|Pinia|Vuex|Redux'
# termos de area sensivel (lista canonica do gate 8 em portugues — 4.427); so padrao.
# Medido no acervo real (140 SPECs): "autenticado" (estado do ator), token e cookie
# (tecnica) eram 5 de 8 disparos e nenhum era demanda de seguranca — fora da lista.
SENS="login|senha|autoriz|permiss|sess(a|ã)o|upload|pagamento|cart(a|ã)o|dados pessoais|cpf|lgpd|criptograf|chave de api|redirecion"

# ---------- awk: BRIEF (decisão 4.519) ----------
# Só o campo Status do cabeçalho, contra o vocabulário do sabor (dono: index-contract.md).
# WARNING por desenho: o campo é escrito em prosa e o legado de campo carrega qualificador.
cat > "$TMP/brief.awk" <<'AWK'
function emit(sev, chk, det) { printf "%s\t%s\t%s (%s)\n", sev, chk, det, FILE }
function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
{ line = $0; sub(/\r$/, "", line) }
line ~ /^## / { exit }
!visto && line ~ /^\*\*Status\*\*[ \t]*:/ {
  visto = 1
  v = line; sub(/^[^:]*:/, "", v)
  p = index(v, " \302\267 **"); if (p > 0) v = substr(v, 1, p - 1)   # cabeçalho em linha única
  v = trim(v); l = tolower(v)
  if (SABOR == "avulso")      { ok = (l == "aberto" || l == "conclu\303\255do"); vocab = "Aberto, Conclu\303\255do" }
  else if (SABOR == "epico")  { ok = (l == "emitido" || l == "em execu\303\247\303\243o" || l == "conclu\303\255do"); vocab = "Emitido, em execu\303\247\303\243o, conclu\303\255do" }
  else { ok = (l ~ /^(rascunho|aguardando-produto|pronto|emitido|aceito|vetado)$/ || l ~ /^decomposto([ \t]|$)/); vocab = "rascunho, aguardando-produto, pronto, Emitido, Aceito, Vetado, decomposto" }
  if (!ok) emit("WARNING", "brief-status-enum", "Status \"" v "\" fora de {" vocab "} \342\200\224 qualificador vai ao Hist\303\263rico recente do INDEX ou ao ledger, nunca ao campo")
}
AWK

lint_file() { # $1 = caminho
  f="$1"
  b="$(basename "$f")"
  case "$b" in
    SPEC-*.md)
      n="$(printf '%s\n' "$b" | sed -n 's/^SPEC-\([0-9][0-9]*\)[-.].*/\1/p')"
      awk -v FILE="$b" -v SPECN="$n" -v TECH="$TECH" -v SENS="$SENS" -f "$TMP/spec.awk" "$f" >> "$OUT" ;;
    PLAN-*.md)
      n="$(printf '%s\n' "$b" | sed -n 's/^PLAN-\([0-9][0-9]*\)[-.].*/\1/p')"
      awk -v FILE="$b" -v PLANM="$n" -f "$TMP/plan.awk" "$f" >> "$OUT" ;;
    TASK-*-INDEX.md) : ;;
    TASK-*.md)
      awk -v FILE="$b" -f "$TMP/task.awk" "$f" >> "$OUT" ;;
    BRIEF-*.md)
      case "$b" in *-avulso.md) sabor="avulso" ;; *-epic.md) sabor="epico" ;; *) sabor="formal" ;; esac
      awk -v FILE="$b" -v SABOR="$sabor" -f "$TMP/brief.awk" "$f" >> "$OUT" ;;
    *)
      die2 "não reconheço o tipo de artefato: $f (esperado SPEC-*.md, PLAN-*.md, TASK-*.md ou BRIEF-*.md)" ;;
  esac
}

# checks cross-arquivo (só no modo diretório): overlap de FR entre PLANs e entre
# TASKs do mesmo PLAN; arquivo do Inclui repetido em TASKs da mesma wave (4.326);
# consumidora paralela a criadora (4.491); simbolo em 2+ Inclui sem dona unica (4.492)
lint_dir_cross() { # $1 = dir do slug
  d="$1"
  for f in "$d"/plans/PLAN-*.md; do
    [ -f "$f" ] || continue
    b="$(basename "$f")"
    awk -v FILE="$b" '
      /^## / { on = ($0 ~ /^## Cobertura/) ? 1 : 0; frmode = 0 }
      on && /^\*\*FRs cobertos( (integralmente|parcialmente|totalmente))?\*\*/ {
        v = $0; sub(/^[^:]*:/, "", v)
        # fronteira a esquerda: NFR-x-y nunca conta como FR-x-y (awk POSIX sem \b — 4.254)
        while (match(v, /(^|[^A-Za-z0-9])FR-[0-9]+-[0-9]+/)) {
          m = substr(v, RSTART, RLENGTH); sub(/^[^F]/, "", m)
          print m "\t" FILE; v = substr(v, RSTART + RLENGTH)
        }
        frmode = 1; next
      }
      on && /^\*\*/ { frmode = 0 }
      on && frmode && /^- / {
        v = $0
        if (match(v, /(^|[^A-Za-z0-9])FR-[0-9]+-[0-9]+/)) {
          m = substr(v, RSTART, RLENGTH); sub(/^[^F]/, "", m)
          print m "\t" FILE
        }
      }
    ' "$f"
  done > "$TMP/plancov.tsv"
  awk -F'\t' '
    { seen[$1] = ($1 in seen) ? seen[$1] ", " $2 : $2; cnt[$1]++ }
    END { for (fr in cnt) if (cnt[fr] > 1)
      printf "WARNING\tplan-overlap-fr\t%s coberto por %d PLANs (%s) — overlap nao justificado?\n", fr, cnt[fr], seen[fr] }
  ' "$TMP/plancov.tsv" >> "$OUT"

  for f in "$d"/tasks/TASK-*.md; do
    [ -f "$f" ] || continue
    b="$(basename "$f")"
    case "$b" in *-INDEX.md) continue ;; esac
    m="$(printf '%s\n' "$b" | sed -n 's/^TASK-\([0-9][0-9]*\)-[0-9][0-9]*[-.].*/\1/p')"
    [ -n "$m" ] || continue
    awk -v FILE="$b" -v M="$m" '
      /^\*\*Realiza \(FRs\)\*\*[ \t]*:/ {
        v = $0; sub(/^[^:]*:/, "", v)
        # mesma fronteira a esquerda do plancov (4.254)
        while (match(v, /(^|[^A-Za-z0-9])FR-[0-9]+-[0-9]+/)) {
          m = substr(v, RSTART, RLENGTH); sub(/^[^F]/, "", m)
          print M "\t" m "\t" FILE; v = substr(v, RSTART + RLENGTH)
        }
      }
    ' "$f"
  done > "$TMP/taskcov.tsv"
  awk -F'\t' '
    { k = $1 SUBSEP $2; seen[k] = (k in seen) ? seen[k] ", " $3 : $3; cnt[k]++; fr[k] = $2 }
    END { for (k in cnt) if (cnt[k] > 1)
      printf "WARNING\ttask-overlap-fr\t%s realizado por %d TASKs do mesmo PLAN (%s)\n", fr[k], cnt[k], seen[k] }
  ' "$TMP/taskcov.tsv" >> "$OUT"

  # mesmo arquivo no "Escopo > Inclui" de 2+ TASKs da mesma wave do mesmo PLAN (4.326).
  # Universo fechado (4.227): token com "/" e extensao final, sem "//" — o resto do
  # bullet nao emite nada. TASK Done ou sem Wave numerica fica fora da conta.
  for f in "$d"/tasks/TASK-*.md; do
    [ -f "$f" ] || continue
    b="$(basename "$f")"
    case "$b" in *-INDEX.md) continue ;; esac
    m="$(printf '%s\n' "$b" | sed -n 's/^TASK-\([0-9][0-9]*\)-[0-9][0-9]*[-.].*/\1/p')"
    [ -n "$m" ] || continue
    awk -v FILE="$b" -v M="$m" '
      function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
      { line = $0; sub(/\r$/, "", line) }
      sect == "" && line ~ /^\*\*Status\*\*[ \t]*:/ { v = line; sub(/^[^:]*:/, "", v); ST = trim(v) }
      sect == "" && line ~ /^\*\*Wave\*\*[ \t]*:/   { v = line; sub(/^[^:]*:/, "", v); WV = trim(v) }
      /^## /  { sect = (line ~ /^## Escopo/) ? "esc" : "x"; q = ""; next }
      /^### / { q = (sect == "esc" && line ~ /^### Inclui/) ? "inc" : ""; next }
      q == "inc" && line ~ /^- / {
        s = line
        while (match(s, /[A-Za-z0-9_.\/-]+/)) {
          t = substr(s, RSTART, RLENGTH); s = substr(s, RSTART + RLENGTH)
          sub(/[.-]+$/, "", t)
          if (index(t, "//") > 0) continue
          if (t !~ /\.[A-Za-z0-9]+$/) continue
          if (t !~ /\//) {
            # nome solto (4.454): entra so com extensao da allowlist e nome antes do ponto
            # (`v1.2`, `e.g.`, `.env` ficam fora) e nunca o nome de um artefato SDD citado
            # como referencia; casa pelo nome dentro da mesma wave, chave `*/nome`
            if (tolower(t) !~ /^[a-z0-9_][a-z0-9_.-]*\.(php|vue|ts|tsx|js|jsx|mjs|py|rb|go|java|kt|cs|sql|json|ya?ml|md|css|scss|html|twig|xml|toml)$/) continue
            if (t ~ /^(SPEC|PLAN|TASK|BRIEF|FEAT)-[0-9]/) continue
            # nome de framework/runtime em prosa ("componente em Vue.js") nao e arquivo
            if (tolower(t) ~ /^(vue|node|next|nuxt|react|angular|svelte|solid|preact|express|nest|three|chart|alpine|d3|jquery|ember|backbone|moment|day|anime|gsap|pixi|phaser|socket|rx|lodash|p5|vite|webpack|rollup|esbuild|babel|tailwind|bootstrap)\.(js|ts|io)$/) continue
            t = "*/" t
          }
          if (!(t in paths)) { paths[t] = 1; order[++np] = t }
        }
      }
      END {
        if (ST == "Done") exit
        if (WV !~ /^[0-9]+$/) exit
        for (i = 1; i <= np; i++) {
          t = order[i]
          if (t ~ /^\*\//) { print M "\t" WV "\t" t "\t" FILE "\tbare"; continue }
          print M "\t" WV "\t" t "\t" FILE "\tpath"
          # o caminho tambem concorre pelo nome: nome solto noutra TASK casa com ele
          n = split(t, a, "/"); print M "\t" WV "\t*/" a[n] "\t" FILE "\tderived"
        }
      }
    ' "$f"
  done > "$TMP/waveinc.tsv"
  awk -F'\t' '
    { k = $1 SUBSEP $2 SUBSEP $3
      if (!((k, $4) in has)) { has[k, $4] = 1; cnt[k]++; seen[k] = (k in seen) ? seen[k] ", " $4 : $4 }
      wv[k] = $2; p[k] = $3; g[k] = $1 SUBSEP $2
      if ($5 == "bare") bare[k] = 1
    }
    END {
      for (k in cnt) if (cnt[k] > 1 && p[k] !~ /^\*\//) {
        printf "WARNING\ttask-wave-overlap-arquivo\t%s no Inclui de %d TASKs da wave %s do mesmo PLAN (%s) — colisao de escrita em wave paralelizavel (4.228)\n", p[k], cnt[k], wv[k], seen[k]
        n = split(p[k], a, "/"); dup[g[k] SUBSEP "*/" a[n]] = 1
      }
      # chave por nome so emite quando ao menos uma TASK citou o nome solto (dois caminhos
      # distintos de mesmo basename nunca colidem por nome) e o caminho completo ainda nao
      # acusou o mesmo par (4.454)
      for (k in cnt) if (cnt[k] > 1 && p[k] ~ /^\*\// && (k in bare) && !((g[k] SUBSEP p[k]) in dup)) {
        b = p[k]; sub(/^\*\//, "", b)
        printf "WARNING\ttask-wave-overlap-arquivo\t%s no Inclui de %d TASKs da wave %s do mesmo PLAN (%s) — colisao de escrita em wave paralelizavel, casada pelo nome do arquivo citado sem diretorio (4.228, 4.454)\n", b, cnt[k], wv[k], seen[k]
      }
    }
  ' "$TMP/waveinc.tsv" >> "$OUT"

  # simbolo citado em crase nos Criterios/Roteiro de uma TASK e declarado em crase no
  # Inclui de outra TASK do mesmo PLAN, em wave igual ou anterior, sem `Depende de`
  # direto (4.491): a consumidora e candidata a rodar em paralelo com quem cria o que
  # ela verifica. Universo fechado (4.227): span INTEIRO em crase, forma de
  # identificador/caminho (sem espaco, >= 6 chars, com letra), nunca id de artefato
  # SDD. Absolvem: token tambem no Inclui da consumidora (contrato congelado, 4.106),
  # criadora ou consumidora Done, Wave nao numerica, wave da consumidora posterior.
  for f in "$d"/tasks/TASK-*.md; do
    [ -f "$f" ] || continue
    b="$(basename "$f")"
    case "$b" in *-INDEX.md) continue ;; esac
    m="$(printf '%s\n' "$b" | sed -n 's/^TASK-\([0-9][0-9]*\)-[0-9][0-9]*[-.].*/\1/p')"
    [ -n "$m" ] || continue
    id="$(printf '%s\n' "$b" | sed -n 's/^\(TASK-[0-9][0-9]*-[0-9][0-9]*\)[-.].*/\1/p')"
    awk -v FILE="$b" -v M="$m" -v ID="$id" '
      function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
      function simbolo(t) {
        if (t ~ /[ \t]/ || length(t) < 6 || t !~ /[A-Za-z]/) return 0
        if (t ~ /^(SPEC|PLAN|TASK|BRIEF|FEAT|AC|FR|NFR|COMP|DEC|MET)-[0-9]/) return 0
        return 1
      }
      { line = $0; sub(/\r$/, "", line) }
      sect == "" && line ~ /^\*\*Status\*\*[ \t]*:/ { v = line; sub(/^[^:]*:/, "", v); ST = trim(v) }
      sect == "" && line ~ /^\*\*Wave\*\*[ \t]*:/   { v = line; sub(/^[^:]*:/, "", v); WV = trim(v) }
      /^## /  { sect = (line ~ /^## Escopo/) ? "esc" : (line ~ /^## Crit/ || line ~ /^## Roteiro do gate 9/) ? "crit" : (line ~ /^## Depend/) ? "dep" : "x"; q = ""; next }
      /^### / { q = (sect == "esc" && line ~ /^### Inclui/) ? "inc" : ""; next }
      sect == "dep" && line ~ /^- \*\*Depende de\*\*[ \t]*:/ {
        v = line; sub(/^[^:]*:/, "", v)
        while (match(v, /TASK-[0-9]+-[0-9]+/)) { deps[substr(v, RSTART, RLENGTH)] = 1; v = substr(v, RSTART + RLENGTH) }
      }
      q == "inc" || sect == "crit" {
        s = line
        while (match(s, /`[^`]+`/)) {
          t = substr(s, RSTART + 1, RLENGTH - 2); s = substr(s, RSTART + RLENGTH)
          if (!simbolo(t)) continue
          if (q == "inc") inc[t] = 1; else crit[t] = 1
        }
      }
      END {
        if (ST == "Done") exit
        if (WV !~ /^[0-9]+$/) exit
        for (t in inc) print M "\t" ID "\t" WV "\tinc\t" t "\t" FILE
        for (t in crit) if (!(t in inc)) print M "\t" ID "\t" WV "\tcrit\t" t "\t" FILE
        for (t in deps) print M "\t" ID "\t" WV "\tdep\t" t "\t" FILE
      }
    ' "$f"
  done > "$TMP/symref.tsv"
  awk -F'\t' '
    $4 == "inc"  { k = $1 SUBSEP $5; cri[k] = (k in cri) ? cri[k] SUBSEP $2 : $2; wv[$2] = $3; file[$2] = $6 }
    $4 == "crit" { con[++nc] = $1 SUBSEP $5 SUBSEP $2; wv[$2] = $3; file[$2] = $6 }
    $4 == "dep"  { dep[$2 SUBSEP $5] = 1 }
    END {
      for (i = 1; i <= nc; i++) {
        split(con[i], a, SUBSEP); k = a[1] SUBSEP a[2]; t = a[2]; b = a[3]
        if (!(k in cri)) continue
        n = split(cri[k], cs, SUBSEP); m = 0; serial = 0
        for (j = 1; j <= n; j++) {
          c = cs[j]
          if (c == b) continue
          if (wv[b] + 0 > wv[c] + 0) continue
          # consumidora que depende de ALGUMA declarante esta serializada atras da
          # criadora; as demais declarantes carregam o token como contrato (4.106)
          if ((b SUBSEP c) in dep) { serial = 1; break }
          m++; ds[m] = c
        }
        if (serial || m == 0) continue
        # ordem estavel por nome de arquivo (saida determinista independe do `for in`)
        for (x = 2; x <= m; x++) { y = ds[x]; z = x - 1; while (z >= 1 && file[ds[z]] > file[y]) { ds[z + 1] = ds[z]; z-- }; ds[z + 1] = y }
        lista = ""
        for (x = 1; x <= m; x++) lista = lista (x > 1 ? ", " : "") file[ds[x]] " (wave " wv[ds[x]] ")"
        printf "WARNING\ttask-consumidor-paralelo-ao-criador\t%s citado nos Criterios/Roteiro de %s (wave %s) e declarado no Inclui de %s do mesmo PLAN, sem Depende de — consumidora nao serializada atras da criadora (4.491)\n", t, file[b], wv[b], lista
      }
    }
  ' "$TMP/symref.tsv" >> "$OUT"

  # simbolo em crase no Inclui de 2+ TASKs do mesmo PLAN sem dona unica (4.492):
  # nenhuma carregadora e alcancada por `Depende de` (fecho transitivo) de todas as
  # outras — o helper nasce em duas (ou em nenhuma) e a colisao so aparece no gate 7.
  # Universo: o mesmo span da 4.491 (symref), restrito a forma de simbolo — sem `/`
  # (arquivo e da 4.228), sem `=`/aspas (atributo), sem ponto + sufixo final (nome de
  # arquivo solto). Absolve o span que o PLAN do mesmo numero cita em crase: contrato
  # congelado na DEC (4.300) e compartilhado por desenho. Done e Wave nao numerica ja
  # ficam fora do symref.
  for f in "$d"/plans/PLAN-*.md; do
    [ -f "$f" ] || continue
    m="$(basename "$f" | sed -n 's/^PLAN-\([0-9][0-9]*\)[-.].*/\1/p')"
    [ -n "$m" ] || continue
    awk -v M="$m" '{ s = $0; while (match(s, /`[^`]+`/)) { print M "\t" substr(s, RSTART + 1, RLENGTH - 2); s = substr(s, RSTART + RLENGTH) } }' "$f"
  done > "$TMP/plancontrato.tsv"
  awk -F'\t' -v plano_f="$TMP/plancontrato.tsv" '
    function simb(t) {
      if (index(t, "/") || index(t, "=") || index(t, "\"") || index(t, "\047")) return 0
      if (t ~ /\.[A-Za-z0-9]+$/) return 0
      return 1
    }
    # alcanca(a, b): b e alcancavel de a pelas arestas Depende de (fecho transitivo);
    # qid isola o visitado por consulta — ciclo e do grafo (dep-ciclo), nao daqui
    function alcanca(a, b, qid,   n, i, q) {
      if (a == b) return 1
      if ((qid SUBSEP a) in vis) return 0
      vis[qid SUBSEP a] = 1
      n = split(adj[a], q, SUBSEP)
      for (i = 1; i <= n; i++) if (alcanca(q[i], b, qid)) return 1
      return 0
    }
    # fase pelo NOME do arquivo, nunca FNR == NR: plancontrato vazio (PLAN sem crase)
    # faria o symref inteiro cair aqui e o check nunca dispararia
    FILENAME == plano_f { plano[$1 SUBSEP $2] = 1; next }
    $4 == "inc" && simb($5) && !(($1 SUBSEP $5) in plano) { k = $1 SUBSEP $5; car[k] = (k in car) ? car[k] SUBSEP $2 : $2; cnt[k]++; wv[$2] = $3; file[$2] = $6 }
    $4 == "dep" { adj[$2] = ($2 in adj) ? adj[$2] SUBSEP $5 : $5 }
    END {
      for (k in cnt) {
        if (cnt[k] < 2) continue
        n = split(car[k], cs, SUBSEP); split(k, kk, SUBSEP); t = kk[2]
        dona = 0
        for (i = 1; i <= n && !dona; i++) {
          ok = 1
          for (j = 1; j <= n; j++) { if (j == i) continue; if (!alcanca(cs[j], cs[i], ++qn)) { ok = 0; break } }
          if (ok) dona = 1
        }
        if (dona) continue
        # ordem estavel por nome de arquivo (saida determinista independe do `for in`)
        for (x = 2; x <= n; x++) { y = cs[x]; z = x - 1; while (z >= 1 && file[cs[z]] > file[y]) { cs[z + 1] = cs[z]; z-- }; cs[z + 1] = y }
        lista = ""
        for (x = 1; x <= n; x++) lista = lista (x > 1 ? ", " : "") file[cs[x]] " (wave " wv[cs[x]] ")"
        printf "WARNING\ttask-compartilhado-sem-dono\t%s no Inclui de %d TASKs do mesmo PLAN (%s) sem criadora unica — nenhuma e alcancada por Depende de de todas as outras (4.492)\n", t, n, lista
      }
    }
  ' "$TMP/plancontrato.tsv" "$TMP/symref.tsv" >> "$OUT"
}

# --fix (4.478): só TASK, só as classes mecânicas; grava o arquivo apenas se mudou.
cat > "$TMP/fix-cifrao.awk" <<'AWK'
function fixseg(q,   inner, out, i, ch, nx) {
  inner = substr(q, 2, length(q) - 2)
  if (index(inner, "\047") == 0) return "\047" inner "\047"
  out = ""
  for (i = 1; i <= length(inner); i++) {
    ch = substr(inner, i, 1); nx = substr(inner, i + 1, 1)
    if (ch == "\\" && nx == "$") { out = out ch nx; i++; continue }
    if (ch == "$" && nx ~ /[A-Za-z_{(0-9@*#?!]/) { out = out "\\$"; continue }
    out = out ch
  }
  return "\"" out "\""
}
function fixspan(c,   out, q, t) {
  out = ""
  while (match(c, /"[^"]*"/)) {
    q = substr(c, RSTART, RLENGTH); t = q; gsub(/\\\$/, "", t)
    if (t ~ /\$[A-Za-z_{(0-9@*#?!]/) { q = fixseg(q); nfix++ }
    out = out substr(c, 1, RSTART - 1) q; c = substr(c, RSTART + RLENGTH)
  }
  return out c
}
BEGIN { sect = "x"; nfix = 0 }
/^## / { h = substr($0, 4); sub(/^[ \t]+/, "", h); sect = (h ~ /^Crit/) ? "crit" : "x"; print; next }
sect == "crit" && $0 ~ /(^|[ `|(])(grep|egrep|rg|sed) / {
  s = $0; out = ""
  while (match(s, /(^|[ `|(])(grep|egrep|rg|sed) [^`|]*/)) {
    rs = RSTART; rl = RLENGTH   # fixspan chama match() e sobrescreve RSTART/RLENGTH
    out = out substr(s, 1, rs - 1) fixspan(substr(s, rs, rl)); s = substr(s, rs + rl)
  }
  print out s; next
}
{ print }
END { print nfix > "/dev/stderr" }
AWK
fix_task() { # $1 = caminho da TASK
  f="$1"; b="$(basename "$f")"
  case "$b" in TASK-*-INDEX.md) return 0 ;; TASK-*.md) ;; *) return 0 ;; esac
  # (a) cifrão em aspas duplas, só em linha de Critérios com grep/egrep/rg/sed (regex do check)
  awk -f "$TMP/fix-cifrao.awk" "$f" > "$TMP/fix.new" 2> "$TMP/fix.n" || return 0
  nfix="$(tr -d '[:space:]' < "$TMP/fix.n")"
  case "$nfix" in ''|*[!0-9]*) nfix=0 ;; esac
  if [ "$nfix" -gt 0 ] && ! cmp -s "$f" "$TMP/fix.new"; then
    cat "$TMP/fix.new" > "$f"
    printf 'FIXED\ttask-criterio-cifrao-aspas-duplas\t%s segmento(s) em aspas duplas com `$` reescrito(s) — aspas simples, ou `\\$` quando ha aspas simples dentro (%s)\n' "$nfix" "$b" >> "$FIXES"
  fi
  # (b) seções de conteúdo fixo do template: Riscos específicos e Histórico de execução
  [ -f "$TPL" ] || return 0
  hasR=0; hasH=0
  grep -q '^## Riscos' "$f" && hasR=1
  grep -q '^## Hist' "$f" && hasH=1
  [ "$hasR" = 1 ] && [ "$hasH" = 1 ] && return 0
  awk '/^## Riscos/ { on = 1 } on && /^---[ \t]*$/ { exit } on { print }' "$TPL" > "$TMP/tpl.riscos"
  awk '/^## Hist/ { on = 1 } on { print }' "$TPL" > "$TMP/tpl.hist"
  [ -s "$TMP/tpl.riscos" ] && [ -s "$TMP/tpl.hist" ] || return 0
  [ -n "$(tail -c 1 "$f" 2>/dev/null)" ] && printf '\n' >> "$f"
  if [ "$hasR" = 0 ] && [ "$hasH" = 0 ]; then
    { printf '\n'; cat "$TMP/tpl.riscos"; printf -- '---\n\n'; cat "$TMP/tpl.hist"; } >> "$f"
    printf 'FIXED\ttask-secao-ausente\tsecao "## Riscos especificos" acrescentada do template (%s)\n' "$b" >> "$FIXES"
    printf 'FIXED\ttask-secao-ausente\tsecao "## Historico de execucao" acrescentada do template (%s)\n' "$b" >> "$FIXES"
  elif [ "$hasH" = 0 ]; then
    { printf '\n---\n\n'; cat "$TMP/tpl.hist"; } >> "$f"
    printf 'FIXED\ttask-secao-ausente\tsecao "## Historico de execucao" acrescentada do template (%s)\n' "$b" >> "$FIXES"
  else
    awk -v R="$TMP/tpl.riscos" '
      /^## Hist/ && !done { while ((getline l < R) > 0) print l; print "---"; print ""; done = 1 }
      { print }' "$f" > "$TMP/fix.new" && cat "$TMP/fix.new" > "$f"
    printf 'FIXED\ttask-secao-ausente\tsecao "## Riscos especificos" acrescentada do template (%s)\n' "$b" >> "$FIXES"
  fi
}
for arg in "$@"; do
  if [ -d "$arg" ]; then
    found=0
    for f in "$arg"/specs/SPEC-*.md "$arg"/plans/PLAN-*.md "$arg"/tasks/TASK-*.md; do
      [ -f "$f" ] || continue
      case "$(basename "$f")" in *-INDEX.md) continue ;; esac
      found=1
      [ "$FIX" = 1 ] && fix_task "$f"
      lint_file "$f"
    done
    [ "$found" = 1 ] || die2 "nenhum artefato SDD em: $arg"
    for f in "$arg"/briefs/BRIEF-*.md; do
      [ -f "$f" ] || continue
      lint_file "$f"
    done
    lint_dir_cross "$arg"
  elif [ -f "$arg" ]; then
    [ "$FIX" = 1 ] && fix_task "$arg"
    lint_file "$arg"
  else
    die2 "caminho não existe: $arg"
  fi
done

[ -s "$FIXES" ] && sort "$FIXES"
sort "$OUT"
if grep -q '^ERROR' "$OUT"; then exit 1; fi
exit 0
