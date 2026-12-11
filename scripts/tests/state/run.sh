#!/usr/bin/env bash
# run.sh — suíte de regressão do state.sh (decisão 4.517) e do `run-state.sh list`.
#
# Projeto sintético em diretório temporário, montado com as fixtures do grafo e com os
# ESCRITORES canônicos (pause.sh, run-state.sh, session-dir.sh) — o state.sh só compõe,
# então a suíte prova a composição: contagem por status com valor de atributo com espaço
# seguido de outra chave, waves concluídas, sabores de brief, pausa aberta, fila de épico,
# régua de dona nos runs, degradações declaradas, filtro por slug, JSON válido com
# caractere que exige escape, determinismo byte a byte, leitura sem escrita e o bloco
# `telemetria` lido dos lotes que o `ledger.sh export` escreve (4.518).
#
# Uso: scripts/tests/state/run.sh
# Exit: 0 tudo verde · 1 alguma divergência. Bash 3.2-compatível.

set -u
# git herdado de contexto de hook aponta para OUTRO repo — neutralizar (4.383)
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_PREFIX
LC_ALL=C
export LC_ALL

HERE="$(cd "$(dirname "$0")" && pwd)"
ST="$HERE/../../state.sh"
RS="$HERE/../../run-state.sh"
SD="$HERE/../../session-dir.sh"
PS="$HERE/../../pause.sh"
FIX="$HERE/../graph/fixtures/valido"

for f in "$ST" "$RS" "$SD" "$PS"; do [ -f "$f" ] || { echo "ERRO: não encontrado: $f" >&2; exit 1; }; done
[ -d "$FIX" ] || { echo "ERRO: fixture do grafo ausente: $FIX" >&2; exit 1; }

TMP="$(mktemp -d)" || { echo "ERRO: mktemp falhou" >&2; exit 1; }
trap 'rm -rf "$TMP"' EXIT
# dentro do pre-commit o git exporta o repositório do hook: sem isto, o `git worktree list`
# do `sessions` olharia o keelson, não a fixture
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_PREFIX
# a suíte nunca lê as sessões reais do Claude Code da máquina (4.542)
CLAUDE_CONFIG_DIR="$TMP/claude-home"; export CLAUDE_CONFIG_DIR

fail=0
total=0
ok()  { total=$((total + 1)); echo "ok   $1"; }
bad() { total=$((total + 1)); fail=$((fail + 1)); echo "FAIL $1"; [ -n "${2:-}" ] && printf '%s\n' "$2" | sed 's/^/  /'; }
tem() { # nome · texto · padrão fixo esperado
  if printf '%s\n' "$2" | grep -qF -- "$3"; then ok "$1"; else bad "$1" "esperava: $3
obtido:
$2"; fi
}
nao_tem() {
  if printf '%s\n' "$2" | grep -qF -- "$3"; then bad "$1" "não esperava: $3"; else ok "$1"; fi
}

# ambiente de sessão controlado: a suíte pode rodar dentro de uma sessão real
limpo() { env -u CLAUDE_CODE_SESSION_ID -u KEELSON_SESSAO -u RUN_STATE_SESSAO -u FORCE "$@"; }
st() { limpo bash "$ST" "$@"; }

bash -n "$ST" && ok "bash -n state.sh" || bad "bash -n state.sh"

# ---------- projeto sintético ----------
R="$TMP/proj"; D="$R/docs"
mkdir -p "$D/alfa/briefs" "$D/ancora/briefs" "$D/so-index" "$D/nao-e-slug"
cp -R "$FIX/specs" "$FIX/plans" "$FIX/tasks" "$D/alfa/"
printf '<!-- comentario -->\n\n# Slug S\303\263 \303\215ndice\n' > "$D/so-index/INDEX.md"
: > "$D/nao-e-slug/leia.txt"
# wave 1 = TASK-001-001 e TASK-001-004; wave 2 = as outras três
troca() { sed "s/^\*\*Status\*\*: Todo\$/**Status**: $2/" "$1" > "$1.tmp" && mv "$1.tmp" "$1"; }
troca "$D/alfa/tasks/TASK-001-001-setup-auth.md" "Done"
troca "$D/alfa/tasks/TASK-001-004-fix-sessao.md" "In Progress"
printf '# BRIEF-001: Demo\n\n**Slug**: alfa\n**Status**: Emitido\n**Data**: 2026-08-01\n**SPEC**: SPEC-001\n\n## Cronologia\n' > "$D/alfa/briefs/BRIEF-001.md"
printf '# BRIEF-002: Ajuste\n\n**Slug**: alfa\n**Tipo**: avulso\n**Status**: Aberto "com \\ aspas"\n**Data**: 2026-08-02\n' > "$D/alfa/briefs/BRIEF-002-ajuste-avulso.md"
limpo bash "$PS" "$R" mark-pause alfa --ponto "fim da wave 1" --brief "$D/alfa/briefs/BRIEF-001.md" --ts "2026-08-01T10:00:00-0300" --host maq >/dev/null 2>&1
{
  printf '# BRIEF épico: Plataforma\n\n**Slug**: ancora\n**Status**: em execução\n**Data**: 2026-08-06\n**Branch**: feat/ancora-plataforma\n**Estratégia**: unica\n\n## Fila\n\n'
  printf '| # | Fatia | Slug de destino | Estado |\n|---|---|---|---|\n| 1 | Autenticação | alfa | pendente |\n| 2 | Sessão | alfa | em ciclo (docs/alfa/briefs/BRIEF-001.md) |\n| 3 | Forja | beta | em ciclo (docs/beta/briefs/BRIEF-001.md) |\n'
} > "$D/ancora/briefs/BRIEF-2026-08-06-plataforma-epic.md"

mkdir -p "$D/beta/briefs"
printf '# BRIEF-001: Forja\n\n**Slug**: beta\n**Status**: aguardando-produto\n**Data**: 2026-08-07\n' > "$D/beta/briefs/BRIEF-001.md"
out="$(st "$R" --json --docs-root docs)"; rc=$?
[ "$rc" -eq 0 ] && ok "exit 0 com JSON" || bad "exit 0 com JSON" "rc=$rc"

