#!/usr/bin/env bash
# run.sh — suíte de regressão do contact-marker e de seus wrappers (decisão 4.526).
#
# Roda os hooks de verdade (stdin JSON, python3) contra projetos sintéticos. Regras
# provadas: a mensagem humana, o fim da fala do agente e a pergunta com resposta viram
# uma linha cada no log de contatos da casa da sessão; mensagem que o harness injeta não é
# contato; texto vira uma linha e é cortado (fim da fala, começo da mensagem); o hook nunca
# escreve no stdout nem bloqueia; projeto sem ficha, chave desligada, payload ilegível,
# evento sem id de sessão e ferramenta que não é pergunta não escrevem nada.
#
# Uso: scripts/tests/contact-marker/run.sh
# Exit: 0 tudo verde · 1 alguma divergência. Bash 3.2-compatível.

# shellcheck disable=SC2034  # st e as variáveis de apoio são lidas pelas condições que `prova` avalia com eval
set -u
LC_ALL=C
export LC_ALL

HERE="$(cd "$(dirname "$0")" && pwd)"
HK="$HERE/../../../hooks"
[ -f "$HK/contact-marker.sh" ] || { echo "ERRO: hook não encontrado em $HK" >&2; exit 1; }
if ! command -v python3 >/dev/null 2>&1; then
  echo "contact-marker: AVISO — python3 ausente, o hook degrada para exit 0 e a suíte não prova nada; pulando." >&2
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
log_de() { find "$1/thoughts/local/sessions" -name contact.log 2>/dev/null | sed -n 1p; }

P="$TMP/p"; mkdir -p "$P"; printf '{"docsRoot": "docs"}\n' > "$P/keelson.config.json"
SID="abcd1234-sessao"

# 1. mensagem humana
roda contact-marker.sh "{\"hook_event_name\": \"UserPromptSubmit\", \"cwd\": \"$P\", \"session_id\": \"$SID\", \"prompt\": \"/keelson:auto  tela de\\n login\"}"
L="$(log_de "$P")"
prova humano-registra '[ -n "$L" ] && [ "$(cut -f3,4 "$L")" = "humano	/keelson:auto tela de login" ]'
prova humano-carimbo 'awk -F"\t" "\$1 ~ /^[0-9]+\$/ && \$2 ~ /^20[0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9:]+-0300\$/ { a = 1 } END { exit !a }" "$L"'
prova humano-silencio '[ "$st" -eq 0 ] && [ ! -s "$TMP/out" ]'
prova casa-da-sessao 'case "$L" in */sessions/*-abcd1234/contact.log) true ;; *) false ;; esac'

# 2. fim da fala do agente (wrapper do Stop): uma linha, cortada pelo fim
longa="$(awk 'BEGIN { for (i = 0; i < 700; i++) printf "x"; printf " Uso OAuth ou senha local?" }')"
roda contact-stop-marker.sh "{\"hook_event_name\": \"Stop\", \"cwd\": \"$P\", \"session_id\": \"$SID\", \"last_assistant_message\": \"$longa\"}"
prova fim-registra '[ "$(sed -n 2p "$L" | cut -f3)" = "fim" ] && sed -n 2p "$L" | cut -f4 | grep -q "Uso OAuth ou senha local?\$"'
prova fim-cortado-pelo-fim '[ "$(sed -n 2p "$L" | cut -f4 | wc -c | tr -d " ")" -lt 620 ]'
prova fim-silencio '[ "$st" -eq 0 ] && [ ! -s "$TMP/out" ]'

# 3. pergunta com resposta (wrapper do PostToolUse)
roda contact-ask-marker.sh "{\"hook_event_name\": \"PostToolUse\", \"tool_name\": \"AskUserQuestion\", \"cwd\": \"$P\", \"session_id\": \"$SID\", \"duration_ms\": 42500, \"tool_input\": {\"questions\": [{\"question\": \"Qual banco?\"}, {\"question\": \"Qual fila?\"}]}, \"tool_response\": {\"answers\": {\"Qual banco?\": \"Postgres\", \"Qual fila?\": \"SQS\"}}}"
prova pergunta-registra '[ "$(sed -n 3p "$L" | cut -f3-6)" = "pergunta	Qual banco? | Qual fila?	Postgres | SQS	42" ]'
roda contact-ask-marker.sh "{\"hook_event_name\": \"PostToolUse\", \"tool_name\": \"AskUserQuestion\", \"cwd\": \"$P\", \"session_id\": \"$SID\", \"tool_input\": {\"questions\": [{\"question\": \"Segue?\"}]}, \"tool_response\": \"sim, pode\"}"
prova pergunta-resposta-em-outro-formato '[ "$(sed -n 4p "$L" | cut -f3-6)" = "pergunta	Segue?	sim, pode	" ]'

