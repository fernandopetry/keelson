#!/usr/bin/env bash
# run.sh — suíte de regressão do run-state.sh (decisões 4.151/4.251/4.314).
#
# Casos inline em diretório temporário. Regras provadas: chaves canônicas do
# sdd-conventions nascem exatas NA CASA DA SESSÃO (4.314; sem id → caminho
# legado), incremento de wave, encerramento que o wave-guard reconhece,
# remoção idempotente cobrindo as duas casas, leitura dupla (run legado continua
# operável pela mesma sessão), absorção de run legado não-alheio no init, e
# posse (4.251) sobre run LEGADO — na casa nova a posse é estrutural: cada
# sessão só alcança a própria pasta (o guard de posse cross-sessão é o
# wave-guard, que vê as duas casas).
# O ambiente de sessão é sempre controlado pelo wrapper rs() — a suíte pode rodar
# dentro de uma sessão real onde CLAUDE_CODE_SESSION_ID existe.
#
# Uso: scripts/tests/run-state/run.sh
# Exit: 0 tudo verde · 1 alguma divergência. Bash 3.2-compatível.

set -u
LC_ALL=C
export LC_ALL

HERE="$(cd "$(dirname "$0")" && pwd)"
RS="$HERE/../../run-state.sh"
SD="$HERE/../../session-dir.sh"

[ -f "$RS" ] || { echo "ERRO: run-state.sh não encontrado em $RS" >&2; exit 1; }
[ -f "$SD" ] || { echo "ERRO: session-dir.sh não encontrado em $SD" >&2; exit 1; }

TMP="$(mktemp -d)" || { echo "ERRO: mktemp falhou" >&2; exit 1; }
trap 'rm -rf "$TMP"' EXIT
# dentro do pre-commit o git exporta o repositório do hook: sem isto, o `git worktree list`
# do `sessions` olharia o keelson, não a fixture
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_PREFIX
# a suíte nunca lê as sessões reais do Claude Code da máquina (4.542): pasta de fixture,
# criada só pelos casos de `sessions`
CLAUDE_CONFIG_DIR="$TMP/claude-home"; export CLAUDE_CONFIG_DIR

fail=0
total=0
ok()   { echo "ok   $1"; }
falha() { echo "FAIL $1"; fail=$((fail + 1)); }

bash -n "$RS" || { echo "FAIL bash -n run-state.sh"; exit 1; }
echo "ok   bash -n run-state.sh"

R="$TMP/repo"; mkdir -p "$R"

# rs — invocação com ambiente de sessão CONTROLADO (a suíte pode rodar dentro de
# uma sessão real, onde CLAUDE_CODE_SESSION_ID existe; o teste decide o id, nunca herda)
rs() { sess="$1"; shift; env -u CLAUDE_CODE_SESSION_ID -u KEELSON_SESSAO -u RUN_STATE_SESSAO -u FORCE ${sess:+RUN_STATE_SESSAO="$sess"} bash "$RS" "$@"; }

# casas pré-criadas com --ts fixo (nome de pasta determinístico)
DA="$(env -u CLAUDE_CODE_SESSION_ID KEELSON_SESSAO=sessao-a bash "$SD" "$R" dir --create --ts "2026-08-30T09:00:00-0300" 2>/dev/null)"
F="$DA/run-state-meu-slug.md"
F_LEG="$R/thoughts/local/run-state-meu-slug.md"

# init escreve as chaves canônicas exatas na casa da sessão (4.314 + posse 4.251)
total=$((total + 1))
rs sessao-a "$R" init meu-slug PLAN-002 4 "docs/meu-slug/INDEX.md + docs/meu-slug/tasks/TASK-002-INDEX.md" 2>/dev/null
want="status: em_andamento
slug: meu-slug
plan: PLAN-002
waves_concluidas: 0
waves_total: 4
retomada: docs/meu-slug/INDEX.md + docs/meu-slug/tasks/TASK-002-INDEX.md
sessao: sessao-a"
if [ "$(cat "$F" 2>/dev/null)" = "$want" ]; then ok init-canonico-casa-sessao; else falha "init-canonico-casa-sessao: $(cat "$F" 2>&1)"; fi

# init registra o slug no session.meta da casa
total=$((total + 1))
if grep -q '^slugs:.*meu-slug' "$DA/session.meta" 2>/dev/null; then ok init-slug-no-meta; else falha init-slug-no-meta; fi

# sem fonte de id, sessao degrada a "desconhecida" e a casa é a LEGADA
total=$((total + 1))
rs "" "$R" init outro-slug PLAN-003 2 "docs/outro-slug/INDEX.md" 2>/dev/null
if grep -q '^sessao: desconhecida$' "$R/thoughts/local/run-state-outro-slug.md" 2>/dev/null; then ok init-sem-fonte-legado; else falha init-sem-fonte-legado; fi
rs "" "$R" remove outro-slug 2>/dev/null

# o wave-guard reconhece o run ativo (mesmo grep do hook)
total=$((total + 1))
if grep -q '^status: em_andamento' "$F"; then ok wave-guard-ve-ativo; else falha wave-guard-ve-ativo; fi

