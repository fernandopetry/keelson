#!/usr/bin/env bash
# run.sh — suíte de regressão do ledger.sh (decisões 4.76/4.151/4.314).
#
# Casos inline em diretório temporário, com --ts fixo (determinismo) e ambiente
# de sessão SEMPRE controlado pelo wrapper lg(). Regras provadas: nome ordenável
# canônico, cabeçalho, catálogo fechado de tipos, sufixo de colisão, list/count,
# arquivamento preservando pendentes — tudo no caminho LEGADO quando não há id de
# sessão (carência 4.314 intacta); e, com id, escrita na casa da sessão
# (<casa>/ledger/, slug registrado no meta), agregação legado+casa em list/count
# e archive arquivando cada casa dentro de si mesma. `last` (4.365): evento mais
# recente do par tipo/origem entre casas, ativos e arquivados; `wave_sequencial`
# aceito no catálogo (4.301 — o script recusava o tipo que a convenção lista);
# `diff_id:` (4.378/4.379): `mark gate <origem>` mede a identidade do escopo no
# DESPACHO e grava a marca; o append consome a marca e grava o diff_id DELA (igual à
# identidade do --guard quando a árvore não mudou); árvore mudada entre marca e registro
# → `diff_id_nota:`; sem marca → sem linha; outro gate não ganha linha; --diff-id
# explícito substitui, `none` suprime; a linha vem depois de `ref:`; stdin diff_id
# descartado; imune a GIT_DIR herdado; worktree vinculado não marca (sem linha); mark
# para origem sem guard → exit 2 (o corpo congelado do append-corpo — raiz sem git —
# prova "sem escopo → sem linha").
# Corrida (4.384): dois append simultâneos (barreira por fifo) ganham caminhos
# distintos e preservam os dois corpos — a reserva do nome é atômica (noclobber).
# Marca de início da TASK (4.430): `mark despacho <agent> <slug> <task-id>` grava sem git,
# a primeira vence, chave por slug, invisível a list/count; `mark-read despacho` ecoa só o
# ISO mais antigo entre casas (sessão corrente, outras sessões, legado), vazio + exit 0 sem
# marca, `--consume` apaga; `mark gate` intacto.
#
# Uso: scripts/tests/ledger/run.sh
# Exit: 0 tudo verde · 1 alguma divergência. Bash 3.2-compatível.

set -u
# git herdado de contexto de hook (pre-commit exporta GIT_INDEX_FILE etc.) aponta para
# OUTRO repo — neutralizar antes de qualquer git nos repos sintéticos (4.383)
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_PREFIX
LC_ALL=C
export LC_ALL

HERE="$(cd "$(dirname "$0")" && pwd)"
LG="$HERE/../../ledger.sh"

[ -f "$LG" ] || { echo "ERRO: ledger.sh não encontrado em $LG" >&2; exit 1; }

TMP="$(mktemp -d)" || { echo "ERRO: mktemp falhou" >&2; exit 1; }
trap 'rm -rf "$TMP"' EXIT

fail=0
total=0
ok()    { echo "ok   $1"; }
falha() { echo "FAIL $1"; fail=$((fail + 1)); }

bash -n "$LG" || { echo "FAIL bash -n ledger.sh"; exit 1; }
echo "ok   bash -n ledger.sh"

# lg — invocação com ambiente de sessão controlado ("" = modo legado)
lg() { sess="$1"; shift; env -u CLAUDE_CODE_SESSION_ID KEELSON_SESSAO="$sess" bash "$LG" "$@"; }

R="$TMP/repo"; mkdir -p "$R"
LD="$R/thoughts/local/session-ledger"
TS1="2026-08-06T14:23:10-0300"

# --- modo legado (sem id de sessão): comportamento pré-4.314 intacto ---

# append cria nome e cabeçalho canônicos e ecoa o caminho
total=$((total + 1))
f="$(printf 'TASK-003 aprovada no retry (gate 4)\n' | lg "" "$R" append gate code-reviewer meu-slug --ref docs/meu-slug/tasks/TASK-003.md --ts "$TS1" 2>/dev/null)"
if [ "$f" = "$LD/20260806-142310-gate-code-reviewer.md" ]; then ok append-nome; else falha "append-nome: [$f]"; fi
total=$((total + 1))
want="ts: $TS1 · tipo: gate · origem: code-reviewer · slug: meu-slug
TASK-003 aprovada no retry (gate 4)
ref: docs/meu-slug/tasks/TASK-003.md"
if [ "$(cat "$f" 2>/dev/null)" = "$want" ]; then ok append-corpo; else falha "append-corpo: [$(cat "$f" 2>/dev/null)]"; fi

# linha ts: duplicada no stdin (formato pré-4.151) é descartada — o cabeçalho é do
# script (4.156). Repo próprio para não poluir as contagens dos casos seguintes.
total=$((total + 1))
RTS="$TMP/repo-ts"; mkdir -p "$RTS"
fts="$(printf 'ts: 2026-01-01T00:00:00-0300 · tipo: gate · origem: qa · slug: meu-slug\ncorpo real do evento\n' | lg "" "$RTS" append gate qa meu-slug --ts "2026-08-06T14:23:11-0300" 2>/dev/null)"
want="ts: 2026-08-06T14:23:11-0300 · tipo: gate · origem: qa · slug: meu-slug
corpo real do evento"
if [ "$(cat "$fts" 2>/dev/null)" = "$want" ]; then ok append-ts-duplicado-descartado; else falha "append-ts-duplicado-descartado: [$(cat "$fts" 2>/dev/null)]"; fi

# colisão de segundo ganha sufixo
total=$((total + 1))
f2="$(printf 'segundo evento no mesmo segundo\n' | lg "" "$R" append gate code-reviewer meu-slug --ts "$TS1" 2>/dev/null)"
if [ "$f2" = "$LD/20260806-142310-gate-code-reviewer-2.md" ]; then ok append-colisao; else falha "append-colisao: [$f2]"; fi

# tipo fora do catálogo fechado
total=$((total + 1))
printf 'x\n' | lg "" "$R" append relatorio qa meu-slug --ts "$TS1" >/dev/null 2>&1
[ $? -eq 2 ] && ok tipo-invalido-exit-2 || falha tipo-invalido-exit-2

# mais eventos para list/count/archive (inclui intervencao — catálogo 4.244)
printf 'largada da demanda\n' | lg "" "$R" append marco tech-lead meu-slug --ts "2026-08-06T09:00:00-0300" >/dev/null 2>&1
printf 'handoff de tela pendente\n' | lg "" "$R" append pendencia qa meu-slug --ts "2026-08-06T15:00:00-0300" >/dev/null 2>&1
printf 'veto do Diretor na janela do brief\n' | lg "" "$R" append intervencao tech-lead meu-slug --ts "2026-08-06T16:00:00-0300" >/dev/null 2>&1

# list ativo, ordenado
total=$((total + 1))
got="$(lg "" "$R" list 2>/dev/null | sed "s|$LD/||")"
want="20260806-090000-marco-tech-lead.md
20260806-142310-gate-code-reviewer-2.md
20260806-142310-gate-code-reviewer.md
20260806-150000-pendencia-qa.md
20260806-160000-intervencao-tech-lead.md"
if [ "$got" = "$want" ]; then ok list-ordenado; else falha "list-ordenado: [$got]"; fi

# count por tipo
total=$((total + 1))
got="$(lg "" "$R" count 2>/dev/null)"
want="gate	2
intervencao	1
marco	1
pendencia	1"
if [ "$got" = "$want" ]; then ok count-por-tipo; else falha "count-por-tipo: [$got]"; fi

# archive preserva o pendente indicado
total=$((total + 1))
msg="$(lg "" "$R" archive --keep 20260806-150000-pendencia-qa.md --ts "2026-08-06T18:00:00-0300" 2>/dev/null)"
case "$msg" in
  "ledger: 4 evento(s) arquivado(s) em $LD/reported-20260806-180000 · 1 pendente(s) preservado(s)") ok archive-keep ;;
  *) falha "archive-keep: [$msg]" ;;
esac
total=$((total + 1))
ativos="$(lg "" "$R" list 2>/dev/null | sed "s|$LD/||")"
if [ "$ativos" = "20260806-150000-pendencia-qa.md" ]; then ok archive-pendente-fica; else falha "archive-pendente-fica: [$ativos]"; fi
total=$((total + 1))
arq="$(lg "" "$R" list --archived 2>/dev/null | grep -c '')"
if [ "$arq" = "4" ]; then ok archive-movidos; else falha "archive-movidos: [$arq]"; fi

# --keep de tipo que não sobrevive ao report (4.479): recusa, nada movido
total=$((total + 1))
printf 'achado fora da task\n' | lg "" "$R" append fora_de_escopo code-reviewer meu-slug --ts "2026-08-06T18:30:00-0300" >/dev/null 2>&1
n_rep_antes="$(find "$LD" -type d -name 'reported-*' | wc -l | tr -d ' ')"
lg "" "$R" archive --keep 20260806-183000-fora_de_escopo-code-reviewer.md --ts "2026-08-06T18:31:00-0300" >/dev/null 2>&1; rc=$?
n_rep_depois="$(find "$LD" -type d -name 'reported-*' | wc -l | tr -d ' ')"
if [ "$rc" -eq 2 ] && [ "$n_rep_antes" = "$n_rep_depois" ] && [ -f "$LD/20260806-183000-fora_de_escopo-code-reviewer.md" ]; then ok archive-keep-recusa-tipo-consumido; else falha "archive-keep-recusa-tipo-consumido: rc=$rc"; fi
total=$((total + 1))
msg="$(lg "" "$R" archive --keep 20260806-150000-pendencia-qa.md --ts "2026-08-06T18:32:00-0300" 2>/dev/null)"
case "$msg" in *"1 evento(s) arquivado(s)"*"1 pendente(s) preservado(s)") ok archive-keep-pendencia-segue-valido ;; *) falha "archive-keep-pendencia-segue-valido: [$msg]" ;; esac

# --casa: list e archive miram outra casa, nunca a corrente (4.479)
total=$((total + 1))
CASA2="$R/thoughts/local/sessions/20260806-200000-abcd1234"; mkdir -p "$CASA2/ledger"
printf 'sessao: abcd1234-0000-0000-0000-000000000000\niniciada: 2026-08-06T20:00:00-0300\nestado: ativa\n' > "$CASA2/session.meta"
printf 'ts: 2026-08-06T20:01:00-0300 · tipo: gate · origem: code-reviewer · slug: outro\nAPROVADO\n' > "$CASA2/ledger/20260806-200100-gate-code-reviewer.md"
printf 'ts: 2026-08-06T20:02:00-0300 · tipo: pendencia · origem: qa · slug: outro\nhandoff aberto\n' > "$CASA2/ledger/20260806-200200-pendencia-qa.md"
got="$(lg "" "$R" list --casa "$CASA2" 2>/dev/null | sed "s|$CASA2/ledger/||" | tr '\n' ' ')"
[ "$got" = "20260806-200100-gate-code-reviewer.md 20260806-200200-pendencia-qa.md " ] && ok list-casa-outra || falha "list-casa-outra: [$got]"
total=$((total + 1))
msg="$(lg "" "$R" archive --casa "$CASA2" --keep 20260806-200200-pendencia-qa.md --ts "2026-08-06T20:30:00-0300" 2>/dev/null)"
if [ -f "$CASA2/ledger/reported-20260806-203000/20260806-200100-gate-code-reviewer.md" ] && [ -f "$CASA2/ledger/20260806-200200-pendencia-qa.md" ] \
   && [ -f "$LD/20260806-150000-pendencia-qa.md" ] && [ ! -d "$LD/reported-20260806-203000" ]; then ok archive-casa-outra-nao-toca-a-corrente; else falha "archive-casa-outra: [$msg]"; fi
