#!/usr/bin/env bash
# run.sh — suíte de regressão do repair-artifacts.sh (decisão 4.530).
#
# Slug sintético montado sobre a fixture válida do grafo, com os defeitos de forma
# plantados por sed. Prova: cada classe consertada sai certa; o que não tem resposta
# única fica intocado e listado; sem --apply nada é escrito; --apply recusa (HOLD) fora
# de git, com árvore suja e quando o conserto revelaria ERROR; a 2ª passada é vazia.
#
# Uso: scripts/tests/repair-artifacts/run.sh
# Exit: 0 tudo verde · 1 alguma divergência. Bash 3.2-compatível.

set -u
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_PREFIX
LC_ALL=C
export LC_ALL

HERE="$(cd "$(dirname "$0")" && pwd)"
RA="$HERE/../../repair-artifacts.sh"
FIX="$HERE/../graph/fixtures/valido"
[ -f "$RA" ] || { echo "ERRO: não encontrado: $RA" >&2; exit 1; }
[ -d "$FIX" ] || { echo "ERRO: fixture do grafo ausente: $FIX" >&2; exit 1; }

TMP="$(mktemp -d)" || { echo "ERRO: mktemp falhou" >&2; exit 1; }
trap 'rm -rf "$TMP"' EXIT

fail=0; total=0
ok()  { total=$((total + 1)); echo "ok   $1"; }
bad() { total=$((total + 1)); fail=$((fail + 1)); echo "FAIL $1"; [ -n "${2:-}" ] && printf '%s\n' "$2" | sed 's/^/  /'; }
tem() { if printf '%s\n' "$2" | grep -qF -- "$3"; then ok "$1"; else bad "$1" "esperava: $3
obtido: $2"; fi; }
nao() { if printf '%s\n' "$2" | grep -qF -- "$3"; then bad "$1" "não esperava: $3"; else ok "$1"; fi; }
sub() { sed "$2" "$1" > "$1.tmp" && mv "$1.tmp" "$1"; }
soma() { find "$1" -type f | sort | xargs cksum | cksum; }

bash -n "$RA" && ok "bash -n repair-artifacts.sh" || bad "bash -n repair-artifacts.sh"

mk() { # monta o slug com os defeitos plantados em $1/docs/alfa
  D="$1/docs"; S="$D/alfa"; mkdir -p "$D"; cp -R "$FIX" "$S"; mkdir -p "$S/briefs" "$S/legacy"
  P="$S/plans/PLAN-001-demo-auth.md"
  sub "$P" 's/^\*\*Realiza\*\*: FR-001-001, FR-001-002$/**Realiza**: FR-001-001..002./'
  sub "$P" 's/^\*\*Realiza\*\*: FR-001-003$/**Realiza**: FR-001-003; NFR-001-001/'
  sub "$P" 's/^\*\*Dependências\*\*: COMP-001-001$/**Dependências**: `AuthRepositoryInterface` existente/'
  sub "$S/specs/SPEC-001-demo-auth.md" 's/(cobre FR-001-003, NFR-001-001)/(cobre FR-001-003 e NFR-001-001)/'
  T2="$S/tasks/TASK-001-002-login-invalido.md"
  sub "$T2" 's/^\*\*Realiza (FRs)\*\*: FR-001-002$/**Realiza (FRs)**: FR-001-001 a FR-001-002/'
  sub "$T2" 's/^\*\*Status\*\*: Todo$/**Status**: Done (parcial — ver nota)/'
  T3="$S/tasks/TASK-001-003-relatorio.md"
  sub "$T3" 's/^\*\*Status\*\*: Todo$/**Status**: Concluída/'
  sub "$T3" 's/^\*\*Realiza (FRs)\*\*: .*$/**Realiza (FRs)**: FR-001-001..009/'
  sub "$S/tasks/TASK-001-001-setup-auth.md" 's/^\*\*Status\*\*: Todo$/Status: Todo/'
  sub "$P" 's/^\*\*Status\*\*: Approved$/**Status**: Done (sugerido)/'
  printf '# BRIEF-002: A\n\n**Tipo**: avulso\n**Status**: Aceito (com ressalvas)\n\n## Critério de aceite\n- x\n' > "$S/briefs/BRIEF-002-a-avulso.md"
  printf '# BRIEF-003: B\n\n**Tipo**: avulso\n**Status**: Emitido\n\n## Critério de aceite\n- x\n' > "$S/briefs/BRIEF-003-b-avulso.md"
  printf '# BRIEF-004: C\n\n**Tipo**: avulso\n**Status**: Emitido\n\n## Critério de aceite\n- x\n\n## Execução\n- **Commit**: abc1234\n' > "$S/briefs/BRIEF-004-c-avulso.md"
  printf '# BRIEF-005: D\n\n**Slug**: alfa\nstatus: Aceito\n' > "$S/briefs/BRIEF-005.md"
  printf -- '---\nid: BRIEF-006\nstatus: Aceito\n---\n\n# BRIEF-006: E\n' > "$S/briefs/BRIEF-006.md"
  printf -- '---\nid: BRIEF-007\nstatus: Aceito\nresponsavel: fulano\n---\n\n# BRIEF-007: F\n' > "$S/briefs/BRIEF-007.md"
  printf '**Realiza**: FR-001-001..002\n' > "$S/legacy/antigo.md"
}

# ---------- sem --apply: relata e não escreve ----------
mk "$TMP/a"; S="$TMP/a/docs/alfa"
antes="$(soma "$S")"
out="$(bash "$RA" "$S" 2>&1)"; rc=$?
[ "$rc" -eq 0 ] && ok "dry-run sai 0" || bad "dry-run sai 0" "rc=$rc
$out"
[ "$antes" = "$(soma "$S")" ] && ok "dry-run não escreve nada" || bad "dry-run não escreve nada"
tem "faixa com .. vira lista"            "$out" "**Realiza**: FR-001-001, FR-001-002"
tem "; vira vírgula"                      "$out" "**Realiza**: FR-001-003, NFR-001-001"
tem "faixa com ' a ' vira lista"          "$out" "**Realiza (FRs)**: FR-001-001, FR-001-002"
tem "' e ' no cobre vira vírgula"         "$out" "(cobre FR-001-003, NFR-001-001)"
tem "Status sem negrito ganha negrito"    "$out" "WOULD	status-negrito	tasks/TASK-001-001-setup-auth.md:"
tem "TASK Concluída vira Done"            "$out" "**Status**: Concluída	**Status**: Done"
tem "sufixo sai do Status da TASK"        "$out" "WOULD	status-sufixo	tasks/TASK-001-002-login-invalido.md:"
tem "avulso Aceito vira Concluído"        "$out" "briefs/BRIEF-002-a-avulso.md:4	**Status**: Aceito (com ressalvas)	**Status**: Concluído"
tem "avulso Emitido sem prova vira Aberto" "$out" "briefs/BRIEF-003-b-avulso.md:4	**Status**: Emitido	**Status**: Aberto"
tem "avulso Emitido com SHA vira Concluído" "$out" "briefs/BRIEF-004-c-avulso.md:4	**Status**: Emitido	**Status**: Concluído"
tem "brief formal: status minúsculo sem negrito" "$out" "briefs/BRIEF-005.md:4	status: Aceito	**Status**: Aceito"
nao "faixa com ID inexistente não é expandida" "$out" "FR-001-009"
nao "prosa com crase não é tocada"        "$out" "AuthRepositoryInterface\` existente	"
tem "prosa fica listada como pendência"   "$out" "LEFT	nao-parseavel	plans/PLAN-001-demo-auth.md campo \"Dependências\""
nao "Done (sugerido) de PLAN não é promovido" "$out" "	**Status**: Done (sugerido)	"
tem "Done (sugerido) fica listado"        "$out" "LEFT	plan-status-enum"
tem "frontmatter de chaves conhecidas vira cabeçalho" "$out" "WOULD	status-cabecalho	briefs/BRIEF-006.md:3	status: Aceito (frontmatter YAML)	**Status**: Aceito"
tem "frontmatter com chave desconhecida fica listado" "$out" "LEFT	status-frontmatter	briefs/BRIEF-007.md:3"
nao "legacy/ fica fora"                   "$out" "legacy/"
tem "linha DELTA do slug"                 "$out" "DELTA	alfa	"

# ---------- --apply fora de git: HOLD ----------
out="$(bash "$RA" "$S" --apply 2>&1)"; rc=$?
[ "$rc" -eq 3 ] && ok "--apply fora de git sai 3" || bad "--apply fora de git sai 3" "rc=$rc"
tem "HOLD nomeia o motivo"                "$out" "HOLD	alfa	fora de repositório git"
[ "$antes" = "$(soma "$S")" ] && ok "HOLD não escreve" || bad "HOLD não escreve"

# ---------- --apply --allow-dirty: grava; 2ª passada vazia ----------
out="$(bash "$RA" "$S" --apply --allow-dirty 2>&1)"; rc=$?
[ "$rc" -eq 0 ] && ok "--apply --allow-dirty sai 0" || bad "--apply --allow-dirty sai 0" "rc=$rc
$out"
tem "linhas FIX no lugar de WOULD"        "$out" "FIX	aresta-lista	plans/PLAN-001-demo-auth.md:"
nao "sem INDEX no slug não há linha NEXT" "$out" "NEXT	alfa"
[ "$(bash "$RA" "$S" --count 2>&1)" = "0" ] && ok "--count é zero depois do --apply" || bad "--count é zero depois do --apply" "$(bash "$RA" "$S" --count 2>&1)"
grep -q '^\*\*Realiza\*\*: FR-001-001, FR-001-002$' "$S/plans/PLAN-001-demo-auth.md" && ok "arquivo gravado com a lista" || bad "arquivo gravado com a lista"
grep -q '^\*\*Observação do status\*\*: parcial — ver nota$' "$S/tasks/TASK-001-002-login-invalido.md" && ok "sufixo preservado em linha própria" || bad "sufixo preservado em linha própria" "$(sed -n 9,13p "$S/tasks/TASK-001-002-login-invalido.md")"
grep -q '^\*\*Realiza\*\*: FR-001-001..002$' "$S/legacy/antigo.md" && ok "legacy/ intacto" || bad "legacy/ intacto"
[ "$(sed -n 1,4p "$S/briefs/BRIEF-006.md" | tr '\n' '|')" = "# BRIEF-006: E||**Brief**: BRIEF-006|**Status**: Aceito|" ] && ok "frontmatter convertido no disco" || bad "frontmatter convertido no disco" "$(sed -n 1,5p "$S/briefs/BRIEF-006.md")"
grep -q '^status: Aceito$' "$S/briefs/BRIEF-007.md" && ok "frontmatter de chave desconhecida intacto" || bad "frontmatter de chave desconhecida intacto"
out="$(bash "$RA" "$S" --apply --allow-dirty 2>&1)"
nao "2ª passada não conserta nada (idempotente)" "$out" "FIX	"

# ---------- --apply em git: limpo grava, sujo recusa ----------
mk "$TMP/g"; S="$TMP/g/docs/alfa"
( cd "$TMP/g" && git init -q . && git add -A && git -c user.email=t@t -c user.name=t commit -q -m base ) >/dev/null 2>&1
echo "x" >> "$S/briefs/BRIEF-005.md"
out="$(bash "$RA" "$S" --apply 2>&1)"; rc=$?
[ "$rc" -eq 3 ] && ok "árvore suja: sai 3" || bad "árvore suja: sai 3" "rc=$rc"
tem "árvore suja: HOLD"                   "$out" "HOLD	alfa	diretório com mudança não commitada"
( cd "$TMP/g" && git checkout -q -- . ) >/dev/null 2>&1
out="$(bash "$RA" "$S" --apply 2>&1)"; rc=$?
[ "$rc" -eq 0 ] && ok "árvore limpa: grava" || bad "árvore limpa: grava" "rc=$rc
$out"
[ -n "$( cd "$TMP/g" && git status --porcelain )" ] && ok "git vê a mudança (desfazer por checkout)" || bad "git vê a mudança"

# ---------- INDEX: células dos Status consertados ----------
mkidx() { # $1 = dir do slug
  {
    printf '# Alfa\n\n**Slug**: alfa\n\n## Resumo\n\nx\n\n## Capacidades\n\n## SPECs\n\n| ID | T\303\255tulo | Status | Data |\n|---|---|---|---|\n| SPEC-001 | Demo | Approved | 2026-01-01 |\n\n'
    printf '## PLANs\n\n| ID | Cobre | FRs cobertos | Tasks | Status |\n|---|---|---|---|---|\n| PLAN-001 | SPEC-001 | FR-001-001 | 0/%s \342\217\270 | Done (sugerido) |\n\n' "$2"
    printf '## Avulsas\n\n| ID | T\303\255tulo | Status | Jira | Data |\n|---|---|---|---|---|\n| BRIEF-002 | A | Aceito (com ressalvas) | - | 2026-01-01 |\n| BRIEF-003 | B | Em revis\303\243o | - | 2026-01-01 |\n\n## Hist\303\263rico recente\n'
  } > "$1/INDEX.md"
}
mk "$TMP/i"; S="$TMP/i/docs/alfa"
NT=0; for t in "$S"/tasks/TASK-001-[0-9][0-9][0-9]*.md; do [ -f "$t" ] && NT=$((NT + 1)); done
mkidx "$S" "$NT"
[ "$(bash "$RA" "$S" --count 2>&1)" = "8" ] && ok "--count conta os Status a consertar" || bad "--count conta os Status a consertar" "$(bash "$RA" "$S" --count 2>&1)"
antes="$(cksum < "$S/INDEX.md")"
out="$(bash "$RA" "$S" 2>/dev/null)"
tem "INDEX: ensaio anuncia a célula"      "$out" "WOULD	index-status	INDEX.md:"
[ "$antes" = "$(cksum < "$S/INDEX.md")" ] && ok "INDEX: ensaio não escreve" || bad "INDEX: ensaio não escreve"
( cd "$TMP/i" && git init -q . && git add -A && git -c user.email=t@t -c user.name=t commit -q -m base ) >/dev/null 2>&1
out="$(bash "$RA" "$S" --apply --summary 2>"$TMP/i.err")"; rc=$?
[ "$rc" -eq 0 ] && ok "INDEX: --apply sai 0" || bad "INDEX: --apply sai 0" "rc=$rc
$out"
tem "INDEX: célula Status gravada"        "$out" "	Aceito (com ressalvas)	Concluído"
grep -q '^| BRIEF-002 | A | Concluído | - | 2026-01-01 |$' "$S/INDEX.md" && ok "INDEX: linha do avulso no disco" || bad "INDEX: linha do avulso no disco" "$(grep BRIEF-002 "$S/INDEX.md")"
tem "INDEX: célula Tasks recomputada"     "$out" "FIX	index-tasks	INDEX.md:"
grep -q "^| PLAN-001 | SPEC-001 | FR-001-001 | 2/$NT .* | Done (sugerido) |\$" "$S/INDEX.md" && ok "INDEX: Tasks no disco; Done (sugerido) intacto" || bad "INDEX: Tasks no disco; Done (sugerido) intacto" "$(grep PLAN-001 "$S/INDEX.md")"
tem "INDEX: célula que não bate fica LEFT" "$out" "LEFT	index-status	INDEX.md:"
grep -q '^| BRIEF-003 | B | Em revisão | - | 2026-01-01 |$' "$S/INDEX.md" && ok "INDEX: célula que não bate intacta" || bad "INDEX: célula que não bate intacta"
tem "INDEX: avulso sem linha fica LEFT"   "$out" "LEFT	index-status	INDEX.md BRIEF-004: sem linha"
nao "INDEX: linha nunca é criada"         "$(cat "$S/INDEX.md")" "BRIEF-004"
tem "INDEX: NEXT quando sobrou célula"    "$out" "NEXT	alfa	/keelson:rebuild-index alfa"
nao "--summary não suja o stdout"         "$out" "resumo do reparo"
tem "--summary sai no stderr"             "$(cat "$TMP/i.err")" "Gravado: "
tem "--help cita --count"                 "$(bash "$RA" --help 2>&1)" "--count"

# ---------- INDEX sem a tabela Avulsas: nada a espelhar, nenhum LEFT ----------
mk "$TMP/l"; S="$TMP/l/docs/alfa"; mkidx "$S" "$NT"
awk '/^## Avulsas/{skip=1} /^## Hist/{skip=0} !skip' "$S/INDEX.md" > "$S/INDEX.tmp" && mv "$S/INDEX.tmp" "$S/INDEX.md"
out="$(bash "$RA" "$S" 2>/dev/null)"
nao "sem tabela Avulsas: sem LEFT de INDEX" "$out" "LEFT	index-status"
nao "sem tabela Avulsas: sem NEXT"          "$out" "NEXT	alfa"
tem "sem tabela Avulsas: Tasks ainda alinha" "$out" "WOULD	index-tasks	INDEX.md:"

# ---------- INDEX sob HOLD parcial: só o que foi gravado ----------
mk "$TMP/j"; S="$TMP/j/docs/alfa"; mkidx "$S" "$NT"
sub "$S/tasks/TASK-001-004-fix-sessao.md" 's/^\*\*Realiza (FRs)\*\*: .*$/**Realiza (FRs)**: FR-001-001; FR-001-777/'
( cd "$TMP/j" && git init -q . && git add -A && git -c user.email=t@t -c user.name=t commit -q -m base ) >/dev/null 2>&1
out="$(bash "$RA" "$S" --apply 2>/dev/null)"
tem "HOLD parcial: célula do Status gravado entra" "$out" "FIX	index-status	INDEX.md:"
grep -q '^| BRIEF-002 | A | Concluído |' "$S/INDEX.md" && ok "HOLD parcial: INDEX acompanha o Status" || bad "HOLD parcial: INDEX acompanha o Status"

# ---------- INDEX com árvore suja: nada é escrito ----------
mk "$TMP/k"; S="$TMP/k/docs/alfa"; mkidx "$S" "$NT"
antes="$(cksum < "$S/INDEX.md")"
out="$(bash "$RA" "$S" --apply 2>/dev/null)"
tem "HOLD total: célula fica WOULD"       "$out" "WOULD	index-status	INDEX.md:"
[ "$antes" = "$(cksum < "$S/INDEX.md")" ] && ok "HOLD total: INDEX intacto" || bad "HOLD total: INDEX intacto"

# ---------- conserto que revelaria ERROR: HOLD ----------
mk "$TMP/e"; S="$TMP/e/docs/alfa"
sub "$S/tasks/TASK-001-004-fix-sessao.md" 's/^\*\*Realiza (FRs)\*\*: .*$/**Realiza (FRs)**: FR-001-001; FR-001-777/'
( cd "$TMP/e" && git init -q . && git add -A && git -c user.email=t@t -c user.name=t commit -q -m base ) >/dev/null 2>&1
out="$(bash "$RA" "$S" --apply 2>&1)"; rc=$?
[ "$rc" -eq 3 ] && ok "ERROR revelado: sai 3" || bad "ERROR revelado: sai 3" "rc=$rc
$out"
tem "ERROR revelado: HOLD explica"        "$out" "HOLD	alfa	campos de aresta não gravados"
tem "ERROR revelado: linha REVEALED"      "$out" "REVEALED	alfa	ref-quebrada"
tem "ERROR revelado: aresta fica WOULD"   "$out" "WOULD	aresta-lista	plans/PLAN-001-demo-auth.md:"
tem "ERROR revelado: Status é gravado"    "$out" "FIX	status-sabor	briefs/BRIEF-002-a-avulso.md:4"
grep -q '^\*\*Realiza\*\*: FR-001-001\.\.002\.$' "$S/plans/PLAN-001-demo-auth.md" && ok "ERROR revelado: aresta intacta no disco" || bad "ERROR revelado: aresta intacta no disco"
grep -q '^\*\*Status\*\*: Concluído$' "$S/briefs/BRIEF-002-a-avulso.md" && ok "ERROR revelado: Status gravado no disco" || bad "ERROR revelado: Status gravado no disco"
out="$(bash "$RA" "$S" --apply --allow-dirty --force 2>&1)"; rc=$?
[ "$rc" -eq 0 ] && ok "--force grava as arestas" || bad "--force grava as arestas" "rc=$rc
$out"
grep -q '^\*\*Realiza\*\*: FR-001-001, FR-001-002$' "$S/plans/PLAN-001-demo-auth.md" && ok "--force: aresta gravada" || bad "--force: aresta gravada"

# ---------- controle positivo da trava de aresta perdida (edge-diff com nome qualquer) ----------
T2="$FIX/tasks/TASK-001-002-login-invalido.md"
sed 's/^- \*\*Depende de\*\*: TASK-001-001$/- **Depende de**: nenhuma/' "$T2" > "$TMP/new"
bash "$HERE/../../edge-diff.sh" "$TMP/new" --old "$T2" 2>/dev/null | grep -q '^perdida' && ok "edge-diff acusa aresta perdida em arquivo de nome livre" || bad "edge-diff acusa aresta perdida em arquivo de nome livre"

# ---------- saída é UTF-8 íntegro mesmo com campo longo acentuado cortado ----------
mk "$TMP/u"; S="$TMP/u/docs/alfa"
# dois deslocamentos: em um deles o corte de 77 bytes cai no meio de um caractere de 2 bytes
longo="$(printf '\303\247%.0s' 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30 31 32 33 34 35 36 37 38 39 40)"
sub "$S/plans/PLAN-001-demo-auth.md" "s/^\(\*\*Realiza\*\*: FR-001-003; NFR-001-001\)\$/\1 a$longo/"
sub "$S/plans/PLAN-001-demo-auth.md" "s/ existente\$/ existente $longo/"
out="$(bash "$RA" "$S" 2>&1)"
tem "campo longo acentuado fica em LEFT" "$out" "existente $(printf "\303\247")"
if printf '%s\n' "$out" | iconv -f UTF-8 -t UTF-8 >/dev/null 2>&1; then ok "saída é UTF-8 íntegro"; else bad "saída é UTF-8 íntegro"; fi

# ---------- --all ----------
mk "$TMP/m"; cp -R "$TMP/m/docs/alfa" "$TMP/m/docs/beta"; mkdir -p "$TMP/m/docs/_meta"
out="$(bash "$RA" --all "$TMP/m/docs" 2>&1)"; rc=$?
[ "$rc" -eq 0 ] && ok "--all sai 0" || bad "--all sai 0" "rc=$rc"
tem "--all prefixa o slug"                "$out" "WOULD	aresta-lista	beta/plans/PLAN-001-demo-auth.md:"
bash "$RA" > /dev/null 2>&1; [ $? -eq 2 ] && ok "sem argumento sai 2" || bad "sem argumento sai 2"
bash "$RA" "$TMP/nao-existe" > /dev/null 2>&1; [ $? -eq 2 ] && ok "diretório inexistente sai 2" || bad "diretório inexistente sai 2"

echo ""
# ---------- faixa em bullet de cobertura, célula Tasks com texto a mais, avulso parado ----------
mk "$TMP/n"; S="$TMP/n/docs/alfa"
P="$(ls "$S"/plans/PLAN-001-*.md)"
awk '/^\*\*FRs cobertos\*\*/ { print "**FRs cobertos**:"; print ""; print "- FR-001-001 a FR-001-003 (todos)"; next } { print }' "$P" > "$P.t" && mv "$P.t" "$P"
NT=0; for t in "$S"/tasks/TASK-001-[0-9][0-9][0-9]*.md; do [ -f "$t" ] || continue; NT=$((NT + 1)); done
mkidx "$S" "$NT"
sed 's/| PLAN-001 | SPEC-001 | FR-001-001 | [^|]*|/| PLAN-001 | SPEC-001 | FR-001-001 | CELULA |/' "$S/INDEX.md" > "$S/INDEX.t" && mv "$S/INDEX.t" "$S/INDEX.md"
( cd "$TMP/n" && git init -q . && git add -A && GIT_AUTHOR_DATE="2026-01-01T00:00:00Z" GIT_COMMITTER_DATE="2026-01-01T00:00:00Z" git -c user.email=t@t -c user.name=t commit -q -m base ) >/dev/null 2>&1
out="$(bash "$RA" "$S" 2>/dev/null)"
tem "bullet de cobertura com faixa é expandido" "$out" "WOULD	aresta-lista	plans/PLAN-001-demo-auth.md:"
tem "bullet de cobertura: lista por vírgula"   "$out" "- FR-001-001, FR-001-002, FR-001-003"
tem "avulso aberto parado é listado"           "$out" "LEFT	avulso-parado	briefs/"
nao "sem --close-stale nada é encerrado"       "$out" "status-parado"
out="$(bash "$RA" "$S" --close-stale 2>/dev/null)"
tem "--close-stale encerra o avulso parado"    "$out" "WOULD	status-parado	briefs/"
tem "--close-stale leva o motivo à observação" "$out" "**Status**: Concluído"
out="$(bash "$RA" "$S" --stale-days 99999 2>/dev/null)"
nao "abaixo do limiar o avulso não é listado"  "$out" "avulso-parado"
# célula Tasks sem TASK consertada: só o texto a mais sai; contagem que diverge fica
bash "$RA" "$S" --apply --close-stale >/dev/null 2>&1
( cd "$TMP/n" && git add -A && git -c user.email=t@t -c user.name=t commit -q -m reparo ) >/dev/null 2>&1
cel="$(awk -F'|' '/^\| PLAN-001 /{gsub(/^ +| +$/, "", $5); print $5}' "$S/INDEX.md")"
sed "s#| $cel |#| $cel Done |#" "$S/INDEX.md" > "$S/INDEX.t" && mv "$S/INDEX.t" "$S/INDEX.md"
( cd "$TMP/n" && git add -A && git -c user.email=t@t -c user.name=t commit -q -m celula ) >/dev/null 2>&1
out="$(bash "$RA" "$S" 2>/dev/null)"
tem "célula Tasks com texto a mais é normalizada" "$out" "WOULD	index-tasks	INDEX.md:"
# o commit do próprio reparo (acerto de Status, poucas linhas) não zera a idade do avulso
printf '# BRIEF-090: parado\n\n**Status**: Emitido\n\n## Pedido como dito\n\nx\n\ny\n\nz\n' > "$S/briefs/BRIEF-090-parado-avulso.md"
( cd "$TMP/n" && git add -A && GIT_AUTHOR_DATE="2026-01-01T00:00:00Z" GIT_COMMITTER_DATE="2026-01-01T00:00:00Z" git -c user.email=t@t -c user.name=t commit -q -m antigo ) >/dev/null 2>&1
bash "$RA" "$S" --apply >/dev/null 2>&1
grep -q '^\*\*Status\*\*: Aberto' "$S/briefs/BRIEF-090-parado-avulso.md" && ok "Emitido vira Aberto" || bad "Emitido vira Aberto"
( cd "$TMP/n" && git add -A && git -c user.email=t@t -c user.name=t commit -q -m "reparo de status" ) >/dev/null 2>&1
out="$(bash "$RA" "$S" 2>/dev/null)"
tem "commit de acerto de Status não zera a idade" "$out" "LEFT	avulso-parado	briefs/BRIEF-090-parado-avulso.md"
sed "s#| $cel Done |#| $cel (nota humana) |#" "$S/INDEX.md" > "$S/INDEX.t" && mv "$S/INDEX.t" "$S/INDEX.md"
out="$(bash "$RA" "$S" 2>/dev/null)"
nao "célula Tasks com nota humana não é tocada" "$out" "index-tasks	INDEX.md"
sed "s#| $cel (nota humana) |#| $cel Done |#" "$S/INDEX.md" > "$S/INDEX.t" && mv "$S/INDEX.t" "$S/INDEX.md"
# frontmatter com chave em maiúscula e linha já em negrito; avulso "Implementado"
printf -- '---\nBrief: BRIEF-092\nStatus: Aceito\n**Jira**: X-2\n---\n\n# BRIEF-092: H\n' > "$S/briefs/BRIEF-092.md"
printf '# BRIEF-093: I\n\n**Tipo**: avulso\n**Status**: Implementado (aguarda commit)\n\n## Crit\303\251rio de aceite\n- x\n' > "$S/briefs/BRIEF-093-i-avulso.md"
out="$(bash "$RA" "$S" 2>/dev/null)"
tem "frontmatter: chave maiúscula e linha em negrito" "$out" "WOULD	status-cabecalho	briefs/BRIEF-092.md:3"
tem "avulso Implementado vira Concluído" "$out" "briefs/BRIEF-093-i-avulso.md:4	**Status**: Implementado (aguarda commit)	**Status**: Concluído"
# negrito nas células do INDEX: sai só quando, sem ele, a célula é o valor certo
( cd "$TMP/n" && git add -A && git -c user.email=t@t -c user.name=t commit -q -m pre-negrito ) >/dev/null 2>&1
bash "$RA" "$S" --apply >/dev/null 2>&1
( cd "$TMP/n" && git add -A && git -c user.email=t@t -c user.name=t commit -q -m limpo ) >/dev/null 2>&1
cel="$(awk -F'|' '/^\| PLAN-001 /{gsub(/^ +| +$/, "", $5); print $5}' "$S/INDEX.md")"
stc="$(awk -F'|' '/^\| PLAN-001 /{gsub(/^ +| +$/, "", $6); print $6}' "$S/INDEX.md")"
sed "s#| $cel | $stc |#| **$cel** | **$stc** |#" "$S/INDEX.md" > "$S/INDEX.t" && mv "$S/INDEX.t" "$S/INDEX.md"
out="$(bash "$RA" "$S" 2>/dev/null)"
tem "negrito na célula Tasks sai" "$out" "WOULD	index-tasks	INDEX.md:"
sed "s#| \*\*$cel\*\* |#| **99/99** |#" "$S/INDEX.md" > "$S/INDEX.t" && mv "$S/INDEX.t" "$S/INDEX.md"
out="$(bash "$RA" "$S" 2>/dev/null)"
nao "negrito com contagem divergente fica" "$out" "index-tasks	INDEX.md"
git -C "$TMP/n" checkout -q -- . 2>/dev/null
# frontmatter sem heading logo depois: os campos ficam no lugar do bloco
printf -- '---\nid: BRIEF-091\nstatus: Aceito\n---\n\n**Jira**: X-1\n\n# BRIEF-091: G\n' > "$S/briefs/BRIEF-091.md"
bash "$RA" "$S" --apply --allow-dirty >/dev/null 2>&1
[ "$(sed -n 1,2p "$S/briefs/BRIEF-091.md" | tr '\n' '|')" = "**Brief**: BRIEF-091|**Status**: Aceito|" ] && ok "frontmatter sem heading: campos no lugar do bloco" || bad "frontmatter sem heading: campos no lugar do bloco" "$(sed -n 1,6p "$S/briefs/BRIEF-091.md")"

sed "s#| $cel Done |#| 99/99 |#" "$S/INDEX.md" > "$S/INDEX.t" && mv "$S/INDEX.t" "$S/INDEX.md"
out="$(bash "$RA" "$S" 2>/dev/null)"
nao "célula Tasks que diverge na contagem não é tocada" "$out" "index-tasks	INDEX.md"

if [ "$fail" -gt 0 ]; then echo "repair-artifacts: $fail de $total falharam"; exit 1; fi
echo "repair-artifacts: $total/$total verdes"