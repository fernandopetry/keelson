#!/usr/bin/env bash
# run.sh — suíte de regressão do handoff-marker, de seus wrappers e do passagem.sh
# (decisão 4.540).
#
# Roda os hooks de verdade (stdin JSON, python3) contra projetos sintéticos. Regras
# provadas: cada despacho a agent do elenco abre uma passagem (agente, objetivo, slug,
# TASK ou brief); o fim chega pelo retorno em primeiro plano, pelo vínculo do lançamento
# em segundo plano, pelo meta do subagent, pelo alvo do transcript ou pela única aberta;
# sem como decidir, nenhuma linha de fim; a chamada repetida depois de uma recusa não
# abre outra; o developer de uma TASK existente ganha a marca de início; o hook nunca
# escreve no stdout nem bloqueia; fora do elenco, sem ficha, sem id de sessão ou com
# payload ilegível, nada é gravado. O export vira `<casa>.passagem.tsv`.
#
# Uso: scripts/tests/handoff-marker/run.sh
# Exit: 0 tudo verde · 1 alguma divergência. Bash 3.2-compatível.

# shellcheck disable=SC2034  # st e as variáveis de apoio são lidas pelas condições que `prova` avalia com eval
set -u
LC_ALL=C
export LC_ALL

HERE="$(cd "$(dirname "$0")" && pwd)"
HK="$HERE/../../../hooks"
SC="$HERE/../.."
[ -f "$HK/handoff-marker.sh" ] || { echo "ERRO: hook não encontrado em $HK" >&2; exit 1; }
if ! command -v python3 >/dev/null 2>&1; then
  echo "handoff-marker: AVISO — python3 ausente, o hook degrada para exit 0 e a suíte não prova nada; pulando." >&2
  exit 0
fi
unset GIT_DIR GIT_INDEX_FILE GIT_WORK_TREE GIT_PREFIX GIT_OBJECT_DIRECTORY 2>/dev/null || true

TMP="$(mktemp -d)" || { echo "ERRO: mktemp falhou" >&2; exit 1; }
trap 'rm -rf "$TMP"' EXIT

fail=0
total=0
ok()    { total=$((total + 1)); echo "ok   $1"; }
falha() { total=$((total + 1)); echo "FAIL $1"; fail=$((fail + 1)); }
prova() { if eval "$2"; then ok "$1"; else falha "$1"; fi; }
roda() { # hook payload-json -> $TMP/out, $st
  printf '%s' "$2" | env -u CLAUDE_CODE_SESSION_ID -u KEELSON_SESSAO bash "$HK/$1" > "$TMP/out" 2>&1
  st=$?
}
novo() { # dir -> projeto com ficha e uma TASK no disco
  mkdir -p "$1/docs/pagamentos/tasks"
  printf '{"docsRoot": "docs"}\n' > "$1/keelson.config.json"
  : > "$1/docs/pagamentos/tasks/TASK-001-001-fila.md"
}
log_de() { find "$1/thoughts/local/sessions" -name passagens.log 2>/dev/null | sed -n 1p; }
casa_de() { dirname "$(log_de "$1")"; }
pre() { # dir sid tool_use_id tipo prompt
  printf '{"hook_event_name": "PreToolUse", "tool_name": "Agent", "cwd": "%s", "session_id": "%s", "tool_use_id": "%s", "tool_input": {"subagent_type": "%s", "description": "despacho", "prompt": "%s"}}' "$1" "$2" "$3" "$4" "$5"
}
post() { # dir sid tool_use_id tipo resposta-json
  printf '{"hook_event_name": "PostToolUse", "tool_name": "Agent", "cwd": "%s", "session_id": "%s", "tool_use_id": "%s", "tool_input": {"subagent_type": "%s"}, "tool_response": %s}' "$1" "$2" "$3" "$4" "$5"
}
stop() { # dir sid agent_id tipo transcript
  printf '{"hook_event_name": "SubagentStop", "cwd": "%s", "session_id": "%s", "agent_id": "%s", "agent_type": "%s", "agent_transcript_path": "%s"}' "$1" "$2" "$3" "$4" "$5"
}
SID="abcd1234-sessao"

