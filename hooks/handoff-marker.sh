#!/usr/bin/env bash
# handoff-marker — grava a PASSAGEM de trabalho a um agent do elenco (decisão 4.540):
# quem pegou, com que objetivo, qual TASK ou brief, quando começou e quando terminou.
# Nunca bloqueia, nunca escreve no contexto: é só um medidor, como o window-marker.
#
# Três eventos, um script (os wrappers handoff-post-marker.sh e handoff-stop-marker.sh
# existem porque cada script entra uma vez no manifesto hooks/hooks.json):
#   PreToolUse   (Task|Agent)  subagent_type `keelson:*` → linha de INÍCIO
#   PostToolUse  (Task|Agent)  retorno em primeiro plano → linha de FIM; lançamento em
#                              segundo plano → linha de VÍNCULO (tool_use_id ↔ agent_id)
#   SubagentStop               agent_type `keelson:*` → linha de FIM
#
# Onde grava: `<casa da sessão>/passagens.log`, append-only, uma linha TSV por fato:
#   I <epoch> <iso> <id> <agente> <objetivo> <slug> <tasks> <brief>
#   L <epoch> <iso> <id> <agent_id>
#   A <epoch> <iso> <id> <outro tool_use_id da mesma passagem>
#   F <epoch> <iso> <id> <fonte>
# Quem lê e consolida é o scripts/passagem.sh (dono do formato de saída); o que vai à
# telemetria e ao estado está no state-contract.md (§6.7, §3.5).
#
# Regras da linha de início:
#   - agente = subagent_type sem o prefixo `keelson:`; fora do elenco não é passagem.
#   - tasks = ids `TASK-MMM-XXX` citados como caminho (`tasks/TASK-…`); sem caminho,
#     os citados soltos. brief = `BRIEF-NNN` de caminho `briefs/BRIEF-…`, só sem TASK.
#   - slug = o da pasta do artefato citado; senão o do run em andamento desta sessão
#     (quando é um só); senão vazio.
#   - objetivo = vocabulário fechado por papel; no developer, `corrigir` quando esta
#     sessão já tem passagem dele para o mesmo alvo, senão `implementar`.
#   - chamada repetida em até 2 min para o mesmo agente e alvo (TASK ou brief), com a
#     anterior ainda aberta, não abre outra: é a repetição da chamada que um guard
#     recusou, e o id novo vira apelido da passagem (linha A) — é por ele que o fim
#     chega. Despacho sem TASK nem brief nunca é tratado como repetição (dois
#     exploradores em paralelo são duas passagens).
#   - developer com uma TASK e slug conhecido, e o arquivo da TASK no disco: grava também
#     a marca de início da TASK (`ledger.sh mark despacho`, 4.430 — a primeira vence).
# Fim: o id vem do vínculo, do `toolUseId` do meta do subagent, do alvo lido na primeira
# mensagem do transcript dele ou, por último, da única passagem aberta daquele agente.
# Sem como decidir, nenhuma linha de fim: a passagem fica "sem marca", nunca inventada.
# O formato do transcript e do meta é interno ao harness: o que não parseia é ignorado.
#
# Escopo: só projeto com ficha do keelson e casa de sessão (sem id de sessão, nada).
# Fallback gracioso: sem python3, payload ilegível, sem casa → exit 0. Bash 3.2-compatível.

set -u

input="$(cat)"
command -v python3 >/dev/null 2>&1 || exit 0

fatos="$(printf '%s' "$input" | python3 -c '
import sys, json
try:
    d = json.load(sys.stdin)
except Exception:
    sys.exit(0)
ev = d.get("hook_event_name") or ""
ti = d.get("tool_input") if isinstance(d.get("tool_input"), dict) else {}
tipo = ""
if ev in ("PreToolUse", "PostToolUse"):
    if d.get("tool_name") in ("Task", "Agent"):
        tipo = ti.get("subagent_type") or ""
elif ev == "SubagentStop":
    tipo = d.get("agent_type") or ""
if not isinstance(tipo, str) or not tipo.startswith("keelson:"):
    sys.exit(0)
print(d.get("cwd") or "")
print(d.get("session_id") or "")
print(ev)
' 2>/dev/null)" || exit 0

cwd="$(printf '%s\n' "$fatos" | sed -n 1p)"
sid="$(printf '%s\n' "$fatos" | sed -n 2p)"
[ -n "$sid" ] && [ -n "$cwd" ] && [ -d "$cwd" ] || exit 0
[ -f "$cwd/keelson.config.json" ] || exit 0