# wave-done incrementa e ecoa (na casa da sessão)
total=$((total + 1))
got="$(rs sessao-a "$R" wave-done meu-slug 2>/dev/null)"
if [ "$got" = "1" ] && grep -q '^waves_concluidas: 1$' "$F"; then ok wave-done-1; else falha "wave-done-1: [$got]"; fi
total=$((total + 1))
got="$(rs sessao-a "$R" wave-done meu-slug 2>/dev/null)"
if [ "$got" = "2" ] && grep -q '^waves_concluidas: 2$' "$F"; then ok wave-done-2; else falha "wave-done-2: [$got]"; fi

# posse estrutural (4.314): sessão B não alcança o run da casa da sessão A
total=$((total + 1))
err="$(rs sessao-b "$R" wave-done meu-slug 2>&1 >/dev/null)"; rc=$?
if [ "$rc" -eq 2 ] && grep -q '^waves_concluidas: 2$' "$F"; then ok posse-estrutural-wave-done; else falha "posse-estrutural-wave-done: [$rc:$err]"; fi

# leitura dupla (carência 4.314): run LEGADO segue operável pela mesma sessão
legado() { # slug sessao — escreve run legado em_andamento à mão (formato pré-4.314)
  mkdir -p "$R/thoughts/local"
  cat > "$R/thoughts/local/run-state-$1.md" <<EOF
status: em_andamento
slug: $1
plan: PLAN-001
waves_concluidas: 1
waves_total: 3
retomada: docs/$1/INDEX.md
sessao: $2
EOF
}
legado slug-velho sessao-a
total=$((total + 1))
got="$(rs sessao-a "$R" wave-done slug-velho 2>/dev/null)"
if [ "$got" = "2" ] && grep -q '^waves_concluidas: 2$' "$R/thoughts/local/run-state-slug-velho.md"; then ok leitura-dupla-wave-done; else falha "leitura-dupla-wave-done: [$got]"; fi
total=$((total + 1))
rs sessao-a "$R" close slug-velho "Entrega concluída" 2>/dev/null
if grep -q '^status: encerrado' "$R/thoughts/local/run-state-slug-velho.md"; then ok leitura-dupla-close; else falha leitura-dupla-close; fi
rs sessao-a "$R" remove slug-velho 2>/dev/null

# posse (4.251) sobre run LEGADO: outra sessão não toca run em_andamento de terceiro
legado meu-slug-leg sessao-a
total=$((total + 1))
err="$(rs sessao-b "$R" wave-done meu-slug-leg 2>&1 >/dev/null)"; rc=$?
case "$rc:$err" in 2:*"posse de terceiro"*) ok posse-legado-recusa ;; *) falha "posse-legado-recusa: [$rc:$err]" ;; esac
total=$((total + 1))
rs sessao-b "$R" close meu-slug-leg "tentativa alheia" >/dev/null 2>&1
[ $? -eq 2 ] && grep -q '^status: em_andamento' "$R/thoughts/local/run-state-meu-slug-leg.md" && ok posse-legado-close-recusa || falha posse-legado-close-recusa
total=$((total + 1))
rs sessao-b "$R" remove meu-slug-leg >/dev/null 2>&1
[ $? -eq 2 ] && [ -f "$R/thoughts/local/run-state-meu-slug-leg.md" ] && ok posse-legado-remove-recusa || falha posse-legado-remove-recusa

# posse degrada quando o chamador não tem id (nunca bloqueio cego)
total=$((total + 1))
err="$(rs "" "$R" init meu-slug-leg PLAN-001 3 "docs/meu-slug-leg/INDEX.md" 2>&1 >/dev/null)"
case "$err" in *sobrescrevendo*) ok posse-degrada-sem-id ;; *) falha "posse-degrada-sem-id: [$err]" ;; esac
rs "" "$R" remove meu-slug-leg 2>/dev/null

# FORCE=1 assume a posse de run legado alheio de propósito
legado meu-slug-leg sessao-a
total=$((total + 1))
err="$(env -u CLAUDE_CODE_SESSION_ID -u KEELSON_SESSAO RUN_STATE_SESSAO=sessao-b FORCE=1 bash "$RS" "$R" close meu-slug-leg "assumido" 2>&1 >/dev/null)"; rc=$?
if [ "$rc" -eq 0 ] && grep -q '^status: encerrado' "$R/thoughts/local/run-state-meu-slug-leg.md"; then ok posse-force-assume; else falha "posse-force-assume: [$rc:$err]"; fi
rs sessao-b "$R" remove meu-slug-leg 2>/dev/null

# absorção (4.314): init da MESMA sessão com run legado em_andamento do slug →
# o legado é removido com aviso (nunca fica órfão re-acusando no wave-guard)
legado meu-slug sessao-a
total=$((total + 1))
err="$(rs sessao-a "$R" init meu-slug PLAN-002 4 "docs/meu-slug/INDEX.md" 2>&1 >/dev/null)"
case "$err" in *"absorvendo run legado"*) ok init-absorve-legado ;; *) falha "init-absorve-legado: [$err]" ;; esac
total=$((total + 1))
[ ! -f "$F_LEG" ] && grep -q '^status: em_andamento' "$F" && ok init-absorve-remove-orfao || falha init-absorve-remove-orfao

