#!/usr/bin/env bash
# run.sh — suíte de regressão do session-dir.sh (decisão 4.314).
#
# Casos inline em diretório temporário, com --ts fixo (determinismo) e ambiente
# de sessão SEMPRE controlado (a suíte pode rodar dentro de uma sessão real onde
# CLAUDE_CODE_SESSION_ID existe). Regras provadas: modo legado sem id (dir,
# ledger-dir e window-log colapsam nos caminhos antigos), criação idempotente com
# session.meta canônico, resolução por meta (colisão de sid8 não confunde),
# registro dedupado de slugs, show, e "desconhecida" força o legado.
#
# Uso: scripts/tests/session-dir/run.sh
# Exit: 0 tudo verde · 1 alguma divergência. Bash 3.2-compatível.

set -u
LC_ALL=C
export LC_ALL

HERE="$(cd "$(dirname "$0")" && pwd)"
SD="$HERE/../../session-dir.sh"

[ -f "$SD" ] || { echo "ERRO: session-dir.sh não encontrado em $SD" >&2; exit 1; }

TMP="$(mktemp -d)" || { echo "ERRO: mktemp falhou" >&2; exit 1; }
trap 'rm -rf "$TMP"' EXIT

fail=0
total=0
ok()    { echo "ok   $1"; }
falha() { echo "FAIL $1"; fail=$((fail + 1)); }

bash -n "$SD" || { echo "FAIL bash -n session-dir.sh"; exit 1; }
echo "ok   bash -n session-dir.sh"

R="$TMP/repo"; mkdir -p "$R"
TS1="2026-08-30T10:00:00-0300"

# sd — invocação com ambiente de sessão controlado
sd() { sess="$1"; shift; env -u CLAUDE_CODE_SESSION_ID KEELSON_SESSAO="$sess" bash "$SD" "$@"; }

# sem id de sessão → modo legado nos três subcomandos
total=$((total + 1))
got="$(sd "" "$R" dir 2>/dev/null)"
[ "$got" = "$R/thoughts/local" ] && ok legado-dir || falha "legado-dir: [$got]"
total=$((total + 1))
got="$(sd "" "$R" ledger-dir 2>/dev/null)"
[ "$got" = "$R/thoughts/local/session-ledger" ] && ok legado-ledger-dir || falha "legado-ledger-dir: [$got]"
total=$((total + 1))
got="$(sd "" "$R" window-log 2>/dev/null)"
[ "$got" = "$R/thoughts/local/session-window.log" ] && ok legado-window-log || falha "legado-window-log: [$got]"

# "desconhecida" também força o legado (é o valor de degradação do run-state)
total=$((total + 1))
got="$(sd "desconhecida" "$R" dir 2>/dev/null)"
[ "$got" = "$R/thoughts/local" ] && ok desconhecida-legado || falha "desconhecida-legado: [$got]"

# sem --create, sessão sem pasta → também cai no legado (leitor lê onde os dados estão)
total=$((total + 1))
got="$(sd "sessao-a-11112222" "$R" dir 2>/dev/null)"
[ "$got" = "$R/thoughts/local" ] && ok sem-pasta-cai-no-legado || falha "sem-pasta-cai-no-legado: [$got]"

# --create nasce a pasta com o session.meta canônico
total=$((total + 1))
D="$R/thoughts/local/sessions/20260830-100000-sessaoa1"
got="$(sd "sessao-a-11112222" "$R" dir --create --ts "$TS1" 2>/dev/null)"
[ "$got" = "$D" ] && [ -d "$D" ] && ok create-nome || falha "create-nome: [$got]"
total=$((total + 1))
want="sessao: sessao-a-11112222
iniciada: $TS1
estado: ativa
slugs:"
[ "$(cat "$D/session.meta" 2>/dev/null)" = "$want" ] && ok create-meta || falha "create-meta: [$(cat "$D/session.meta" 2>/dev/null)]"

# criação é idempotente: segundo --create (mesmo com outro --ts) resolve a existente
total=$((total + 1))
got="$(sd "sessao-a-11112222" "$R" dir --create --ts "2026-08-30T11:00:00-0300" 2>/dev/null)"
[ "$got" = "$D" ] && ok create-idempotente || falha "create-idempotente: [$got]"
total=$((total + 1))
n=0; for d in "$R/thoughts/local/sessions"/*; do [ -d "$d" ] && n=$((n + 1)); done
[ "$n" = "1" ] && ok create-sem-duplicata || falha "create-sem-duplicata: [$n]"

# ledger-dir e window-log da casa nova
total=$((total + 1))
got="$(sd "sessao-a-11112222" "$R" ledger-dir --create 2>/dev/null)"
[ "$got" = "$D/ledger" ] && [ -d "$D/ledger" ] && ok novo-ledger-dir || falha "novo-ledger-dir: [$got]"
total=$((total + 1))
got="$(sd "sessao-a-11112222" "$R" window-log 2>/dev/null)"
[ "$got" = "$D/window.log" ] && ok novo-window-log || falha "novo-window-log: [$got]"

# --slug registra na linha slugs: com dedup
sd "sessao-a-11112222" "$R" dir --slug alfa >/dev/null 2>&1
sd "sessao-a-11112222" "$R" dir --slug beta >/dev/null 2>&1
sd "sessao-a-11112222" "$R" dir --slug alfa >/dev/null 2>&1
total=$((total + 1))
got="$(sed -n 's/^slugs:[ 	]*//p' "$D/session.meta")"
[ "$got" = "alfa beta" ] && ok slug-dedup || falha "slug-dedup: [$got]"