total=$((total + 1))
lg "" "$R" archive --casa "$R/nao-existe" >/dev/null 2>&1; [ $? -eq 2 ] && ok archive-casa-inexistente-exit-2 || falha archive-casa-inexistente-exit-2

# archive leva o log de janela da casa para o MESMO reported-<ts>/ (4.491): dois reports da
# mesma sessão nunca sobrescrevem o log um do outro; o offset fica; log sem evento ativo
# também arquiva
total=$((total + 1))
CASA3="$R/thoughts/local/sessions/20260806-210000-ef012345"; mkdir -p "$CASA3/ledger"
printf 'sessao: ef012345-0000-0000-0000-000000000000\niniciada: 2026-08-06T21:00:00-0300\nestado: ativa\n' > "$CASA3/session.meta"
printf 'ts: 2026-08-06T21:01:00-0300 · tipo: gate · origem: qa · slug: outro\nAPROVADO\n' > "$CASA3/ledger/20260806-210100-gate-qa.md"
printf '2026-08-06T21:02:00-0300 janela=1000\n' > "$CASA3/window.log"
printf '42\n' > "$CASA3/.window-offset.abc"
msg="$(lg "" "$R" archive --casa "$CASA3" --ts "2026-08-06T21:30:00-0300" 2>/dev/null)"
if [ -f "$CASA3/ledger/reported-20260806-213000/window.log" ] && [ ! -f "$CASA3/window.log" ] && [ -f "$CASA3/.window-offset.abc" ] \
   && [ "$(cat "$CASA3/ledger/reported-20260806-213000/window.log")" = "2026-08-06T21:02:00-0300 janela=1000" ] \
   && case "$msg" in *"1 evento(s) arquivado(s)"*"log de janela arquivado") true ;; *) false ;; esac; then ok archive-move-window-log; else falha "archive-move-window-log: [$msg]"; fi
total=$((total + 1))
printf '2026-08-06T21:40:00-0300 janela=2000\n' > "$CASA3/window.log"
msg="$(lg "" "$R" archive --casa "$CASA3" --ts "2026-08-06T21:50:00-0300" 2>/dev/null)"
if [ -f "$CASA3/ledger/reported-20260806-215000/window.log" ] && [ -f "$CASA3/ledger/reported-20260806-213000/window.log" ] \
   && [ "$(cat "$CASA3/ledger/reported-20260806-213000/window.log")" = "2026-08-06T21:02:00-0300 janela=1000" ] \
   && [ "$msg" = "ledger: 0 evento(s) arquivado(s) em $CASA3/ledger/reported-20260806-215000 · 0 pendente(s) preservado(s) · log de janela arquivado" ]; then ok archive-window-log-sem-evento-nao-sobrescreve; else falha "archive-window-log-sem-evento: [$msg]"; fi
total=$((total + 1))
printf '2026-08-06T21:55:00-0300 janela=3000\n' > "$R/thoughts/local/session-window.log"
msg="$(lg "" "$R" archive --keep 20260806-150000-pendencia-qa.md --ts "2026-08-06T21:58:00-0300" 2>/dev/null)"
if [ -f "$LD/reported-20260806-215800/window.log" ] && [ ! -f "$R/thoughts/local/session-window.log" ]; then ok archive-window-log-legado; else falha "archive-window-log-legado: [$msg]"; fi

# archive sem nada a mover
lg "" "$R" archive --keep 20260806-150000-pendencia-qa.md --ts "2026-08-06T19:00:00-0300" >/dev/null 2>&1
total=$((total + 1))
lg "" "$R" archive --ts "2026-08-06T20:00:00-0300" >/dev/null 2>&1 && \
  msg="$(lg "" "$R" archive --ts "2026-08-06T21:00:00-0300" 2>/dev/null)" && \
  [ "$msg" = "ledger: nada a arquivar." ] && ok archive-vazio || falha "archive-vazio: [$msg]"

# ledger inexistente: list/count vazios, exit 0 (nunca é gate)
R2="$TMP/repo2"; mkdir -p "$R2"
total=$((total + 1))
got="$(lg "" "$R2" list 2>/dev/null)"; st=$?
if [ -z "$got" ] && [ "$st" -eq 0 ] 2>/dev/null; then ok list-vazio-exit-0; else falha list-vazio-exit-0; fi

# --- casa da sessão (4.314) ---

R3="$TMP/repo3"; mkdir -p "$R3"
LD3="$R3/thoughts/local/session-ledger"
SID="sessao-l-12345678"

# evento legado (trecho da sessão anterior ao update)
printf 'evento do trecho legado\n' | lg "" "$R3" append marco tech-lead meu-slug --ts "2026-08-30T08:00:00-0300" >/dev/null 2>&1

# append com id de sessão nasce na casa dela e registra o slug no meta
total=$((total + 1))
f3="$(printf 'gate na casa da sessão\n' | lg "$SID" "$R3" append gate qa meu-slug --ts "2026-08-30T10:00:00-0300" 2>/dev/null)"
SDIR3="$R3/thoughts/local/sessions/20260830-100000-sessaol1"
if [ "$f3" = "$SDIR3/ledger/20260830-100000-gate-qa.md" ]; then ok sessao-append-na-casa; else falha "sessao-append-na-casa: [$f3]"; fi
total=$((total + 1))
grep -q '^slugs:.*meu-slug' "$SDIR3/session.meta" 2>/dev/null && ok sessao-slug-no-meta || falha sessao-slug-no-meta

# list agrega: legado primeiro (trecho mais antigo), depois a casa da sessão
total=$((total + 1))
got="$(lg "$SID" "$R3" list 2>/dev/null | sed "s|$R3/thoughts/local/||")"
want="session-ledger/20260830-080000-marco-tech-lead.md
sessions/20260830-100000-sessaol1/ledger/20260830-100000-gate-qa.md"
if [ "$got" = "$want" ]; then ok sessao-list-agrega; else falha "sessao-list-agrega: [$got]"; fi

# count agrega os tipos das duas casas
total=$((total + 1))
got="$(lg "$SID" "$R3" count 2>/dev/null)"
want="gate	1
marco	1"
if [ "$got" = "$want" ]; then ok sessao-count-agrega; else falha "sessao-count-agrega: [$got]"; fi

# archive arquiva cada casa DENTRO de si (uma linha por casa com ativos)
total=$((total + 1))
msg="$(lg "$SID" "$R3" archive --ts "2026-08-30T18:00:00-0300" 2>/dev/null)"
want="ledger: 1 evento(s) arquivado(s) em $LD3/reported-20260830-180000 · 0 pendente(s) preservado(s)
ledger: 1 evento(s) arquivado(s) em $SDIR3/ledger/reported-20260830-180000 · 0 pendente(s) preservado(s)"
if [ "$msg" = "$want" ]; then ok sessao-archive-por-casa; else falha "sessao-archive-por-casa: [$msg]"; fi
total=$((total + 1))
got="$(lg "$SID" "$R3" list 2>/dev/null)"
[ -z "$got" ] && ok sessao-archive-esvazia || falha "sessao-archive-esvazia: [$got]"
total=$((total + 1))
arq="$(lg "$SID" "$R3" list --archived 2>/dev/null | grep -c '')"
[ "$arq" = "2" ] && ok sessao-archived-agrega || falha "sessao-archived-agrega: [$arq]"

# sem id, a casa da sessão é invisível (leitura dupla é da sessão dona)
total=$((total + 1))
printf 'novo evento na casa\n' | lg "$SID" "$R3" append marco tech-lead meu-slug --ts "2026-08-30T19:00:00-0300" >/dev/null 2>&1
got="$(lg "" "$R3" list 2>/dev/null)"
[ -z "$got" ] && ok legado-nao-ve-casa-alheia || falha "legado-nao-ve-casa-alheia: [$got]"

# --- last (4.365): evento mais recente do par tipo/origem, entre casas e pastas ---

R4="$TMP/repo4"; mkdir -p "$R4"
SID4="sessao-last-1234"
printf 'legado antigo\n' | lg "" "$R4" append gate code-reviewer s --ts "2026-08-30T08:00:00-0300" >/dev/null 2>&1
printf 'casa mais nova\n' | lg "$SID4" "$R4" append gate code-reviewer s --ts "2026-08-30T10:00:00-0300" >/dev/null 2>&1
printf 'outro gate\n' | lg "$SID4" "$R4" append gate qa s --ts "2026-08-30T11:00:00-0300" >/dev/null 2>&1
SDIR4="sessions/20260830-100000-sessaola"
total=$((total + 1))
got="$(lg "$SID4" "$R4" last gate code-reviewer 2>/dev/null | sed "s|$R4/thoughts/local/||")"
[ "$got" = "$SDIR4/ledger/20260830-100000-gate-code-reviewer.md" ] && ok last-mais-recente-entre-casas || falha "last-mais-recente-entre-casas: [$got]"

# arquivado continua contando (reported-*/ entra na busca)
lg "$SID4" "$R4" archive --ts "2026-08-30T12:00:00-0300" >/dev/null 2>&1
total=$((total + 1))
got="$(lg "$SID4" "$R4" last gate code-reviewer 2>/dev/null | sed "s|$R4/thoughts/local/||")"
[ "$got" = "$SDIR4/ledger/reported-20260830-120000/20260830-100000-gate-code-reviewer.md" ] && ok last-inclui-arquivado || falha "last-inclui-arquivado: [$got]"

# legado mais novo que a casa vence pelo timestamp do nome, não pela ordem das casas
printf 'legado mais novo\n' | lg "" "$R4" append gate code-reviewer s --ts "2026-08-30T13:00:00-0300" >/dev/null 2>&1
total=$((total + 1))
got="$(lg "$SID4" "$R4" last gate code-reviewer 2>/dev/null | sed "s|$R4/thoughts/local/||")"
[ "$got" = "session-ledger/20260830-130000-gate-code-reviewer.md" ] && ok last-legado-mais-novo || falha "last-legado-mais-novo: [$got]"

# sem evento do par → vazio, exit 0 (nunca é gate); sem argumentos → exit 2
total=$((total + 1))
got="$(lg "$SID4" "$R4" last gate security-engineer 2>/dev/null)"; st=$?
if [ -z "$got" ] && [ "$st" -eq 0 ]; then ok last-vazio-exit-0; else falha "last-vazio-exit-0: [$got] exit $st"; fi
total=$((total + 1))
lg "$SID4" "$R4" last gate >/dev/null 2>&1
[ $? -eq 2 ] && ok last-sem-origem-exit-2 || falha last-sem-origem-exit-2

# wave_sequencial pertence ao catálogo (sdd-conventions, 4.301) — o append aceita
total=$((total + 1))
fw="$(printf 'recurso compartilhado: mesma tabela\n' | lg "" "$R4" append wave_sequencial tech-lead s --ts "2026-08-30T14:00:00-0300" 2>/dev/null)"
if [ -f "$fw" ] && [ "$(basename "$fw")" = "20260830-140000-wave_sequencial-tech-lead.md" ]; then ok append-wave-sequencial; else falha "append-wave-sequencial: [$fw]"; fi