# init sobre run ativo da MESMA sessão sobrescreve com aviso e zera
total=$((total + 1))
err="$(rs sessao-a "$R" init meu-slug PLAN-002 4 "docs/meu-slug/INDEX.md" 2>&1 >/dev/null)"
case "$err" in
  *sobrescrevendo*) ok init-sobrescreve-avisando ;;
  *) falha "init-sobrescreve-avisando: [$err]" ;;
esac
total=$((total + 1))
if grep -q '^waves_concluidas: 0$' "$F"; then ok init-zera; else falha init-zera; fi

# close muda o status e o wave-guard deixa de casar
total=$((total + 1))
rs sessao-a "$R" close meu-slug "Entrega concluída" 2>/dev/null
if grep -q '^status: encerrado' "$F" && ! grep -q '^status: em_andamento' "$F"; then ok close-encerra; else falha close-encerra; fi
total=$((total + 1))
if grep -q 'Entrega conclu' "$F"; then ok close-motivo; else falha close-motivo; fi

# show e remove (idempotente; remove cobre a casa da sessão E resíduo legado)
total=$((total + 1))
got="$(rs sessao-a "$R" show meu-slug 2>/dev/null | sed -n 1p)"
if [ "$got" = "status: encerrado — Entrega concluída" ]; then ok show; else falha "show: [$got]"; fi
total=$((total + 1))
touch "$F_LEG"
rs sessao-a "$R" remove meu-slug && rs sessao-a "$R" remove meu-slug && [ ! -f "$F" ] && [ ! -f "$F_LEG" ] && ok remove-ambas-casas-idempotente || falha remove-ambas-casas-idempotente
total=$((total + 1))
got="$(rs sessao-a "$R" show meu-slug 2>/dev/null)"
if [ -z "$got" ]; then ok show-ausente-vazio; else falha "show-ausente-vazio: [$got]"; fi

# open (4.348): run da forja nasce na largada com plan — e waves_total 0, chaves exatas
total=$((total + 1))
rs sessao-a "$R" open forja-slug "docs/forja-slug/briefs/BRIEF-007.md" 2>/dev/null
FO="$DA/run-state-forja-slug.md"
want="status: em_andamento
slug: forja-slug
plan: —
waves_concluidas: 0
waves_total: 0
retomada: docs/forja-slug/briefs/BRIEF-007.md
sessao: sessao-a"
if [ "$(cat "$FO" 2>/dev/null)" = "$want" ]; then ok open-forja-canonico; else falha "open-forja-canonico: $(cat "$FO" 2>&1)"; fi
# o wave-guard vê o run da forja (mesmo grep do hook)
total=$((total + 1))
if grep -q '^status: em_andamento' "$FO" 2>/dev/null; then ok open-guard-ve-ativo; else falha open-guard-ve-ativo; fi
# init PROMOVE o run aberto: plan/waves_total entram, posse mantida, aviso de promoção (não de sobrescrita)
total=$((total + 1))
err="$(rs sessao-a "$R" init forja-slug PLAN-007 3 "docs/forja-slug/INDEX.md + docs/forja-slug/tasks/TASK-007-INDEX.md" 2>&1 >/dev/null)"
case "$err" in *promovendo*) ok init-promove-forja ;; *) falha "init-promove-forja: [$err]" ;; esac
total=$((total + 1))
if grep -q '^plan: PLAN-007$' "$FO" && grep -q '^waves_total: 3$' "$FO" && grep -q '^waves_concluidas: 0$' "$FO" && grep -q '^sessao: sessao-a$' "$FO"; then ok init-promove-campos; else falha "init-promove-campos: $(cat "$FO")"; fi
# init sobre run JÁ promovido volta ao aviso de sobrescrita (não é forja)
total=$((total + 1))
err="$(rs sessao-a "$R" init forja-slug PLAN-007 3 "docs/forja-slug/INDEX.md" 2>&1 >/dev/null)"
case "$err" in *sobrescrevendo*) ok init-pos-promocao-sobrescreve ;; *) falha "init-pos-promocao-sobrescreve: [$err]" ;; esac
rs sessao-a "$R" remove forja-slug 2>/dev/null
# open exige retomada
total=$((total + 1))
rs sessao-a "$R" open forja-slug >/dev/null 2>&1
[ $? -eq 2 ] && ok open-sem-retomada-exit-2 || falha open-sem-retomada-exit-2
# open respeita a posse (4.251): run legado em_andamento de terceiro → exit 2
legado forja-leg sessao-a
total=$((total + 1))
err="$(rs sessao-b "$R" open forja-leg "docs/forja-leg/briefs/BRIEF-001.md" 2>&1 >/dev/null)"; rc=$?
case "$rc:$err" in 2:*"posse de terceiro"*) ok open-posse-recusa ;; *) falha "open-posse-recusa: [$rc:$err]" ;; esac
rs sessao-a "$R" remove forja-leg 2>/dev/null