SCRIPTS="$(cd "$(dirname "$0")/../scripts" 2>/dev/null && pwd)"
[ -f "$SCRIPTS/session-dir.sh" ] || exit 0
evento="$(printf '%s\n' "$fatos" | sed -n 3p)"
# a casa só nasce no despacho: retorno ou fim em outro diretório (subagent em worktree)
# não cria casa vazia
cria=""; [ "$evento" != "PreToolUse" ] || cria="--create"
casa="$(KEELSON_SESSAO="$sid" bash "$SCRIPTS/session-dir.sh" "$cwd" dir $cria 2>/dev/null)" || exit 0
[ -n "$casa" ] && [ -d "$casa" ] || exit 0
case "$casa" in */sessions/*) ;; *) exit 0 ;; esac

iso="$(TZ=America/Sao_Paulo date +%Y-%m-%dT%H:%M:%S%z)"
marca="$(printf '%s' "$input" | KEELSON_CASA="$casa" KEELSON_ISO="$iso" python3 -c '
import sys, json, os, re, time, glob

casa = os.environ["KEELSON_CASA"]; iso = os.environ["KEELSON_ISO"]
log = os.path.join(casa, "passagens.log")
now = int(time.time())
d = json.load(sys.stdin)
ev = d.get("hook_event_name") or ""

OBJ = {
    "developer": "implementar", "code-reviewer": "revisar", "qa": "verificar-comportamento",
    "security-engineer": "seguranca", "performance-engineer": "performance",
    "product-designer": "design", "po": "validar", "product-analyst": "criticar",
    "pm": "decompor", "scribe": "redigir", "tracker-sync": "sincronizar",
    "code-scout": "explorar", "estimator": "estimar", "agile-coach": "refinar-processo",
    "staff-engineer": "gerar-perfil",
}

def limpo(s):
    return re.sub(r"[\t\r\n]+", " ", s or "")

def alvo(texto):
    """(slug, tasks, brief) citados num texto de despacho."""
    tasks = re.findall(r"tasks/(TASK-\d{3}-\d{3})", texto)
    if not tasks:
        tasks = re.findall(r"(?<![A-Za-z0-9-])(TASK-\d{3}-\d{3})(?![0-9])", texto)
    vistos = []
    for t in tasks:
        if t not in vistos:
            vistos.append(t)
    tasks = vistos[:12]
    brief = ""
    if not tasks:
        m = re.search(r"briefs/(BRIEF-\d+)", texto)
        if m:
            brief = m.group(1)
    slug = ""
    m = re.search(r"([A-Za-z0-9][A-Za-z0-9._-]*)/(?:tasks/TASK-|briefs/BRIEF-|plans/PLAN-|specs/SPEC-)", texto)
    if m:
        slug = m.group(1)
    return slug, ",".join(tasks), brief

def slug_do_run():
    achados = []
    for f in glob.glob(os.path.join(casa, "run-state-*.md")):
        try:
            txt = open(f, encoding="utf-8", errors="replace").read()
        except Exception:
            continue
        if re.search(r"^status:\s*em_andamento", txt, re.M):
            achados.append(os.path.basename(f)[len("run-state-"):-3])
    return achados[0] if len(achados) == 1 else ""

def le():
    """passagens do log: id -> dict; ordem de abertura preservada."""
    ps, ordem, elo, apelido = {}, [], {}, {}
    try:
        linhas = open(log, encoding="utf-8", errors="replace").read().split("\n")
    except Exception:
        linhas = []
    for l in linhas:
        c = l.split("\t")
        if len(c) < 4:
            continue
        if c[0] == "I" and len(c) >= 9 and c[3] not in ps:
            ps[c[3]] = {"epoch": c[1], "agente": c[4], "slug": c[6], "tasks": c[7], "brief": c[8], "fim": False}
            ordem.append(c[3])
        elif c[0] == "L" and len(c) >= 5:
            elo[c[4]] = c[3]
        elif c[0] == "A" and len(c) >= 5 and c[3] in ps:
            apelido[c[4]] = c[3]
        elif c[0] == "F" and c[3] in ps:
            ps[c[3]]["fim"] = True
    return ps, ordem, elo, apelido

def grava(campos):
    with open(log, "a", encoding="utf-8") as fh:
        fh.write("\t".join(campos) + "\n")

def fecha(pid, ps):
    if pid and pid in ps and not ps[pid]["fim"]:
        grava(["F", str(now), iso, pid, "hook"])

ps, ordem, elo, apelido = le()

if ev == "PreToolUse":
    ti = d.get("tool_input") or {}
    agente = (ti.get("subagent_type") or "")[len("keelson:"):]
    if not re.match(r"^[a-z][a-z0-9-]*$", agente):
        sys.exit(0)
    texto = (ti.get("description") or "") + " " + (ti.get("prompt") or "")
    slug, tasks, brief = alvo(texto)
    if not slug:
        slug = slug_do_run()
    objetivo = OBJ.get(agente, "outro")
    antes = [p for p in ordem if ps[p]["agente"] == agente and ps[p]["slug"] == slug
             and ps[p]["tasks"] == tasks and ps[p]["brief"] == brief]
    for p in antes:
        try:
            recente = now - int(ps[p]["epoch"]) <= 120
        except Exception:
            recente = False
        if not ps[p]["fim"] and recente and (tasks or brief):
            novo = d.get("tool_use_id") or ""
            if re.match(r"^[A-Za-z0-9_-]+$", novo) and novo != p and novo not in ps and novo not in apelido:
                grava(["A", str(now), iso, p, novo])
            sys.exit(0)
    if agente == "developer" and antes and (tasks or brief):
        objetivo = "corrigir"
    pid = d.get("tool_use_id") or ""
    if not re.match(r"^[A-Za-z0-9_-]+$", pid) or pid in ps:
        pid = "p%d-%d" % (now, len(ordem) + 1)
    grava(["I", str(now), iso, pid, agente, objetivo, limpo(slug), tasks, brief])
    if agente == "developer" and slug and tasks and "," not in tasks:
        print(slug + "\t" + tasks)
elif ev == "PostToolUse":
    pid = d.get("tool_use_id") or ""
    pid = apelido.get(pid, pid)
    tr = d.get("tool_response") if isinstance(d.get("tool_response"), dict) else {}
    if pid not in ps:
        sys.exit(0)
    if tr.get("status") == "async_launched" or tr.get("isAsync") is True:
        aid = tr.get("agentId") or ""
        if re.match(r"^[A-Za-z0-9_-]+$", aid) and aid not in elo:
            grava(["L", str(now), iso, pid, aid])
    else:
        fecha(pid, ps)
elif ev == "SubagentStop":
    agente = (d.get("agent_type") or "")[len("keelson:"):]
    aid = d.get("agent_id") or ""
    if aid.startswith("agent-"):
        aid = aid[len("agent-"):]
    pid = elo.get(aid, "")
    tp = d.get("agent_transcript_path") or ""
    if not pid and tp:
        try:
            meta = json.load(open(os.path.expanduser(re.sub(r"\.jsonl$", ".meta.json", tp)), encoding="utf-8"))
            mt = apelido.get(meta.get("toolUseId"), meta.get("toolUseId"))
            if mt in ps:
                pid = mt
        except Exception:
            pass
    abertas = [p for p in ordem if ps[p]["agente"] == agente and not ps[p]["fim"]]
    if not pid and tp:
        try:
            with open(os.path.expanduser(tp), encoding="utf-8", errors="replace") as fh:
                prim = json.loads(fh.readline())
            c = (prim.get("message") or {}).get("content")
            if isinstance(c, list):
                c = " ".join(x.get("text", "") for x in c if isinstance(x, dict))
            if isinstance(c, str):
                slug, tasks, brief = alvo(c)
                if tasks or brief:
                    mesmas = [p for p in abertas if ps[p]["tasks"] == tasks and ps[p]["brief"] == brief]
                    if mesmas:
                        pid = mesmas[0]
        except Exception:
            pass
    if not pid and len(abertas) == 1:
        pid = abertas[0]
    fecha(pid, ps)
' 2>/dev/null)" || exit 0

# marca de início da TASK (4.430): a primeira vence — a chamada do comando vira no-op
if [ -n "$marca" ] && [ -f "$SCRIPTS/ledger.sh" ]; then
  mslug="${marca%%	*}"; mtask="${marca##*	}"
  # só com a TASK no disco sob aquele slug: id ou slug mal lido não deixa marca órfã
  droot="docs"
  [ ! -f "$SCRIPTS/ficha.sh" ] || droot="$(bash "$SCRIPTS/ficha.sh" "$cwd" --get docsRoot --default docs 2>/dev/null)" || droot="docs"
  case "$droot" in /*) dbase="$droot" ;; *) dbase="$cwd/$droot" ;; esac
  tem=""
  for tf in "$dbase/$mslug/tasks/$mtask"*.md "$dbase"/*/"$mslug/tasks/$mtask"*.md; do
    [ -f "$tf" ] && { tem=1; break; }
  done
  [ -z "$tem" ] || KEELSON_SESSAO="$sid" bash "$SCRIPTS/ledger.sh" "$cwd" mark despacho developer "$mslug" "$mtask" >/dev/null 2>&1 || true
fi
exit 0