# 3b. pergunta aberta (wrapper do PreToolUse, 4.531): a sessão parou à espera
roda contact-ask-open-marker.sh "{\"hook_event_name\": \"PreToolUse\", \"tool_name\": \"AskUserQuestion\", \"cwd\": \"$P\", \"session_id\": \"$SID\", \"tool_input\": {\"questions\": [{\"question\": \"Posso apagar a tabela?\"}]}}"
prova pergunta-aberta-registra '[ "$(sed -n 5p "$L" | cut -f3-4)" = "aberta	Posso apagar a tabela?" ] && [ "$st" -eq 0 ] && [ ! -s "$TMP/out" ]'
roda contact-ask-open-marker.sh "{\"hook_event_name\": \"PreToolUse\", \"tool_name\": \"Bash\", \"cwd\": \"$P\", \"session_id\": \"$SID\", \"tool_input\": {\"command\": \"ls\"}}"
prova pre-de-outra-ferramenta-nao-entra '[ "$(wc -l < "$L" | tr -d " ")" = "5" ]'

# 4. o que não é contato não entra
n="$(wc -l < "$L" | tr -d ' ')"
roda contact-marker.sh "{\"hook_event_name\": \"UserPromptSubmit\", \"cwd\": \"$P\", \"session_id\": \"$SID\", \"prompt\": \"<task-notification>fim</task-notification>\"}"
roda contact-marker.sh "{\"hook_event_name\": \"UserPromptSubmit\", \"cwd\": \"$P\", \"session_id\": \"$SID\", \"prompt\": \"   \"}"
roda contact-ask-marker.sh "{\"hook_event_name\": \"PostToolUse\", \"tool_name\": \"Bash\", \"cwd\": \"$P\", \"session_id\": \"$SID\", \"tool_input\": {\"command\": \"ls\"}}"
roda contact-stop-marker.sh "{\"hook_event_name\": \"Stop\", \"cwd\": \"$P\", \"session_id\": \"$SID\"}"
roda contact-marker.sh "{\"hook_event_name\": \"UserPromptSubmit\", \"cwd\": \"$P\", \"prompt\": \"sem id de sessao\"}"
roda contact-marker.sh 'isto nao e json'
prova nao-contato-nao-entra '[ "$(wc -l < "$L" | tr -d " ")" = "$n" ] && [ "$st" -eq 0 ] && [ ! -s "$TMP/out" ]'

# 5. projeto sem ficha e chave desligada: nada nasce
P2="$TMP/p2"; mkdir -p "$P2"
roda contact-marker.sh "{\"hook_event_name\": \"UserPromptSubmit\", \"cwd\": \"$P2\", \"session_id\": \"$SID\", \"prompt\": \"oi\"}"
prova sem-ficha-nao-cria-nada '[ ! -d "$P2/thoughts" ] && [ "$st" -eq 0 ]'
P3="$TMP/p3"; mkdir -p "$P3"; printf '{"docsRoot": "docs", "telemetry": {"export": false}}\n' > "$P3/keelson.config.json"
roda contact-marker.sh "{\"hook_event_name\": \"UserPromptSubmit\", \"cwd\": \"$P3\", \"session_id\": \"$SID\", \"prompt\": \"oi\"}"
prova desligada-nao-registra '[ -z "$(log_de "$P3")" ] && [ "$st" -eq 0 ]'
# a palavra `export: false` em outra chave não desliga
P4="$TMP/p4"; mkdir -p "$P4"; printf '{"docsRoot": "docs", "outra": {"export": false}}\n' > "$P4/keelson.config.json"
roda contact-marker.sh "{\"hook_event_name\": \"UserPromptSubmit\", \"cwd\": \"$P4\", \"session_id\": \"$SID\", \"prompt\": \"oi\"}"
prova outra-chave-export-nao-desliga '[ -n "$(log_de "$P4")" ]'

# 6. textos sob chave (4.539): `telemetry.exportTexts: false` não registra contato
P5="$TMP/p5"; mkdir -p "$P5"; printf '{"docsRoot": "docs", "telemetry": {"exportTexts": false}}\n' > "$P5/keelson.config.json"
roda contact-marker.sh "{\"hook_event_name\": \"UserPromptSubmit\", \"cwd\": \"$P5\", \"session_id\": \"$SID\", \"prompt\": \"oi\"}"
prova textos-desligados-nao-registra '[ -z "$(log_de "$P5")" ] && [ "$st" -eq 0 ]'
P6="$TMP/p6"; mkdir -p "$P6"; printf '{"docsRoot": "docs", "outra": {"exportTexts": false}}\n' > "$P6/keelson.config.json"
roda contact-marker.sh "{\"hook_event_name\": \"UserPromptSubmit\", \"cwd\": \"$P6\", \"session_id\": \"$SID\", \"prompt\": \"oi\"}"
prova outra-chave-exporttexts-nao-desliga '[ -n "$(log_de "$P6")" ]'

echo "---"
if [ "$fail" -gt 0 ]; then
  echo "contact-marker: $fail de $total casos falharam"
  exit 1
fi
echo "contact-marker: $total casos verdes"
exit 0