# ---------- composição do slug ----------
tem "schema versionado"          "$out" '"schema":1,'
tem "ref é o working tree"       "$out" '"ref":"working-tree",'
tem "spec com status"            "$out" '"status":"Approved","estado":"pronto","arquivo":"specs/SPEC-001-demo-auth.md"}'
tem "plan: contagem por status (In Progress antes de tipo=)" "$out" '"tasks":{"total":5,"todo":3,"in_progress":1,"done":1,"blocked":0,"outro":0},"waves_total":2,"waves_concluidas":0,"waves":[{"wave":1,"tasks":{"total":2,"todo":0,"in_progress":1,"done":1,"blocked":0,"outro":0}},{"wave":2,"tasks":{"total":3,"todo":3,"in_progress":0,"done":0,"blocked":0,"outro":0}}]}'
tem "brief formal com pausa aberta" "$out" '{"id":"BRIEF-001","titulo":"Demo","arquivo":"briefs/BRIEF-001.md","sabor":"formal","status":"Emitido","estado":"em_andamento","pausas_abertas":1}'
tem "brief avulso com escape"    "$out" '"sabor":"avulso","status":"Aberto \"com \\ aspas\"","estado":"outro","pausas_abertas":0,"commit_pendente":false,"dias_sem_commit":null,"execucao":{"etapa_atual":"largada","em_execucao":false,"parado":true,"sem_sequencia":true,"etapas":[{"etapa":"largada","estado":"pendente","ts":null},'
tem "brief avulso com id e título" "$out" '{"id":"BRIEF-002","titulo":"Ajuste","arquivo":"briefs/BRIEF-002-ajuste-avulso.md"'
tem "épico com fila"             "$out" '"sabor":"epico","status":"em execução","estado":"em_andamento","pausas_abertas":0,"fila":[{"n":"1","slug":"alfa","declarado":"pendente"'
tem "fila: fatia não conferida sai divergente null (4.529)" "$out" '"declarado":"pendente","verificado":"-","divergente":null}'
tem "fila: em ciclo que bate com os artefatos sai false" "$out" '"n":"2","slug":"alfa","declarado":"em ciclo (docs/alfa/briefs/BRIEF-001.md)","verificado":"parcial","divergente":false}'
tem "fila: em ciclo que os artefatos desmentem sai true" "$out" '"n":"3","slug":"beta","declarado":"em ciclo (docs/beta/briefs/BRIEF-001.md)","verificado":"aguardando-produto","divergente":true}'
tem "slug só com INDEX entra, com o título do H1" "$out" '{"slug":"so-index","titulo":"Slug Só Índice",'
tem "slug sem INDEX: título nulo" "$out" '{"slug":"ancora","titulo":null,'
tem "título da SPEC vem do H1"   "$(printf '%s' "$out" | grep -c '{"id":"SPEC-001","titulo":"[^"]')" '1'
tem "título do PLAN vem do H1"   "$(printf '%s' "$out" | grep -c '{"id":"PLAN-001","titulo":"[^"]')" '1'

# estado normalizado (4.521): todo valor que o lint aceita tem estado; o resto é "outro"
RV="$TMP/proj-voc"; V="$RV/docs/voc"; mkdir -p "$V/briefs" "$V/specs"
i=0
for par in "rascunho:preparando" "aguardando-produto:aguardando" "pronto:pronto" "Emitido:em_andamento" "Aceito:concluido" "Vetado:cancelado" "decomposto docs/x/briefs/BRIEF-epic.md:substituido"; do
  i=$((i + 1)); printf '# BRIEF-00%s: x\n\n**Status**: %s\n' "$i" "${par%%:*}" > "$V/briefs/BRIEF-00$i-x.md"
done
printf '# BRIEF-020: x\n\n**Status**: Aberto\n' > "$V/briefs/BRIEF-020-a-avulso.md"
printf '# BRIEF-021: x\n\n**Status**: Conclu\303\255do\n' > "$V/briefs/BRIEF-021-b-avulso.md"
printf '# BRIEF \303\251pico: x\n\n**Status**: Emitido\n' > "$V/briefs/BRIEF-2026-01-01-a-epic.md"
printf '# BRIEF \303\251pico: x\n\n**Status**: conclu\303\255do\n' > "$V/briefs/BRIEF-2026-01-02-b-epic.md"
outv="$(st "$RV" --json --docs-root docs)"
nao_tem "estado: vocabulário do lint nunca cai em outro" "$outv" '"estado":"outro"'
for par in "rascunho:preparando" "aguardando-produto:aguardando" "pronto:pronto" "Emitido:em_andamento" "Aceito:concluido" "Vetado:cancelado" "decomposto docs/x/briefs/BRIEF-epic.md:substituido"; do
  tem "estado formal: ${par%%:*}" "$outv" "\"sabor\":\"formal\",\"status\":\"${par%%:*}\",\"estado\":\"${par#*:}\""
done
tem "título do épico sem o prefixo" "$outv" '"id":"BRIEF-2026-01-01-a-epic","titulo":"x"'
printf '# BRIEF-070: formal\n\n**Status**: Aceito\n' > "$V/briefs/BRIEF-070.md"
printf '# Plano anexo\n\ntexto\n' > "$V/briefs/BRIEF-070-plano-anexo.md"
outa="$(st "$RV" --json --docs-root docs)"
nao_tem "anexo do brief não vira brief" "$outa" 'BRIEF-070-plano-anexo.md'
tem "estado épico: Emitido é pronto" "$outv" '"sabor":"epico","status":"Emitido","estado":"pronto"'
tem "estado avulso: Aberto" "$outv" '"sabor":"avulso","status":"Aberto","estado":"em_andamento"'
printf '# BRIEF-030: x\n\n**Status**: Aceito (falta homologar)\n' > "$V/briefs/BRIEF-030-x.md"
printf '# BRIEF-031: x\n\n**Status**: Emitido\n' > "$V/briefs/BRIEF-031-c-avulso.md"
outv="$(st "$RV" --json --docs-root docs)"
tem "estado: qualificador em prosa é outro" "$outv" '"status":"Aceito (falta homologar)","estado":"outro"'
tem "estado: valor de outro sabor é outro" "$outv" '"sabor":"avulso","status":"Emitido","estado":"outro"'

nao_tem "diretório sem casa SDD não é slug" "$out" '"nao-e-slug"'
tem "avisos do grafo contados"   "$out" '"avisos":{"grafo":{"error":'
printf '%s' "$out" | grep -qE '"grafo":\{"error":[0-9]+,"warning":[0-9]+,"info":[0-9]+,"error_concluida":[0-9]+,"warning_legado":[0-9]+\}' && ok "avisos.grafo separa erro de demanda concluída e aviso legado" || bad "avisos.grafo separa erro de demanda concluída e aviso legado"
tem "slug sem fonte de grafo: avisos.grafo null" "$out" '"avisos":{"grafo":null,"index":{'
outnf="$(st "$R" --json)"
tem "sem ficha: degradação declarada e docsRoot assumido" "$outnf" '{"fonte":"ficha"'
tem "sem ficha: slugs lidos de docs" "$outnf" '{"slug":"alfa",'

# wave 1 inteira Done → 1 wave concluída
sed 's/^\*\*Status\*\*: In Progress$/**Status**: Done/' "$D/alfa/tasks/TASK-001-004-fix-sessao.md" > "$TMP/t" && mv "$TMP/t" "$D/alfa/tasks/TASK-001-004-fix-sessao.md"
out2="$(st "$R" --json --docs-root docs)"
tem "wave concluída quando todas as TASKs dela estão Done" "$out2" '"done":2,"blocked":0,"outro":0},"waves_total":2,"waves_concluidas":1,"waves":[{"wave":1,"tasks":{"total":2,"todo":0,"in_progress":0,"done":2,'

# ---------- filtro, JSON, determinismo, read-only ----------
outs="$(st "$R" --json --docs-root docs --slug alfa)"
tem "--slug mantém o pedido" "$outs" '{"slug":"alfa",'
nao_tem "--slug tira os outros" "$outs" '{"slug":"ancora",'

if command -v python3 >/dev/null 2>&1; then
  v="$(printf '%s' "$out" | python3 -c 'import json,sys
d=json.load(sys.stdin)
b=[x for s in d["slugs"] if s["slug"]=="alfa" for x in s["briefs"] if x["sabor"]=="avulso"][0]
print(b["status"])' 2>&1)"
  [ "$v" = 'Aberto "com \ aspas"' ] && ok "JSON válido e escape reversível" || bad "JSON válido e escape reversível" "$v"
else
  echo "skip JSON válido (python3 ausente)"
fi

a="$(st "$R" --json --docs-root docs | cksum)"; b="$(st "$R" --json --docs-root docs | cksum)"
[ "$a" = "$b" ] && ok "determinístico byte a byte" || bad "determinístico byte a byte"

antes="$(cd "$R" && find . -type f -exec cksum {} + | sort)"
st "$R" --json --docs-root docs >/dev/null
depois="$(cd "$R" && find . -type f -exec cksum {} + | sort)"
[ "$antes" = "$depois" ] && ok "read-only: nenhum arquivo criado ou alterado" || bad "read-only" "$(diff <(echo "$antes") <(echo "$depois"))"

# ---------- runs: régua de dona ----------
CASA="$(env -u CLAUDE_CODE_SESSION_ID KEELSON_SESSAO=zz-dona-state-fixture bash "$SD" "$R" dir --create --ts "2026-08-30T09:00:00-0300" 2>/dev/null)"
limpo env RUN_STATE_SESSAO=zz-dona-state-fixture bash "$RS" "$R" init alfa PLAN-001 2 "wave 1" >/dev/null 2>&1
find "$CASA" -type f -exec touch -t 202608300900 {} +
base="$(date -r "$CASA/run-state-alfa.md" +%s)"
agora=$((base + 600))

outr="$(st "$R" --json --docs-root docs --now "$agora")"
tem "run ativo → dona viva, inatividade medida" "$outr" '"slug":"alfa","plan":"PLAN-001","waves_concluidas":0,"waves_total":2,"sessao":"zz-dona-state-fixture"'
tem "run ativo: evidência ativa 10 min" "$outr" '"dona":"viva","evidencia":"ativa","inatividade_min":10,"processos_medidos":true,"janela_desde":null,"eventos_total":0,"eventos":[],"passagens_medidas":false,"em_voo":[],"ritmo":{"implementadas":[],"fechadas":[]}}'
outr="$(st "$R" --json --docs-root docs --now "$agora" --stale-min 5)"
tem "acima do limiar → dona morta" "$outr" '"dona":"morta","evidencia":"inativa","inatividade_min":10,"processos_medidos":true,"janela_desde":null,"eventos_total":0,"eventos":[],"passagens_medidas":false,"em_voo":[],"ritmo":{"implementadas":[],"fechadas":[]}}'
outr="$(st "$R" --json --docs-root docs --now "$agora" --stale-min 5 --sem-processos)"
tem "sem visão de processos: inativa não prova morte" "$outr" '"dona":"incerta","evidencia":"inativa","inatividade_min":10,"processos_medidos":false,"janela_desde":null,"eventos_total":0,"eventos":[],"passagens_medidas":false,"em_voo":[],"ritmo":{"implementadas":[],"fechadas":[]}}'
outr="$(st "$R" --json --docs-root docs --now "$agora" --sem-processos)"
tem "sem visão de processos: ativa segue viva" "$outr" '"dona":"viva","evidencia":"ativa","inatividade_min":10,"processos_medidos":false,"janela_desde":null,"eventos_total":0,"eventos":[],"passagens_medidas":false,"em_voo":[],"ritmo":{"implementadas":[],"fechadas":[]}}'
outr="$(st "$R" --json --docs-root docs --now "$agora" --slug ancora)"
tem "--slug filtra runs" "$outr" '"runs":[],'

lst="$(limpo bash "$RS" "$R" list --now "$agora")"
esperado="$(printf 'run\talfa\tPLAN-001\t0\t2\tzz-dona-state-fixture\t%s\tativa\t10\tmedido' "${CASA#"$R"/}")"
[ "$lst" = "$esperado" ] && ok "run-state list: linha TSV canônica" || bad "run-state list: linha TSV canônica" "$lst"
antes="$(cat "$CASA/run-state-alfa.md")"
limpo env RUN_STATE_SESSAO=outra-sessao bash "$RS" "$R" list >/dev/null
[ "$(cat "$CASA/run-state-alfa.md")" = "$antes" ] && ok "run-state list não muda a posse" || bad "run-state list não muda a posse"

# ---------- sessões do Claude Code e a medida da casa em toda classe (4.542) ----------
tem "sem pasta de sessões: sessoes_claude null, sem degradação" "$outr" '"sessoes_claude":null,'
outr="$(st "$R" --json --docs-root docs --now "$agora")"
tem "run: última escrita e inatividade em segundos" "$outr" "\"casa\":\"${CASA#"$R"/}\",\"ultima_escrita\":$base,\"inatividade_seg\":600,\"pid\":null,\"entrypoint\":null,\"status\":null,\"arquivo_sessao\":null,\"transcript\":null,\"dona\":\"viva\""
mkdir -p "$CLAUDE_CONFIG_DIR/sessions" "$CLAUDE_CONFIG_DIR/projects/qualquer"
sleep 60 >/dev/null 2>&1 & PCC=$!
printf '{"pid":%s,"sessionId":"zz-dona-state-fixture","cwd":"%s","entrypoint":"cli","name":"titulo privado","updatedAt":77,"status":"idle"}' "$PCC" "$R" > "$CLAUDE_CONFIG_DIR/sessions/$PCC.json"
: > "$CLAUDE_CONFIG_DIR/projects/qualquer/zz-dona-state-fixture.jsonl"
outr="$(st "$R" --json --docs-root docs --now "$agora")"
tem "run: caminhos da sessão do Claude Code" "$outr" "\"inatividade_seg\":600,\"pid\":$PCC,\"entrypoint\":\"cli\",\"status\":\"idle\",\"arquivo_sessao\":\"$CLAUDE_CONFIG_DIR/sessions/$PCC.json\",\"transcript\":\"$CLAUDE_CONFIG_DIR/projects/qualquer/zz-dona-state-fixture.jsonl\",\"dona\":\"viva\",\"evidencia\":\"ativa\""
tem "sessoes_claude: sessão aberta no projeto" "$outr" "{\"sessao\":\"zz-dona-state-fixture\",\"pid\":$PCC,\"cwd\":\"$R\",\"entrypoint\":\"cli\",\"status\":\"idle\",\"updated_at\":77,\"arquivo_sessao\":\"$CLAUDE_CONFIG_DIR/sessions/$PCC.json\",\"transcript\":\"$CLAUDE_CONFIG_DIR/projects/qualquer/zz-dona-state-fixture.jsonl\"}"
nao_tem "sessoes_claude: nada além da lista de campos" "$outr" 'privado'
tem "sessoes_claude independe de --slug" "$(st "$R" --json --docs-root docs --now "$agora" --slug ancora)" '"sessao":"zz-dona-state-fixture","pid":'
if command -v python3 >/dev/null 2>&1; then
  printf '%s' "$outr" | python3 -I -c 'import json,sys; d=json.load(sys.stdin); assert len(d["sessoes_claude"])==1 and d["runs"][0]["inatividade_seg"]==600' 2>/dev/null && ok "sessões: JSON válido" || bad "sessões: JSON válido"
else echo "skip sessões: JSON válido (python3 ausente)"; fi
outr="$(st "$R" --json --docs-root docs --now "$agora" --sem-processos)"
tem "sem visão de processos: sessoes_claude null" "$outr" '"sessoes_claude":null,'
tem "sem visão de processos: casa medida, sessão não" "$outr" "\"ultima_escrita\":$base,\"inatividade_seg\":600,\"pid\":null,\"entrypoint\":null,\"status\":null,\"arquivo_sessao\":null,\"transcript\":null,\"dona\":\"viva\""
kill "$PCC" 2>/dev/null; wait "$PCC" 2>/dev/null
outr="$(st "$R" --json --docs-root docs --now "$agora")"
tem "processo morto: sessão sai da lista, que segue medida" "$outr" '"sessoes_claude":[],'

env -u CLAUDE_CODE_SESSION_ID KEELSON_SESSAO=zz-dona-state-fixture bash "$SD" "$R" mark-reported --dir "$CASA" >/dev/null 2>&1
outr="$(st "$R" --json --docs-root docs --now "$agora")"
tem "casa reportada → morta, sem inatividade" "$outr" '"dona":"morta","evidencia":"reportada","inatividade_min":null,"processos_medidos":true,"janela_desde":null,"eventos_total":0,"eventos":[],"passagens_medidas":false,"em_voo":[],"ritmo":{"implementadas":[],"fechadas":[]}}'
tem "casa reportada: a medida em segundos vem mesmo assim" "$outr" '"inatividade_seg":'

limpo env RUN_STATE_SESSAO=zz-dona-state-fixture FORCE=1 bash "$RS" "$R" close alfa "fim" >/dev/null 2>&1
outr="$(st "$R" --json --docs-root docs --now "$agora")"
tem "run encerrado sai da lista" "$outr" '"runs":[],'

# ---------- degradação e uso ----------
outd="$(st "$R" --json --docs-root nao-existe)"; rc=$?
[ "$rc" -eq 0 ] && ok "docs-root inexistente: exit 0" || bad "docs-root inexistente: exit 0" "rc=$rc"
tem "docs-root inexistente: degradação declarada" "$outd" '{"fonte":"docs-root"'
tem "docs-root inexistente: slugs vazio" "$outd" '"slugs":[],'

if command -v python3 >/dev/null 2>&1 || command -v jq >/dev/null 2>&1; then
  R2="$TMP/proj2"; mkdir -p "$R2/documentos/beta/specs"
  printf '{"docsRoot": "documentos"}\n' > "$R2/keelson.config.json"
  outf="$(st "$R2" --json)"
  tem "docsRoot vem da ficha" "$outf" '"docs_root":"documentos",'
  tem "ficha lida: sem degradação global" "$outf" '"degradacoes":[]'
  tem "slug da ficha listado" "$outf" '{"slug":"beta",'
else
  echo "skip ficha (sem python3 nem jq)"
fi

# ---------- telemetria (4.518): lotes exportados pelo ledger.sh export ----------
LG="$HERE/../../ledger.sh"
R3="$TMP/proj3"; mkdir -p "$R3/docs/alfa/specs"
tem "sem pasta de telemetria: bloco vazio" "$(st "$R3" --json --docs-root docs)" '"telemetria":{"dir":"docs/_meta/telemetry","formato":1,"exportacao":"ligada","textos":"ligados","pendente":{"lotes":0,"eventos_em_lotes":0,"sessoes_abertas":0,"eventos_abertos":0,"custos":0},"lotes":[],"custos":[],"ref":"refs/keelson/telemetry","enviado":"sem-git","legado":0,"contatos":[],"chave":[],"passagens":[]},'
lg3() { limpo bash "$LG" "$R3" "$@" >/dev/null 2>&1; }
# textos sob chave (4.539): campo próprio; `exportacao` só diz `desligada` no legado
if command -v python3 >/dev/null 2>&1 || command -v jq >/dev/null 2>&1; then
  printf '{"docsRoot": "docs", "telemetry": {"exportTexts": false}}\n' > "$R3/keelson.config.json"
  tem "telemetria: textos desligados, exportação ligada" "$(st "$R3" --json)" '"exportacao":"ligada","textos":"desligados"'
  printf '{"docsRoot": "docs", "telemetry": {"export": false}}\n' > "$R3/keelson.config.json"
  tem "telemetria: export false legado desliga os dois" "$(st "$R3" --json)" '"exportacao":"desligada","textos":"desligados"'
  rm -f "$R3/keelson.config.json"
fi
printf 'gate 9 ok\n'   | lg3 append gate qa alfa --ts "2026-09-01T10:00:00-0300" --gate 9 --veredito aprovado
printf 'gate 1-7\n'    | lg3 append gate code-reviewer alfa --ts "2026-09-01T10:05:00-0300" --gate 1-7 --veredito reprovado --tentativa 1
printf 'sem campo\n'   | lg3 append gate qa beta --ts "2026-09-01T10:06:00-0300"
printf 'largada\n'     | lg3 append marco tech-lead alfa --ts "2026-09-01T09:00:00-0300" --marco largada
lg3 archive --ts "2026-09-01T11:00:00-0300"
printf 'depois\n'      | lg3 append decisao tech-lead alfa --ts "2026-09-01T12:00:00-0300"
LOTE3="$(find "$R3/thoughts" -type d -name 'reported-*' | sed -n 1p)"
: > "$LOTE3/window.log"
tem "telemetria: lote com log de janela e sem arquivo de custo é pendência" "$(st "$R3" --json --docs-root docs)" '"eventos_abertos":1,"custos":1}'
rm -f "$LOTE3/window.log"
tem "telemetria: pendência antes do export (1 lote, 1 sessão aberta)" "$(st "$R3" --json --docs-root docs)" '"pendente":{"lotes":1,"eventos_em_lotes":4,"sessoes_abertas":1,"eventos_abertos":1,"custos":0}'
nao_tem "telemetria: medir a pendência não escreve" "$(ls "$R3/docs")" '_meta'
lg3 export --out "$R3/docs/_meta/telemetry" --ativos
outt="$(st "$R3" --json --docs-root docs)"
tem "telemetria: lote exportado sai da pendência; sessão aberta fica" "$outt" '"pendente":{"lotes":0,"eventos_em_lotes":0,"sessoes_abertas":1,"eventos_abertos":1,"custos":0}'
tem "telemetria: lote arquivado com contagens" "$outt" '{"arquivo":"legado--reported-20260901-110000.tsv","provisorio":false,"abandonada":false,"eventos":4,"primeiro":"2026-09-01T09:00:00-0300","ultimo":"2026-09-01T10:06:00-0300","por_tipo":{"gate":3,"decisao":0,"intervencao":0,"fora_de_escopo":0,"pendencia":0,"tracker":0,"marco":1,"wave_sequencial":0,"outro":0},"gates":{"aprovado":1,"reprovado":1,"parcial":0,"pendente":0,"sem_veredito":1}}'
tem "telemetria: arquivo de ativos é provisório" "$outt" '{"arquivo":"legado--ativos.tsv","provisorio":true,"abandonada":false,"eventos":1,'
tem "telemetria: --slug restringe os eventos" "$(st "$R3" --json --docs-root docs --slug alfa)" '"provisorio":false,"abandonada":false,"eventos":3,'
# custo por papel e foto de casa abandonada (4.520)
printf '# keelson-telemetry-custo\t1\nfato\tpapel\ttokens\tspawns\tsegundos\tchamadas\npico\t-\t623400\t-\t-\t-\npapel\tkeelson:developer\t451600\t2\t3132\t48\npapel\tkeelson:qa\t9000\t1\t0\t-\n' > "$R3/docs/_meta/telemetry/legado--reported-20260901-110000.custo.tsv"
cp "$R3/docs/_meta/telemetry/legado--ativos.tsv" "$R3/docs/_meta/telemetry/20260801-090000-abcd1234--abandonada.tsv"
outc="$(st "$R3" --json --docs-root docs)"
tem "custo: arquivo de custo vira item de custos, com não medido nulo" "$outc" '{"arquivo":"legado--reported-20260901-110000.custo.tsv","lote":"legado--reported-20260901-110000.tsv","slugs":[{"slug":"alfa","eventos":3},{"slug":"beta","eventos":1}],"pico_tokens":623400,"papeis":[{"papel":"keelson:developer","tokens":451600,"spawns":2,"segundos":3132,"chamadas":48},{"papel":"keelson:qa","tokens":9000,"spawns":1,"segundos":0,"chamadas":null}]}'
nao_tem "custo: arquivo de custo não vira lote de eventos nem degrada" "$outc" 'formato desconhecido'
tem "custo: --slug mantém o custo do lote que tocou o slug" "$(st "$R3" --json --docs-root docs --slug beta)" '"arquivo":"legado--reported-20260901-110000.custo.tsv"'
nao_tem "custo: --slug tira o custo do lote que não tocou o slug" "$(st "$R3" --json --docs-root docs --slug gama)" '.custo.tsv"'
printf '# keelson-telemetry-custo\t1\nfato\tpapel\ttokens\tspawns\tsegundos\tchamadas\npico\t-\t100\t-\t-\t-\n' > "$R3/docs/_meta/telemetry/orfa--reported-20260101-000000.custo.tsv"
tem "custo: lote sem arquivo de eventos fica sem atribuição" "$(st "$R3" --json --docs-root docs)" '{"arquivo":"orfa--reported-20260101-000000.custo.tsv","lote":null,"slugs":[],"pico_tokens":100,"papeis":[]}'
rm -f "$R3/docs/_meta/telemetry/orfa--reported-20260101-000000.custo.tsv"
tem "foto de casa abandonada é marcada" "$outc" '{"arquivo":"20260801-090000-abcd1234--abandonada.tsv","provisorio":false,"abandonada":true,"eventos":1,'
rm -f "$R3/docs/_meta/telemetry/20260801-090000-abcd1234--abandonada.tsv"

# estimativa e calibração (4.520): fatos do estimate-facts.sh
tem "estimativa: sem bloco nem calibração, listas vazias" "$outc" '"estimativa":{"previstas":[],"calibracao":[],"ilegiveis":0},'
mkdir -p "$R3/docs/alfa/briefs" "$R3/guidelines/project"
printf '# BRIEF-001: x\n\n**Slug**: alfa\n**Status**: Emitido\n\n## Estimativa\n\n- **Dimens\303\243o**: ~5\342\200\2236 waves \302\267 ~17 tasks (~7 small \302\267 ~10 medium)\n- **Total**: 5,5\342\200\22312h (horas de ciclo)\n- **Confian\303\247a**: m\303\251dia \342\200\224 escopo fechado\n' > "$R3/docs/alfa/briefs/BRIEF-001-x.md"
printf -- '- 2026-10-09 \302\267 alfa \342\200\224 x \302\267 previsto: ~2 waves/~5 tasks \302\267 3\342\200\2236h \302\267 realizado: 2 waves/5 tasks \302\267 4h10min \302\267 desvio: no teto\n- 2026-10-10 sem rotulo algum previsto:\n' > "$R3/guidelines/project/estimates.md"
oute="$(st "$R3" --json --docs-root docs)"
tem "estimativa: bloco do BRIEF em faixa" "$oute" '{"slug":"alfa","arquivo":"briefs/BRIEF-001-x.md","waves":[5,6],"tasks":[17,17],"total_h":[5.5,12],"confianca":"media"}'
printf -- '- 2026-10-11 \302\267 alfa \342\200\224 y \302\267 previsto: ~1 wave/~2 tasks \302\267 1\342\200\2232h \302\267 realizado: 1 wave/2 tasks \302\267 parede 4h10min \302\267 trabalho 1h05min \302\267 interven\303\247\303\265es: 3 \302\267 desvio: ok\n' >> "$R3/guidelines/project/estimates.md"
tem "estimativa: duração realizada e intervenções" "$(st "$R3" --json --docs-root docs)" '"realizado":{"waves":1,"tasks":2,"parede_min":250,"trabalho_min":65},"intervencoes":3,"desvio":"ok"}'
tem "estimativa: linha ilegível é contada" "$oute" '"ilegiveis":1}'
printf '# BRIEF-002: y\n\n**Slug**: alfa\n**Status**: Emitido\n\n## Estimativa\n\nN\303\243o estim\303\241vel \342\200\224 falta escopo.\n' > "$R3/docs/alfa/briefs/BRIEF-002-y.md"
tem "estimativa: não estimável" "$(st "$R3" --json --docs-root docs)" '{"slug":"alfa","arquivo":"briefs/BRIEF-002-y.md","nao_estimavel":true}'
rm -f "$R3/docs/alfa/briefs/BRIEF-002-y.md"
tem "estimativa: linha de calibração" "$oute" '{"data":"2026-10-09","slug":"alfa","previsto":{"waves":[2,2],"tasks":[5,5],"total_h":[3,6]},"realizado":{"waves":2,"tasks":5,"parede_min":null,"trabalho_min":null},"intervencoes":null,"desvio":"no teto"}'
SEMEST="$TMP/scripts-sem-estimate"; mkdir -p "$SEMEST"; cp "$HERE"/../../*.sh "$SEMEST/"; rm -f "$SEMEST/estimate-facts.sh"
outd="$(limpo bash "$SEMEST/state.sh" "$R3" --json --docs-root docs)"
tem "estimativa: script ausente degrada o campo" "$outd" '"estimativa":null,'
tem "estimativa: degradação declarada" "$outd" '"fonte":"estimativa"'
if command -v python3 >/dev/null 2>&1; then
  printf '%s' "$oute" | python3 -I -c 'import json,sys; json.load(sys.stdin)' 2>/dev/null && ok "estimativa e custo: JSON válido" || bad "estimativa e custo: JSON válido"
fi

# passagens de trabalho (4.540): resumo por arquivo; não conta como lote de eventos
printf '# keelson-telemetry-passagem\t1\ninicio\tfim\tduracao_s\tagente\tobjetivo\tslug\ttask\tbrief\tfim_fonte\n2026-09-01T10:00:00-0300\t2026-09-01T10:05:00-0300\t300\tdeveloper\timplementar\tpagamentos\tTASK-001-001\t\thook\n2026-09-01T10:06:00-0300\t\t-\tqa\tverificar-comportamento\toutro-slug\tTASK-001-001\t\t-\n' > "$R3/docs/_meta/telemetry/20260901-100000-abcd1234.passagem.tsv"
PJ="$(st "$R3" --json --docs-root docs)"
tem "passagens: resumo por arquivo" "$PJ" '{"arquivo":"20260901-100000-abcd1234.passagem.tsv","passagens":2,"sem_fim":1,"primeiro":"2026-09-01T10:00:00-0300","ultimo":"2026-09-01T10:06:00-0300"}'
nao_tem "passagens: arquivo não vira lote nem degradação" "$PJ" 'formato desconhecido: 20260901-100000-abcd1234.passagem.tsv'
tem "passagens: --slug conta só as do slug" "$(st "$R3" --json --docs-root docs --slug outro-slug 2>/dev/null)" '"passagens":1,"sem_fim":1'
rm -f "$R3/docs/_meta/telemetry/20260901-100000-abcd1234.passagem.tsv"
printf 'outra coisa\n' > "$R3/docs/_meta/telemetry/estranho.tsv"
outt="$(st "$R3" --json --docs-root docs)"
tem "telemetria: formato desconhecido degrada declarando" "$outt" '{"fonte":"telemetria","motivo":"formato desconhecido: estranho.tsv"}'
: > "$R3/docs/_meta/telemetry/vazio.tsv"
tem "telemetria: arquivo vazio degrada declarando" "$(st "$R3" --json --docs-root docs)" '"motivo":"formato desconhecido: vazio.tsv"}'
nao_tem "telemetria: arquivo de formato desconhecido não vira lote" "$outt" '"arquivo":"estranho.tsv"'
if command -v python3 >/dev/null 2>&1; then
  printf '%s' "$outt" | python3 -I -c 'import json,sys; json.load(sys.stdin)' 2>/dev/null && ok "telemetria: JSON válido" || bad "telemetria: JSON válido"
fi

outx="$(st "$R" --json --docs-root docs --slug nao-ha)"
tem "--slug inexistente: degradação declarada" "$outx" '{"fonte":"slug"'

st "$R" >/dev/null 2>&1; [ "$?" -eq 2 ] && ok "sem --json → 2" || bad "sem --json → 2"
st "$TMP/inexistente" --json >/dev/null 2>&1; [ "$?" -eq 2 ] && ok "raiz inexistente → 2" || bad "raiz inexistente → 2"
# ---------- pendências (4.531) ----------
tem "pendências: bloco presente e vazio sem fonte" "$out" '"pendencias":{"riscos":[],"duvidas_produto":[],"handoffs":[],"dividas":[],"aguardando":[],"perguntas_abertas":[]}'
RP="$TMP/pend"; DP="$RP/docs"; mkdir -p "$DP/alfa/briefs" "$DP/alfa/handoffs" "$DP/beta/briefs"
cp -R "$FIX/specs" "$FIX/plans" "$FIX/tasks" "$DP/alfa/"
printf '{"docsRoot": "docs"}\n' > "$RP/keelson.config.json"
printf '# Alfa\n\n## Riscos ativos\n\n| ID | Risco | Mitiga\303\247\303\243o | Origem |\n|----|-------|-----------|--------|\n| RISK-001-001 | Fila pode atrasar | medir no gate 10 | PLAN-001 |\n\n## Hist\303\263rico recente\n\n| x | y |\n' > "$DP/alfa/INDEX.md"
printf '# BRIEF-001: A\n\n**Status**: aguardando-produto\n\n## Perguntas\n### Respondidas\n- **Q-01** \342\200\224 a? \302\267 **Resposta** (Diretor, 2026-12-01): sim\n### Pendentes a produto\n- **Q-02** `[bloqueia-n\303\272cleo]` \342\200\224 destrava: FR-1 \302\267 qual o limite? \302\267 **Resposta**: \342\200\224 (pendente desde 2026-12-02)\n- **Q-03** \342\200\224 qual a cor? \302\267 **Resposta**: \342\200\224\n\n## Riscos declarados\n- **Q-09** fora da se\303\247\303\243o\n' > "$DP/alfa/briefs/BRIEF-001.md"
printf -- '---\nid: HANDOFF-2026-12-01-tela\nslug: alfa\nstatus: Pendente\n---\n\n### V1 \342\200\224 abre\n**Evid\303\252ncia**:\n\n### V2 \342\200\224 salva\n**Evid\303\252ncia**: \342\234\205 ok\n' > "$DP/alfa/handoffs/HANDOFF-2026-12-01-tela.md"
mkdir -p "$DP/alfa/briefs"
printf '# BRIEF-007: Cache\n\n**Status**: Concluído\n\n## Execução\n- **Commit**: pendente — commit é ato do Diretor\n' > "$DP/alfa/briefs/BRIEF-007-cache-avulso.md"
printf '# BRIEF-008: Menu\n\n**Status**: Concluído\n\n## Execução\n- **Commit**: abc1234\n' > "$DP/alfa/briefs/BRIEF-008-menu-avulso.md"
printf -- '---\nid: HANDOFF-livre\nslug: alfa\nstatus: Pendente\n---\n\n## 1. Relato em formato livre\n' > "$DP/alfa/handoffs/HANDOFF-livre.md"
printf '# DEBT\n\n- [ ] `abc1234` \302\267 2026-12-03 \302\267 branch `fix/x` \302\267 gates n\303\243o rodados: 1-7 \302\267 1 arquivo(s): a.php \302\267 sensivel: sim \302\267 janela: w (motivo: urgente)\n- [x] `def5678` \302\267 2026-12-01 \302\267 fechada\n' > "$DP/DEBT.md"
LG="$HERE/../../ledger.sh"
printf 'posso apagar a coluna legada?\n' | env -u CLAUDE_CODE_SESSION_ID KEELSON_SESSAO=pppp1111-pend bash "$LG" "$RP" append pendencia po alfa --aguarda diretor --ts "2026-12-04T10:00:00-0300" >/dev/null 2>&1
printf 'achado menor\n' | env -u CLAUDE_CODE_SESSION_ID KEELSON_SESSAO=pppp1111-pend bash "$LG" "$RP" append pendencia qa beta --ts "2026-12-04T10:01:00-0300" >/dev/null 2>&1
casa=""; for c in "$RP"/thoughts/local/sessions/*/; do [ -d "$c" ] && { casa="$c"; break; }; done
printf '1\t2026-12-04T10:02:00-0300\taberta\tQual banco?\n' > "${casa}contact.log"
outp="$(st "$RP" --json --sem-processos 2>&1)"
tem "pendências: risco do INDEX" "$outp" '{"slug":"alfa","id":"RISK-001-001","risco":"Fila pode atrasar","mitigacao":"medir no gate 10","origem":"PLAN-001"}'
nao_tem "pendências: tabela de outra seção não é risco" "$outp" '"id":"x"'
tem "pendências: dúvida a produto com bloqueio e data" "$outp" '"brief":"briefs/BRIEF-001.md","id":"Q-02","bloqueia_nucleo":true,"desde":"2026-12-02"'
tem "pendências: dúvida sem data" "$outp" '"id":"Q-03","bloqueia_nucleo":false,"desde":null'
nao_tem "pendências: pergunta respondida fica fora" "$outp" '"id":"Q-01"'
nao_tem "pendências: item fora da subseção fica fora" "$outp" '"id":"Q-09"'
tem "pendências: handoff com contagem" "$outp" '"slug":"alfa","id":"HANDOFF-2026-12-01-tela","worktree":".","branch":null,"pendentes":1,"total":2}'
tem "avulso concluído com commit pendente → commit_pendente true" "$outp" '"arquivo":"briefs/BRIEF-007-cache-avulso.md","sabor":"avulso","status":"Concluído","estado":"concluido","pausas_abertas":0,"commit_pendente":true,"dias_sem_commit":null,"execucao":{"etapa_atual":"commit","em_execucao":false,"parado":false,"sem_sequencia":false,"etapas":[{"etapa":"largada","estado":"concluida","ts":null},{"etapa":"implementacao","estado":"concluida","ts":null},{"etapa":"revisao","estado":"concluida","ts":null},{"etapa":"aceitacao","estado":"concluida","ts":null},{"etapa":"commit","estado":"pendente","ts":null}]}}'
tem "avulso concluído e commitado → commit_pendente false" "$outp" '"arquivo":"briefs/BRIEF-008-menu-avulso.md","sabor":"avulso","status":"Concluído","estado":"concluido","pausas_abertas":0,"commit_pendente":false,"dias_sem_commit":null,"execucao":null}'

# ---------- commit pendente só vale com o brief ainda não commitado; avulso aberto diz há quantos dias ----------
RG="$TMP/projg"; mkdir -p "$RG/docs/alfa/briefs"
printf '{"docsRoot":"docs"}\n' > "$RG/keelson.config.json"
printf '# BRIEF-001 \342\200\224 Cache\n\n**Status**: Conclu\303\255do\n\n## Execu\303\247\303\243o\n- **Commit**: pendente\n' > "$RG/docs/alfa/briefs/BRIEF-001-cache-avulso.md"
printf '# BRIEF-002: Menu\n\n**Status**: Aberto\n' > "$RG/docs/alfa/briefs/BRIEF-002-menu-avulso.md"
printf '# Epico grande\n\n**Status**: Emitido\n' > "$RG/docs/alfa/briefs/BRIEF-2026-01-02-grande-epic.md"
( cd "$RG" && git init -q . && git add -A && GIT_AUTHOR_DATE="2026-01-01T00:00:00Z" GIT_COMMITTER_DATE="2026-01-01T00:00:00Z" git -c user.name=t -c user.email=t@t commit -qm base ) >/dev/null 2>&1
outg="$(st "$RG" --json --sem-processos --now 1769904000 2>&1)"
tem "brief já commitado: texto 'pendente' envelhecido não vale" "$outg" '"id":"BRIEF-001","titulo":"Cache","arquivo":"briefs/BRIEF-001-cache-avulso.md","sabor":"avulso","status":"Concluído","estado":"concluido","pausas_abertas":0,"commit_pendente":false,"dias_sem_commit":null,"execucao":null}'
tem "avulso aberto: dias desde o último commit do brief" "$outg" '"id":"BRIEF-002","titulo":"Menu","arquivo":"briefs/BRIEF-002-menu-avulso.md","sabor":"avulso","status":"Aberto","estado":"em_andamento","pausas_abertas":0,"commit_pendente":false,"dias_sem_commit":31,"execucao":{"etapa_atual":"largada","em_execucao":false,"parado":true,"sem_sequencia":true,'
tem "épico: id é o nome do arquivo, não o ano" "$outg" '{"id":"BRIEF-2026-01-02-grande-epic","titulo":"Epico grande","arquivo":"briefs/BRIEF-2026-01-02-grande-epic.md"'
printf '\nnota\n' >> "$RG/docs/alfa/briefs/BRIEF-001-cache-avulso.md"
tem "brief com mudança não commitada: o texto 'pendente' vale" "$(st "$RG" --json --sem-processos 2>&1)" '"status":"Concluído","estado":"concluido","pausas_abertas":0,"commit_pendente":true'
tem "pendências: handoff sem item no formato → contagem null" "$outp" '"id":"HANDOFF-livre","worktree":".","branch":null,"pendentes":null,"total":null}'
tem "pendências: dívida aberta de warroom" "$outp" '{"commit":"abc1234","data":"2026-12-03","sensivel":true,'
nao_tem "pendências: dívida fechada fica fora" "$outp" 'def5678'
tem "pendências: evento que aguarda o Diretor" "$outp" '"origem":"po","slug":"alfa","aguarda":"diretor","casa":'
tem "pendências: evento sem destinatário declarado" "$outp" '"origem":"qa","slug":"beta","aguarda":null'
tem "pendências: pergunta estruturada sem resposta" "$outp" '"slug":"beta","casa_parada":false,"texto":"Qual banco?"}'
printf '2\t2026-12-04T10:03:00-0300\tpergunta\tQual banco?\tPostgres\t60\n' >> "${casa}contact.log"
outp="$(st "$RP" --json --sem-processos 2>&1)"
tem "pendências: pergunta respondida fecha" "$outp" '"perguntas_abertas":[]'
outp="$(st "$RP" --json --sem-processos --slug alfa 2>&1)"
nao_tem "pendências: --slug filtra os eventos" "$outp" '"slug":"beta"'
tem "pendências: --slug mantém as dívidas do projeto" "$outp" '"commit":"abc1234"'

st "$R" --json --slug "a/b" >/dev/null 2>&1; [ "$?" -eq 2 ] && ok "slug inválido → 2" || bad "slug inválido → 2"
st "$R" --json --stale-min x >/dev/null 2>&1; [ "$?" -eq 2 ] && ok "--stale-min inválido → 2" || bad "--stale-min inválido → 2"
limpo bash "$RS" "$R" list --bogus >/dev/null 2>&1; [ "$?" -eq 2 ] && ok "run-state list: opção desconhecida → 2" || bad "run-state list: opção desconhecida → 2"

echo "state: $((total - fail))/$total verdes"
[ "$fail" -eq 0 ]