# 1. início: developer de uma TASK citada por caminho
P="$TMP/p1"; novo "$P"
roda handoff-marker.sh "$(pre "$P" "$SID" toolu_A keelson:developer "Implemente docs/pagamentos/tasks/TASK-001-001-fila.md (depende de TASK-001-000).")"
L="$(log_de "$P")"
prova inicio-registra '[ -n "$L" ] && [ "$(cut -f1,4-9 "$L")" = "I	toolu_A	developer	implementar	pagamentos	TASK-001-001	" ]'
prova inicio-carimbo 'awk -F"\t" "\$2 ~ /^[0-9]+\$/ && \$3 ~ /^20[0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9:]+-0300\$/ { a = 1 } END { exit !a }" "$L"'
prova inicio-silencio '[ "$st" -eq 0 ] && [ ! -s "$TMP/out" ]'
prova casa-da-sessao 'case "$L" in */sessions/*-abcd1234/passagens.log) true ;; *) false ;; esac'
prova marca-de-despacho 'ls "$(casa_de "$P")"/ledger/mark-despacho-developer-pagamentos-TASK-001-001 >/dev/null 2>&1'

# 2. chamada repetida (a anterior foi recusada por um guard): não abre outra
roda handoff-marker.sh "$(pre "$P" "$SID" toolu_B keelson:developer "Implemente docs/pagamentos/tasks/TASK-001-001-fila.md (depende de TASK-001-000).")"
prova repetida-nao-duplica '[ "$(grep -c "^I" "$L")" = "1" ]'
prova repetida-vira-apelido '[ "$(sed -n 2p "$L" | cut -f1,4,5)" = "A	toolu_A	toolu_B" ]'

# 3. fim pelo retorno em primeiro plano (wrapper do PostToolUse); repetido é no-op
# (o retorno traz o id da chamada que de fato rodou — a repetida)
roda handoff-post-marker.sh "$(post "$P" "$SID" toolu_B keelson:developer '{"status": "completed", "content": []}')"
prova fim-primeiro-plano-pelo-apelido '[ "$(sed -n 3p "$L" | cut -f1,4,5)" = "F	toolu_A	hook" ]'
roda handoff-post-marker.sh "$(post "$P" "$SID" toolu_B keelson:developer '{"status": "completed"}')"
prova fim-idempotente '[ "$(wc -l < "$L" | tr -d " ")" = "3" ] && [ "$st" -eq 0 ] && [ ! -s "$TMP/out" ]'

# 4. nova passagem do developer para o mesmo alvo: corrigir
roda handoff-marker.sh "$(pre "$P" "$SID" toolu_C keelson:developer "Corrija os achados em docs/pagamentos/tasks/TASK-001-001-fila.md")"
prova developer-de-novo-corrige '[ "$(sed -n 4p "$L" | cut -f4-6)" = "toolu_C	developer	corrigir" ]'

# 5. segundo plano: lançamento grava o vínculo; o SubagentStop fecha por ele
roda handoff-post-marker.sh "$(post "$P" "$SID" toolu_C keelson:developer '{"isAsync": true, "status": "async_launched", "agentId": "a1b2c3"}')"
prova vinculo-registra '[ "$(sed -n 5p "$L" | cut -f1,4,5)" = "L	toolu_C	a1b2c3" ]'
roda handoff-stop-marker.sh "$(stop "$P" "$SID" a1b2c3 keelson:developer "")"
prova fim-pelo-vinculo '[ "$(sed -n 6p "$L" | cut -f1,4,5)" = "F	toolu_C	hook" ]'

# 6. revisores em paralelo do mesmo tipo: o meta do subagent decide qual fechar
P="$TMP/p2"; novo "$P"
roda handoff-marker.sh "$(pre "$P" "$SID" toolu_R1 keelson:code-reviewer "Revise docs/pagamentos/tasks/TASK-001-001-fila.md")"
roda handoff-marker.sh "$(pre "$P" "$SID" toolu_R2 keelson:code-reviewer "Revise docs/pagamentos/tasks/TASK-001-002-api.md")"
L="$(log_de "$P")"
mkdir -p "$TMP/tr"
printf '{"agentType": "keelson:code-reviewer", "toolUseId": "toolu_R2"}\n' > "$TMP/tr/agent-zz9.meta.json"
: > "$TMP/tr/agent-zz9.jsonl"
roda handoff-stop-marker.sh "$(stop "$P" "$SID" zz9 keelson:code-reviewer "$TMP/tr/agent-zz9.jsonl")"
prova fim-pelo-meta '[ "$(sed -n 3p "$L" | cut -f1,4)" = "F	toolu_R2" ]'
prova objetivo-do-revisor '[ "$(sed -n 1p "$L" | cut -f5,6,8)" = "code-reviewer	revisar	TASK-001-001" ]'

