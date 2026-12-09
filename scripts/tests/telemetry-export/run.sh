#!/usr/bin/env bash
# run.sh — suíte de regressão do telemetry-export (decisão 4.525).
#
# Roda o hook de verdade (stdin JSON, python3) contra repositórios sintéticos.
# Regras provadas: abertura de sessão exporta o lote arquivado sem TSV; o hook nunca
# escreve no stdout; source fora de startup/resume, projeto sem ficha, ficha ilegível,
# projeto sem ledger e `telemetry.export: false` não escrevem nada; lote que outra
# branch já commitou não renasce untracked (o merge dela segue possível); a casa da sessão que retoma
# não vira foto de parada (a de outra sessão vira); segunda execução não reescreve;
# sem `--sync` o export sai em segundo plano e termina sozinho.
#
# Uso: scripts/tests/telemetry-export/run.sh
# Exit: 0 tudo verde · 1 alguma divergência. Bash 3.2-compatível.

# shellcheck disable=SC2034  # st/antes/FOTO são lidos pelas condições que `prova` avalia com eval
set -u
LC_ALL=C
export LC_ALL

HERE="$(cd "$(dirname "$0")" && pwd)"
HOOK="$HERE/../../../hooks/telemetry-export.sh"

[ -f "$HOOK" ] || { echo "ERRO: hook não encontrado em $HOOK" >&2; exit 1; }
if ! command -v python3 >/dev/null 2>&1; then
  echo "telemetry-export: AVISO — python3 ausente, o hook degrada para exit 0 e a suíte não prova nada; pulando." >&2
  exit 0
fi

# git herdado de contexto de hook (pre-commit exporta GIT_INDEX_FILE etc.) apontaria os
# repositórios sintéticos para o repo de fora
unset GIT_DIR GIT_INDEX_FILE GIT_WORK_TREE GIT_PREFIX GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES 2>/dev/null || true

TMP="$(mktemp -d)" || { echo "ERRO: mktemp falhou" >&2; exit 1; }
trap 'rm -rf "$TMP"' EXIT

fail=0
total=0
ok()    { total=$((total + 1)); echo "ok   $1"; }
falha() { total=$((total + 1)); echo "FAIL $1"; fail=$((fail + 1)); }
prova() { if eval "$2"; then ok "$1"; else falha "$1"; fi; }

evento() { # arquivo ts
  printf 'ts: %s · tipo: gate · origem: code-reviewer · slug: s1\ngate 1-7: APROVADO\ngate: 1-7\nveredito: aprovado\ntentativa: 1\ntask: TASK-001-001\n' "$2" > "$1"
}

projeto() { # dir [ficha-json] — ficha + uma casa com um lote arquivado
  mkdir -p "$1"
  ficha="${2:-}"; [ -n "$ficha" ] || ficha='{"docsRoot": "docs"}'
  printf '%s\n' "$ficha" > "$1/keelson.config.json"
  casa="$1/thoughts/local/sessions/20260901-100000-aaaa1111"
  mkdir -p "$casa/ledger/reported-20260901-120000"
  printf 'sessao: aaaa1111-sessao-a\niniciada: 2026-09-01T10:00:00-0300\nestado: reportada\nslugs: s1\n' > "$casa/session.meta"
  evento "$casa/ledger/reported-20260901-120000/20260901-110000-gate-code-reviewer.md" "2026-09-01T11:00:00-0300"
}

roda() { # payload-json [--sync] -> $TMP/out, $st
  printf '%s' "$1" | env -u CLAUDE_CODE_SESSION_ID -u KEELSON_SESSAO bash "$HOOK" "${2:-}" > "$TMP/out" 2>&1
  st=$?
}

LOTE="docs/_meta/telemetry/20260901-100000-aaaa1111--reported-20260901-120000.tsv"