# erros de uso
total=$((total + 1))
rs sessao-a "$R" wave-done meu-slug >/dev/null 2>&1
[ $? -eq 2 ] && ok wave-done-sem-arquivo-exit-2 || falha wave-done-sem-arquivo-exit-2
total=$((total + 1))
rs sessao-a "$R" init meu-slug PLAN-002 4 "docs/meu-slug/INDEX.md" 2>/dev/null
rs sessao-a "$R" close meu-slug >/dev/null 2>&1
[ $? -eq 2 ] && ok close-sem-motivo-exit-2 || falha close-sem-motivo-exit-2
rs sessao-a "$R" remove meu-slug 2>/dev/null
total=$((total + 1))
rs sessao-a "$R" init meu-slug PLANO-X 4 "x" >/dev/null 2>&1
[ $? -eq 2 ] && ok init-plan-invalido-exit-2 || falha init-plan-invalido-exit-2
total=$((total + 1))
rs sessao-a "$TMP/nao-existe" show meu-slug >/dev/null 2>&1
[ $? -eq 2 ] && ok raiz-inexistente-exit-2 || falha raiz-inexistente-exit-2

# --- claim (4.396): posse sob evidência de morte da dona ---
RC="$TMP/repo-claim"; mkdir -p "$RC"
DONA="$(env -u CLAUDE_CODE_SESSION_ID KEELSON_SESSAO=sessao-dona bash "$SD" "$RC" dir --create --ts "2026-09-08T10:00:00-0300" 2>/dev/null)"
rs sessao-dona "$RC" init claim-slug PLAN-001 2 "wave 1" >/dev/null 2>&1
FD="$DONA/run-state-claim-slug.md"
# dona ATIVA (arquivos recém-tocados) → recusada, exit 3, nada escrito
total=$((total + 1))
out="$(rs sessao-nova "$RC" claim claim-slug 2>/dev/null)"; rc=$?
if [ "$rc" -eq 3 ] && printf '%s' "$out" | grep -q '^posse: recusada' && printf '%s' "$out" | grep -q 'ativa há' && [ -f "$FD" ] && grep -q '^sessao: sessao-dona' "$FD"; then ok claim-dona-ativa-recusa
else falha "claim-dona-ativa-recusa: rc=$rc [$out]"; fi
# --stale-min 0 torna qualquer inatividade suficiente; --check só julga
total=$((total + 1))
out="$(rs sessao-nova "$RC" claim claim-slug --stale-min 0 --check 2>/dev/null)"; rc=$?
if [ "$rc" -eq 0 ] && printf '%s' "$out" | grep -q '^posse: assumivel' && grep -q '^sessao: sessao-dona' "$FD"; then ok claim-check-nao-escreve
else falha "claim-check-nao-escreve: rc=$rc [$out]"; fi
# processo vivo carregando o id da dona → recusada mesmo com casa velha
( exec -a "claude --keelson-teste sessao-dona" sleep 20 ) & PVIVO=$!
total=$((total + 1))
out="$(rs sessao-nova "$RC" claim claim-slug --stale-min 0 2>/dev/null)"; rc=$?
kill "$PVIVO" 2>/dev/null; wait "$PVIVO" 2>/dev/null
if [ "$rc" -eq 3 ] && printf '%s' "$out" | grep -q 'processo vivo'; then ok claim-processo-vivo-recusa
else falha "claim-processo-vivo-recusa: rc=$rc [$out]"; fi
# casa velha (mtimes antigos) → assumida: run MOVIDO para a casa da nova, sessao reescrita, origem registrada
find "$DONA" -type f -exec touch -t 202601010000 {} +
NOVA="$(env -u CLAUDE_CODE_SESSION_ID KEELSON_SESSAO=sessao-nova bash "$SD" "$RC" dir --create --ts "2026-09-08T11:00:00-0300" 2>/dev/null)"
total=$((total + 1))
out="$(rs sessao-nova "$RC" claim claim-slug 2>/dev/null)"; rc=$?
FN="$NOVA/run-state-claim-slug.md"
if [ "$rc" -eq 0 ] && printf '%s' "$out" | grep -q '^posse: assumida' && [ -f "$FN" ] && [ ! -f "$FD" ] \
   && grep -q '^sessao: sessao-nova' "$FN" && grep -q '^posse_anterior: sessao-dona · assumida ' "$FN" && grep -q '^waves_concluidas: 0' "$FN" && grep -q '^plan: PLAN-001' "$FN"; then ok claim-inatividade-assume-e-move
