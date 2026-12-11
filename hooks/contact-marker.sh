#!/usr/bin/env bash
# contact-marker — registra cada contato humano da sessão no log de contatos da
# CASA DA SESSÃO (decisão 4.526). Nunca bloqueia, nunca escreve no contexto: é um
# medidor, como o window-marker.
#
# Quantas vezes o humano foi acionado, quando, qual era a dúvida e o que ele
# respondeu são fatos do harness, não memória do agente. Três eventos alimentam o
# mesmo log (`<casa>/contact.log`, uma linha por fato, campos separados por TAB):
#   - UserPromptSubmit → `<epoch> <iso> humano <mensagem>`: o que o humano escreveu.
#     Mensagem que o próprio harness injeta (notificação de tarefa, evento de
#     outra sessão) não é contato e fica fora.
#   - Stop (wrapper contact-stop-marker.sh) → `<epoch> <iso> fim <última fala>`: o
#     fim da última fala do agente — a dúvida que a próxima mensagem responde.
#   - PreToolUse de AskUserQuestion (wrapper contact-ask-open-marker.sh, 4.531) →
#     `<epoch> <iso> aberta <perguntas>`: a sessão parou à espera da resposta. Fica
#     aberta até a próxima linha `pergunta`, `humano` ou `fim` da mesma casa — é o que o
#     `ledger.sh pending` lê.
#   - PostToolUse de AskUserQuestion (wrapper contact-ask-marker.sh) →
#     `<epoch> <iso> pergunta <perguntas> <respostas> <espera em s>`.
# O `ledger.sh export` casa `fim` com o `humano` seguinte e grava
# `<casa>.contato.tsv` (state-contract.md §6). Texto é achatado em uma linha e
# cortado em 600 caracteres — o fim da fala do agente, o começo da mensagem humana.
#
# Escopo: só projeto com ficha do keelson; `telemetry.export: false` ou
# `telemetry.exportTexts: false` (4.539) não registra.
# Fallback gracioso: sem python3, sem cwd, sem id de sessão, sem resolvedor da
# casa → exit 0 em silêncio. Bash 3.2-compatível.

set -u

input="$(cat)"
command -v python3 >/dev/null 2>&1 || exit 0

fatos="$(printf '%s' "$input" | python3 -c '
import sys, json, re, time, datetime
try:
    d = json.load(sys.stdin)
except Exception:
    sys.exit(0)
def flat(s, n, tail=False):
    s = re.sub(r"\s+", " ", s if isinstance(s, str) else json.dumps(s, ensure_ascii=False)).strip()
    if len(s) > n:
        s = ("…" + s[-n:]) if tail else (s[:n] + "…")
    return s
now = time.time()
iso = datetime.datetime.fromtimestamp(now, datetime.timezone(datetime.timedelta(hours=-3))).strftime("%Y-%m-%dT%H:%M:%S%z")
ev = d.get("hook_event_name") or ""
campos = []
if ev == "UserPromptSubmit":
    p = d.get("prompt")
    if isinstance(p, str) and p.strip() and not re.match(r"\s*<(task-notification|side-sessions-event|ci-monitor-event|system-reminder|local-command-)", p):
        campos = ["humano", flat(p, 600)]
elif ev == "Stop":
    m = d.get("last_assistant_message")
    if isinstance(m, str) and m.strip():
        campos = ["fim", flat(m, 600, True)]
elif ev == "PreToolUse" and d.get("tool_name") == "AskUserQuestion":
    ti = d.get("tool_input") if isinstance(d.get("tool_input"), dict) else {}
    qs = [q.get("question", "") for q in (ti.get("questions") or []) if isinstance(q, dict)]
    if any(q.strip() for q in qs):
        campos = ["aberta", flat(" | ".join(qs), 600)]
elif ev == "PostToolUse" and d.get("tool_name") == "AskUserQuestion":
    ti = d.get("tool_input") if isinstance(d.get("tool_input"), dict) else {}
    qs = [q.get("question", "") for q in (ti.get("questions") or []) if isinstance(q, dict)]
    tr = d.get("tool_response")
    ans = tr.get("answers") if isinstance(tr, dict) else None
    if isinstance(ans, dict):
        resp = " | ".join(v if isinstance(v, str) else json.dumps(v, ensure_ascii=False) for v in ans.values())
    else:
        resp = tr if tr is not None else ""
    dur = d.get("duration_ms")
    esp = str(int(dur / 1000)) if isinstance(dur, (int, float)) else ""
    campos = ["pergunta", flat(" | ".join(qs), 600), flat(resp, 600), esp]
print(d.get("cwd") or "")
print(d.get("session_id") or "")
if campos:
    print("\t".join([str(int(now)), iso] + campos))
' 2>/dev/null)" || exit 0

cwd="$(printf '%s\n' "$fatos" | sed -n 1p)"
sid="$(printf '%s\n' "$fatos" | sed -n 2p)"
linha="$(printf '%s\n' "$fatos" | sed -n 3p)"
[ -n "$linha" ] && [ -n "$sid" ] && [ -n "$cwd" ] && [ -d "$cwd" ] || exit 0
[ -f "$cwd/keelson.config.json" ] || exit 0

SCRIPTS="$(cd "$(dirname "$0")/../scripts" 2>/dev/null && pwd)"
[ -f "$SCRIPTS/session-dir.sh" ] || exit 0
# a consulta completa à ficha só roda quando o arquivo tem cara de chave desligada
if grep -Eq '"export(Texts)?"[[:space:]]*:[[:space:]]*false' "$cwd/keelson.config.json" 2>/dev/null; then
  liga="$(bash "$SCRIPTS/ficha.sh" "$cwd" --get telemetry.export --default true 2>/dev/null)" || exit 0
  [ "$liga" != "false" ] || exit 0
  # trecho de conversa é texto sob chave (4.539)
  liga="$(bash "$SCRIPTS/ficha.sh" "$cwd" --get telemetry.exportTexts --default true 2>/dev/null)" || exit 0
  [ "$liga" != "false" ] || exit 0
fi

casa="$(KEELSON_SESSAO="$sid" bash "$SCRIPTS/session-dir.sh" "$cwd" dir --create 2>/dev/null)" || exit 0
[ -n "$casa" ] && [ -d "$casa" ] || exit 0
case "$casa" in */sessions/*) ;; *) exit 0 ;; esac
printf '%s\n' "$linha" >> "$casa/contact.log" 2>/dev/null
exit 0