# colisão de sid8: outra sessão com o MESMO prefixo não resolve a pasta alheia
total=$((total + 1))
got="$(sd "sessao-a-11119999" "$R" dir 2>/dev/null)"
[ "$got" = "$R/thoughts/local" ] && ok colisao-sid8-nao-confunde || falha "colisao-sid8-nao-confunde: [$got]"
total=$((total + 1))
D2="$(sd "sessao-a-11119999" "$R" dir --create --ts "2026-08-30T12:00:00-0300" 2>/dev/null)"
[ "$D2" != "$D" ] && [ -d "$D2" ] && grep -qxF "sessao: sessao-a-11119999" "$D2/session.meta" && ok colisao-cria-propria || falha "colisao-cria-propria: [$D2]"

# show imprime o meta da sessão corrente; nada sem pasta
total=$((total + 1))
got="$(sd "sessao-a-11112222" "$R" show 2>/dev/null | sed -n 1p)"
[ "$got" = "sessao: sessao-a-11112222" ] && ok show || falha "show: [$got]"
total=$((total + 1))
got="$(sd "sessao-c-inexistente" "$R" show 2>/dev/null)"
[ -z "$got" ] && ok show-ausente-vazio || falha "show-ausente-vazio: [$got]"

# CLAUDE_CODE_SESSION_ID é a fonte quando KEELSON_SESSAO não está definida
total=$((total + 1))
got="$(env -u KEELSON_SESSAO CLAUDE_CODE_SESSION_ID="sessao-a-11112222" bash "$SD" "$R" dir 2>/dev/null)"
[ "$got" = "$D" ] && ok fonte-env-harness || falha "fonte-env-harness: [$got]"

# --- handover local (4.315): latest-for · memo-find · adopt-memo · mark-reported ---

R2="$TMP/repo-handover"; mkdir -p "$R2"
S2="$R2/thoughts/local/sessions"
casa() { # nome sessao slugs — casa sintética com manifest
  mkdir -p "$S2/$1"
  printf 'sessao: %s\niniciada: 2026-08-29T09:00:00-0300\nestado: ativa\nslugs: %s\n' "$2" "$3" > "$S2/$1/session.meta"
}
casa 20260829-090000-sessanti sessao-antiga-1111 "gama"
casa 20260830-090000-sessmedi sessao-media-2222 "gama delta"
printf 'memo antigo\n' > "$S2/20260829-090000-sessanti/exploration-gama.md"
printf 'memo medio\n'  > "$S2/20260830-090000-sessmedi/exploration-gama.md"
mkdir -p "$R2/thoughts/local"
printf 'memo legado\n' > "$R2/thoughts/local/exploration-gama.md"
printf 'memo omega legado\n' > "$R2/thoughts/local/exploration-omega.md"
NOVA="sessao-nova-3333"

# latest-for devolve a casa mais recente com o slug
total=$((total + 1))
got="$(sd "$NOVA" "$R2" latest-for gama 2>/dev/null)"
[ "$got" = "$S2/20260830-090000-sessmedi" ] && ok latest-for-mais-recente || falha "latest-for-mais-recente: [$got]"

# latest-for exclui a casa da sessão corrente
sd "$NOVA" "$R2" dir --create --slug gama --ts "2026-08-30T12:00:00-0300" >/dev/null 2>&1
DN="$S2/20260830-120000-sessaono"
total=$((total + 1))
got="$(sd "$NOVA" "$R2" latest-for gama 2>/dev/null)"
[ "$got" = "$S2/20260830-090000-sessmedi" ] && ok latest-for-exclui-corrente || falha "latest-for-exclui-corrente: [$got]"

# latest-for sem match → vazio, exit 0
total=$((total + 1))
got="$(sd "$NOVA" "$R2" latest-for slug-inexistente 2>/dev/null)"; st=$?
[ -z "$got" ] && [ "$st" -eq 0 ] && ok latest-for-vazio || falha "latest-for-vazio: [$got]"

# memo-find: cadeia — anterior mais recente primeiro (corrente sem memo próprio)
total=$((total + 1))
got="$(sd "$NOVA" "$R2" memo-find gama 2>/dev/null)"
[ "$got" = "$S2/20260830-090000-sessmedi/exploration-gama.md" ] && ok memo-find-cadeia || falha "memo-find-cadeia: [$got]"

# memo-find --all lista todos: anteriores (recente→antiga) e o legado por último
total=$((total + 1))
got="$(sd "$NOVA" "$R2" memo-find gama --all 2>/dev/null)"
want="$S2/20260830-090000-sessmedi/exploration-gama.md
$S2/20260829-090000-sessanti/exploration-gama.md
$R2/thoughts/local/exploration-gama.md"
[ "$got" = "$want" ] && ok memo-find-all || falha "memo-find-all: [$got]"

# memo-find cai no legado quando nenhuma casa tem o memo; vazio quando nada existe
total=$((total + 1))
got="$(sd "$NOVA" "$R2" memo-find omega 2>/dev/null)"
[ "$got" = "$R2/thoughts/local/exploration-omega.md" ] && ok memo-find-legado || falha "memo-find-legado: [$got]"
total=$((total + 1))
got="$(sd "$NOVA" "$R2" memo-find nada 2>/dev/null)"; st=$?
[ -z "$got" ] && [ "$st" -eq 0 ] && ok memo-find-vazio || falha "memo-find-vazio: [$got]"

# sem id de sessão a cadeia degrada para o legado
total=$((total + 1))
got="$(sd "" "$R2" memo-find gama 2>/dev/null)"
[ "$got" = "$R2/thoughts/local/exploration-gama.md" ] && ok memo-find-sem-id-legado || falha "memo-find-sem-id-legado: [$got]"

# adopt-memo herda o mais recente da cadeia para a casa própria e grava anterior:
total=$((total + 1))
got="$(sd "$NOVA" "$R2" adopt-memo gama 2>/dev/null)"
[ "$got" = "$DN/exploration-gama.md" ] && [ "$(cat "$DN/exploration-gama.md" 2>/dev/null)" = "memo medio" ] \
  && grep -qxF "anterior: sessao-media-2222" "$DN/session.meta" && ok adopt-herda || falha "adopt-herda: [$got]"