else falha "claim-inatividade-assume-e-move: rc=$rc [$out] $(cat "$FN" 2>/dev/null)"; fi
# depois de assumir, a nova sessão opera o run normalmente; a dona (se voltasse) é recusada
total=$((total + 1))
if rs sessao-nova "$RC" wave-done claim-slug >/dev/null 2>&1 && ! rs sessao-dona "$RC" wave-done claim-slug >/dev/null 2>&1; then ok claim-posse-efetiva
else falha claim-posse-efetiva; fi
# run já meu → propria; sem run → nenhum-run
total=$((total + 1))
out="$(rs sessao-nova "$RC" claim claim-slug 2>/dev/null)"; rc=$?
[ "$rc" -eq 0 ] && printf '%s' "$out" | grep -q '^posse: propria' && ok claim-propria || falha "claim-propria: rc=$rc [$out]"
total=$((total + 1))
out="$(rs sessao-nova "$RC" claim outro-slug 2>/dev/null)"; rc=$?
[ "$rc" -eq 0 ] && printf '%s' "$out" | grep -q '^posse: nenhum-run' && ok claim-nenhum-run || falha "claim-nenhum-run: rc=$rc [$out]"
# casa reportada → assumida mesmo recém-tocada
RC2="$TMP/repo-claim2"; mkdir -p "$RC2"
env -u CLAUDE_CODE_SESSION_ID KEELSON_SESSAO=sessao-dona2 bash "$SD" "$RC2" dir --create --ts "2026-09-08T10:00:00-0300" >/dev/null 2>&1
rs sessao-dona2 "$RC2" open claim-slug "largada" >/dev/null 2>&1
env -u CLAUDE_CODE_SESSION_ID KEELSON_SESSAO=sessao-dona2 bash "$SD" "$RC2" mark-reported --ts "2026-09-08T10:30:00-0300" >/dev/null 2>&1
total=$((total + 1))
out="$(rs sessao-nova "$RC2" claim claim-slug 2>/dev/null)"; rc=$?
if [ "$rc" -eq 0 ] && printf '%s' "$out" | grep -q 'estado: reportada'; then ok claim-casa-reportada-assume
else falha "claim-casa-reportada-assume: rc=$rc [$out]"; fi
# sem identidade própria → recusada
total=$((total + 1))
out="$(rs "" "$RC2" claim claim-slug 2>/dev/null)"; rc=$?
[ "$rc" -eq 3 ] && printf '%s' "$out" | grep -q 'não tem id' && ok claim-sem-identidade-recusa || falha "claim-sem-identidade-recusa: rc=$rc [$out]"
# run legado (thoughts/local) de outra sessão, velho → assumida e movido para a casa da nova
RC3="$TMP/repo-claim3"; mkdir -p "$RC3/thoughts/local"
printf 'status: em_andamento\nslug: claim-slug\nplan: PLAN-001\nwaves_concluidas: 1\nwaves_total: 3\nretomada: wave 2\nsessao: sessao-legada\n' > "$RC3/thoughts/local/run-state-claim-slug.md"
touch -t 202601010000 "$RC3/thoughts/local/run-state-claim-slug.md"
total=$((total + 1))
out="$(rs sessao-nova "$RC3" claim claim-slug 2>/dev/null)"; rc=$?
if [ "$rc" -eq 0 ] && printf '%s' "$out" | grep -q '^posse: assumida' && [ ! -f "$RC3/thoughts/local/run-state-claim-slug.md" ] && grep -q '^sessao: sessao-nova' "$RC3"/thoughts/local/sessions/*/run-state-claim-slug.md; then ok claim-legado-assume
else falha "claim-legado-assume: rc=$rc [$out]"; fi

# FORCE=1 (4.431): processo vivo carregando o id da dona E casa recente → assumida de propósito
RC4="$TMP/repo-claim4"; mkdir -p "$RC4"
rs sessao-dona "$RC4" init claim-slug PLAN-001 2 "wave 1" >/dev/null 2>&1
( exec -a "claude --keelson-teste sessao-dona" sleep 20 ) & PVIVO4=$!
total=$((total + 1))
out="$(rs sessao-nova "$RC4" claim claim-slug 2>/dev/null)"; rc=$?
# o wrapper rs() apaga FORCE de propósito — aqui a variável entra DEPOIS dele
out2="$(env -u CLAUDE_CODE_SESSION_ID -u KEELSON_SESSAO RUN_STATE_SESSAO=sessao-nova FORCE=1 bash "$RS" "$RC4" claim claim-slug 2>/dev/null)"; rc2=$?
kill "$PVIVO4" 2>/dev/null; wait "$PVIVO4" 2>/dev/null
if [ "$rc" -eq 3 ] && [ "$rc2" -eq 0 ] && printf '%s' "$out2" | grep -q '^posse: assumida' && grep -q '^sessao: sessao-nova' "$RC4"/thoughts/local/sessions/*/run-state-claim-slug.md && grep -q 'FORCE=1' "$RC4"/thoughts/local/sessions/*/run-state-claim-slug.md; then ok claim-force-assume-com-processo-vivo
else falha "claim-force-assume-com-processo-vivo: rc=$rc rc2=$rc2 [$out2]"; fi

# --- list --sem-processos (4.521): leitor que não enxerga os processos da dona ---
RL="$TMP/repo-list"; mkdir -p "$RL"
DL="$(env -u CLAUDE_CODE_SESSION_ID KEELSON_SESSAO=sessao-lista-4521 bash "$SD" "$RL" dir --create --ts "2026-12-07T10:00:00-0300" 2>/dev/null)"
rs sessao-lista-4521 "$RL" init list-slug PLAN-001 2 "wave 1" >/dev/null 2>&1
find "$DL" -type f -exec touch -t 202612010000 {} +
agora_l=$(( $(date -r "$DL/run-state-list-slug.md" +%s) + 600 ))
nove="$(printf 'run\tlist-slug\tPLAN-001\t0\t2\tsessao-lista-4521\t%s\tativa\t10' "${DL#"$RL"/}")"
# sem a flag: nove colunas como antes + 10ª `medido`
total=$((total + 1))
out="$(rs "" "$RL" list --now "$agora_l" 2>/dev/null)"; rc=$?
if [ "$rc" -eq 0 ] && [ "$out" = "$nove	medido" ] && [ "$(printf '%s\n' "$out" | awk -F'\t' '{print NF}')" = "10" ]; then ok list-decima-coluna-medido
else falha "list-decima-coluna-medido: rc=$rc [$out]"; fi
# com a flag e SEM processo: mesmas nove colunas, 10ª `nao-medido`
total=$((total + 1))
out="$(rs "" "$RL" list --now "$agora_l" --sem-processos 2>/dev/null)"; rc=$?
if [ "$rc" -eq 0 ] && [ "$out" = "$nove	nao-medido" ]; then ok list-sem-processos-nao-medido
else falha "list-sem-processos-nao-medido: rc=$rc [$out]"; fi
# processo vivo carregando o id da dona: sem a flag é processo-vivo; com a flag a régua não
# consulta processos — a classe cai na inatividade (ativa/inativa pelo limiar), nunca processo-vivo
( exec -a "claude --keelson-teste sessao-lista-4521" sleep 20 ) & PVIVOL=$!
total=$((total + 1))
out="$(rs "" "$RL" list --now "$agora_l" 2>/dev/null)"
out2="$(rs "" "$RL" list --now "$agora_l" --sem-processos 2>/dev/null)"
out3="$(rs "" "$RL" list --now "$agora_l" --stale-min 5 --sem-processos 2>/dev/null)"
# o claim do mesmo run continua vendo o processo (a régua dele não mudou)
out4="$(rs sessao-nova "$RL" claim list-slug --stale-min 0 --check 2>/dev/null)"; rc4=$?
kill "$PVIVOL" 2>/dev/null; wait "$PVIVOL" 2>/dev/null
if [ "$(printf '%s\n' "$out" | cut -f8-10)" = "processo-vivo	-	medido" ] && [ "$out2" = "$nove	nao-medido" ] \
   && [ "$(printf '%s\n' "$out3" | cut -f8-10)" = "inativa	10	nao-medido" ] \
   && [ "$rc4" -eq 3 ] && [ "$out4" = "posse: recusada · processo vivo carrega o id da dona (sessao-lista-4521) — a sessão pode estar em execução. Morta de verdade? FORCE=1 assume de propósito (4.431)." ]; then ok list-sem-processos-ignora-processo-vivo
else falha "list-sem-processos-ignora-processo-vivo: [$out] [$out2] [$out3] rc4=$rc4 [$out4]"; fi
# claim NÃO aceita a flag (com e sem --check): erro de uso, nada escrito
total=$((total + 1))
antes_l="$(cat "$DL/run-state-list-slug.md")"
err="$(rs sessao-nova "$RL" claim list-slug --sem-processos 2>&1 >/dev/null)"; rc=$?
err2="$(rs sessao-nova "$RL" claim list-slug --check --sem-processos 2>&1 >/dev/null)"; rc2=$?
if [ "$rc" -eq 2 ] && [ "$rc2" -eq 2 ] && [ "$err" = "ERRO: opção desconhecida: --sem-processos" ] && [ "$err2" = "$err" ] \
   && [ "$(cat "$DL/run-state-list-slug.md")" = "$antes_l" ]; then ok claim-recusa-sem-processos
else falha "claim-recusa-sem-processos: rc=$rc rc2=$rc2 [$err] [$err2]"; fi
# saída do claim inalterada, literal (sem processo): inatividade medida pela mesma régua
total=$((total + 1))
out="$(rs sessao-nova "$RL" claim list-slug --check 2>/dev/null)"; rc=$?
inat_l="$(printf '%s' "$out" | sed -n 's/.* · inatividade \([0-9][0-9]*\)min (limiar 20min) · .*/\1/p')"
want="posse: assumivel · dona sessao-lista-4521 · inatividade ${inat_l}min (limiar 20min) · run $RL/thoughts/local/sessions/${DL##*/}//run-state-list-slug.md"
if [ "$rc" -eq 0 ] && [ -n "$inat_l" ] && [ "$out" = "$want" ]; then ok claim-check-saida-inalterada
else falha "claim-check-saida-inalterada: rc=$rc [$out] want [$want]"; fi
total=$((total + 1))
out="$(rs sessao-nova "$RL" claim list-slug --stale-min 999999999 2>/dev/null)"; rc=$?
want="posse: recusada · casa da dona (sessao-lista-4521) ativa há ${inat_l}min (limiar 999999999min) — sem evidência de morte, escale ao humano (4.251)"
if [ "$rc" -eq 3 ] && [ "$out" = "$want" ] && [ "$(cat "$DL/run-state-list-slug.md")" = "$antes_l" ]; then ok claim-recusa-saida-inalterada
else falha "claim-recusa-saida-inalterada: rc=$rc [$out]"; fi