# --- diff_id (4.378): evento gate de code-reviewer/security-engineer carrega a identidade ---
DF="$HERE/../../diff-facts.sh"
R5="$TMP/repo-diffid"; mkdir -p "$R5/src"
( cd "$R5" && { git init -q -b main 2>/dev/null || { git init -q; git checkout -qb main; }; } )
printf '{ "codePaths": { "backend": ["src"] }, "sensitiveGlobs": ["src/**"] }\n' > "$R5/keelson.config.json"
printf 'a\n' > "$R5/src/a.php"
( cd "$R5" && git add -A && git -c user.email=t@t -c user.name=t commit -q -m base && git checkout -qb feat )
printf 'b\n' > "$R5/src/a.php"
# sem marca → sem linha (medir a árvore no registro não prova que ela foi revisada — 4.379)
total=$((total + 1))
f5="$(printf 'APROVADO\n' | lg "" "$R5" append gate code-reviewer s --ts "2026-09-06T10:00:00-0300" 2>/dev/null)"
if grep -q '^diff_id:' "$f5" 2>/dev/null; then falha "diff-id-sem-marca-ausente: $(cat "$f5")"; else ok diff-id-sem-marca-ausente; fi
# mark grava a marca (ts/diff_id/scope) com a identidade do --guard e ecoa o caminho
total=$((total + 1))
mk="$(lg "" "$R5" mark gate code-reviewer s --ts "2026-09-06T10:00:00-0300" 2>/dev/null)"
now="$(bash "$DF" --repo "$R5" --guard review 2>/dev/null | awk -F'\t' '$1 == "identity" { print $2 }')"
if [ -f "$mk" ] && [ "$(basename "$mk")" = "mark-gate-code-reviewer" ] && [ "$(sed -n 's/^diff_id: //p' "$mk")" = "$now" ] && grep -q '^scope: review$' "$mk"; then ok mark-grava-identidade-do-guard; else falha "mark-grava-identidade-do-guard: [$mk] $(cat "$mk" 2>/dev/null)"; fi
# a marca não entra em list/count/last (sem .md)
total=$((total + 1))
if lg "" "$R5" list 2>/dev/null | grep -q "mark-gate"; then falha "mark-invisivel-ao-list"; else ok mark-invisivel-ao-list; fi
# append consome a marca: diff_id = o da marca (== identidade atual, árvore intacta), marca removida
total=$((total + 1))
f5b="$(printf 'APROVADO\n' | lg "" "$R5" append gate code-reviewer s --ts "2026-09-06T10:00:00-0300" 2>/dev/null)"
did="$(sed -n 's/^diff_id: //p' "$f5b" 2>/dev/null)"
if [ -n "$did" ] && [ "$did" = "$now" ] && [ ! -f "$mk" ]; then ok diff-id-da-marca-consumida; else falha "diff-id-da-marca-consumida: [$did] vs [$now], marca $([ -f "$mk" ] && echo presente || echo ausente)"; fi
total=$((total + 1))
if grep -q '^diff_id_nota:' "$f5b" 2>/dev/null; then falha "diff-id-sem-nota-arvore-intacta"; else ok diff-id-sem-nota-arvore-intacta; fi
# P1 (4.379): marca em A, árvore vai a B, registro do parecer de A → diff_id de A + nota
total=$((total + 1))
lg "" "$R5" mark gate code-reviewer s --ts "2026-09-06T10:00:00-0300" >/dev/null 2>&1
idA="$now"
printf 'c\n' > "$R5/src/a.php"
idB="$(bash "$DF" --repo "$R5" --guard review 2>/dev/null | awk -F'\t' '$1 == "identity" { print $2 }')"
f5c="$(printf 'APROVADO (parecer sobre A)\n' | lg "" "$R5" append gate code-reviewer s --ts "2026-09-06T10:00:00-0300" 2>/dev/null)"
didc="$(sed -n 's/^diff_id: //p' "$f5c" 2>/dev/null)"
if [ "$didc" = "$idA" ] && [ "$didc" != "$idB" ] && grep -q '^diff_id_nota:' "$f5c"; then ok diff-id-e-da-marca-nao-da-arvore-com-nota; else falha "diff-id-e-da-marca-nao-da-arvore-com-nota: gravado [$didc] A [$idA] B [$idB] $(grep -c diff_id_nota "$f5c")"; fi
# security-engineer → escopo security
total=$((total + 1))
lg "" "$R5" mark gate security-engineer s --ts "2026-09-06T10:00:01-0300" >/dev/null 2>&1
f6="$(printf 'APROVADO\n' | lg "" "$R5" append gate security-engineer s --ts "2026-09-06T10:00:01-0300" 2>/dev/null)"
sid="$(sed -n 's/^diff_id: //p' "$f6" 2>/dev/null)"
sec="$(bash "$DF" --repo "$R5" --guard security 2>/dev/null | awk -F'\t' '$1 == "identity" { print $2 }')"
if [ -n "$sid" ] && [ "$sid" = "$sec" ]; then ok diff-id-igual-ao-guard-security; else falha "diff-id-igual-ao-guard-security: [$sid] vs [$sec]"; fi
# marca órfã de OUTRO slug nunca é consumida: o veredito sai sem diff_id e a marca fica
total=$((total + 1))
lg "" "$R5" mark gate code-reviewer outro-slug --ts "2026-09-06T10:00:02-0300" >/dev/null 2>&1
f5d="$(printf 'x\n' | lg "" "$R5" append gate code-reviewer s --ts "2026-09-06T10:00:02-0300" 2>/dev/null)"
LD5="$R5/thoughts/local/session-ledger"
if ! grep -q '^diff_id:' "$f5d" 2>/dev/null && [ -f "$LD5/mark-gate-code-reviewer" ] && grep -q '^slug: outro-slug$' "$LD5/mark-gate-code-reviewer"; then ok mark-orfa-de-outro-slug-ignorada; else falha "mark-orfa-de-outro-slug-ignorada: $(cat "$f5d" 2>/dev/null) marca=$(cat "$LD5/mark-gate-code-reviewer" 2>/dev/null)"; fi
rm -f "$LD5/mark-gate-code-reviewer"
# nota vem antes de ref:; diff_id: fecha o arquivo mesmo com nota
total=$((total + 1))
lg "" "$R5" mark gate code-reviewer s >/dev/null 2>&1
printf 'd\n' > "$R5/src/a.php"
f5e="$(printf 'x\n' | lg "" "$R5" append gate code-reviewer s --ts "2026-09-06T10:00:02-0300" --ref docs/y.md 2>/dev/null)"
if [ "$(tail -1 "$f5e" | cut -c1-9)" = "diff_id: " ] && [ "$(tail -2 "$f5e" | head -1)" = "ref: docs/y.md" ] && grep -q '^diff_id_nota:' "$f5e"; then ok nota-antes-de-ref-diff-id-fecha; else falha "nota-antes-de-ref-diff-id-fecha: $(cat "$f5e")"; fi
# mark para origem sem guard → exit 2
total=$((total + 1))
lg "" "$R5" mark gate qa s >/dev/null 2>&1
[ $? -eq 2 ] && ok mark-origem-sem-guard-exit-2 || falha "mark-origem-sem-guard-exit-2"
total=$((total + 1))
f7="$(printf 'PASSOU\n' | lg "" "$R5" append gate qa s --ts "2026-09-06T10:00:02-0300" 2>/dev/null)"
if grep -q '^diff_id:' "$f7" 2>/dev/null; then falha "diff-id-qa: gate de outro papel não ganha diff_id"; else ok diff-id-outro-gate-ausente; fi
total=$((total + 1))
f8="$(printf 'x\n' | lg "" "$R5" append gate code-reviewer s --ts "2026-09-06T10:00:03-0300" --diff-id deadbeef 2>/dev/null)"
if [ "$(sed -n 's/^diff_id: //p' "$f8" 2>/dev/null)" = "deadbeef" ]; then ok diff-id-explicito; else falha "diff-id-explicito: $(cat "$f8" 2>/dev/null)"; fi
total=$((total + 1))
f9="$(printf 'x\n' | lg "" "$R5" append gate code-reviewer s --ts "2026-09-06T10:00:04-0300" --diff-id none 2>/dev/null)"
if grep -q '^diff_id:' "$f9" 2>/dev/null; then falha "diff-id-none: linha devia estar suprimida"; else ok diff-id-none-suprime; fi
total=$((total + 1))
lg "" "$R5" mark gate code-reviewer s >/dev/null 2>&1
f10="$(printf 'x\n' | lg "" "$R5" append gate code-reviewer s --ts "2026-09-06T10:00:05-0300" --ref docs/x.md 2>/dev/null)"
if [ "$(tail -2 "$f10" 2>/dev/null | head -1)" = "ref: docs/x.md" ] && tail -1 "$f10" 2>/dev/null | grep -q '^diff_id: '; then ok diff-id-apos-ref; else falha "diff-id-apos-ref: $(cat "$f10" 2>/dev/null)"; fi

# diff_id: escrita de memória no stdin é descartada (mesma classe do ts:, 4.156)
total=$((total + 1))
f11="$(printf 'diff_id: 1111111111111111111111111111111111111111\ncorpo real\n' | lg "" "$R5" append gate qa s --ts "2026-09-06T10:00:06-0300" 2>/dev/null)"
if grep -q '^diff_id:' "$f11" 2>/dev/null; then falha "diff-id-stdin-descartado: $(cat "$f11")"; else ok diff-id-stdin-descartado; fi
# GIT_DIR herdado de contexto de hook não desvia a medição (diff-facts desarma as variáveis)
total=$((total + 1))
GIT_DIR=/nao/existe/.git GIT_WORK_TREE=/nao/existe lg "" "$R5" mark gate code-reviewer s >/dev/null 2>&1
f12="$(printf 'x\n' | GIT_DIR=/nao/existe/.git GIT_WORK_TREE=/nao/existe lg "" "$R5" append gate code-reviewer s --ts "2026-09-06T10:00:07-0300" 2>/dev/null)"
idnow="$(bash "$DF" --repo "$R5" --guard review 2>/dev/null | awk -F'\t' '$1 == "identity" { print $2 }')"
if [ -n "$idnow" ] && [ "$(sed -n 's/^diff_id: //p' "$f12" 2>/dev/null)" = "$idnow" ]; then ok diff-id-imune-a-git-dir-herdado; else falha "diff-id-imune-a-git-dir-herdado: [$(sed -n 's/^diff_id: //p' "$f12" 2>/dev/null)] vs [$idnow]"; fi
# raiz que é worktree vinculado → sem linha (a árvore medida tem de ser a principal)
total=$((total + 1))
WT="$TMP/wt-ledger"
if git -C "$R5" worktree add -q "$WT" -b wt-branch >/dev/null 2>&1; then
  printf '{ "codePaths": { "backend": ["src"] } }\n' > "$WT/keelson.config.json"
  printf 'w\n' > "$WT/src/a.php"
  mkw="$(lg "" "$WT" mark gate code-reviewer s 2>/dev/null)"
  f13="$(printf 'x\n' | lg "" "$WT" append gate code-reviewer s --ts "2026-09-06T10:00:08-0300" 2>/dev/null)"
  if [ -z "$mkw" ] && ! grep -q '^diff_id:' "$f13" 2>/dev/null; then ok diff-id-worktree-sem-marca-nem-linha; else falha "diff-id-worktree-sem-marca-nem-linha: marca [$mkw] $(cat "$f13")"; fi
  git -C "$R5" worktree remove --force "$WT" >/dev/null 2>&1 || true
else
  echo "ok   diff-id-worktree-sem-linha (git worktree indisponível — pulado)"
fi

