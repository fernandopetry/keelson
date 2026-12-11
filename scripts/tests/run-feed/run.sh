#!/usr/bin/env bash
# run.sh — suíte de regressão do run-feed.sh (decisão 4.541).
#
# Projeto git sintético com uma execução que ATRAVESSA um relatório: eventos arquivados
# e exportados, eventos vivos, passagens e commits. Regras provadas: a janela começa no
# último marco de largada; o mesmo evento no ledger e na telemetria sai uma vez; commit
# que cita TASK do slug vira `commit_task`, o de fecho `commit_fecho`, o de outro slug
# fica de fora; passagem vira `passagem` e `retorno`; só `gate`/`marco`/`tracker` levam
# texto, com credencial redigida; `--max` corta pelos mais recentes; em voo ignora a
# passagem substituída e a de TASK já Done; o avulso sai em cinco etapas, com parado e
# sem sequência. O state.sh transcreve tudo em `runs[]`, `lista_tasks` e `execucao`.
#
# Uso: scripts/tests/run-feed/run.sh
# Exit: 0 tudo verde · 1 alguma divergência. Bash 3.2-compatível.

# shellcheck disable=SC2034  # variáveis de apoio são lidas pelas condições que `prova` avalia com eval
set -u
LC_ALL=C
export LC_ALL
HERE="$(cd "$(dirname "$0")" && pwd)"
SC="$HERE/../.."
unset GIT_DIR GIT_INDEX_FILE GIT_WORK_TREE GIT_PREFIX GIT_OBJECT_DIRECTORY 2>/dev/null || true
command -v git >/dev/null 2>&1 || { echo "run-feed: AVISO — git ausente; pulando." >&2; exit 0; }

TMP="$(mktemp -d)" || { echo "ERRO: mktemp falhou" >&2; exit 1; }
trap 'rm -rf "$TMP"' EXIT
fail=0; total=0
ok()    { total=$((total + 1)); echo "ok   $1"; }
falha() { total=$((total + 1)); echo "FAIL $1"; fail=$((fail + 1)); }
prova() { if eval "$2"; then ok "$1"; else falha "$1"; fi; }
tem()   { total=$((total + 1)); case "$2" in *"$3"*) echo "ok   $1" ;; *) echo "FAIL $1"; echo "  esperava: $3"; fail=$((fail + 1)) ;; esac; }
nao()   { total=$((total + 1)); case "$2" in *"$3"*) echo "FAIL $1"; echo "  não esperava: $3"; fail=$((fail + 1)) ;; *) echo "ok   $1" ;; esac; }

P="$TMP/p"; mkdir -p "$P/docs/alfa/tasks" "$P/docs/alfa/briefs" "$P/docs/beta/tasks"
printf '{"docsRoot": "docs"}\n' > "$P/keelson.config.json"
SID="abcd1234-sessao"
G() { git -C "$P" -c user.name=t -c user.email=t@t -c commit.gpgsign=false "$@" >/dev/null 2>&1; }
LG() { env -u CLAUDE_CODE_SESSION_ID KEELSON_SESSAO="$SID" bash "$SC/ledger.sh" "$P" "$@" >/dev/null 2>&1; }
commit() { # iso assunto
  printf '%s\n' "$2" >> "$P/codigo.txt"; G add -A
  GIT_AUTHOR_DATE="$1" GIT_COMMITTER_DATE="$1" git -C "$P" -c user.name=t -c user.email=t@t -c commit.gpgsign=false commit -q -m "$2" >/dev/null 2>&1
}
task() { # arquivo status
  printf '# %s: Tarefa %s\n\n**Pertence a**: PLAN-001\n**Status**: %s\n**Wave**: 1\n\n## Histórico de execução (preenchido pelo /keelson:implement)\n\n**Data criação**: 2026-09-01T08:00:00-0300\n**Data início**: \n**Data conclusão**: \n' "$(printf '%s' "$1" | cut -c1-12)" "$1" "$2" > "$P/docs/alfa/tasks/$1.md"
}
task TASK-001-001-a Done; task TASK-001-002-b Todo; task TASK-001-003-c Todo
: > "$P/docs/beta/tasks/TASK-001-001-z.md"
G init -q; G add -A; GIT_AUTHOR_DATE="2026-08-01T09:00:00-0300" GIT_COMMITTER_DATE="2026-08-01T09:00:00-0300" git -C "$P" -c user.name=t -c user.email=t@t -c commit.gpgsign=false commit -q -m "chore: base" >/dev/null 2>&1