# --- sessions e list --detalhe (4.542): sessões do Claude Code vivas no projeto ---
total=$((total + 1))
out="$(rs "" "$RL" sessions 2>&1)"; rc=$?
out2="$(rs "" "$RL" sessions --sem-processos 2>&1)"; rc2=$?
if [ "$rc" -eq 0 ] && [ "$out" = "sessoes	nao-medido	sem-pasta" ] && [ "$rc2" -eq 0 ] && [ "$out2" = "sessoes	nao-medido	sem-processos" ]; then ok sessions-nao-medido-sem-erro
else falha "sessions-nao-medido-sem-erro: rc=$rc [$out] rc2=$rc2 [$out2]"; fi

CC="$CLAUDE_CONFIG_DIR"; mkdir -p "$CC/sessions" "$CC/projects"
RS2="$TMP/repo sess"; mkdir -p "$RS2/sub"
git -C "$RS2" init -q 2>/dev/null && git -C "$RS2" -c user.name=t -c user.email=t@t commit -q --allow-empty -m base 2>/dev/null \
  && git -C "$RS2" worktree add -q "$TMP/wt-sess" -b wt-sess >/dev/null 2>&1
SIDV="11111111-2222-3333-4444-555555555555"; SIDW="aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee"; SIDS="99999999-8888-7777-6666-555555555555"
( exec -a "claude --keelson-teste $SIDV" sleep 60 ) >/dev/null 2>&1 & PV=$!
sleep 60 >/dev/null 2>&1 & PW=$!
sleep 60 >/dev/null 2>&1 & PS_=$!
sleep 60 >/dev/null 2>&1 & PX=$!
( : ) & PMORTO=$!; wait "$PMORTO" 2>/dev/null
# sessão viva na raiz — sem newline final, com o início real do processo (prova positiva da
# checagem de pid reusado) e campos que nunca podem sair (name, socket)
printf '{"pid":%s,"sessionId":"%s","cwd":"%s","startedAt":1,"kind":"interactive","entrypoint":"cli","messagingSocketPath":"/tmp/segredo.sock","name":"conversa privada \\"cwd\\":\\"/x\\"","procStart":"%s","updatedAt":1796989445009,"status":"idle"}' "$PV" "$SIDV" "$RS2" "$(TZ=UTC ps -o lstart= -p "$PV" 2>/dev/null | sed 's/ *$//')" > "$CC/sessions/$PV.json"
# sessão viva numa worktree (JSON com espaços) e outra numa subpasta, sem status
printf '{ "pid": %s, "sessionId": "%s", "cwd": "%s", "entrypoint": "claude-vscode", "status": "busy", "updatedAt": 5 }\n' "$PW" "$SIDW" "$TMP/wt-sess" > "$CC/sessions/$PW.json"
printf '{"pid":%s,"sessionId":"%s","cwd":"%s"}' "$PS_" "$SIDS" "$RS2/sub" > "$CC/sessions/$PS_.json"
# o que NÃO pode sair: outro diretório, processo morto, lixo, id inválido, pid reusado, .key
printf '{"pid":%s,"sessionId":"outro-dir","cwd":"%s","entrypoint":"cli","status":"idle"}' "$PX" "$TMP" > "$CC/sessions/$PX.json"
printf '{"pid":%s,"sessionId":"morta","cwd":"%s"}' "$PMORTO" "$RS2" > "$CC/sessions/$PMORTO.json"
printf 'isto nao e json' > "$CC/sessions/1.json"
printf '{"pid":%s,"sessionId":"../../etc","cwd":"%s"}' "$PX" "$RS2" > "$CC/sessions/2.json"
printf '{"pid":%s,"sessionId":"pid-reusado","cwd":"%s","procStart":"Mon Jan  1 00:00:00 2001"}' "$PX" "$RS2" > "$CC/sessions/3.json"
printf 'chave-secreta' > "$CC/sessions/$PV.$SIDV.key"
# transcript: caminho calculado pelo cwd (raiz) e achado pelo id (worktree); a subpasta não tem
ENCV="$(printf '%s' "$RS2" | sed 's/[^A-Za-z0-9]/-/g')"
mkdir -p "$CC/projects/$ENCV" "$CC/projects/outro-nome"
: > "$CC/projects/$ENCV/$SIDV.jsonl"; : > "$CC/projects/outro-nome/$SIDW.jsonl"
want="$(printf 'sessoes\tmedido\nclaude\t%s\t%s\t%s\tcli\tidle\t1796989445009\t%s\t%s\nclaude\t%s\t%s\t%s\t-\t-\t-\t%s\t-\nclaude\t%s\t%s\t%s\tclaude-vscode\tbusy\t5\t%s\t%s' \
  "$SIDV" "$PV" "$RS2" "$CC/sessions/$PV.json" "$CC/projects/$ENCV/$SIDV.jsonl" \
  "$SIDS" "$PS_" "$RS2/sub" "$CC/sessions/$PS_.json" \
  "$SIDW" "$PW" "$TMP/wt-sess" "$CC/sessions/$PW.json" "$CC/projects/outro-nome/$SIDW.jsonl")"