# memo-find passa a devolver o próprio (topo da cadeia)
total=$((total + 1))
got="$(sd "$NOVA" "$R2" memo-find gama 2>/dev/null)"
[ "$got" = "$DN/exploration-gama.md" ] && ok memo-find-proprio-primeiro || falha "memo-find-proprio-primeiro: [$got]"

# adopt-memo é idempotente e a primeira herança não é sobrescrita
printf 'memo editado pela nova\n' > "$DN/exploration-gama.md"
total=$((total + 1))
got="$(sd "$NOVA" "$R2" adopt-memo gama 2>/dev/null)"
[ "$got" = "$DN/exploration-gama.md" ] && [ "$(cat "$DN/exploration-gama.md")" = "memo editado pela nova" ] \
  && ok adopt-idempotente || falha "adopt-idempotente: [$got]"
total=$((total + 1))
got="$(sd "$NOVA" "$R2" adopt-memo omega 2>/dev/null)"
[ "$(cat "$DN/exploration-omega.md" 2>/dev/null)" = "memo omega legado" ] \
  && grep -qxF "anterior: sessao-media-2222" "$DN/session.meta" \
  && ! grep -qxF "anterior: legado" "$DN/session.meta" && ok adopt-legado-sem-sobrescrever-anterior || falha adopt-legado-sem-sobrescrever-anterior

# adopt-memo sem nada na cadeia ecoa o caminho e NÃO cria o arquivo
total=$((total + 1))
got="$(sd "$NOVA" "$R2" adopt-memo virgem 2>/dev/null)"
[ "$got" = "$DN/exploration-virgem.md" ] && [ ! -f "$DN/exploration-virgem.md" ] && ok adopt-virgem || falha "adopt-virgem: [$got]"

# adopt-memo sem id de sessão → caminho legado (comportamento antigo)
total=$((total + 1))
got="$(sd "" "$R2" adopt-memo gama 2>/dev/null)"
[ "$got" = "$R2/thoughts/local/exploration-gama.md" ] && ok adopt-sem-id-legado || falha "adopt-sem-id-legado: [$got]"

# mark-reported marca o estado; escrita posterior com --create reabre
total=$((total + 1))
sd "$NOVA" "$R2" mark-reported 2>/dev/null
grep -qxF "estado: reportada" "$DN/session.meta" && ok mark-reported || falha mark-reported
total=$((total + 1))
sd "$NOVA" "$R2" dir --create >/dev/null 2>&1
grep -qxF "estado: ativa" "$DN/session.meta" && ok reabertura-no-create || falha reabertura-no-create
# telemetria não reabre (4.402): mark-reported → window-log --create (o que o window-marker faz no Stop) → segue reportada
total=$((total + 1))
sd "$NOVA" "$R2" mark-reported 2>/dev/null
sd "$NOVA" "$R2" window-log --create >/dev/null 2>&1
grep -qxF "estado: reportada" "$DN/session.meta" && ok window-log-nao-reabre || falha window-log-nao-reabre
total=$((total + 1))
sd "$NOVA" "$R2" ledger-dir --create >/dev/null 2>&1
grep -qxF "estado: ativa" "$DN/session.meta" && ok ledger-dir-reabre || falha ledger-dir-reabre

# mark-reported --dir marca OUTRA casa (4.403: report em sessão nova fecha a casa consumida);
# fora de sessions/ → exit 2
total=$((total + 1))
sd "sessao-outra-77" "$R2" mark-reported --dir "$DN" --ts "2026-08-30T12:00:00-0300" 2>/dev/null
grep -qxF "estado: reportada" "$DN/session.meta" && grep -qxF "reportada_em: 2026-08-30T12:00:00-0300" "$DN/session.meta" && ok mark-reported-dir-outra-casa || falha mark-reported-dir-outra-casa
total=$((total + 1))
sd "sessao-outra-77" "$R2" mark-reported --dir "thoughts/local/sessions/$(basename "$DN")/" --ts "2026-08-30T12:30:00-0300" 2>/dev/null
grep -qxF "reportada_em: 2026-08-30T12:30:00-0300" "$DN/session.meta" && ok mark-reported-dir-relativo-a-raiz || falha mark-reported-dir-relativo-a-raiz
total=$((total + 1))
sd "sessao-outra-77" "$R2" mark-reported --dir "$R2/thoughts/local" >/dev/null 2>&1; rc=$?
[ "$rc" -eq 2 ] && ok mark-reported-dir-fora-de-sessions-exit-2 || falha "mark-reported-dir-fora-de-sessions-exit-2: rc=$rc"
total=$((total + 1))
sd "sessao-outra-77" "$R2" mark-reported --dir "thoughts/local/sessions/nao-existe" >/dev/null 2>&1; rc=$?
[ "$rc" -eq 2 ] && ok mark-reported-dir-inexistente-exit-2 || falha "mark-reported-dir-inexistente-exit-2: rc=$rc"

# mark-reported sem casa → no-op silencioso
total=$((total + 1))
got="$(sd "sessao-sem-casa-9" "$R2" mark-reported 2>&1)"; st=$?
[ -z "$got" ] && [ "$st" -eq 0 ] && ok mark-reported-sem-casa || falha "mark-reported-sem-casa: [$got]"