# execução antiga do mesmo slug (antes da largada atual) + a atual
printf 'antiga\n'            | LG append gate qa alfa --ts "2026-08-20T10:00:00-0300" --gate 9 --veredito aprovado
printf 'largada do run\n'    | LG append marco tech-lead alfa --ts "2026-09-01T09:00:00-0300" --marco largada
printf 'revisão token=abcdefghij123 ok\n' | LG append gate code-reviewer alfa --ts "2026-09-01T10:05:00-0300" --gate 1-7 --veredito reprovado --tentativa 1 --task TASK-001-001
printf 'o Diretor pediu X\n' | LG append intervencao tech-lead alfa --ts "2026-09-01T10:06:00-0300" --natureza correcao
printf 'outro slug\n'        | LG append gate qa beta --ts "2026-09-01T10:07:00-0300" --gate 9 --veredito aprovado
LG archive
bash "$SC/ledger.sh" "$P" export --all --out "$TMP/tel" >/dev/null 2>&1
printf 'gêmeo um\n'          | LG append gate qa alfa --ts "2026-09-01T10:50:00-0300" --gate 9 --veredito aprovado
printf 'gêmeo dois\n'        | LG append gate qa alfa --ts "2026-09-01T10:50:00-0300" --gate 9 --veredito aprovado
printf 'segunda rodada\n'    | LG append gate code-reviewer alfa --ts "2026-09-01T11:00:00-0300" --gate 1-7 --veredito aprovado --tentativa 2 --task TASK-001-001
printf 'wave 1\n'            | LG append marco tech-lead alfa --ts "2026-09-01T11:30:00-0300" --marco wave
CASA="$(find "$P/thoughts/local/sessions" -maxdepth 1 -mindepth 1 -type d | sed -n 1p)"
{
  printf 'I\t1\t2026-09-01T09:10:00-0300\tt1\tdeveloper\timplementar\talfa\tTASK-001-001\t\n'
  printf 'F\t2\t2026-09-01T10:00:00-0300\tt1\thook\n'
  printf 'I\t3\t2026-09-01T10:10:00-0300\tt2\tdeveloper\tcorrigir\talfa\tTASK-001-001\t\n'
  printf 'I\t4\t2026-09-01T11:35:00-0300\tt3\tdeveloper\timplementar\talfa\tTASK-001-002\t\n'
  printf 'I\t5\t2026-09-01T11:36:00-0300\tt4\tqa\tverificar-comportamento\talfa\tTASK-001-003\t\n'
  printf 'I\t6\t2026-09-01T11:40:00-0300\tt5\tqa\tverificar-comportamento\talfa\tTASK-001-003\t\n'
  printf 'I\t7\t2026-09-01T11:41:00-0300\tt6\tpo\tvalidar\tbeta\t\t\n'
} > "$CASA/passagens.log"
commit "2026-08-25T10:00:00-0300" "feat(alfa): TASK-001-001 antes da largada"
commit "2026-09-01T09:50:00-0300" "feat(alfa): TASK-001-001 fila de envio"
commit "2026-09-01T11:10:00-0300" "chore(alfa): close TASK-001-001"
commit "2026-09-01T11:20:00-0300" "feat(beta): TASK-001-001 de outro slug"
commit "2026-09-01T11:25:00-0300" "fix: TASK-001-002 sem escopo"
commit "2026-09-01T11:26:00-0300" "docs(alfa): ajuste de texto"
commit "2026-09-01T11:27:00-0300" "chore: nada a ver"