total=$((total + 1))
out="$(rs "" "$RS2" sessions 2>&1)"; rc=$?
if [ "$rc" -eq 0 ] && [ "$out" = "$want" ]; then ok sessions-raiz-worktree-subpasta
else falha "sessions-raiz-worktree-subpasta: rc=$rc
[$out]
[$want]"; fi
total=$((total + 1))
if printf '%s' "$out" | grep -q 'segredo\|privada\|chave\|morta\|outro-dir\|pid-reusado\|etc'; then falha "sessions-so-lista-branca: [$out]"; else ok sessions-so-lista-branca; fi
# a pasta de sessões não é tocada
total=$((total + 1))
antes_cc="$(cd "$CC" && find . -type f -exec cksum {} + | sort)"
rs "" "$RS2" sessions >/dev/null 2>&1; rs "" "$RS2" list --detalhe >/dev/null 2>&1
if [ "$(cd "$CC" && find . -type f -exec cksum {} + | sort)" = "$antes_cc" ]; then ok sessions-read-only; else falha sessions-read-only; fi
total=$((total + 1))
out="$(rs "" "$RS2" sessions --bogus 2>&1)"; rc=$?
if [ "$rc" -eq 2 ] && [ "$out" = "ERRO: opção desconhecida: --bogus" ]; then ok sessions-opcao-desconhecida; else falha "sessions-opcao-desconhecida: rc=$rc [$out]"; fi