# mark-reported com --ts grava reportada_em determinístico (e re-report atualiza)
total=$((total + 1))
sd "$NOVA" "$R2" mark-reported --ts "2026-08-30T18:00:00-0300" 2>/dev/null
grep -qxF "reportada_em: 2026-08-30T18:00:00-0300" "$DN/session.meta" && ok mark-reported-em || falha "mark-reported-em: [$(cat "$DN/session.meta")]"
total=$((total + 1))
sd "$NOVA" "$R2" mark-reported --ts "2026-08-30T19:00:00-0300" 2>/dev/null
grep -qxF "reportada_em: 2026-08-30T19:00:00-0300" "$DN/session.meta" \
  && [ "$(grep -c '^reportada_em:' "$DN/session.meta")" = "1" ] && ok mark-reported-atualiza || falha mark-reported-atualiza

# --- gc (4.316): report-only por default, régua conservadora ---

R3="$TMP/repo-gc"; mkdir -p "$R3"
S3="$R3/thoughts/local/sessions"
HOJE="2026-08-30T12:00:00-0300"
casa_gc() { # nome sessao estado [reportada_em]
  mkdir -p "$S3/$1"
  printf 'sessao: %s\niniciada: 2026-07-01T09:00:00-0300\nestado: %s\nslugs: gama\n' "$2" "$3" > "$S3/$1/session.meta"
  [ -n "${4:-}" ] && printf 'reportada_em: %s\n' "$4" >> "$S3/$1/session.meta"
}
casa_gc 20260801-090000-gvelha11 sessao-gv-1 reportada "2026-08-01T10:00:00-0300"   # 29 dias → elegível
casa_gc 20260825-090000-grecent1 sessao-gr-1 reportada "2026-08-25T10:00:00-0300"   # 5 dias → mantida
casa_gc 20260701-090000-gativa11 sessao-ga-1 ativa                                   # ativa → invisível
casa_gc 20260801-090000-gledger1 sessao-gl-1 reportada "2026-08-01T10:00:00-0300"
mkdir -p "$S3/20260801-090000-gledger1/ledger"
printf 'x\n' > "$S3/20260801-090000-gledger1/ledger/20260801-100000-pendencia-qa.md"  # pendência → mantida
casa_gc 20260801-090000-grunst11 sessao-gs-1 reportada "2026-08-01T10:00:00-0300"
printf 'status: em_andamento\nslug: gama\nsessao: sessao-gs-1\n' > "$S3/20260801-090000-grunst11/run-state-gama.md"  # → mantida
casa_gc 20260710-090000-gsemrep1 sessao-gn-1 reportada                                # sem reportada_em → idade pela criação (51d) → elegível
mkdir -p "$R3/thoughts/local/session-ledger/reported-20260701-120000"                 # 60 dias → elegível
printf 'x\n' > "$R3/thoughts/local/session-ledger/reported-20260701-120000/20260701-110000-gate-qa.md"
mkdir -p "$R3/thoughts/local/session-ledger/reported-20260829-120000"                 # 1 dia → fora

# report-only: lista elegíveis e mantidas, remove nada, ativa invisível
total=$((total + 1))
got="$(sd "sessao-gc-atual" "$R3" gc --ts "$HOJE" 2>/dev/null)"
echo "$got" | grep -q "elegivel: $S3/20260801-090000-gvelha11 · reportada há 29 dia(s)" \
  && echo "$got" | grep -q "elegivel: $S3/20260710-090000-gsemrep1 · criada (sem reportada_em) há 51 dia(s)" \
  && echo "$got" | grep -q "elegivel: $R3/thoughts/local/session-ledger/reported-20260701-120000 · arquivado há 60 dia(s)" \
  && ok gc-report-elegiveis || falha "gc-report-elegiveis: [$got]"
total=$((total + 1))
echo "$got" | grep -q "mantida: $S3/20260825-090000-grecent1 · reportada há 5 dia(s) (limiar 14)" \
  && echo "$got" | grep -q "mantida: $S3/20260801-090000-gledger1 · ledger com evento ativo" \
  && echo "$got" | grep -q "mantida: $S3/20260801-090000-grunst11 · run-state em_andamento" \
  && ok gc-report-mantidas || falha "gc-report-mantidas: [$got]"
total=$((total + 1))
! echo "$got" | grep -q "gativa11" && [ -d "$S3/20260801-090000-gvelha11" ] && ok gc-report-only-nao-remove || falha gc-report-only-nao-remove

# --days sobe o limiar
total=$((total + 1))
got="$(sd "sessao-gc-atual" "$R3" gc --days 40 --ts "$HOJE" 2>/dev/null)"
echo "$got" | grep -q "mantida: $S3/20260801-090000-gvelha11 · reportada há 29 dia(s) (limiar 40)" \
  && echo "$got" | grep -q "elegivel: $R3/thoughts/local/session-ledger/reported-20260701-120000" \
  && ok gc-days || falha "gc-days: [$got]"

# --apply remove só os elegíveis
total=$((total + 1))
got="$(sd "sessao-gc-atual" "$R3" gc --apply --ts "$HOJE" 2>/dev/null)"
[ ! -d "$S3/20260801-090000-gvelha11" ] && [ ! -d "$S3/20260710-090000-gsemrep1" ] \
  && [ ! -d "$R3/thoughts/local/session-ledger/reported-20260701-120000" ] \
  && [ -d "$S3/20260825-090000-grecent1" ] && [ -d "$S3/20260701-090000-gativa11" ] \
  && [ -d "$S3/20260801-090000-gledger1" ] && [ -d "$S3/20260801-090000-grunst11" ] \
  && [ -d "$R3/thoughts/local/session-ledger/reported-20260829-120000" ] \
  && echo "$got" | grep -q "removida: $S3/20260801-090000-gvelha11" && ok gc-apply || falha "gc-apply: [$got]"

# nova passada: nada elegível → "nada a limpar" (mantidas continuam listadas)
total=$((total + 1))
got="$(sd "sessao-gc-atual" "$R3" gc --ts "$HOJE" 2>/dev/null)"
! echo "$got" | grep -q "^elegivel:" && echo "$got" | grep -q "gc: nada a limpar." && ok gc-nada || falha "gc-nada: [$got]"