F="$(bash "$SC/run-feed.sh" "$P" run --slug alfa --casa "$CASA" --telemetria "$TMP/tel")"; rc=$?
ev() { printf '%s\n' "$F" | awk -F'\t' '$1 == "evento"'; }
prova exit-0 '[ "$rc" -eq 0 ]'
tem janela-na-largada "$F" "janela	2026-09-01T09:00:00-0300	"
nao antes-da-largada-fora "$F" "2026-08-20T10:00:00-0300"
nao commit-antes-da-largada-fora "$F" "antes da largada"
prova mesma-fonte-uma-vez '[ "$(ev | awk -F"\t" "\$2 == \"2026-09-01T10:05:00-0300\"" | wc -l | tr -d " ")" = "1" ]'
tem ledger-vence-telemetria "$(ev | awk -F'\t' '$2 == "2026-09-01T10:05:00-0300"')" "	ledger	gate	code-reviewer	TASK-001-001	1-7	reprovado	1	"
tem texto-de-gate-redigido "$(ev | awk -F'\t' '$2 == "2026-09-01T10:05:00-0300"')" "token=[redigido]"
prova intervencao-sem-texto '[ "$(ev | awk -F"\t" "\$4 == \"intervencao\" { print \$13 }")" = "" ] && ev | grep -q "	intervencao	tech-lead	"'
nao outro-slug-fora "$F" "outro slug"
prova gemeos-do-ledger-ficam-os-dois '[ "$(ev | awk -F"\t" "\$2 == \"2026-09-01T10:50:00-0300\"" | wc -l | tr -d " ")" = "2" ]'
cp "$TMP/tel/"*--reported-*.tsv "$TMP/tel/copia--ativos.tsv" 2>/dev/null
mkdir -p "$TMP/vz"; printf '{"docsRoot": "docs"}\n' > "$TMP/vz/keelson.config.json"
FT="$(bash "$SC/run-feed.sh" "$TMP/vz" run --slug alfa --casa "$TMP/vz" --telemetria "$TMP/tel")"
prova so-telemetria-em-dois-arquivos-uma-vez '[ "$(printf "%s\n" "$FT" | awk -F"\t" "\$1 == \"evento\" && \$2 == \"2026-09-01T10:05:00-0300\"" | wc -l | tr -d " ")" = "1" ] && printf "%s\n" "$FT" | grep -q "	telemetria	gate	"'
rm -f "$TMP/tel/copia--ativos.tsv"
tem commit-de-task "$F" "evento	2026-09-01T09:50:00-0300	commit	commit_task	commit	TASK-001-001	"
tem commit-de-fecho "$F" "evento	2026-09-01T11:10:00-0300	commit	commit_fecho	commit	TASK-001-001	"
nao commit-de-outro-slug-fora "$F" "de outro slug"
tem commit-sem-escopo-com-task-do-slug "$F" "	commit_task	commit	TASK-001-002	"
tem commit-do-slug-sem-task "$F" "	commit	commit	commit		"
nao commit-alheio-fora "$F" "nada a ver"
tem passagem-vira-evento "$F" "evento	2026-09-01T09:10:00-0300	passagem	passagem	developer	TASK-001-001					implementar	"
tem retorno-vira-evento "$F" "evento	2026-09-01T10:00:00-0300	passagem	retorno	developer	TASK-001-001					implementar	"
prova ordem-crescente '[ "$(ev | cut -f2)" = "$(ev | cut -f2 | sort)" ]'
tem medida-com-log "$F" "medida	1"
tem voo-developer-corrigir-fica "$F" "voo	2026-09-01T11:35:00-0300	developer	implementar	TASK-001-002	"
nao voo-task-done-sai "$F" "voo	2026-09-01T10:10:00-0300"
nao voo-substituida-sai "$F" "voo	2026-09-01T11:36:00-0300"
tem voo-a-que-substituiu-fica "$F" "voo	2026-09-01T11:40:00-0300	qa	verificar-comportamento	TASK-001-003	"
nao voo-de-outro-slug-fora "$F" "	po	validar"
tem ritmo-implementada "$F" "impl	2026-09-01T09:50:00-0300	TASK-001-001	2026-09-01T09:50:00-0300	1	"
prova ritmo-uma-linha-por-task '[ "$(printf "%s\n" "$F" | grep -c "^impl")" = "2" ]'
tem ritmo-fechada "$F" "fecho	2026-09-01T11:10:00-0300	TASK-001-001	"
tot="$(printf '%s\n' "$F" | awk -F'\t' '$1 == "janela" { print $3 }')"
F2="$(bash "$SC/run-feed.sh" "$P" run --slug alfa --casa "$CASA" --telemetria "$TMP/tel" --max 3)"
prova max-corta-pelos-recentes '[ "$(printf "%s\n" "$F2" | grep -c "^evento")" = "3" ] && [ "$(printf "%s\n" "$F2" | awk -F"\t" "\$1 == \"janela\" { print \$3 }")" = "$tot" ] && printf "%s\n" "$F2" | grep -q "^evento	2026-09-01T11:40:00-0300"'
F3="$(bash "$SC/run-feed.sh" "$P" run --slug alfa --casa "$CASA")"
prova sem-telemetria-igual '[ "$(printf "%s\n" "$F3" | grep -c "^evento")" = "$(printf "%s\n" "$F" | grep -c "^evento")" ]'
F4="$(bash "$SC/run-feed.sh" "$P" run --slug gama --casa "$CASA")"
tem slug-sem-fato "$F4" "janela	-	0"
bash "$SC/run-feed.sh" "$P" run --casa "$CASA" >/dev/null 2>&1; prova sem-slug-uso '[ "$?" -eq 2 ]'
bash "$SC/run-feed.sh" "$P" run --slug "a/b" --casa "$CASA" >/dev/null 2>&1; prova slug-invalido-uso '[ "$?" -eq 2 ]'
prova read-only '[ -z "$(git -C "$P" status --porcelain -- docs codigo.txt)" ]'