# --- corrida (4.384): dois append SIMULTÂNEOS com mesmo ts/tipo/origem ---
# Barreira por stdin: cada processo escolhe o nome antes de ler o corpo (fifo), então
# os dois estão vivos no mesmo instante. Contrato: dois caminhos DISTINTOS e os dois
# corpos preservados — testar-existir-depois-escrever devolvia o mesmo caminho e
# perdia um evento (reproduzido pela auditoria externa de 2026-09-07).
RR="$TMP/repo-race"; mkdir -p "$RR"
mkfifo "$TMP/fifo-a" "$TMP/fifo-b" 2>/dev/null
if [ -p "$TMP/fifo-a" ] && [ -p "$TMP/fifo-b" ]; then
  ( lg "" "$RR" append gate qa slug-x --ts "$TS1" < "$TMP/fifo-a" > "$TMP/race-a" 2>/dev/null ) &
  pa=$!
  ( lg "" "$RR" append gate qa slug-x --ts "$TS1" < "$TMP/fifo-b" > "$TMP/race-b" 2>/dev/null ) &
  pb=$!
  # os dois abrem o fifo (bloqueiam no cat) só depois de reservar o nome
  printf 'corpo A\n' > "$TMP/fifo-a"
  printf 'corpo B\n' > "$TMP/fifo-b"
  wait "$pa" "$pb"
  fa="$(cat "$TMP/race-a")"; fb="$(cat "$TMP/race-b")"
  total=$((total + 1))
  if [ -n "$fa" ] && [ -n "$fb" ] && [ "$fa" != "$fb" ]; then ok race-caminhos-distintos
  else falha "race-caminhos-distintos: [$fa] [$fb]"; fi
  total=$((total + 1))
  if grep -qx 'corpo A' "$fa" 2>/dev/null && grep -qx 'corpo B' "$fb" 2>/dev/null; then ok race-corpos-preservados
  else falha "race-corpos-preservados"; fi
  total=$((total + 1))
  nrace="$(find "$RR" -name "*-gate-qa*.md" | wc -l | tr -d ' ')"
  if [ "$nrace" = "2" ]; then ok race-dois-arquivos; else falha "race-dois-arquivos: $nrace"; fi
else
  echo "ok   race (mkfifo indisponível — pulado)"
fi

# --- mark despacho / mark-read (decisão 4.430: marca de início da TASK escrita por script) ---
R9="$TMP/repo9"; mkdir -p "$R9"
LD9="$R9/thoughts/local/session-ledger"
total=$((total + 1))
m1="$(lg "" "$R9" mark despacho developer slug-a TASK-001-001 --ts "2026-09-27T10:00:00-0300" 2>/dev/null)"
if [ -f "$m1" ] && [ "$(basename "$m1")" = "mark-despacho-developer-slug-a-TASK-001-001" ] && grep -q '^ts: 2026-09-27T10:00:00-0300$' "$m1" && grep -q '^task: TASK-001-001$' "$m1"; then ok despacho-grava-marca; else falha "despacho-grava-marca: [$m1] $(cat "$m1" 2>/dev/null)"; fi
# invisível a list/count (sem .md) — nunca vira evento nem é arquivada
total=$((total + 1))
if lg "" "$R9" list 2>/dev/null | grep -q mark-despacho || [ -n "$(lg "" "$R9" count 2>/dev/null)" ]; then falha despacho-invisivel-ao-ledger; else ok despacho-invisivel-ao-ledger; fi
# a primeira vence: redespacho com ts posterior não regrava (4.308: retry não recaptura)
total=$((total + 1))
lg "" "$R9" mark despacho developer slug-a TASK-001-001 --ts "2026-09-27T11:00:00-0300" >/dev/null 2>&1
if grep -q '^ts: 2026-09-27T10:00:00-0300$' "$m1"; then ok despacho-primeira-vence; else falha "despacho-primeira-vence: $(cat "$m1")"; fi
# mark-read ecoa só o ISO, uma linha
total=$((total + 1))
r1="$(lg "" "$R9" mark-read despacho developer slug-a TASK-001-001 2>/dev/null)"
[ "$r1" = "2026-09-27T10:00:00-0300" ] && ok mark-read-eco-iso || falha "mark-read-eco-iso: [$r1]"
# chave por slug: o mesmo task-id noutro slug não colide (4.124)
total=$((total + 1))
lg "" "$R9" mark despacho developer slug-b TASK-001-001 --ts "2026-09-27T12:00:00-0300" >/dev/null 2>&1
r2="$(lg "" "$R9" mark-read despacho developer slug-b TASK-001-001 2>/dev/null)"
r1b="$(lg "" "$R9" mark-read despacho developer slug-a TASK-001-001 2>/dev/null)"
if [ "$r2" = "2026-09-27T12:00:00-0300" ] && [ "$r1b" = "2026-09-27T10:00:00-0300" ]; then ok despacho-chave-por-slug; else falha "despacho-chave-por-slug: [$r1b] [$r2]"; fi
# sem marca → stdout vazio, exit 0 (a lacuna "—" é da closure, 4.337)
total=$((total + 1))
r3="$(lg "" "$R9" mark-read despacho developer slug-a TASK-009-009 2>/dev/null)"; rc=$?
if [ -z "$r3" ] && [ $rc -eq 0 ]; then ok mark-read-sem-marca-vazio-exit-0; else falha "mark-read-sem-marca-vazio-exit-0: [$r3] rc=$rc"; fi
# --consume apaga a marca; segunda leitura vazia (TASK reaberta não herda início velho)
total=$((total + 1))
r4="$(lg "" "$R9" mark-read despacho developer slug-b TASK-001-001 --consume 2>/dev/null)"
r5="$(lg "" "$R9" mark-read despacho developer slug-b TASK-001-001 2>/dev/null)"
if [ "$r4" = "2026-09-27T12:00:00-0300" ] && [ -z "$r5" ] && [ ! -f "$LD9/mark-despacho-developer-slug-b-TASK-001-001" ]; then ok mark-read-consume; else falha "mark-read-consume: [$r4] [$r5]"; fi
# marca gravada na casa de OUTRA sessão é lida (closure noutra sessão) — a mais antiga vence
total=$((total + 1))
lg "sess-um" "$R9" mark despacho developer slug-c TASK-002-002 --ts "2026-09-27T08:00:00-0300" >/dev/null 2>&1
lg "sess-dois" "$R9" mark despacho developer slug-c TASK-002-002 --ts "2026-09-27T09:00:00-0300" >/dev/null 2>&1
r6="$(lg "sess-tres" "$R9" mark-read despacho developer slug-c TASK-002-002 2>/dev/null)"
[ "$r6" = "2026-09-27T08:00:00-0300" ] && ok mark-read-entre-casas-mais-antiga || falha "mark-read-entre-casas-mais-antiga: [$r6] casas=$(find "$R9/thoughts/local/sessions" -mindepth 1 -maxdepth 1 2>/dev/null | tr '\n' ' ')"
# raiz com ESPAÇO no caminho (4.485): a lista de marcas é array — mark-read ecoa o ISO e
# --consume apaga a marca; antes, o word-splitting partia o caminho e o sed não achava o arquivo
total=$((total + 1))
RSP="$TMP/raiz com espaco"; mkdir -p "$RSP"
lg "" "$RSP" mark despacho developer slug-e TASK-003-003 --ts "2026-10-23T09:00:00-0300" >/dev/null 2>&1
lg "sess-esp" "$RSP" mark despacho developer slug-e TASK-003-003 --ts "2026-10-23T08:30:00-0300" >/dev/null 2>&1
r7="$(lg "sess-outra" "$RSP" mark-read despacho developer slug-e TASK-003-003 --consume 2>"$TMP/esp.err")"; rc7=$?
r8="$(lg "sess-outra" "$RSP" mark-read despacho developer slug-e TASK-003-003 2>/dev/null)"
if [ "$r7" = "2026-10-23T08:30:00-0300" ] && [ $rc7 -eq 0 ] && ! grep -q "can.t read" "$TMP/esp.err" && [ -z "$r8" ] && [ ! -f "$RSP/thoughts/local/session-ledger/mark-despacho-developer-slug-e-TASK-003-003" ]; then ok mark-read-raiz-com-espaco; else falha "mark-read-raiz-com-espaco: [$r7] rc=$rc7 [$r8] err=$(cat "$TMP/esp.err")"; fi
# task-id fora da forma → exit 2; agent com barra → exit 2
total=$((total + 1))
lg "" "$R9" mark despacho developer slug-a T-1 >/dev/null 2>&1; a=$?
lg "" "$R9" mark despacho dev/x slug-a TASK-001-002 >/dev/null 2>&1; b=$?
[ $a -eq 2 ] && [ $b -eq 2 ] && ok despacho-forma-exit-2 || falha "despacho-forma-exit-2: $a $b"
# mark gate segue intacto: origem sem guard continua exit 2
total=$((total + 1))
lg "" "$R9" mark gate qa slug-a >/dev/null 2>&1
[ $? -eq 2 ] && ok despacho-nao-toca-mark-gate || falha despacho-nao-toca-mark-gate

# --- campos fixos (4.518): linha própria só com a flag; enum validado; stdin não os forja ---
RF="$TMP/repo-campos"; mkdir -p "$RF"
caso() { total=$((total + 1)); if [ "$2" = "$3" ]; then ok "$1"; else falha "$1: esperado [$3] obtido [$2]"; fi; }

f="$(printf 'gate 1-7 wave 2: REPROVADO (DRY)\n' | lg "" "$RF" append gate code-reviewer s1 --ts "2026-09-01T10:00:00-0300" --gate 1-7 --veredito reprovado --tentativa 1 --task TASK-001-002 --task TASK-001-003 --ref docs/x.md --diff-id abc 2>/dev/null)"
caso campos-ordem "$(cat "$f")" "ts: 2026-09-01T10:00:00-0300 · tipo: gate · origem: code-reviewer · slug: s1
gate 1-7 wave 2: REPROVADO (DRY)
gate: 1-7
veredito: reprovado
tentativa: 1
task: TASK-001-002,TASK-001-003
ref: docs/x.md
diff_id: abc"

f="$(printf 'corpo\nveredito: aprovado\nmarco: entrega\ngate: 9\n' | lg "" "$RF" append gate qa s1 --ts "2026-09-01T10:01:00-0300" --veredito parcial 2>/dev/null)"
caso campos-stdin-nao-forja "$(sed -n '2,$p' "$f")" "corpo
veredito: parcial"

err="$(printf 'x\n' | lg "" "$RF" append gate qa s1 --ts "2026-09-01T10:02:00-0300" 2>&1 >/dev/null)"; rc=$?
total=$((total + 1)); if [ "$rc" -eq 0 ] && printf '%s' "$err" | grep -q 'gate sem --veredito'; then ok campos-gate-sem-veredito-avisa-exit-0; else falha "campos-gate-sem-veredito-avisa-exit-0: rc=$rc [$err]"; fi

f="$(printf 'Largada do ciclo\n' | lg "" "$RF" append marco tech-lead s1 --ts "2026-09-01T09:00:00-0300" --marco largada 2>/dev/null)"
caso campos-marco "$(sed -n '2,$p' "$f")" "Largada do ciclo
marco: largada"

for args in "gate qa s1 --veredito talvez" "gate qa s1 --tentativa 0" "gate qa s1 --gate Oito" "marco tl s1 --veredito aprovado" "decisao tl s1 --marco wave" "marco tl s1 --marco fim"; do
  total=$((total + 1))
  # shellcheck disable=SC2086
  printf 'x\n' | lg "" "$RF" append $args >/dev/null 2>&1; rc=$?
  if [ "$rc" -eq 2 ]; then ok "campos-recusa: $args"; else falha "campos-recusa: $args (rc=$rc)"; fi
done

# --- export (4.518): um TSV por lote arquivado, nunca reescrito, só lê o ledger ---
printf 'token de acesso: token=abcdef123456 no log\n' | lg "" "$RF" append pendencia tech-lead s1 --ts "2026-09-01T10:03:00-0300" >/dev/null 2>&1
OUTD="$TMP/out"
out="$(lg "" "$RF" export --out "$OUTD" 2>&1)"
total=$((total + 1)); if printf '%s' "$out" | grep -q '0 arquivo(s) novo(s)' && [ ! -d "$OUTD" ]; then ok export-sem-lote-nao-escreve; else falha "export-sem-lote-nao-escreve: [$out]"; fi