# repo vazio → nada a limpar, exit 0
total=$((total + 1))
R4="$TMP/repo-gc-vazio"; mkdir -p "$R4"
got="$(sd "" "$R4" gc --ts "$HOJE" 2>/dev/null)"; st=$?
[ "$got" = "gc: nada a limpar." ] && [ "$st" -eq 0 ] && ok gc-vazio || falha "gc-vazio: [$got]"

# --days não-numérico → exit 2
total=$((total + 1))
sd "" "$R3" gc --days abc >/dev/null 2>&1
[ $? -eq 2 ] && ok gc-days-invalido-exit-2 || falha gc-days-invalido-exit-2

# ---------- session-key (4.330) ----------
total=$((total + 1))
R5="$TMP/repo-key"; mkdir -p "$R5"
got="$(sd "sessao-key-1122" "$R5" session-key --create --slug gama --ts "$TS1" 2>/dev/null)"
dir5="$(sd "sessao-key-1122" "$R5" dir 2>/dev/null)"
[ "$got" = "20260830-100000-sessaoke" ] && [ "$got" = "$(basename "$dir5")" ] \
  && ok session-key-ecoa-chave || falha "session-key-ecoa-chave: [$got] vs [$dir5]"
total=$((total + 1))
got="$(sd "" "$R5" session-key 2>/dev/null)"; st=$?
[ -z "$got" ] && [ "$st" -eq 0 ] && ok session-key-sem-id-vazio || falha "session-key-sem-id-vazio: [$got]"
total=$((total + 1))
got="$(sd "sessao-nova-3344" "$R5" session-key 2>/dev/null)"; st=$?
[ -z "$got" ] && [ "$st" -eq 0 ] && ok session-key-sem-casa-vazio || falha "session-key-sem-casa-vazio: [$got]"

# ---------- gc espelho do screen-verify (4.330) ----------
R6="$TMP/repo-gc-espelho"; S6="$R6/thoughts/local/sessions"; A6="$R6/thoughts/screen-verify"
mkdir -p "$S6" "$R6/docs/demandas/gama/handoffs"
printf '{"docsRoot":"docs/demandas","gates":{"screenVerify":{"enabled":true,"method":"skill:screen-verify"}}}\n' > "$R6/keelson.config.json"
casa_esp() { # nome sessao estado [reportada_em] — casa em S6
  mkdir -p "$S6/$1"
  printf 'sessao: %s\niniciada: 2026-07-01T09:00:00-0300\nestado: %s\nslugs: gama\n' "$2" "$3" > "$S6/$1/session.meta"
  [ -n "${4:-}" ] && printf 'reportada_em: %s\n' "$4" >> "$S6/$1/session.meta"
}
casa_esp 20260801-090000-evelha11 sessao-ev-1 reportada "2026-08-01T10:00:00-0300"  # elegível + espelho
mkdir -p "$A6/gama/20260801-090000-evelha11"; printf 'png\n' > "$A6/gama/20260801-090000-evelha11/V1.png"
casa_esp 20260801-090000-ehand111 sessao-eh-1 reportada "2026-08-01T10:00:00-0300"  # elegível; espelho seguro por HANDOFF
mkdir -p "$A6/gama/20260801-090000-ehand111"; printf 'png\n' > "$A6/gama/20260801-090000-ehand111/V1.png"
printf -- '---\nid: HANDOFF-01\nstatus: Pendente\n---\nEvidência: thoughts/screen-verify/gama/20260801-090000-ehand111/V1.png\n' \
  > "$R6/docs/demandas/gama/handoffs/HANDOFF-01.md"
casa_esp 20260701-090000-eativa11 sessao-ea-1 ativa                                  # ativa → invisível, espelho intocado
mkdir -p "$A6/gama/20260701-090000-eativa11"
mkdir -p "$A6/gama/20260701-090000-orfao111"                                         # órfão (sem casa, 60d) → elegível
mkdir -p "$A6/gama/PLAN-003"; printf 'png\n' > "$A6/gama/PLAN-003/antigo.png"        # acervo sem chave → invisível

# report-only: casa e espelho elegíveis; handoff segura; ativa e acervo invisíveis; órfão entra
total=$((total + 1))
got="$(sd "sessao-gc-esp" "$R6" gc --ts "$HOJE" 2>/dev/null)"
echo "$got" | grep -q "elegivel: $S6/20260801-090000-evelha11 · reportada há 29 dia(s)" \
  && echo "$got" | grep -q "elegivel: $A6/gama/20260801-090000-evelha11 · espelho da casa 20260801-090000-evelha11" \
  && ok gc-espelho-elegivel || falha "gc-espelho-elegivel: [$got]"
total=$((total + 1))
echo "$got" | grep -q "mantida: $A6/gama/20260801-090000-ehand111 · citado em HANDOFF pendente ($R6/docs/demandas/gama/handoffs/HANDOFF-01.md)" \
  && ok gc-espelho-handoff-segura || falha "gc-espelho-handoff-segura: [$got]"
total=$((total + 1))
echo "$got" | grep -q "elegivel: $A6/gama/20260701-090000-orfao111 · espelho órfão (sem casa) há 60 dia(s)" \
  && ok gc-espelho-orfao || falha "gc-espelho-orfao: [$got]"
total=$((total + 1))
! echo "$got" | grep -q "eativa11" && ! echo "$got" | grep -q "PLAN-003" \
  && ok gc-espelho-ativa-e-acervo-invisiveis || falha "gc-espelho-ativa-e-acervo-invisiveis: [$got]"