# avulso: etapas
brief() { # arquivo status largada
  printf '# BRIEF-007: Cache\n\n**Tipo**: avulso\n**Status**: %s\n%s\n\n## Execução\n- **Commit**: pendente\n' "$2" "${3:+**Largada**: $3}" > "$P/docs/alfa/briefs/$1"
}
av() { bash "$SC/run-feed.sh" "$P" avulso --slug alfa --brief "$P/docs/alfa/briefs/$1" --commit-pendente "$2" --telemetria "$TMP/tel"; }
brief BRIEF-007-cache-avulso.md Aberto ""
A="$(av BRIEF-007-cache-avulso.md 1)"
tem avulso-sem-largada "$A" "exec	largada	0	1	1"
brief BRIEF-007-cache-avulso.md Aberto "2026-09-01T12:00:00-0300"
A="$(av BRIEF-007-cache-avulso.md 1)"
tem avulso-so-largada-sem-sequencia "$A" "exec	implementacao	0	1	1"
tem avulso-largada-com-instante "$A" "etapa	largada	concluida	2026-09-01T12:00:00-0300"
printf 'I\t8\t2026-09-01T12:05:00-0300\tt7\tdeveloper\timplementar\talfa\t\tBRIEF-007\n' >> "$CASA/passagens.log"
A="$(av BRIEF-007-cache-avulso.md 1)"
tem avulso-implementando "$A" "etapa	implementacao	em_andamento	-"
tem avulso-parou-na-implementacao "$A" "exec	implementacao	0	1	0"
printf 'F\t9\t2026-09-01T12:30:00-0300\tt7\thook\n' >> "$CASA/passagens.log"
printf 'revisão do avulso\n' | LG append gate code-reviewer alfa --ts "2026-09-01T12:40:00-0300" --gate 1-7 --veredito reprovado
A="$(av BRIEF-007-cache-avulso.md 1)"
tem avulso-implementado-com-instante "$A" "etapa	implementacao	concluida	2026-09-01T12:30:00-0300"
tem avulso-em-revisao "$A" "etapa	revisao	em_andamento	-"
printf 'revisão do avulso 2\n' | LG append gate code-reviewer alfa --ts "2026-09-01T12:50:00-0300" --gate 1-7 --veredito aprovado --tentativa 2
printf 'segurança\n' | LG append gate security-engineer alfa --ts "2026-09-01T12:45:00-0300" --gate 8 --veredito reprovado
A="$(av BRIEF-007-cache-avulso.md 1)"
tem avulso-outro-gate-reprovado-segura-a-revisao "$A" "etapa	revisao	em_andamento	-"
printf 'segurança 2\n' | LG append gate security-engineer alfa --ts "2026-09-01T12:48:00-0300" --gate 8 --veredito aprovado --tentativa 2
printf 'status: em_andamento\n' > "$CASA/run-state-alfa.md"
A="$(av BRIEF-007-cache-avulso.md 1)"
tem avulso-revisado "$A" "etapa	revisao	concluida	2026-09-01T12:50:00-0300"
tem avulso-em-execucao-na-aceitacao "$A" "exec	aceitacao	1	0	0"
brief BRIEF-007-cache-avulso.md "Concluído" "2026-09-01T12:00:00-0300"
A="$(av BRIEF-007-cache-avulso.md 1)"
tem avulso-concluido-espera-commit "$A" "exec	commit	1	0	0"
A="$(av BRIEF-007-cache-avulso.md 0)"
tem avulso-tudo-concluido "$A" "exec	-	1	0	0"
prova avulso-cinco-etapas '[ "$(printf "%s\n" "$A" | grep -c "^etapa")" = "5" ]'