# 1. abertura de sessão exporta o lote pendente, em silêncio
P1="$TMP/p1"; projeto "$P1"
roda "{\"source\": \"startup\", \"cwd\": \"$P1\", \"session_id\": \"cccc3333-sessao-nova\"}" --sync
prova startup-exporta-lote '[ -f "$P1/$LOTE" ]'
prova startup-conteudo 'grep -q "	gate	code-reviewer	s1	1-7	aprovado	1	TASK-001-001" "$P1/$LOTE"'
prova startup-silencio '[ "$st" -eq 0 ] && [ ! -s "$TMP/out" ]'

# 2. segunda abertura não reescreve o arquivo
antes="$(ls -l "$P1/$LOTE")"; cp "$P1/$LOTE" "$TMP/copia"
roda "{\"source\": \"resume\", \"cwd\": \"$P1\", \"session_id\": \"cccc3333-sessao-nova\"}" --sync
prova resume-idempotente 'cmp -s "$TMP/copia" "$P1/$LOTE" && [ "$antes" = "$(ls -l "$P1/$LOTE")" ]'

# 3. source fora de startup/resume → nada
for src in compact clear ""; do
  P3="$TMP/p3-${src:-vazio}"; projeto "$P3"
  roda "{\"source\": \"$src\", \"cwd\": \"$P3\"}" --sync
  prova "source-${src:-vazio}-nao-exporta" '[ ! -d "$P3/docs" ] && [ "$st" -eq 0 ] && [ ! -s "$TMP/out" ]'
done

# 4. projeto sem ficha → nada
P4="$TMP/p4"; projeto "$P4"; rm -f "$P4/keelson.config.json"
roda "{\"source\": \"startup\", \"cwd\": \"$P4\"}" --sync
prova sem-ficha-nao-exporta '[ ! -d "$P4/docs" ] && [ "$st" -eq 0 ] && [ ! -s "$TMP/out" ]'

# 5. projeto com ficha e sem ledger → nada, e nenhuma pasta nasce
P5="$TMP/p5"; mkdir -p "$P5"; printf '{"docsRoot": "docs"}\n' > "$P5/keelson.config.json"
roda "{\"source\": \"startup\", \"cwd\": \"$P5\", \"session_id\": \"cccc3333-sessao-nova\"}" --sync
prova sem-ledger-nao-cria-nada '[ ! -d "$P5/docs" ] && [ ! -d "$P5/thoughts" ] && [ "$st" -eq 0 ]'

# 6. telemetry.export: false desliga
P6="$TMP/p6"; projeto "$P6" '{"docsRoot": "docs", "telemetry": {"export": false}}'
roda "{\"source\": \"startup\", \"cwd\": \"$P6\"}" --sync
prova desligado-na-ficha '[ ! -d "$P6/docs" ] && [ "$st" -eq 0 ] && [ ! -s "$TMP/out" ]'

# 7. casa parada com evento ativo: a de outra sessão vira foto; a de quem retoma, não
P7="$TMP/p7"; projeto "$P7"
parada="$P7/thoughts/local/sessions/20260801-100000-bbbb2222"
mkdir -p "$parada/ledger"
printf 'sessao: bbbb2222-sessao-b\niniciada: 2026-08-01T10:00:00-0300\nestado: ativa\nslugs: s1\n' > "$parada/session.meta"
evento "$parada/ledger/20260801-110000-gate-code-reviewer.md" "2026-08-01T11:00:00-0300"
find "$parada" -exec touch -t 202608011200 {} +
FOTO="$P7/docs/_meta/telemetry/20260801-100000-bbbb2222--abandonada.tsv"
roda "{\"source\": \"resume\", \"cwd\": \"$P7\", \"session_id\": \"bbbb2222-sessao-b\"}" --sync
prova retomada-nao-fotografa-a-propria-casa '[ ! -f "$FOTO" ] && [ -f "$P7/$LOTE" ]'
find "$parada" -exec touch -t 202608011200 {} +
roda "{\"source\": \"startup\", \"cwd\": \"$P7\", \"session_id\": \"cccc3333-sessao-nova\"}" --sync
prova outra-sessao-fotografa-a-parada '[ -f "$FOTO" ]'
prova casa-parada-intocada '[ -f "$parada/ledger/20260801-110000-gate-code-reviewer.md" ] && grep -qx "estado: ativa" "$parada/session.meta"'
prova nenhuma-casa-nova '[ "$(ls "$P7/thoughts/local/sessions" | wc -l | tr -d " ")" = "2" ]'