# 7. sem vínculo nem meta: o alvo da primeira mensagem do transcript decide
roda handoff-marker.sh "$(pre "$P" "$SID" toolu_R3 keelson:code-reviewer "Revise docs/pagamentos/tasks/TASK-001-003-ui.md")"
printf '%s\n' '{"type": "user", "message": {"role": "user", "content": "Revise docs/pagamentos/tasks/TASK-001-003-ui.md"}}' > "$TMP/tr/agent-yy8.jsonl"
roda handoff-stop-marker.sh "$(stop "$P" "$SID" yy8 keelson:code-reviewer "$TMP/tr/agent-yy8.jsonl")"
prova fim-pelo-transcript '[ "$(tail -1 "$L" | cut -f1,4)" = "F	toolu_R3" ]'

# 8. só uma aberta daquele agente: fecha; nenhuma ou duas sem como decidir: sem marca
roda handoff-stop-marker.sh "$(stop "$P" "$SID" xx7 keelson:code-reviewer "")"
prova fim-pela-unica-aberta '[ "$(tail -1 "$L" | cut -f1,4)" = "F	toolu_R1" ]'
n="$(wc -l < "$L" | tr -d " ")"
roda handoff-stop-marker.sh "$(stop "$P" "$SID" ww6 keelson:code-reviewer "")"
prova nenhuma-aberta-nao-inventa '[ "$(wc -l < "$L" | tr -d " ")" = "$n" ]'
roda handoff-marker.sh "$(pre "$P" "$SID" toolu_Q1 keelson:qa "Prove docs/pagamentos/tasks/TASK-001-001-fila.md")"
roda handoff-marker.sh "$(pre "$P" "$SID" toolu_Q2 keelson:qa "Prove docs/pagamentos/tasks/TASK-001-002-api.md")"
n="$(wc -l < "$L" | tr -d " ")"
roda handoff-stop-marker.sh "$(stop "$P" "$SID" vv5 keelson:qa "")"
prova duas-abertas-sem-marca '[ "$(wc -l < "$L" | tr -d " ")" = "$n" ] && [ "$st" -eq 0 ] && [ ! -s "$TMP/out" ]'

# 8b. repetição cujo fim chega pelo meta do subagent (id da chamada repetida);
#     despacho sem alvo nunca é repetição; fim em diretório sem casa não cria casa
P="$TMP/p2b"; novo "$P"
roda handoff-marker.sh "$(pre "$P" "$SID" toolu_N1 keelson:qa "Prove docs/pagamentos/tasks/TASK-001-001-fila.md")"
roda handoff-marker.sh "$(pre "$P" "$SID" toolu_N2 keelson:qa "Prove docs/pagamentos/tasks/TASK-001-001-fila.md")"
L="$(log_de "$P")"
printf '{"agentType": "keelson:qa", "toolUseId": "toolu_N2"}\n' > "$TMP/tr/agent-mm1.meta.json"; : > "$TMP/tr/agent-mm1.jsonl"
roda handoff-marker.sh "$(pre "$P" "$SID" toolu_N3 keelson:qa "Prove docs/pagamentos/tasks/TASK-001-002-api.md")"
roda handoff-stop-marker.sh "$(stop "$P" "$SID" mm1 keelson:qa "$TMP/tr/agent-mm1.jsonl")"
prova fim-pelo-meta-da-repetida '[ "$(tail -1 "$L" | cut -f1,4)" = "F	toolu_N1" ]'
roda handoff-marker.sh "$(pre "$P" "$SID" toolu_S1 keelson:code-scout "Mapeie o módulo de filas.")"
roda handoff-marker.sh "$(pre "$P" "$SID" toolu_S2 keelson:code-scout "Mapeie o módulo de envio.")"
prova sem-alvo-em-paralelo-sao-duas '[ "$(grep -c "	code-scout	" "$L")" = "2" ]'
P="$TMP/p2c"; novo "$P"
roda handoff-stop-marker.sh "$(stop "$P" "$SID" qq1 keelson:qa "")"
prova fim-sem-casa-nao-cria '[ ! -d "$P/thoughts/local/sessions" ] && [ "$st" -eq 0 ]'

