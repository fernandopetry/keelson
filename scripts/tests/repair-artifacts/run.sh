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
nao "Status em frontmatter YAML não é negritado" "$out" "briefs/BRIEF-006.md:3	status: Aceito"
tem "frontmatter fica listado"            "$out" "LEFT	status-frontmatter	briefs/BRIEF-006.md:3"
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
tem "NEXT aponta o rebuild do INDEX"      "$out" "NEXT	alfa	/keelson:rebuild-index alfa"
grep -q '^\*\*Realiza\*\*: FR-001-001, FR-001-002$' "$S/plans/PLAN-001-demo-auth.md" && ok "arquivo gravado com a lista" || bad "arquivo gravado com a lista"
grep -q '^\*\*Observação do status\*\*: parcial — ver nota$' "$S/tasks/TASK-001-002-login-invalido.md" && ok "sufixo preservado em linha própria" || bad "sufixo preservado em linha própria" "$(sed -n 9,13p "$S/tasks/TASK-001-002-login-invalido.md")"
grep -q '^\*\*Realiza\*\*: FR-001-001..002$' "$S/legacy/antigo.md" && ok "legacy/ intacto" || bad "legacy/ intacto"
grep -q '^status: Aceito$' "$S/briefs/BRIEF-006.md" && ok "frontmatter intacto no disco" || bad "frontmatter intacto no disco"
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
if [ "$fail" -gt 0 ]; then echo "repair-artifacts: $fail de $total falharam"; exit 1; fi
echo "repair-artifacts: $total/$total verdes"