lg "" "$RF" archive --ts "2026-09-01T11:00:00-0300" >/dev/null 2>&1
caso export-pendentes-lista-lote "$(lg "" "$RF" export --pendentes --out "$OUTD" 2>&1)" "lote	legado	reported-20260901-110000	5"
total=$((total + 1)); if [ ! -d "$OUTD" ]; then ok export-pendentes-nao-escreve; else falha export-pendentes-nao-escreve; fi
out="$(lg "" "$RF" export --out "$OUTD" 2>&1)"
T1="$OUTD/legado--reported-20260901-110000.tsv"
total=$((total + 1)); if [ -f "$T1" ] && printf '%s' "$out" | grep -q '1 arquivo(s) novo(s) · 0 já exportado(s)'; then ok export-um-arquivo-por-lote; else falha "export-um-arquivo-por-lote: [$out]"; fi
caso export-cabecalho "$(sed -n '1,2p' "$T1")" "# keelson-telemetry	1
ts	tipo	origem	slug	gate	veredito	tentativa	task	marco	texto	natureza"
caso export-linha-gate "$(grep 'code-reviewer' "$T1")" "2026-09-01T10:00:00-0300	gate	code-reviewer	s1	1-7	reprovado	1	TASK-001-002,TASK-001-003		gate 1-7 wave 2: REPROVADO (DRY)	"
caso export-linha-marco "$(grep 'Largada do ciclo' "$T1")" "2026-09-01T09:00:00-0300	marco	tech-lead	s1					largada	Largada do ciclo	"
caso export-ordenado "$(sed -n '3p' "$T1" | cut -f1)" "2026-09-01T09:00:00-0300"
caso export-onze-colunas "$(awk -F'\t' 'NR > 1 && NF != 11' "$T1" | wc -l | tr -d ' ')" "0"
total=$((total + 1)); if grep -q 'token=\[redigido\] no log' "$T1" && ! grep -q 'abcdef123456' "$T1"; then ok export-redige-credencial; else falha "export-redige-credencial: $(grep pendencia "$T1")"; fi

antes="$(cksum < "$T1")"
printf 'depois do lote\n' | lg "" "$RF" append decisao tech-lead s1 --ts "2026-09-01T12:00:00-0300" >/dev/null 2>&1
out="$(lg "" "$RF" export --out "$OUTD" 2>&1)"
total=$((total + 1)); if [ "$(cksum < "$T1")" = "$antes" ] && printf '%s' "$out" | grep -q '0 arquivo(s) novo(s) · 1 já exportado(s)'; then ok export-lote-nunca-reescrito; else falha "export-lote-nunca-reescrito: [$out]"; fi
caso export-pendentes-so-ativos "$(lg "" "$RF" export --pendentes --out "$OUTD" 2>&1)" "ativos	legado	1"
lg "" "$RF" export --out "$OUTD" --ativos >/dev/null 2>&1
total=$((total + 1)); if grep -q 'depois do lote' "$OUTD/legado--ativos.tsv" 2>/dev/null; then ok export-ativos-provisorio; else falha export-ativos-provisorio; fi

led_antes="$(cd "$RF/thoughts" && find . -type f -exec cksum {} + | sort)"
lg "" "$RF" export --out "$TMP/out2" --all --ativos >/dev/null 2>&1
caso export-nao-toca-o-ledger "$(cd "$RF/thoughts" && find . -type f -exec cksum {} + | sort)" "$led_antes"

# projeto sem git: sem --out não há onde gravar — degradação declarada, nada na árvore
if command -v python3 >/dev/null 2>&1 || command -v jq >/dev/null 2>&1; then
  printf '{"docsRoot": "documentos"}\n' > "$RF/keelson.config.json"
  out="$(lg "" "$RF" export 2>&1)"; rc=$?
  total=$((total + 1)); if [ "$rc" -eq 0 ] && [ ! -d "$RF/documentos" ] && printf '%s' "$out" | grep -q 'não é um repositório git'; then ok export-sem-git-nao-escreve-na-arvore; else falha "export-sem-git-nao-escreve-na-arvore: rc=$rc [$out]"; fi
  printf '{"docsRoot": "documentos", "telemetry": {"export": false}}\n' > "$RF/keelson.config.json"
  out="$(lg "" "$RF" export --pendentes 2>&1)"
  total=$((total + 1)); if [ ! -d "$RF/documentos" ] && printf '%s' "$out" | grep -q 'desligada na ficha'; then ok export-desligado-na-ficha; else falha "export-desligado-na-ficha: [$out]"; fi
else
  echo "skip export-ficha (sem python3 nem jq)"
fi