# 9. alvo: várias TASKs, brief avulso, slug pelo run em andamento, papel fora do mapa
P="$TMP/p3"; novo "$P"
roda handoff-marker.sh "$(pre "$P" "$SID" toolu_1 keelson:security-engineer "Diff da wave: TASK-001-001, TASK-001-002 e TASK-001-001 de novo.")"
L="$(log_de "$P")"
prova varias-tasks-sem-repetir '[ "$(sed -n 1p "$L" | cut -f5-9)" = "security-engineer	seguranca		TASK-001-001,TASK-001-002	" ]'
roda handoff-marker.sh "$(pre "$P" "$SID" toolu_2 keelson:developer "Aplique docs/pagamentos/briefs/BRIEF-007-avulso.md")"
prova brief-avulso '[ "$(sed -n 2p "$L" | cut -f5-9)" = "developer	implementar	pagamentos		BRIEF-007" ]'
prova brief-sem-marca-de-task '! ls "$(casa_de "$P")"/ledger/mark-despacho-* >/dev/null 2>&1'
printf 'status: em_andamento\n' > "$(casa_de "$P")/run-state-cobranca.md"
roda handoff-marker.sh "$(pre "$P" "$SID" toolu_3 keelson:po "Valide a entrega contra o brief.")"
prova slug-pelo-run '[ "$(sed -n 3p "$L" | cut -f5-9)" = "po	validar	cobranca		" ]'
roda handoff-marker.sh "$(pre "$P" "$SID" toolu_4 keelson:papel-novo "Faça algo.")"
prova papel-fora-do-mapa '[ "$(sed -n 4p "$L" | cut -f5,6)" = "papel-novo	outro" ]'
roda handoff-marker.sh "$(pre "$P" "$SID" toolu_5 keelson:developer "Implemente docs/cobranca/tasks/TASK-009-001-x.md")"
prova task-ausente-sem-marca-orfa '[ "$(sed -n 5p "$L" | cut -f7,8)" = "cobranca	TASK-009-001" ] && ! ls "$(casa_de "$P")"/ledger/mark-despacho-* >/dev/null 2>&1'

# 10. nada é gravado: fora do elenco, sem ficha, sem sessão, payload ilegível, outra ferramenta
P="$TMP/p4"; novo "$P"
roda handoff-marker.sh "$(pre "$P" "$SID" toolu_1 general-purpose "Implemente docs/pagamentos/tasks/TASK-001-001-fila.md")"
prova fora-do-elenco '[ -z "$(log_de "$P")" ] && [ "$st" -eq 0 ] && [ ! -s "$TMP/out" ]'
roda handoff-marker.sh "$(pre "$P" "" toolu_1 keelson:developer "x")"
prova sem-sessao '[ -z "$(log_de "$P")" ] && [ "$st" -eq 0 ]'
roda handoff-marker.sh "{\"hook_event_name\": \"PreToolUse\", \"tool_name\": \"Bash\", \"cwd\": \"$P\", \"session_id\": \"$SID\", \"tool_input\": {\"subagent_type\": \"keelson:developer\"}}"
prova outra-ferramenta '[ -z "$(log_de "$P")" ]'
roda handoff-marker.sh 'isto não é json'
prova payload-ilegivel '[ "$st" -eq 0 ] && [ ! -s "$TMP/out" ]'
rm -f "$P/keelson.config.json"
roda handoff-marker.sh "$(pre "$P" "$SID" toolu_1 keelson:developer "x")"
prova sem-ficha '[ -z "$(log_de "$P")" ] && [ "$st" -eq 0 ]'