# --apply: remove casa+espelho+órfão; preserva espelho com handoff, ativa e acervo
total=$((total + 1))
got="$(sd "sessao-gc-esp" "$R6" gc --apply --ts "$HOJE" 2>/dev/null)"
[ ! -d "$S6/20260801-090000-evelha11" ] && [ ! -d "$A6/gama/20260801-090000-evelha11" ] \
  && [ ! -d "$A6/gama/20260701-090000-orfao111" ] \
  && [ -d "$A6/gama/20260801-090000-ehand111" ] && [ -d "$A6/gama/20260701-090000-eativa11" ] \
  && [ -d "$A6/gama/PLAN-003" ] \
  && echo "$got" | grep -q "removida: $A6/gama/20260801-090000-evelha11" \
  && ok gc-espelho-apply || falha "gc-espelho-apply: [$got]"

# docsRoot ilegível → espelho mantido, declarado (casa segue a régua própria)
total=$((total + 1))
R7="$TMP/repo-gc-semdocs"; S7="$R7/thoughts/local/sessions"; A7="$R7/thoughts/screen-verify"
mkdir -p "$S7" "$A7/gama/20260801-090000-svelha11"
printf '{"gates":{"screenVerify":{"enabled":true}}}\n' > "$R7/keelson.config.json"
mkdir -p "$S7/20260801-090000-svelha11"
printf 'sessao: sessao-sv-1\niniciada: 2026-07-01T09:00:00-0300\nestado: reportada\nslugs: gama\nreportada_em: 2026-08-01T10:00:00-0300\n' \
  > "$S7/20260801-090000-svelha11/session.meta"
got="$(sd "sessao-gc-sd" "$R7" gc --ts "$HOJE" 2>/dev/null)"
echo "$got" | grep -q "elegivel: $S7/20260801-090000-svelha11" \
  && echo "$got" | grep -q "mantida: $A7/gama/20260801-090000-svelha11 · HANDOFF não checável (docsRoot ilegível)" \
  && ok gc-espelho-docsroot-ilegivel || falha "gc-espelho-docsroot-ilegivel: [$got]"

# ficha presente mas ilegível → aviso declarado, espelho não varrido (casa segue a régua)
total=$((total + 1))
R8="$TMP/repo-gc-ficha-quebrada"; mkdir -p "$R8/thoughts/local/sessions"
printf '{quebrada\n' > "$R8/keelson.config.json"
got="$(sd "" "$R8" gc --ts "$HOJE" 2>/dev/null)"
echo "$got" | grep -q "aviso: ficha ilegível — espelho do screen-verify não varrido" \
  && ok gc-espelho-ficha-quebrada-avisa || falha "gc-espelho-ficha-quebrada-avisa: [$got]"

# ---------- gc × telemetria pendente (4.520) ----------
LGS="$HERE/../../ledger.sh"
lgx() { env -u CLAUDE_CODE_SESSION_ID KEELSON_SESSAO="" bash "$LGS" "$@"; }
R9="$TMP/repo-gc-tel"; S9="$R9/thoughts/local/sessions"; mkdir -p "$S9"
# a guarda de telemetria vale em projeto com git: é a referência que recebe o export (4.526)
G9() { env -u GIT_DIR -u GIT_INDEX_FILE -u GIT_WORK_TREE -u GIT_PREFIX git -C "$R9" -c user.name=t -c user.email=t@t.invalid -c commit.gpgsign=false "$@"; }
( cd "$R9" && { G9 init -q -b main 2>/dev/null || { G9 init -q; G9 checkout -qb main; }; } )
printf 'thoughts/\n' > "$R9/.gitignore"; G9 add .gitignore; G9 commit -q -m base
casa_tel() { # raiz-das-casas nome sessao — casa reportada há 29 dias, com um reported-*/ vazio
  mkdir -p "$1/$2/ledger/reported-20260801-100000"
  printf 'sessao: %s\niniciada: 2026-07-01T09:00:00-0300\nestado: reportada\nslugs: gama\nreportada_em: 2026-08-01T10:00:00-0300\n' "$3" > "$1/$2/session.meta"
}
ev_tel() { printf 'ts: 2026-08-01T09:30:00-0300 · tipo: gate · origem: qa · slug: gama\ngate 9 ok\n' > "$1/ledger/reported-20260801-100000/20260801-093000-gate-qa.md"; }
wl_tel() { printf '2026-08-01T09:40:00-0300 agente=keelson:qa tokens=7000 dur=30s tools=2\n' > "$1/ledger/reported-20260801-100000/window.log"; }
casa_tel "$S9" 20260801-090000-tlote111 sessao-tl-1; ev_tel "$S9/20260801-090000-tlote111"      # lote de eventos não exportado
casa_tel "$S9" 20260801-090000-tcusto11 sessao-tc-1; wl_tel "$S9/20260801-090000-tcusto11"      # só log de janela arquivado
casa_tel "$S9" 20260801-090000-tambos11 sessao-ta-1                                              # lote + custo
ev_tel "$S9/20260801-090000-tambos11"; wl_tel "$S9/20260801-090000-tambos11"
casa_tel "$S9" 20260801-090000-tlimpa11 sessao-tp-1                                              # reported-*/ vazio → nada a exportar

# pendência de exportação segura a casa (lote, custo, ou os dois); casa sem pendência segue elegível
total=$((total + 1))
got="$(sd "sessao-gc-tel" "$R9" gc --ts "$HOJE" 2>/dev/null)"
echo "$got" | grep -qF "mantida: $S9/20260801-090000-tlote111 · telemetria não exportada (1 pendente(s) — ledger.sh <raiz> export --all)" \
  && echo "$got" | grep -qF "mantida: $S9/20260801-090000-tcusto11 · telemetria não exportada (1 pendente(s) — ledger.sh <raiz> export --all)" \
  && echo "$got" | grep -qF "mantida: $S9/20260801-090000-tambos11 · telemetria não exportada (2 pendente(s) — ledger.sh <raiz> export --all)" \
  && echo "$got" | grep -q "elegivel: $S9/20260801-090000-tlimpa11 · reportada há 29 dia(s)" \
  && [ "$(echo "$got" | grep -c '^elegivel:')" = "1" ] \
  && ok gc-telemetria-pendente-mantem || falha "gc-telemetria-pendente-mantem: [$got]"