# casa de sessão: o nome do arquivo carrega a casa
RG="$TMP/repo-casa"; mkdir -p "$RG"
printf 'x\n' | lg sessao-exp "$RG" append marco tech-lead s2 --ts "2026-09-02T09:00:00-0300" --marco wave >/dev/null 2>&1
lg sessao-exp "$RG" archive --ts "2026-09-02T10:00:00-0300" >/dev/null 2>&1
lg sessao-exp "$RG" export --out "$TMP/out3" >/dev/null 2>&1
achou=""
for arq in "$TMP/out3"/*--reported-20260902-100000.tsv; do
  [ -f "$arq" ] || continue
  case "$(basename "$arq")" in legado--*) ;; *) achou="sim" ;; esac
done
total=$((total + 1)); if [ "$achou" = "sim" ]; then ok export-nome-com-casa; else falha "export-nome-com-casa: $(find "$TMP/out3" -type f 2>/dev/null)"; fi
total=$((total + 1)); lg "" "$RG" export --all --casa "$RG" >/dev/null 2>&1; if [ "$?" -eq 2 ]; then ok export-casa-e-all-recusa; else falha export-casa-e-all-recusa; fi

# --- export do custo por papel (4.520): <casa>--reported-<ts>.custo.tsv ao lado do TSV ---
total=$((total + 1)); if [ -z "$(find "$OUTD" "$TMP/out2" "$TMP/out3" -name '*.custo.tsv' 2>/dev/null)" ]; then ok custo-lote-sem-log-nao-gera; else falha "custo-lote-sem-log-nao-gera: $(find "$OUTD" "$TMP/out2" "$TMP/out3" -name '*.custo.tsv')"; fi
RH="$TMP/repo-custo"; mkdir -p "$RH/thoughts/local"; OC="$TMP/out-custo"
printf 'gate 9 ok\n' | lg "" "$RH" append gate qa s1 --ts "2026-09-03T10:00:00-0300" --gate 9 --veredito aprovado --tentativa 1 >/dev/null 2>&1
cat > "$RH/thoughts/local/session-window.log" <<'EOF'
2026-09-03T10:00:00-0300 janela=120000
2026-09-03T10:05:00-0300 janela=623400 inicio=2026-09-03T10:01:00-0300
2026-09-03T10:06:00-0300 agente=keelson:developer tokens=300000 dur=3132s tools=41
2026-09-03T10:07:00-0300 agente=keelson:code-reviewer tokens=210000
2026-09-03T10:08:00-0300 agente=keelson:developer tokens=151600 tools=7
2026-09-03T10:09:00-0300 agente=keelson:qa tokens=9000 dur=0s
2026-09-03T11:10:00-0300 janela=410000 inicio=2026-09-03T10:50:00-0300
EOF
lg "" "$RH" archive --ts "2026-09-03T12:00:00-0300" >/dev/null 2>&1
caso custo-pendentes-lista-lote-e-custo "$(lg "" "$RH" export --pendentes --out "$OC" 2>&1)" "lote	legado	reported-20260903-120000	1
custo	legado	reported-20260903-120000"
total=$((total + 1)); if [ ! -d "$OC" ]; then ok custo-pendentes-nao-escreve; else falha custo-pendentes-nao-escreve; fi
out="$(lg "" "$RH" export --out "$OC" 2>&1)"
E1="$OC/legado--reported-20260903-120000.tsv"; C1="$OC/legado--reported-20260903-120000.custo.tsv"
total=$((total + 1)); if [ -f "$E1" ] && [ -f "$C1" ] && printf '%s' "$out" | grep -q '2 arquivo(s) novo(s) · 0 já exportado(s)' \
  && printf '%s' "$out" | grep -qF "exportado $C1 (5 fato(s))"; then ok custo-conta-como-arquivo-novo; else falha "custo-conta-como-arquivo-novo: [$out]"; fi
caso custo-conteudo "$(cat "$C1")" "# keelson-telemetry-custo	1
fato	papel	tokens	spawns	segundos	chamadas
pico	-	623400	-	-	-
papel	keelson:code-reviewer	210000	1	-	-
papel	keelson:developer	451600	2	3132	48
papel	keelson:qa	9000	1	0	-
espera	-	-	1	2640	2"
caso custo-seis-colunas "$(awk -F'\t' 'NR > 1 && NF != 6' "$C1" | wc -l | tr -d ' ')" "0"
caso custo-sem-coluna-vazia "$(awk -F'\t' 'NR > 1 { for (i = 1; i <= NF; i++) if ($i == "") v++ } END { print v + 0 }' "$C1")" "0"
caso custo-nao-muda-tsv-de-eventos "$(sed -n '1,2p' "$E1"; awk -F'\t' 'NR > 2 && NF != 11' "$E1" | wc -l | tr -d ' ')" "# keelson-telemetry	1
ts	tipo	origem	slug	gate	veredito	tentativa	task	marco	texto	natureza
0"
total=$((total + 1)); if [ -z "$(find "$OC" -name '*.tmp.*')" ]; then ok custo-sem-sobra-de-tmp; else falha custo-sem-sobra-de-tmp; fi
# arquivo de custo existente nunca é reescrito — nem com o log do lote alterado depois
antes_c="$(cksum < "$C1")"; antes_e="$(cksum < "$E1")"
printf '2026-09-03T11:20:00-0300 agente=keelson:po tokens=1 dur=1s tools=1\n' >> "$RH/thoughts/local/session-ledger/reported-20260903-120000/window.log"
out="$(lg "" "$RH" export --out "$OC" 2>&1)"
total=$((total + 1)); if [ "$(cksum < "$C1")" = "$antes_c" ] && printf '%s' "$out" | grep -q '0 arquivo(s) novo(s) · 2 já exportado(s)'; then ok custo-nunca-reescrito; else falha "custo-nunca-reescrito: [$out]"; fi
caso custo-pendentes-zerado "$(lg "" "$RH" export --pendentes --out "$OC" 2>&1)" ""
# idempotência PRÓPRIA: lote com TSV de eventos já exportado e sem custo ganha só o custo
rm -f "$C1"
caso custo-pendentes-so-custo "$(lg "" "$RH" export --pendentes --out "$OC" 2>&1)" "custo	legado	reported-20260903-120000"
out="$(lg "" "$RH" export --out "$OC" 2>&1)"
total=$((total + 1)); if [ -f "$C1" ] && [ "$(cksum < "$E1")" = "$antes_e" ] && printf '%s' "$out" | grep -q '1 arquivo(s) novo(s) · 1 já exportado(s)' \
  && grep -q '^papel	keelson:po	1	1	1	1$' "$C1"; then ok custo-lote-ja-exportado-ganha-custo; else falha "custo-lote-ja-exportado-ganha-custo: [$out]"; fi
# lote só com log de janela (sem evento): gera o custo, nunca um TSV de eventos vazio
printf '2026-09-03T13:00:00-0300 janela=77000\n' > "$RH/thoughts/local/session-window.log"
lg "" "$RH" archive --ts "2026-09-03T14:00:00-0300" >/dev/null 2>&1
caso custo-pendentes-lote-so-log "$(lg "" "$RH" export --pendentes --out "$OC" 2>&1)" "custo	legado	reported-20260903-140000"
out="$(lg "" "$RH" export --out "$OC" 2>&1)"
C2="$OC/legado--reported-20260903-140000.custo.tsv"
total=$((total + 1)); if [ ! -f "$OC/legado--reported-20260903-140000.tsv" ] && printf '%s' "$out" | grep -q '1 arquivo(s) novo(s) · 2 já exportado(s)'; then ok custo-lote-so-log-sem-tsv-de-eventos; else falha "custo-lote-so-log-sem-tsv-de-eventos: [$out]"; fi
caso custo-lote-so-log-conteudo "$(cat "$C2" 2>/dev/null)" "# keelson-telemetry-custo	1
fato	papel	tokens	spawns	segundos	chamadas
pico	-	77000	-	-	-"
# log sem linha no formato: só as 2 linhas de cabeçalho, e o lote deixa de ser pendente
printf 'linha fora do formato\n' > "$RH/thoughts/local/session-window.log"
lg "" "$RH" archive --ts "2026-09-03T15:00:00-0300" >/dev/null 2>&1
lg "" "$RH" export --out "$OC" >/dev/null 2>&1
caso custo-log-sem-fato-so-cabecalho "$(cat "$OC/legado--reported-20260903-150000.custo.tsv" 2>/dev/null)" "# keelson-telemetry-custo	1
fato	papel	tokens	spawns	segundos	chamadas"
caso custo-log-sem-fato-resolvido "$(lg "" "$RH" export --pendentes --out "$OC" 2>&1)" ""
# --ativos não gera custo: log de janela ainda não arquivado fica fora
printf 'ativo\n' | lg "" "$RH" append decisao tech-lead s1 --ts "2026-09-03T16:00:00-0300" >/dev/null 2>&1
printf '2026-09-03T16:01:00-0300 janela=5000\n' > "$RH/thoughts/local/session-window.log"
n_antes="$(find "$OC" -name '*.custo.tsv' | wc -l | tr -d ' ')"
lg "" "$RH" export --out "$OC" --ativos >/dev/null 2>&1
total=$((total + 1)); if [ -f "$OC/legado--ativos.tsv" ] && [ ! -f "$OC/legado--ativos.custo.tsv" ] && [ "$(find "$OC" -name '*.custo.tsv' | wc -l | tr -d ' ')" = "$n_antes" ]; then ok custo-ativos-nao-gera; else falha "custo-ativos-nao-gera: $(ls "$OC")"; fi
caso custo-pendentes-ativos-sem-custo "$(lg "" "$RH" export --pendentes --out "$OC" 2>&1)" "ativos	legado	1"
# casa de sessão: o nome do arquivo de custo carrega a casa
RI="$TMP/repo-custo-casa"; mkdir -p "$RI"
printf 'x\n' | lg sessao-cst "$RI" append marco tech-lead s2 --ts "2026-09-04T09:00:00-0300" --marco wave >/dev/null 2>&1
CASAI="$(dirname "$(env -u CLAUDE_CODE_SESSION_ID KEELSON_SESSAO=sessao-cst bash "$HERE/../../session-dir.sh" "$RI" ledger-dir)")"
NI="$(basename "$CASAI")"
printf '2026-09-04T09:05:00-0300 agente=keelson:scribe tokens=4200 dur=60s tools=3\n' > "$CASAI/window.log"
lg sessao-cst "$RI" archive --ts "2026-09-04T10:00:00-0300" >/dev/null 2>&1
caso custo-pendentes-casa "$(lg "" "$RI" export --pendentes --out "$TMP/out-ci" 2>&1)" "lote	$NI	reported-20260904-100000	1
custo	$NI	reported-20260904-100000"
lg "" "$RI" export --all --out "$TMP/out-ci" >/dev/null 2>&1
caso custo-nome-com-casa "$(sed -n '3,$p' "$TMP/out-ci/$NI--reported-20260904-100000.custo.tsv" 2>/dev/null)" "papel	keelson:scribe	4200	1	60	3"
# context-cost.sh indisponível: nada escrito (nunca arquivo vazio falso), aviso, lote segue pendente
SOLO="$TMP/solo"; mkdir -p "$SOLO"; cp "$LG" "$SOLO/ledger.sh"; cp "$HERE/../../session-dir.sh" "$SOLO/session-dir.sh"
lgs() { env -u CLAUDE_CODE_SESSION_ID KEELSON_SESSAO="" bash "$SOLO/ledger.sh" "$@"; }
out="$(lgs "$RI" export --all --out "$TMP/out-solo" 2>&1)"
total=$((total + 1)); if [ -f "$TMP/out-solo/$NI--reported-20260904-100000.tsv" ] && [ -z "$(find "$TMP/out-solo" -name '*.custo.tsv')" ] \
  && printf '%s' "$out" | grep -q 'AVISO — context-cost.sh ausente ou falhou' && printf '%s' "$out" | grep -q '1 arquivo(s) novo(s)' \
  && [ "$(lgs "$RI" export --pendentes --out "$TMP/out-solo" 2>&1)" = "custo	$NI	reported-20260904-100000" ]; then ok custo-sem-compositor-segue-pendente; else falha "custo-sem-compositor-segue-pendente: [$out]"; fi

# --- foto de casa abandonada (4.520): só com --all, casa de OUTRA sessão, parada ---
RH="$TMP/repo-foto"; mkdir -p "$RH"; OF="$TMP/out-foto"
printf 'ficou para tras\n' | lg sessao-velha "$RH" append decisao tech-lead s9 --ts "2026-08-01T09:00:00-0300" >/dev/null 2>&1
CV=""; for c in "$RH"/thoughts/local/sessions/*/; do CV="${c%/}"; done
NV="$(basename "$CV")"
lg sessao-nova "$RH" export --all --out "$OF" >/dev/null 2>&1
total=$((total + 1)); if [ ! -f "$OF/$NV--abandonada.tsv" ]; then ok foto-casa-recente-nao-fotografa; else falha foto-casa-recente-nao-fotografa; fi
envelhece() { find "$1" -exec touch -t 202001010000 {} + ; }
envelhece "$CV"
lg sessao-velha "$RH" export --all --out "$OF" >/dev/null 2>&1
total=$((total + 1)); if [ ! -f "$OF/$NV--abandonada.tsv" ]; then ok foto-nunca-da-propria-sessao; else falha foto-nunca-da-propria-sessao; fi
envelhece "$CV"
lg sessao-nova "$RH" export --out "$OF" >/dev/null 2>&1
total=$((total + 1)); if [ ! -f "$OF/$NV--abandonada.tsv" ]; then ok foto-so-com-all; else falha foto-so-com-all; fi
printf 'status: em_andamento\n' > "$CV/run-state-s9.md"; envelhece "$CV"
lg sessao-nova "$RH" export --all --out "$OF" >/dev/null 2>&1
total=$((total + 1)); if [ -f "$OF/$NV--abandonada.tsv" ]; then ok foto-casa-que-morreu-no-meio-do-run; else falha foto-casa-que-morreu-no-meio-do-run; fi
: > "$CV/warroom.meta"; envelhece "$CV"
out="$(lg sessao-velha "$RH" export --all --out "$OF" 2>&1)"
total=$((total + 1)); if [ ! -f "$OF/$NV--abandonada.tsv" ] && printf '%s' "$out" | grep -q 'a sessão retomou'; then ok foto-some-quando-a-propria-sessao-volta; else falha "foto-some-quando-a-propria-sessao-volta: $out"; fi
envelhece "$CV"
lg sessao-nova "$RH" export --all --out "$OF" >/dev/null 2>&1
total=$((total + 1)); if [ -f "$OF/$NV--abandonada.tsv" ]; then ok foto-casa-parada-em-warroom; else falha foto-casa-parada-em-warroom; fi
rm -f "$CV/run-state-s9.md" "$CV/warroom.meta" "$OF/$NV--abandonada.tsv"; envelhece "$CV"
caso foto-pendente-antes "$(lg sessao-nova "$RH" export --pendentes --out "$OF" 2>&1)" "ativos	$NV	1"
antes_casa="$(cd "$CV" && find . -type f -exec cksum {} + | sort)"
out="$(lg sessao-nova "$RH" export --all --out "$OF" 2>&1)"
total=$((total + 1)); if grep -q 'ficou para tras' "$OF/$NV--abandonada.tsv" 2>/dev/null && printf '%s' "$out" | grep -q 'foto de casa abandonada'; then ok foto-casa-parada-fotografada; else falha "foto-casa-parada-fotografada: [$out]"; fi
caso foto-nao-arquiva-nem-marca-a-casa "$(cd "$CV" && find . -type f -exec cksum {} + | sort)" "$antes_casa"
caso foto-tira-a-casa-da-pendencia "$(lg sessao-nova "$RH" export --pendentes --out "$OF" 2>&1)" ""
ck="$(cksum < "$OF/$NV--abandonada.tsv")"
out="$(lg sessao-nova "$RH" export --all --out "$OF" 2>&1)"
total=$((total + 1)); if [ "$(cksum < "$OF/$NV--abandonada.tsv")" = "$ck" ] && printf '%s' "$out" | grep -q '0 arquivo(s) novo(s)'; then ok foto-igual-nao-regrava; else falha "foto-igual-nao-regrava: [$out]"; fi
lg sessao-velha "$RH" archive --ts "2026-08-02T09:00:00-0300" >/dev/null 2>&1; envelhece "$CV"
lg sessao-nova "$RH" export --all --out "$OF" >/dev/null 2>&1
total=$((total + 1)); if [ ! -f "$OF/$NV--abandonada.tsv" ] && [ -f "$OF/$NV--reported-20260802-090000.tsv" ]; then ok foto-some-quando-a-casa-e-reportada; else falha "foto-some-quando-a-casa-e-reportada: $(find "$OF" -type f)"; fi
total=$((total + 1)); lg sessao-nova "$RH" export --all --abandonada-dias 0 >/dev/null 2>&1; if [ "$?" -eq 2 ]; then ok foto-dias-invalido-recusa; else falha foto-dias-invalido-recusa; fi