# state.sh transcreve
brief BRIEF-007-cache-avulso.md Aberto "2026-09-01T12:00:00-0300"
rm -f "$CASA/run-state-alfa.md"
env -u CLAUDE_CODE_SESSION_ID RUN_STATE_SESSAO="$SID" KEELSON_SESSAO="$SID" bash "$SC/run-state.sh" "$P" init alfa PLAN-001 2 "wave 2" >/dev/null 2>&1
# o mesmo --now nas duas leituras: a inatividade em segundos do run vivo é fato do relógio
AGORA_J="$(date +%s)"
J="$(bash "$SC/state.sh" "$P" --json --docs-root docs --sem-processos --now "$AGORA_J" 2>/dev/null)"
tem state-evento-de-gate "$J" '{"ts":"2026-09-01T11:00:00-0300","fonte":"ledger","tipo":"gate","origem":"code-reviewer","task":"TASK-001-001","gate":"1-7","veredito":"aprovado","tentativa":2,"marco":null,"objetivo":null,"commit":null,"texto":"segunda rodada"}'
tem state-evento-de-commit "$J" '"fonte":"commit","tipo":"commit_fecho","origem":"commit","task":"TASK-001-001","gate":null,"veredito":null,"tentativa":null,"marco":null,"objetivo":null,"commit":"'
tem state-janela "$J" '"janela_desde":"2026-09-01T09:00:00-0300","eventos_total":'
tem state-em-voo "$J" '{"agente":"developer","objetivo":"implementar","tasks":["TASK-001-002"],"brief":null,"desde":"2026-09-01T11:35:00-0300"}'
tem state-passagens-medidas "$J" '"passagens_medidas":true'
tem state-ritmo "$J" '"ritmo":{"implementadas":[{"task":"TASK-001-001","primeiro":"2026-09-01T09:50:00-0300","ultimo":"2026-09-01T09:50:00-0300","commits":1,"commit":"'
tem state-lista-de-tasks "$J" '{"id":"TASK-001-002","titulo":"Tarefa TASK-001-002-b","plan":"PLAN-001","wave":1,"status":"Todo","estado":"todo","arquivo":"tasks/TASK-001-002-b.md","criada":"2026-09-01T08:00:00-0300","iniciada":null,"finalizada":null}'
tem state-execucao-do-avulso "$J" '"execucao":{"etapa_atual":"aceitacao","em_execucao":true,"parado":false,"sem_sequencia":false,"etapas":[{"etapa":"largada","estado":"concluida","ts":"2026-09-01T12:00:00-0300"},{"etapa":"implementacao","estado":"concluida","ts":"2026-09-01T12:30:00-0300"},{"etapa":"revisao","estado":"concluida","ts":"2026-09-01T12:50:00-0300"},{"etapa":"aceitacao","estado":"pendente","ts":null},{"etapa":"commit","estado":"pendente","ts":null}]}'
if command -v python3 >/dev/null 2>&1; then
  prova state-json-valido 'printf "%s" "$J" | python3 -c "import sys, json; json.load(sys.stdin)" 2>/dev/null'
fi
J2="$(bash "$SC/state.sh" "$P" --json --docs-root docs --sem-processos --now "$AGORA_J" 2>/dev/null)"
prova state-deterministico '[ "$J" = "$J2" ]'

echo "---"
if [ "$fail" -gt 0 ]; then echo "run-feed: $fail de $total casos falharam"; exit 1; fi
echo "run-feed: $total casos verdes"