# casa jovem com lote pendente: o motivo continua sendo a idade (a guarda só entra em quem seria elegível)
total=$((total + 1))
got="$(sd "sessao-gc-tel" "$R9" gc --days 40 --ts "$HOJE" 2>/dev/null)"
echo "$got" | grep -q "mantida: $S9/20260801-090000-tlote111 · reportada há 29 dia(s) (limiar 40)" \
  && ok gc-telemetria-idade-antes || falha "gc-telemetria-idade-antes: [$got]"
# --apply não remove casa com pendência de exportação
total=$((total + 1))
sd "sessao-gc-tel" "$R9" gc --apply --ts "$HOJE" >/dev/null 2>&1
[ -d "$S9/20260801-090000-tlote111" ] && [ -d "$S9/20260801-090000-tcusto11" ] && [ -d "$S9/20260801-090000-tambos11" ] \
  && [ ! -d "$S9/20260801-090000-tlimpa11" ] && ok gc-telemetria-apply-preserva || falha gc-telemetria-apply-preserva
# custo já exportado, lote de eventos ainda não: continua mantida (cada pendência conta sozinha)
total=$((total + 1))
printf '# keelson-telemetry-custo\t1\nfato\tpapel\ttokens\tspawns\tsegundos\tchamadas\n' > "$TMP/custo-plantado.tsv"
blob9="$(G9 hash-object -w "$TMP/custo-plantado.tsv")"
tree9="$(printf '100644 blob %s\t%s\n' "$blob9" "20260801-090000-tambos11--reported-20260801-100000.custo.tsv" | G9 mktree)"
G9 update-ref refs/keelson/telemetry "$(G9 commit-tree "$tree9" -m telemetry)"
got="$(sd "sessao-gc-tel" "$R9" gc --ts "$HOJE" 2>/dev/null)"
echo "$got" | grep -qF "mantida: $S9/20260801-090000-tambos11 · telemetria não exportada (1 pendente(s)" \
  && ok gc-telemetria-parcial-mantem || falha "gc-telemetria-parcial-mantem: [$got]"
G9 update-ref -d refs/keelson/telemetry
# exportou (destino default, sem ficha) → as casas voltam a ser elegíveis e o --apply as remove
total=$((total + 1))
lgx "$R9" export --all >/dev/null 2>&1
got="$(sd "sessao-gc-tel" "$R9" gc --ts "$HOJE" 2>/dev/null)"
G9 ls-tree --name-only refs/keelson/telemetry | grep -qx "20260801-090000-tcusto11--reported-20260801-100000.custo.tsv" \
  && [ ! -d "$R9/docs" ] \
  && echo "$got" | grep -q "elegivel: $S9/20260801-090000-tlote111 · reportada há 29 dia(s)" \
  && echo "$got" | grep -q "elegivel: $S9/20260801-090000-tcusto11 · reportada há 29 dia(s)" \
  && echo "$got" | grep -q "elegivel: $S9/20260801-090000-tambos11 · reportada há 29 dia(s)" \
  && ! echo "$got" | grep -q "telemetria" \
  && ok gc-telemetria-exportada-libera || falha "gc-telemetria-exportada-libera: [$got]"
total=$((total + 1))
sd "sessao-gc-tel" "$R9" gc --apply --ts "$HOJE" >/dev/null 2>&1
[ ! -d "$S9/20260801-090000-tlote111" ] && [ ! -d "$S9/20260801-090000-tcusto11" ] && [ ! -d "$S9/20260801-090000-tambos11" ] \
  && G9 ls-tree --name-only refs/keelson/telemetry | grep -qx "20260801-090000-tlote111--reported-20260801-100000.tsv" \
  && ok gc-telemetria-apply-apos-export || falha gc-telemetria-apply-apos-export

# exportação desligada na ficha → régua antiga: casa com lote e custo não exportados é elegível
if command -v python3 >/dev/null 2>&1 || command -v jq >/dev/null 2>&1; then
  total=$((total + 1))
  R10="$TMP/repo-gc-tel-off"; S10="$R10/thoughts/local/sessions"
  casa_tel "$S10" 20260801-090000-toff1111 sessao-to-1
  ev_tel "$S10/20260801-090000-toff1111"; wl_tel "$S10/20260801-090000-toff1111"
  printf '{"telemetry": {"export": false}}\n' > "$R10/keelson.config.json"
  got="$(sd "sessao-gc-tel" "$R10" gc --ts "$HOJE" 2>/dev/null)"
  echo "$got" | grep -q "elegivel: $S10/20260801-090000-toff1111 · reportada há 29 dia(s)" && ! echo "$got" | grep -q "telemetria" \
    && ok gc-telemetria-desligada-na-ficha || falha "gc-telemetria-desligada-na-ficha: [$got]"
else
  echo "skip gc-telemetria-desligada-na-ficha (sem python3 nem jq)"
fi