# --- foto OU provisório, nunca os dois (4.521): uma decisão por casa por execução ---
RJ="$TMP/repo-foto-ativos"; mkdir -p "$RJ"; OJ="$TMP/out-foto-ativos"
printf 'primeiro evento\n' | lg sessao-parada "$RJ" append decisao tech-lead s7 --ts "2026-08-03T09:00:00-0300" >/dev/null 2>&1
CJ=""; for c in "$RJ"/thoughts/local/sessions/*/; do CJ="${c%/}"; done
NJ="$(basename "$CJ")"
FJ="$OJ/$NJ--abandonada.tsv"; PJ="$OJ/$NJ--ativos.tsv"
# nenhuma casa com foto e provisório ao mesmo tempo no mesmo diretório
sem_dupla() { for sd in "$1"/*--abandonada.tsv; do [ -f "$sd" ] || continue; [ ! -f "${sd%--abandonada.tsv}--ativos.tsv" ] || return 1; done; return 0; }
pendj() { lg sessao-outra "$RJ" export --pendentes --out "$OJ" 2>&1; }
# casa com escrita recente: só o provisório
lg sessao-outra "$RJ" export --all --ativos --out "$OJ" >/dev/null 2>&1
total=$((total + 1)); if [ -f "$PJ" ] && [ ! -f "$FJ" ]; then ok dupla-casa-recente-so-provisorio; else falha "dupla-casa-recente-so-provisorio: $(ls "$OJ" 2>/dev/null)"; fi
caso dupla-pendentes-casa-recente "$(pendj)" "ativos	$NJ	1"
# (b) a casa para: vira foto e o provisório que sobrou é removido
envelhece "$CJ"
out="$(lg sessao-outra "$RJ" export --all --ativos --out "$OJ" 2>&1)"
total=$((total + 1)); if grep -q 'primeiro evento' "$FJ" 2>/dev/null && [ ! -f "$PJ" ] \
  && printf '%s' "$out" | grep -qF "telemetria: provisório removido $PJ (a casa virou foto de parada)"; then ok dupla-provisorio-antigo-removido; else falha "dupla-provisorio-antigo-removido: [$out]"; fi
caso dupla-pendentes-casa-fotografada "$(pendj)" ""
# (a) casa parada em destino limpo: só a foto, nenhum provisório gravado
OJ2="$TMP/out-foto-ativos-2"
out="$(lg sessao-outra "$RJ" export --all --ativos --out "$OJ2" 2>&1)"
total=$((total + 1)); if [ -f "$OJ2/$NJ--abandonada.tsv" ] && [ ! -f "$OJ2/$NJ--ativos.tsv" ] && ! printf '%s' "$out" | grep -q 'provisório' && sem_dupla "$OJ2"; then ok dupla-casa-parada-so-foto; else falha "dupla-casa-parada-so-foto: [$out]"; fi
ck="$(cksum < "$FJ")"
out="$(lg sessao-outra "$RJ" export --all --ativos --out "$OJ" 2>&1)"
total=$((total + 1)); if [ "$(cksum < "$FJ")" = "$ck" ] && [ ! -f "$PJ" ] && printf '%s' "$out" | grep -q '0 arquivo(s) novo(s)'; then ok dupla-foto-mantida-sem-provisorio; else falha "dupla-foto-mantida-sem-provisorio: [$out]"; fi
# (c) a casa fotografada recebe escrita (sem relatar): a foto sai, o provisório traz o evento novo
printf 'evento depois da foto\n' | lg sessao-parada "$RJ" append decisao tech-lead s7 --ts "2026-08-04T09:00:00-0300" >/dev/null 2>&1
caso dupla-pendentes-foto-desatualizada "$(pendj)" "ativos	$NJ	2"
out="$(lg sessao-outra "$RJ" export --all --ativos --out "$OJ" 2>&1)"
total=$((total + 1)); if [ ! -f "$FJ" ] && grep -q 'evento depois da foto' "$PJ" 2>/dev/null && grep -q 'primeiro evento' "$PJ" \
  && printf '%s' "$out" | grep -qF "telemetria: foto removida $FJ (a casa voltou a ter escrita)"; then ok dupla-foto-sai-quando-a-casa-volta-a-escrever; else falha "dupla-foto-sai-quando-a-casa-volta-a-escrever: [$out]"; fi
caso dupla-pendentes-casa-que-voltou "$(pendj)" "ativos	$NJ	2"
# sem --ativos, --all também tira a foto antiga da casa que voltou a escrever
envelhece "$CJ"; lg sessao-outra "$RJ" export --all --ativos --out "$OJ" >/dev/null 2>&1
find "$CJ" -exec touch {} +
out="$(lg sessao-outra "$RJ" export --all --out "$OJ" 2>&1)"
total=$((total + 1)); if [ ! -f "$FJ" ] && [ ! -f "$PJ" ] && printf '%s' "$out" | grep -q 'a casa voltou a ter escrita'; then ok dupla-foto-antiga-sai-sem-ativos; else falha "dupla-foto-antiga-sai-sem-ativos: [$out]"; fi
# (e) --ativos sem --all fica como era: grava o provisório e não mexe na foto
envelhece "$CJ"; lg sessao-outra "$RJ" export --all --ativos --out "$OJ" >/dev/null 2>&1
ck="$(cksum < "$FJ")"
out="$(lg sessao-outra "$RJ" export --casa "$CJ" --ativos --out "$OJ" 2>&1)"
total=$((total + 1)); if [ "$(cksum < "$FJ")" = "$ck" ] && [ "$(sed -n '3,$p' "$PJ" 2>/dev/null | wc -l | tr -d ' ')" = "2" ] \
  && ! printf '%s' "$out" | grep -q 'removid'; then ok dupla-ativos-sem-all-inalterado; else falha "dupla-ativos-sem-all-inalterado: [$out]"; fi
caso dupla-pendentes-apos-ativos-sem-all "$(pendj)" ""
lg sessao-outra "$RJ" export --all --ativos --out "$OJ" >/dev/null 2>&1
total=$((total + 1)); if [ -f "$FJ" ] && [ ! -f "$PJ" ] && sem_dupla "$OJ"; then ok dupla-all-ativos-restaura-o-invariante; else falha "dupla-all-ativos-restaura-o-invariante: $(ls "$OJ")"; fi
caso dupla-pendentes-invariante-restaurado "$(pendj)" ""
# casa reportada (sem evento ativo): foto e provisório que sobraram saem os dois
lg sessao-outra "$RJ" export --casa "$CJ" --ativos --out "$OJ" >/dev/null 2>&1
lg sessao-parada "$RJ" archive --ts "2026-08-05T09:00:00-0300" >/dev/null 2>&1
out="$(lg sessao-outra "$RJ" export --all --ativos --out "$OJ" 2>&1)"
total=$((total + 1)); if [ ! -f "$FJ" ] && [ ! -f "$PJ" ] && [ -f "$OJ/$NJ--reported-20260805-090000.tsv" ] \
  && printf '%s' "$out" | grep -qF "telemetria: provisório removido $PJ (a casa não tem mais evento ativo)" \
  && printf '%s' "$out" | grep -qF "telemetria: foto removida $FJ (a casa não tem mais evento ativo)"; then ok dupla-casa-reportada-limpa-os-dois; else falha "dupla-casa-reportada-limpa-os-dois: [$out]"; fi
caso dupla-pendentes-casa-reportada "$(pendj)" ""

# --- destino padrão (4.526): sem --out o export grava a referência git, nunca a árvore ---
RI="$TMP/ineditos"; mkdir -p "$RI"; printf '{"docsRoot": "docs"}\n' > "$RI/keelson.config.json"
GI() { git -C "$RI" -c user.name=t -c user.email=t@t.invalid -c commit.gpgsign=false "$@"; }
( cd "$RI" && { git init -q -b main 2>/dev/null || { git init -q; git checkout -qb main; }; } )
printf 'thoughts/\n' > "$RI/.gitignore"; GI add .gitignore keelson.config.json; GI commit -q -m base
NI="20260910-100000-eeee5555"; CI="$RI/thoughts/local/sessions/$NI"; OI="$TMP/ineditos-out"
mkdir -p "$CI/ledger/reported-20260910-120000"
printf 'sessao: eeee5555-sessao-e\niniciada: 2026-09-10T10:00:00-0300\nestado: ativa\nslugs: s1\n' > "$CI/session.meta"
printf 'ts: 2026-09-10T11:00:00-0300 · tipo: marco · origem: tech-lead · slug: s1\nLargada\nmarco: largada\n' > "$CI/ledger/reported-20260910-120000/20260910-110000-marco-tech-lead.md"
printf 'ts: 2026-09-10T13:00:00-0300 · tipo: pendencia · origem: po · slug: s1\nficou aberto\n' > "$CI/ledger/20260910-130000-pendencia-po.md"
envelhece "$CI"
caso pendentes-sem-out-antes-da-referencia "$(lg ffff6666-outra "$RI" export --pendentes 2>&1 | sort)" "ativos	$NI	1
lote	$NI	reported-20260910-120000	1"
out="$(lg ffff6666-outra "$RI" export --all 2>&1)"
REFI="$(GI ls-tree --name-only refs/keelson/telemetry 2>/dev/null | sort | tr '\n' ' ')"
total=$((total + 1)); if [ "$REFI" = "$NI--abandonada.tsv $NI--reported-20260910-120000.tsv " ] && [ ! -d "$RI/docs" ] && [ -z "$(GI status --porcelain)" ] && printf '%s' "$out" | grep -q '2 arquivo(s) na referência refs/keelson/telemetry'; then ok export-sem-out-grava-a-referencia; else falha "export-sem-out-grava-a-referencia: [$out] [$REFI] [$(GI status --porcelain)]"; fi
caso pendentes-sem-out-le-a-referencia "$(lg ffff6666-outra "$RI" export --pendentes 2>&1)" ""
out="$(lg ffff6666-outra "$RI" export --all --ineditos 2>&1)"; rc=$?
total=$((total + 1)); if [ "$rc" -eq 0 ] && printf '%s' "$out" | grep -q '0 novo(s)'; then ok ineditos-aceita-e-ignora; else falha "ineditos-aceita-e-ignora: rc=$rc [$out]"; fi
total=$((total + 1)); lg "" "$RI" export --casa "$CI" >/dev/null 2>&1; if [ "$?" -eq 2 ]; then ok export-casa-sem-out-recusa; else falha export-casa-sem-out-recusa; fi

# resto de export interrompido: temporário de um dia ou mais sai; o recente (export em curso) fica
mkdir -p "$OI"; printf 'x\n' > "$OI/velho.tsv.tmp.111"; touch -t 202001010000 "$OI/velho.tsv.tmp.111"; printf 'x\n' > "$OI/novo.tsv.tmp.222"
lg ffff6666-outra "$RI" export --all --out "$OI" >/dev/null 2>&1
total=$((total + 1)); if [ ! -f "$OI/velho.tsv.tmp.111" ] && [ -f "$OI/novo.tsv.tmp.222" ]; then ok export-limpa-temporario-orfao; else falha "export-limpa-temporario-orfao: $(ls "$OI")"; fi
rm -f "$OI/novo.tsv.tmp.222"

# --- natureza do contato humano (4.526): campo fixo de `intervencao`, 11ª coluna do TSV ---
RN="$TMP/natureza"; mkdir -p "$RN"
printf 'vetou o plano\n' | lg nnnn1111-nat "$RN" append intervencao diretor s1 --ts "2026-09-11T10:00:00-0300" --natureza veto >/dev/null 2>&1
printf 'natureza: escopo\nsem flag\n' | lg nnnn1111-nat "$RN" append intervencao diretor s1 --ts "2026-09-11T10:01:00-0300" >/dev/null 2>&1
total=$((total + 1)); printf 'x\n' | lg nnnn1111-nat "$RN" append decisao po s1 --natureza veto >/dev/null 2>&1; if [ "$?" -eq 2 ]; then ok natureza-so-em-intervencao; else falha natureza-so-em-intervencao; fi
total=$((total + 1)); printf 'x\n' | lg nnnn1111-nat "$RN" append intervencao diretor s1 --natureza palpite >/dev/null 2>&1; if [ "$?" -eq 2 ]; then ok natureza-fora-do-enum-recusa; else falha natureza-fora-do-enum-recusa; fi
lg nnnn1111-nat "$RN" export --ativos --out "$TMP/natureza-out" >/dev/null 2>&1
caso natureza-vira-coluna "$(cut -f1,2,10,11 "$TMP/natureza-out"/*--ativos.tsv | sed -n '2,$p')" "ts	tipo	texto	natureza
2026-09-11T10:00:00-0300	intervencao	vetou o plano	veto
2026-09-11T10:01:00-0300	intervencao	sem flag	"

# --- contatos humanos (4.526): o log da casa vira <casa>.contato.tsv ---
CN="$(find "$RN/thoughts/local/sessions" -mindepth 1 -maxdepth 1 -type d | sed -n 1p)"; NN="$(basename "$CN")"
{
  printf '1000\t2026-09-11T09:59:00-0300\thumano\t/keelson:auto tela de login\n'
  printf '1100\t2026-09-11T10:00:30-0300\tfim\tUso OAuth ou senha local?\n'
  printf '1160\t2026-09-11T10:01:30-0300\thumano\tsenha local, password=segredo12345\n'
  printf '1300\t2026-09-11T10:05:00-0300\tpergunta\tQual banco?\tPostgres\t42\n'
} > "$CN/contact.log"
out="$(lg nnnn1111-nat "$RN" export --ativos --out "$TMP/natureza-out" 2>&1)"
caso contato-arquivo "$(cat "$TMP/natureza-out/$NN.contato.tsv" 2>/dev/null)" "# keelson-telemetry-contato	1
ts	ts_pergunta	espera_s	via	slug	pergunta	resposta
2026-09-11T09:59:00-0300		-	mensagem			/keelson:auto tela de login
2026-09-11T10:01:30-0300	2026-09-11T10:00:30-0300	60	mensagem	s1	Uso OAuth ou senha local?	senha local, password=[redigido]
2026-09-11T10:05:00-0300		42	pergunta	s1	Qual banco?	Postgres"
antes="$(cksum < "$TMP/natureza-out/$NN.contato.tsv")"
out="$(lg nnnn1111-nat "$RN" export --ativos --out "$TMP/natureza-out" 2>&1)"
total=$((total + 1)); if [ "$(cksum < "$TMP/natureza-out/$NN.contato.tsv")" = "$antes" ] && ! printf '%s' "$out" | grep -q 'contatos humanos'; then ok contato-sem-mudanca-nao-regrava; else falha "contato-sem-mudanca-nao-regrava: [$out]"; fi
total=$((total + 1)); if ! lg nnnn1111-nat "$RN" export --pendentes --out "$TMP/natureza-pend" 2>&1 | grep -q contato && [ ! -f "$TMP/natureza-pend/$NN.contato.tsv" ]; then ok contato-pendentes-nao-escreve; else falha contato-pendentes-nao-escreve; fi

# --- quem a pendência aguarda e a lista do que segue aberto (4.531) ---
RA="$TMP/aguarda"; mkdir -p "$RA"
printf 'apago a coluna legada? senha=abcdefghijkl\naguarda: time\n' | lg aaaa2222-agu "$RA" append pendencia po s1 --ts "2026-12-04T10:00:00-0300" --aguarda diretor >/dev/null 2>&1
printf 'achado menor\n' | lg aaaa2222-agu "$RA" append pendencia qa s2 --ts "2026-12-04T10:01:00-0300" >/dev/null 2>&1
printf 'aprovado\n' | lg aaaa2222-agu "$RA" append gate qa s1 --ts "2026-12-04T10:02:00-0300" --veredito aprovado >/dev/null 2>&1
printf 'legado\n' | env -u CLAUDE_CODE_SESSION_ID -u KEELSON_SESSAO bash "$LG" "$RA" append pendencia po s3 --ts "2026-12-04T10:03:00-0300" --aguarda produto >/dev/null 2>&1
total=$((total + 1)); printf 'x\n' | lg aaaa2222-agu "$RA" append decisao po s1 --aguarda diretor >/dev/null 2>&1; if [ "$?" -eq 2 ]; then ok aguarda-so-em-pendencia; else falha aguarda-so-em-pendencia; fi
total=$((total + 1)); printf 'x\n' | lg aaaa2222-agu "$RA" append pendencia po s1 --aguarda alguem >/dev/null 2>&1; if [ "$?" -eq 2 ]; then ok aguarda-fora-do-enum-recusa; else falha aguarda-fora-do-enum-recusa; fi
caso pending-lista-todas-as-casas "$(lg zzzz9999-outra "$RA" pending | cut -f1-5,7)" "pendencia	2026-12-04T10:00:00-0300	po	s1	diretor	apago a coluna legada? senha=[redigido]
pendencia	2026-12-04T10:01:00-0300	qa	s2		achado menor
pendencia	2026-12-04T10:03:00-0300	po	s3	produto	legado"
CA=""; for c in "$RA"/thoughts/local/sessions/*aaaa2222/; do [ -d "$c" ] && { CA="$c"; break; }; done
printf '1\t2026-12-04T10:04:00-0300\tfim\tterminei\n2\t2026-12-04T10:05:00-0300\taberta\tQual banco?\n' > "${CA}contact.log"
caso pending-pergunta-aberta "$(lg zzzz9999-outra "$RA" pending | awk -F'\t' '$1 == "aberta"' | cut -f1,2,4,5,6)" "aberta	2026-12-04T10:05:00-0300	s1	Qual banco?	0"
touch -t 202601010000 "${CA}contact.log" "${CA}"ledger/*.md "${CA}"session.meta 2>/dev/null
caso pending-casa-parada "$(lg zzzz9999-outra "$RA" pending | awk -F'\t' '$1 == "aberta" { print $6 } $1 == "pendencia" && $4 == "s1" { print $8 }' | sort -u)" "1"
printf '3\t2026-12-04T10:05:30-0300\tfim\tsegui sem a resposta\n' >> "${CA}contact.log"
caso pending-pergunta-fecha-na-fala-seguinte "$(lg zzzz9999-outra "$RA" pending | awk -F'\t' '$1 == "aberta"')" ""
printf '4\t2026-12-04T10:05:40-0300\taberta\tQual banco?\n' >> "${CA}contact.log"
printf '3\t2026-12-04T10:06:00-0300\thumano\tPostgres\n' >> "${CA}contact.log"
caso pending-pergunta-fecha-na-resposta "$(lg zzzz9999-outra "$RA" pending | awk -F'\t' '$1 == "aberta"')" ""
lg aaaa2222-agu "$RA" archive --ts "2026-12-04T11:00:00-0300" >/dev/null 2>&1
caso pending-some-ao-arquivar "$(lg aaaa2222-agu "$RA" pending | cut -f2)" ""
lg aaaa2222-agu "$RA" export --casa "${CA%/}" --out "$TMP/aguarda-out" >/dev/null 2>&1
caso aguarda-fica-fora-do-texto-exportado "$(cat "$TMP/aguarda-out"/*.tsv 2>/dev/null | grep -c 'aguarda: ')" "0"

# --- textos sob chave (4.539): com `telemetry.exportTexts: false` só gate/marco/tracker levam texto e o contato não sai ---
if command -v python3 >/dev/null 2>&1 || command -v jq >/dev/null 2>&1; then
  RX="$TMP/textos"; mkdir -p "$RX"
  printf 'aprovado sem ressalva\n' | lg tttt1111-txt "$RX" append gate code-reviewer s1 --ts "2026-12-10T10:00:00-0300" --gate 1-7 --veredito aprovado --tentativa 1 --task TASK-001-001 >/dev/null 2>&1
  printf 'wave 1 concluida\n' | lg tttt1111-txt "$RX" append marco tech-lead s1 --ts "2026-12-10T10:01:00-0300" --marco wave >/dev/null 2>&1
  printf 'sync degradado\n' | lg tttt1111-txt "$RX" append tracker tracker-sync s1 --ts "2026-12-10T10:02:00-0300" >/dev/null 2>&1
  printf 'o Diretor pediu para trocar o banco\n' | lg tttt1111-txt "$RX" append intervencao diretor s1 --ts "2026-12-10T10:03:00-0300" --natureza correcao >/dev/null 2>&1
  printf 'segui pelo default\n' | lg tttt1111-txt "$RX" append decisao po s1 --ts "2026-12-10T10:04:00-0300" >/dev/null 2>&1
  printf 'aguarda resposta\n' | lg tttt1111-txt "$RX" append pendencia po s1 --ts "2026-12-10T10:05:00-0300" --aguarda diretor >/dev/null 2>&1
  printf 'achado ao lado\n' | lg tttt1111-txt "$RX" append fora_de_escopo code-reviewer s1 --ts "2026-12-10T10:06:00-0300" >/dev/null 2>&1
  CX="$(find "$RX/thoughts/local/sessions" -mindepth 1 -maxdepth 1 -type d | sed -n 1p)"; NX="$(basename "$CX")"
  printf '1000\t2026-12-10T09:59:00-0300\thumano\tfaz a tela\n' > "$CX/contact.log"
  ESP_COM="2026-12-10T10:00:00-0300	gate	TASK-001-001	aprovado sem ressalva
2026-12-10T10:01:00-0300	marco		wave 1 concluida
2026-12-10T10:02:00-0300	tracker		sync degradado
2026-12-10T10:03:00-0300	intervencao		o Diretor pediu para trocar o banco
2026-12-10T10:04:00-0300	decisao		segui pelo default
2026-12-10T10:05:00-0300	pendencia		aguarda resposta
2026-12-10T10:06:00-0300	fora_de_escopo		achado ao lado"
  ESP_SEM="2026-12-10T10:00:00-0300	gate	TASK-001-001	aprovado sem ressalva
2026-12-10T10:01:00-0300	marco		wave 1 concluida
2026-12-10T10:02:00-0300	tracker		sync degradado
2026-12-10T10:03:00-0300	intervencao		
2026-12-10T10:04:00-0300	decisao		
2026-12-10T10:05:00-0300	pendencia		
2026-12-10T10:06:00-0300	fora_de_escopo		"
  # controle: sem a chave, tudo sai como sempre
  printf '{"docsRoot": "docs"}\n' > "$RX/keelson.config.json"
  lg tttt1111-txt "$RX" export --ativos --out "$TMP/textos-com" >/dev/null 2>&1
  caso textos-ligados-controle "$(cut -f1,2,8,10 "$TMP/textos-com/$NX--ativos.tsv" | sed -n '3,$p')" "$ESP_COM"
  total=$((total + 1)); if [ -f "$TMP/textos-com/$NX.contato.tsv" ]; then ok textos-ligados-contato-sai; else falha textos-ligados-contato-sai; fi
  printf '{"docsRoot": "docs", "telemetry": {"exportTexts": false}}\n' > "$RX/keelson.config.json"
  lg tttt1111-txt "$RX" export --ativos --out "$TMP/textos-sem" >/dev/null 2>&1
  caso textos-desligados-so-gate-marco-tracker "$(cut -f1,2,8,10 "$TMP/textos-sem/$NX--ativos.tsv" | sed -n '3,$p')" "$ESP_SEM"
  caso textos-desligados-natureza-fica "$(awk -F'\t' '$2 == "intervencao" { print $11 }' "$TMP/textos-sem/$NX--ativos.tsv")" "correcao"
  total=$((total + 1)); if [ ! -f "$TMP/textos-sem/$NX.contato.tsv" ]; then ok textos-desligados-contato-nao-sai; else falha textos-desligados-contato-nao-sai; fi
  # `exportTexts: false` noutra chave não desliga
  printf '{"docsRoot": "docs", "outra": {"exportTexts": false}}\n' > "$RX/keelson.config.json"
  lg tttt1111-txt "$RX" export --ativos --out "$TMP/textos-outra" >/dev/null 2>&1
  caso textos-outra-chave-nao-desliga "$(cut -f1,2,8,10 "$TMP/textos-outra/$NX--ativos.tsv" | sed -n '3,$p')" "$ESP_COM"
  # lote exportado não é reescrito: o que saiu sem texto fica sem texto depois de religar
  printf '{"docsRoot": "docs", "telemetry": {"exportTexts": false}}\n' > "$RX/keelson.config.json"
  lg tttt1111-txt "$RX" archive --ts "2026-12-10T11:00:00-0300" >/dev/null 2>&1
  lg tttt1111-txt "$RX" export --out "$TMP/textos-lote" >/dev/null 2>&1
  printf '{"docsRoot": "docs"}\n' > "$RX/keelson.config.json"
  lg tttt1111-txt "$RX" export --out "$TMP/textos-lote" >/dev/null 2>&1
  caso textos-lote-nao-reescrito "$(cut -f1,2,8,10 "$TMP/textos-lote/$NX--reported-20261210-110000.tsv" | sed -n '3,$p')" "$ESP_SEM"
else
  echo "skip textos-sob-chave (sem python3 nem jq)"
fi

echo "---"
if [ "$fail" -gt 0 ]; then
  echo "ledger: $fail de $total casos falharam"
  exit 1
fi
echo "ledger: $total casos verdes"
exit 0