# list --detalhe: as 10 colunas não mudam e sete entram depois delas
DD="$(env -u CLAUDE_CODE_SESSION_ID KEELSON_SESSAO="$SIDV" bash "$SD" "$RS2" dir --create --ts "2026-12-07T10:00:00-0300" 2>/dev/null)"
rs "$SIDV" "$RS2" init det-slug PLAN-001 2 "wave 1" >/dev/null 2>&1
find "$DD" -type f -exec touch -t 202612010000 {} +
base_d="$(date -r "$DD/run-state-det-slug.md" +%s)"; agora_d=$((base_d + 605))
dez="$(printf 'run\tdet-slug\tPLAN-001\t0\t2\t%s\t%s\tprocesso-vivo\t-\tmedido' "$SIDV" "${DD#"$RS2"/}")"
total=$((total + 1))
out="$(rs "" "$RS2" list --now "$agora_d" 2>/dev/null)"
out2="$(rs "" "$RS2" list --now "$agora_d" --detalhe 2>/dev/null)"
want="$(printf '%s\t%s\t605\t%s\tcli\tidle\t%s\t%s' "$dez" "$base_d" "$PV" "$CC/sessions/$PV.json" "$CC/projects/$ENCV/$SIDV.jsonl")"
if [ "$out" = "$dez" ] && [ "$out2" = "$want" ] && [ "$(printf '%s\n' "$out2" | awk -F'\t' '{print NF}')" = "17" ]; then ok list-detalhe-processo-vivo-mede-a-casa
else falha "list-detalhe-processo-vivo-mede-a-casa:
[$out]
[$out2]
[$want]"; fi
# sem visão de processos: a casa continua medida, a sessão do Claude Code não
total=$((total + 1))
out="$(rs "" "$RS2" list --now "$agora_d" --detalhe --sem-processos 2>/dev/null)"
want="$(printf 'run\tdet-slug\tPLAN-001\t0\t2\t%s\t%s\tativa\t10\tnao-medido\t%s\t605\t-\t-\t-\t-\t-' "$SIDV" "${DD#"$RS2"/}" "$base_d")"
if [ "$out" = "$want" ]; then ok list-detalhe-sem-processos; else falha "list-detalhe-sem-processos: [$out]"; fi
# o claim continua recusando pelo processo vivo, com a mesma mensagem
total=$((total + 1))
out="$(rs sessao-nova "$RS2" claim det-slug --stale-min 0 --check 2>/dev/null)"; rc=$?
if [ "$rc" -eq 3 ] && [ "$out" = "posse: recusada · processo vivo carrega o id da dona ($SIDV) — a sessão pode estar em execução. Morta de verdade? FORCE=1 assume de propósito (4.431)." ]; then ok claim-inalterado-com-detalhe
else falha "claim-inalterado-com-detalhe: rc=$rc [$out]"; fi
# casa reportada: 9ª coluna segue `-`, a medida nova vem
kill "$PV" 2>/dev/null; wait "$PV" 2>/dev/null
env -u CLAUDE_CODE_SESSION_ID KEELSON_SESSAO="$SIDV" bash "$SD" "$RS2" mark-reported --dir "$DD" >/dev/null 2>&1
find "$DD" -type f -exec touch -t 202612010000 {} +
total=$((total + 1))
out="$(rs "" "$RS2" list --now "$agora_d" --detalhe 2>/dev/null | cut -f8-17)"
if [ "$out" = "$(printf 'reportada\t-\tmedido\t%s\t605\t-\t-\t-\t-\t-' "$base_d")" ]; then ok list-detalhe-reportada-mede-a-casa
else falha "list-detalhe-reportada-mede-a-casa: [$out]"; fi
kill "$PW" "$PS_" "$PX" 2>/dev/null; wait "$PW" "$PS_" "$PX" 2>/dev/null
# --help chega ao fim do cabeçalho
total=$((total + 1))
if rs "" --help 2>/dev/null | tail -1 | grep -q '^Bash 3.2-compatível'; then ok help-cabecalho-inteiro; else falha help-cabecalho-inteiro; fi

echo "---"
if [ "$fail" -gt 0 ]; then
  echo "run-state: $fail de $total casos falharam"
  exit 1
fi
echo "run-state: $total casos verdes"
exit 0