# consulta falha (ledger.sh indisponível) → conservador: casa com lote arquivado é mantida; sem lote segue a régua
total=$((total + 1))
SOLO="$TMP/solo"; mkdir -p "$SOLO"; cp "$SD" "$SOLO/session-dir.sh"
R11="$TMP/repo-gc-tel-falha"; S11="$R11/thoughts/local/sessions"
casa_tel "$S11" 20260801-090000-tfalha11 sessao-tf-1; wl_tel "$S11/20260801-090000-tfalha11"
casa_tel "$S11" 20260801-090000-tfalha22 sessao-tf-2; rm -rf "$S11/20260801-090000-tfalha22/ledger"
got="$(env -u CLAUDE_CODE_SESSION_ID KEELSON_SESSAO="sessao-gc-tel" bash "$SOLO/session-dir.sh" "$R11" gc --apply --ts "$HOJE" 2>/dev/null)"
echo "$got" | grep -qF "mantida: $S11/20260801-090000-tfalha11 · telemetria não checável (ledger.sh export --pendentes falhou)" \
  && [ -d "$S11/20260801-090000-tfalha11" ] && [ ! -d "$S11/20260801-090000-tfalha22" ] \
  && ok gc-telemetria-consulta-falha-mantem || falha "gc-telemetria-consulta-falha-mantem: [$got]"

# erros de uso
total=$((total + 1))
sd "x" "$R" latest-for >/dev/null 2>&1
[ $? -eq 2 ] && ok latest-for-sem-slug-exit-2 || falha latest-for-sem-slug-exit-2
total=$((total + 1))
sd "x" "$TMP/nao-existe" dir >/dev/null 2>&1
[ $? -eq 2 ] && ok raiz-inexistente-exit-2 || falha raiz-inexistente-exit-2
total=$((total + 1))
sd "x" "$R" acao-invalida >/dev/null 2>&1
[ $? -eq 2 ] && ok acao-invalida-exit-2 || falha acao-invalida-exit-2
total=$((total + 1))
sd "x" "$R" dir --ts "nao-e-iso" --create >/dev/null 2>&1
[ $? -eq 2 ] && ok ts-ilegivel-exit-2 || falha ts-ilegivel-exit-2

# ---------- gc × telemetria gravada e ainda não enviada ao remoto (4.526) ----------
RA="$TMP/repo-gc-untr"; SA="$RA/thoughts/local/sessions"; mkdir -p "$SA"
GA() { env -u GIT_DIR -u GIT_INDEX_FILE -u GIT_WORK_TREE -u GIT_PREFIX git -C "$RA" -c user.name=t -c user.email=t@t.invalid -c commit.gpgsign=false "$@"; }
( cd "$RA" && { GA init -q -b main 2>/dev/null || { GA init -q; GA checkout -qb main; }; } )
printf 'thoughts/\n' > "$RA/.gitignore"; GA add .gitignore; GA commit -q -m base
git init -q --bare "$TMP/remoto-gc.git" 2>/dev/null; GA remote add origin "$TMP/remoto-gc.git"
casa_tel "$SA" 20260801-090000-tuntr111 sessao-tu-1; ev_tel "$SA/20260801-090000-tuntr111"
TRS="$HERE/../../telemetry-ref.sh"
env -u GIT_DIR -u GIT_INDEX_FILE -u GIT_WORK_TREE -u GIT_PREFIX env -u CLAUDE_CODE_SESSION_ID KEELSON_SESSAO="" bash "$TRS" "$RA" sync --sem-rede >/dev/null 2>&1
total=$((total + 1))
got="$(env -u GIT_DIR -u GIT_INDEX_FILE -u GIT_WORK_TREE -u GIT_PREFIX env -u CLAUDE_CODE_SESSION_ID KEELSON_SESSAO="sessao-gc-untr" bash "$SD" "$RA" gc --apply --ts "$HOJE" 2>/dev/null)"
echo "$got" | grep -qF "mantida: $SA/20260801-090000-tuntr111 · telemetria gravada e ainda não enviada ao remoto" \
  && [ -d "$SA/20260801-090000-tuntr111" ] && ok gc-telemetria-nao-enviada-mantem || falha "gc-telemetria-nao-enviada-mantem: [$got]"
total=$((total + 1))
env -u GIT_DIR -u GIT_INDEX_FILE -u GIT_WORK_TREE -u GIT_PREFIX env -u CLAUDE_CODE_SESSION_ID KEELSON_SESSAO="" bash "$LGS" "$RA" export --all >/dev/null 2>&1
got="$(env -u GIT_DIR -u GIT_INDEX_FILE -u GIT_WORK_TREE -u GIT_PREFIX env -u CLAUDE_CODE_SESSION_ID KEELSON_SESSAO="sessao-gc-untr" bash "$SD" "$RA" gc --ts "$HOJE" 2>/dev/null)"
echo "$got" | grep -q "elegivel: $SA/20260801-090000-tuntr111 · reportada há 29 dia(s)" \
  && ok gc-telemetria-enviada-libera || falha "gc-telemetria-enviada-libera: [$got]"
# projeto sem git: não há referência para onde exportar — a guarda não se aplica
total=$((total + 1))
RB="$TMP/repo-gc-semgit"; SB="$RB/thoughts/local/sessions"; mkdir -p "$SB"
casa_tel "$SB" 20260801-090000-tsemgit1 sessao-ts-1; ev_tel "$SB/20260801-090000-tsemgit1"
got="$(env -u GIT_DIR -u GIT_INDEX_FILE -u GIT_WORK_TREE -u GIT_PREFIX env -u CLAUDE_CODE_SESSION_ID KEELSON_SESSAO="sessao-gc-untr" GIT_CEILING_DIRECTORIES="$TMP" bash "$SD" "$RB" gc --ts "$HOJE" 2>/dev/null)"
echo "$got" | grep -q "elegivel: $SB/20260801-090000-tsemgit1 · reportada há 29 dia(s)" \
  && ok gc-telemetria-sem-git-sem-guarda || falha "gc-telemetria-sem-git-sem-guarda: [$got]"

echo "---"
if [ "$fail" -gt 0 ]; then
  echo "session-dir: $fail de $total casos falharam"
  exit 1
fi
echo "session-dir: $total casos verdes"
exit 0