# 11. passagem.sh consolida: uma linha por passagem, fim e duração, aberta sem marca
C="$TMP/casa"; mkdir -p "$C"
{
  printf 'I\t1000\t2026-01-05T10:00:00-0300\tt1\tdeveloper\timplementar\tpagamentos\tTASK-001-001\t\n'
  printf 'I\t1010\t2026-01-05T10:00:10-0300\tt2\tqa\tverificar-comportamento\tpagamentos\tTASK-001-001\t\n'
  printf 'linha torta\n'
  printf 'F\t1090\t2026-01-05T10:01:30-0300\tt1\thook\n'
  printf 'F\t1095\t2026-01-05T10:01:35-0300\tt1\thook\n'
  printf 'F\t1099\t2026-01-05T10:01:39-0300\tt9\thook\n'
} > "$C/passagens.log"
out="$(bash "$SC/passagem.sh" "$C")"
prova consolida-fechada '[ "$(printf "%s\n" "$out" | sed -n 1p)" = "2026-01-05T10:00:00-0300	2026-01-05T10:01:30-0300	90	developer	implementar	pagamentos	TASK-001-001		hook" ]'
prova consolida-aberta '[ "$(printf "%s\n" "$out" | sed -n 2p)" = "2026-01-05T10:00:10-0300		-	qa	verificar-comportamento	pagamentos	TASK-001-001		-" ]'
prova consolida-duas-linhas '[ "$(printf "%s\n" "$out" | wc -l | tr -d " ")" = "2" ]'
prova so-abertas '[ "$(bash "$SC/passagem.sh" "$C" --abertas | cut -f4)" = "qa" ]'
mkdir -p "$TMP/vazia"
prova sem-log-saida-vazia '[ -z "$(bash "$SC/passagem.sh" "$TMP/vazia")" ]'
bash "$SC/passagem.sh" "$TMP/nao-existe" >/dev/null 2>&1; rc=$?
prova casa-ausente-uso '[ "$rc" -eq 2 ]'

# 12. export: a casa com passagens ganha `<casa>.passagem.tsv`; regravado só quando muda;
#     sai também com os textos desligados
P="$TMP/p5"; novo "$P"
roda handoff-marker.sh "$(pre "$P" "$SID" toolu_A keelson:developer "Implemente docs/pagamentos/tasks/TASK-001-001-fila.md")"
bash "$SC/ledger.sh" "$P" export --all --out "$TMP/tel" > "$TMP/exp1" 2>&1
arq="$(find "$TMP/tel" -name '*.passagem.tsv' 2>/dev/null | sed -n 1p)"
prova export-grava '[ -n "$arq" ] && [ "$(sed -n 1p "$arq")" = "# keelson-telemetry-passagem	1" ] && [ "$(sed -n 2p "$arq")" = "inicio	fim	duracao_s	agente	objetivo	slug	task	brief	fim_fonte" ]'
prova export-linha 'sed -n 3p "$arq" | awk -F"\t" "NF == 9 && \$2 == \"\" && \$4 == \"developer\" && \$7 == \"TASK-001-001\" && \$9 == \"-\" { a = 1 } END { exit !a }"'
bash "$SC/ledger.sh" "$P" export --all --out "$TMP/tel" > "$TMP/exp2" 2>&1
prova export-sem-mudanca-nao-regrava '! grep -q "passagens de trabalho" "$TMP/exp2"'
roda handoff-post-marker.sh "$(post "$P" "$SID" toolu_A keelson:developer '{"status": "completed"}')"
bash "$SC/ledger.sh" "$P" export --all --out "$TMP/tel" > "$TMP/exp3" 2>&1
prova export-regrava-com-fim 'grep -q "passagens de trabalho" "$TMP/exp3" && sed -n 3p "$arq" | awk -F"\t" "\$2 != \"\" && \$9 == \"hook\" { a = 1 } END { exit !a }"'
printf '{"docsRoot": "docs", "telemetry": {"exportTexts": false}}\n' > "$P/keelson.config.json"
bash "$SC/ledger.sh" "$P" export --all --out "$TMP/tel2" > /dev/null 2>&1
prova export-com-textos-desligados '[ -n "$(find "$TMP/tel2" -name "*.passagem.tsv" 2>/dev/null | sed -n 1p)" ]'
pend="$(bash "$SC/ledger.sh" "$P" export --pendentes --out "$TMP/tel3" 2>/dev/null)"
prova pendentes-nao-lista-passagem '! printf "%s\n" "$pend" | grep -q passag && [ -z "$(find "$TMP/tel3" -name "*.passagem.tsv" 2>/dev/null)" ]'

echo "---"
if [ "$fail" -gt 0 ]; then
  echo "handoff-marker: $fail de $total casos falharam"
  exit 1
fi
echo "handoff-marker: $total casos verdes"