# 7b. ficha ilegível não é "ligado"
P7B="$TMP/p7b"; projeto "$P7B" '{"docsRoot": "docs", "telemetry": {"export": fal'
roda "{\"source\": \"startup\", \"cwd\": \"$P7B\"}" --sync
prova ficha-ilegivel-nao-exporta '[ ! -d "$P7B/docs" ] && [ "$st" -eq 0 ] && [ ! -s "$TMP/out" ]'

# 7c. lote commitado em outra branch não renasce untracked: o merge dela segue possível
PG="$TMP/pg"; projeto "$PG"
G() { git -C "$PG" -c user.name=t -c user.email=t@t.invalid -c commit.gpgsign=false "$@"; }
G init -q -b main . && printf 'thoughts/\n' > "$PG/.gitignore"
G add .gitignore keelson.config.json && G commit -q -m base
G checkout -q -b entrega
roda "{\"source\": \"startup\", \"cwd\": \"$PG\", \"session_id\": \"cccc3333-sessao-nova\"}" --sync
prova git-branch-de-trabalho-exporta '[ -f "$PG/$LOTE" ]'
G add docs && G commit -q -m "chore(keelson): telemetry"
G checkout -q main
prova git-main-sem-o-arquivo '[ ! -f "$PG/$LOTE" ]'
roda "{\"source\": \"startup\", \"cwd\": \"$PG\", \"session_id\": \"cccc3333-sessao-nova\"}" --sync
prova git-nao-recria-o-que-outra-branch-commitou '[ ! -f "$PG/$LOTE" ] && [ -z "$(G status --porcelain)" ]'
prova git-merge-da-branch-segue-possivel 'G merge -q entrega >/dev/null 2>&1 && [ -f "$PG/$LOTE" ]'
# lote novo, que nenhum ref carrega, sai normalmente
casa2="$PG/thoughts/local/sessions/20260902-100000-dddd4444"
mkdir -p "$casa2/ledger/reported-20260902-120000"
printf 'sessao: dddd4444-sessao-d\niniciada: 2026-09-02T10:00:00-0300\nestado: reportada\nslugs: s1\n' > "$casa2/session.meta"
evento "$casa2/ledger/reported-20260902-120000/20260902-110000-gate-code-reviewer.md" "2026-09-02T11:00:00-0300"
roda "{\"source\": \"startup\", \"cwd\": \"$PG\", \"session_id\": \"cccc3333-sessao-nova\"}" --sync
prova git-lote-inedito-exporta '[ -f "$PG/docs/_meta/telemetry/20260902-100000-dddd4444--reported-20260902-120000.tsv" ]'

# 8. payload ilegível ou cwd inexistente → exit 0 em silêncio
roda 'isto nao e json' --sync
prova payload-ilegivel '[ "$st" -eq 0 ] && [ ! -s "$TMP/out" ]'
roda "{\"source\": \"startup\", \"cwd\": \"$TMP/nao-existe\"}" --sync
prova cwd-inexistente '[ "$st" -eq 0 ] && [ ! -s "$TMP/out" ]'

# 9. sem --sync: o hook volta já e o export termina em segundo plano
P9="$TMP/p9"; projeto "$P9"
roda "{\"source\": \"startup\", \"cwd\": \"$P9\", \"session_id\": \"cccc3333-sessao-nova\"}"
prova segundo-plano-silencio '[ "$st" -eq 0 ] && [ ! -s "$TMP/out" ]'
i=0; while [ ! -f "$P9/$LOTE" ] && [ "$i" -lt 100 ]; do sleep 0.1; i=$((i + 1)); done
prova segundo-plano-exporta '[ -f "$P9/$LOTE" ]'

echo "---"
if [ "$fail" -gt 0 ]; then
  echo "telemetry-export: $fail de $total casos falharam"
  exit 1
fi
echo "telemetry-export: $total casos verdes"
exit 0
