#!/usr/bin/env bash
# run.sh — suíte de regressão do telemetry-export e do telemetry-ref.sh (decisões 4.525 e 4.526).
#
# Roda o hook de verdade (stdin JSON, python3) contra repositórios sintéticos com remoto
# bare. Regras provadas: abertura de sessão grava a telemetria na referência git e a envia,
# sem tocar a árvore nem o índice do projeto; o hook nunca escreve no stdout; segunda
# execução não cria commit; source fora de startup/resume, projeto sem ficha, ficha
# ilegível e projeto sem git não gravam nada; a casa da sessão que retoma não vira foto de
# parada (a de outra sessão vira); telemetria que um branch ainda carrega na árvore entra na
# referência, o arquivo solto sai do disco e `retira` tira o rastreado; duas máquinas no
# mesmo remoto se unem sem perder arquivo, o provisório de uma sobrevive à execução da
# outra, e o que uma apagou não renasce; o leitor de outro
# clone busca e materializa; `pre-push` do projeto não roda; máquina sem identidade git e
# com assinatura obrigatória grava; remoto fora do ar deixa o commit local e a execução
# seguinte envia; a chave desligada não exporta e registra a mudança uma vez, com autor do
# commit ou identidade local; no Stop a sincronização respeita o intervalo; projeto em
# subpasta grava na subpasta da referência; execução concorrente não faz nada; sem `--sync`
# o hook volta já e a sincronização termina em segundo plano.
#
# Uso: scripts/tests/telemetry-export/run.sh
# Exit: 0 tudo verde · 1 alguma divergência. Bash 3.2-compatível.

# shellcheck disable=SC2034  # st e as variáveis de apoio são lidas pelas condições que `prova` avalia com eval
set -u
LC_ALL=C
export LC_ALL

HERE="$(cd "$(dirname "$0")" && pwd)"
HOOK="$HERE/../../../hooks/telemetry-export.sh"
HSTOP="$HERE/../../../hooks/telemetry-export-stop.sh"
TREF="$HERE/../../telemetry-ref.sh"
LG="$HERE/../../ledger.sh"
REF="refs/keelson/telemetry"

[ -f "$HOOK" ] && [ -f "$TREF" ] || { echo "ERRO: hook ou telemetry-ref.sh não encontrado" >&2; exit 1; }
if ! command -v python3 >/dev/null 2>&1; then
  echo "telemetry-export: AVISO — python3 ausente, o hook degrada para exit 0 e a suíte não prova nada; pulando." >&2
  exit 0
fi

# git herdado de contexto de hook (pre-commit exporta GIT_INDEX_FILE etc.) apontaria os
# repositórios sintéticos para o repo de fora
unset GIT_DIR GIT_INDEX_FILE GIT_WORK_TREE GIT_PREFIX GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES 2>/dev/null || true

TMP="$(mktemp -d)" || { echo "ERRO: mktemp falhou" >&2; exit 1; }
TMP="$(cd "$TMP" && pwd -P)"
trap 'rm -rf "$TMP"' EXIT
# máquina sem configuração git: nenhuma identidade, nenhum ajuste do usuário que roda a suíte
mkdir -p "$TMP/home"
HOME="$TMP/home"; export HOME
GIT_CONFIG_NOSYSTEM=1; export GIT_CONFIG_NOSYSTEM
unset XDG_CONFIG_HOME GIT_CONFIG_GLOBAL GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL 2>/dev/null || true

fail=0
total=0
ok()    { total=$((total + 1)); echo "ok   $1"; }
falha() { total=$((total + 1)); echo "FAIL $1"; fail=$((fail + 1)); }
prova() { if eval "$2"; then ok "$1"; else falha "$1"; fi; }

evento() { # arquivo ts
  printf 'ts: %s · tipo: gate · origem: code-reviewer · slug: s1\ngate 1-7: APROVADO\ngate: 1-7\nveredito: aprovado\ntentativa: 1\ntask: TASK-001-001\n' "$2" > "$1"
}
casa_com_lote() { # raiz nome-da-casa sessao lote-ts
  c="$1/thoughts/local/sessions/$2"
  mkdir -p "$c/ledger/reported-$4"
  printf 'sessao: %s\niniciada: 2026-09-01T10:00:00-0300\nestado: reportada\nslugs: s1\n' "$3" > "$c/session.meta"
  evento "$c/ledger/reported-$4/20260901-110000-gate-code-reviewer.md" "2026-09-01T11:00:00-0300"
}
projeto() { # dir [ficha-json] — ficha + uma casa com um lote arquivado (sem git)
  mkdir -p "$1"
  ficha="${2:-}"; [ -n "$ficha" ] || ficha='{"docsRoot": "docs"}'
  printf '%s\n' "$ficha" > "$1/keelson.config.json"
  casa_com_lote "$1" 20260901-100000-aaaa1111 aaaa1111-sessao-a 20260901-120000
}
gt() { d="$1"; shift; git -C "$d" -c user.name=teste -c user.email=teste@t.invalid -c commit.gpgsign=false "$@"; }
remoto() { git init -q --bare "$1" 2>/dev/null && git --git-dir="$1" symbolic-ref HEAD refs/heads/main; }
projeto_git() { # dir remoto-bare [ficha-json] — projeto() dentro de um clone do remoto, com base commitada
  if [ -n "$(git --git-dir="$2" for-each-ref 2>/dev/null)" ]; then
    git clone -q "$2" "$1" 2>/dev/null
    casa_com_lote "$1" 20260901-100000-aaaa1111 aaaa1111-sessao-a 20260901-120000
  else
    git clone -q "$2" "$1" 2>/dev/null
    projeto "$1" "${3:-}"
    printf 'thoughts/\n' > "$1/.gitignore"
    gt "$1" checkout -q -b main 2>/dev/null
    gt "$1" add .gitignore keelson.config.json && gt "$1" commit -q -m base && gt "$1" push -q origin main 2>/dev/null
  fi
}
roda() { # payload-json [--sync] [hook] -> $TMP/out, $st
  printf '%s' "$1" | env -u CLAUDE_CODE_SESSION_ID -u KEELSON_SESSAO bash "${3:-$HOOK}" "${2:-}" > "$TMP/out" 2>&1
  st=$?
}
abre() { roda "{\"source\": \"startup\", \"cwd\": \"$1\", \"session_id\": \"${2:-cccc3333-sessao-nova}\"}" --sync; }
naref() { git -C "$1" ls-tree -r --name-only "${2:-$REF}" 2>/dev/null | sort | tr '\n' ' '; }
ncommits() { git -C "$1" rev-list --count "$REF" 2>/dev/null || echo 0; }

LOTE="20260901-100000-aaaa1111--reported-20260901-120000.tsv"

# 1. abertura de sessão grava a referência e envia, em silêncio, sem tocar a árvore
R1="$TMP/r1.git"; remoto "$R1"; P1="$TMP/p1"; projeto_git "$P1" "$R1"
abre "$P1"
prova startup-grava-a-referencia '[ "$(naref "$P1")" = "$LOTE " ]'
prova startup-conteudo 'git -C "$P1" show "$REF:$LOTE" | grep -q "	gate	code-reviewer	s1	1-7	aprovado	1	TASK-001-001"'
prova startup-silencio '[ "$st" -eq 0 ] && [ ! -s "$TMP/out" ]'
prova startup-arvore-e-indice-intactos '[ -z "$(gt "$P1" status --porcelain)" ] && [ ! -d "$P1/docs" ]'
prova startup-envia-ao-remoto '[ "$(git --git-dir="$R1" rev-parse "$REF" 2>/dev/null)" = "$(git -C "$P1" rev-parse "$REF")" ]'
prova startup-estado-enviado 'bash "$TREF" "$P1" estado | grep -qx "enviado	sim"'
prova commit-sem-identidade-do-usuario '[ "$(git -C "$P1" log -1 --format=%an "$REF")" = "keelson" ]'

# 2. segunda abertura não cria commit
n1="$(ncommits "$P1")"
roda "{\"source\": \"resume\", \"cwd\": \"$P1\", \"session_id\": \"cccc3333-sessao-nova\"}" --sync
prova resume-idempotente '[ "$(ncommits "$P1")" = "$n1" ]'

# 3. source fora de startup/resume → nada
for src in compact clear ""; do
  P3="$TMP/p3-${src:-vazio}"; R3="$TMP/r3-${src:-vazio}.git"; remoto "$R3"; projeto_git "$P3" "$R3"
  roda "{\"source\": \"$src\", \"cwd\": \"$P3\"}" --sync
  prova "source-${src:-vazio}-nao-grava" '[ -z "$(naref "$P3")" ] && [ "$st" -eq 0 ] && [ ! -s "$TMP/out" ]'
done

# 4. projeto sem ficha → nada
R4="$TMP/r4.git"; remoto "$R4"; P4="$TMP/p4"; projeto_git "$P4" "$R4"; rm -f "$P4/keelson.config.json"
abre "$P4"
prova sem-ficha-nao-grava '[ -z "$(naref "$P4")" ] && [ "$st" -eq 0 ] && [ ! -s "$TMP/out" ]'

# 5. projeto sem git → nada nasce na árvore
P5="$TMP/p5"; projeto "$P5"
abre "$P5"
prova sem-git-nao-cria-nada '[ ! -d "$P5/docs" ] && [ ! -d "$P5/.git" ] && [ "$st" -eq 0 ] && [ ! -s "$TMP/out" ]'
prova sem-git-estado-declarado 'bash "$TREF" "$P5" estado | grep -qx "enviado	sem-git"'

# 6. ficha ilegível não é "ligado"
R6="$TMP/r6.git"; remoto "$R6"; P6="$TMP/p6"; projeto_git "$P6" "$R6"
printf '{"docsRoot": "docs", "telemetry": {"export": fal\n' > "$P6/keelson.config.json"
abre "$P6"
prova ficha-ilegivel-nao-grava '[ -z "$(naref "$P6")" ] && [ "$st" -eq 0 ] && [ ! -s "$TMP/out" ]'

# 7. casa parada com evento ativo: a de outra sessão vira foto; a de quem retoma, provisório
R7="$TMP/r7.git"; remoto "$R7"; P7="$TMP/p7"; projeto_git "$P7" "$R7"
parada="$P7/thoughts/local/sessions/20260801-100000-bbbb2222"
mkdir -p "$parada/ledger"
printf 'sessao: bbbb2222-sessao-b\niniciada: 2026-08-01T10:00:00-0300\nestado: ativa\nslugs: s1\n' > "$parada/session.meta"
evento "$parada/ledger/20260801-110000-gate-code-reviewer.md" "2026-08-01T11:00:00-0300"
find "$parada" -exec touch -t 202608011200 {} +
abre "$P7" bbbb2222-sessao-b
prova retomada-nao-fotografa-a-propria-casa '[ "$(naref "$P7")" = "20260801-100000-bbbb2222--ativos.tsv $LOTE " ]'
find "$parada" -exec touch -t 202608011200 {} +
abre "$P7"
prova outra-sessao-fotografa-a-parada '[ "$(naref "$P7")" = "20260801-100000-bbbb2222--abandonada.tsv $LOTE " ]'
prova casa-parada-intocada '[ -f "$parada/ledger/20260801-110000-gate-code-reviewer.md" ] && grep -qx "estado: ativa" "$parada/session.meta"'
prova nenhuma-casa-nova '[ "$(ls "$P7/thoughts/local/sessions" | wc -l | tr -d " ")" = "2" ]'

# 8. telemetria que um branch ainda carrega na árvore entra; o arquivo solto sai do disco
R8="$TMP/r8.git"; remoto "$R8"; P8="$TMP/p8"; projeto_git "$P8" "$R8"
VELHO="20260701-100000-0000aaaa--reported-20260701-120000.tsv"; SOLTO="20260702-100000-0000bbbb--reported-20260702-120000.tsv"
gt "$P8" checkout -q -b entrega
mkdir -p "$P8/docs/_meta/telemetry"
printf '# keelson-telemetry\t1\nts\ttipo\torigem\tslug\tgate\tveredito\ttentativa\ttask\tmarco\ttexto\n2026-07-01T11:00:00-0300\tdecisao\tpo\ts1\t\t\t\t\t\tcommitado antes\n' > "$P8/docs/_meta/telemetry/$VELHO"
gt "$P8" add docs && gt "$P8" commit -q -m "chore(keelson): telemetry"
gt "$P8" checkout -q main
mkdir -p "$P8/docs/_meta/telemetry"
printf '# keelson-telemetry\t1\nts\ttipo\torigem\tslug\tgate\tveredito\ttentativa\ttask\tmarco\ttexto\n2026-07-02T11:00:00-0300\tdecisao\tpo\ts1\t\t\t\t\t\tsolto sem commit\n' > "$P8/docs/_meta/telemetry/$SOLTO"
abre "$P8"
prova legado-de-outro-branch-entra '[ "$(naref "$P8")" = "$VELHO $SOLTO $LOTE " ]'
prova legado-conteudo-preservado 'git -C "$P8" show "$REF:$VELHO" | grep -q "commitado antes"'
prova legado-solto-sai-do-disco '[ ! -e "$P8/docs/_meta/telemetry/$SOLTO" ] && [ ! -d "$P8/docs/_meta" ] && [ -z "$(gt "$P8" status --porcelain)" ]'
prova legado-merge-da-branch-segue-possivel 'gt "$P8" merge -q entrega >/dev/null 2>&1 && [ -f "$P8/docs/_meta/telemetry/$VELHO" ]'
prova legado-estado-conta-rastreados 'bash "$TREF" "$P8" estado | grep -qx "legado	1"'
out="$(bash "$TREF" "$P8" retira 2>&1)"
prova retira-tira-o-rastreado '[ ! -e "$P8/docs/_meta/telemetry/$VELHO" ] && [ "$(gt "$P8" status --porcelain)" = "D  docs/_meta/telemetry/$VELHO" ] && printf "%s" "$out" | grep -q "1 arquivo(s) retirado(s)"'
prova retira-nao-commita '[ "$(gt "$P8" log -1 --format=%s)" != "" ] && ! gt "$P8" diff --cached --quiet'

# 9. duas máquinas no mesmo remoto: união sem perda; o leitor busca e materializa
R9="$TMP/r9.git"; remoto "$R9"; A9="$TMP/a9"; projeto_git "$A9" "$R9"
B9="$TMP/b9"; git clone -q "$R9" "$B9" 2>/dev/null
casa_com_lote "$B9" 20260905-100000-eeee5555 eeee5555-sessao-e 20260905-120000
LOTEB="20260905-100000-eeee5555--reported-20260905-120000.tsv"
bash "$TREF" "$A9" sync --sem-rede >/dev/null 2>&1
bash "$TREF" "$B9" sync --sem-rede >/dev/null 2>&1
prova sem-rede-nao-envia '[ -z "$(git --git-dir="$R9" for-each-ref "$REF")" ] && bash "$TREF" "$A9" estado | grep -qx "enviado	nao"'
abre "$A9"; abre "$B9"
prova duas-maquinas-uniao-no-remoto '[ "$(git --git-dir="$R9" ls-tree --name-only "$REF" | sort | tr "\n" " ")" = "$LOTE $LOTEB " ]'
abre "$A9"
prova primeira-maquina-recebe-a-outra '[ "$(naref "$A9")" = "$LOTE $LOTEB " ] && bash "$TREF" "$A9" estado | grep -qx "enviado	sim"'
C9="$TMP/c9"; git clone -q "$R9" "$C9" 2>/dev/null
prova clone-novo-nao-traz-a-referencia '[ -z "$(git -C "$C9" for-each-ref refs/keelson)" ] && bash "$TREF" "$C9" estado | grep -qx "enviado	sem-ref"'
bash "$TREF" "$C9" busca >/dev/null 2>&1
dm="$(bash "$TREF" "$C9" materializa --out "$TMP/mat9" 2>/dev/null)"
prova leitor-busca-e-materializa '[ "$(ls "$dm" | sort | tr "\n" " ")" = "$LOTE $LOTEB " ] && [ -z "$(gt "$C9" status --porcelain)" ]'
prova leitor-nao-grava-referencia-local '[ -z "$(git -C "$C9" for-each-ref "$REF")" ] && [ -n "$(git -C "$C9" for-each-ref refs/keelson/telemetry-origin)" ]'
prova pendentes-sem-out-le-a-referencia '[ -z "$(env -u KEELSON_SESSAO bash "$LG" "$A9" export --pendentes 2>&1)" ]'

# 9b. o que uma máquina apagou (provisório que virou lote) não renasce pela união
viva="$A9/thoughts/local/sessions/20260906-100000-ffff6666"; mkdir -p "$viva/ledger"
printf 'sessao: ffff6666-sessao-f\niniciada: 2026-09-06T10:00:00-0300\nestado: ativa\nslugs: s1\n' > "$viva/session.meta"
evento "$viva/ledger/20260906-110000-gate-code-reviewer.md" "2026-09-06T11:00:00-0300"
abre "$A9" ffff6666-sessao-f
prova provisorio-entra 'naref "$A9" | grep -q "20260906-100000-ffff6666--ativos.tsv"'
abre "$B9"
prova provisorio-de-outra-maquina-sobrevive 'git --git-dir="$R9" ls-tree --name-only "$REF" | grep -q "20260906-100000-ffff6666--ativos.tsv"'
abre "$A9" ffff6666-sessao-f; n9="$(git --git-dir="$R9" rev-list --count "$REF")"; abre "$B9"; abre "$A9" ffff6666-sessao-f
prova maquinas-em-dia-nao-criam-commit '[ "$(git --git-dir="$R9" rev-list --count "$REF")" = "$n9" ]'
mkdir -p "$viva/ledger/reported-20260906-130000" && mv "$viva/ledger/20260906-110000-gate-code-reviewer.md" "$viva/ledger/reported-20260906-130000/"
abre "$A9" ffff6666-sessao-f
prova provisorio-sai-quando-vira-lote '! naref "$A9" | grep -q -- "--ativos.tsv" && naref "$A9" | grep -q "20260906-100000-ffff6666--reported-20260906-130000.tsv"'
abre "$B9"
prova apagado-nao-renasce-na-outra-maquina '! naref "$B9" | grep -q -- "--ativos.tsv" && ! git --git-dir="$R9" ls-tree --name-only "$REF" | grep -q -- "--ativos.tsv"'

# 10. pre-push do projeto não roda; assinatura obrigatória e falta de identidade não impedem
R10="$TMP/r10.git"; remoto "$R10"; P10="$TMP/p10"; projeto_git "$P10" "$R10"
printf '#!/bin/sh\necho rodou > "%s/prepush.rodou"\nexit 1\n' "$TMP" > "$P10/.git/hooks/pre-push"; chmod +x "$P10/.git/hooks/pre-push"
git -C "$P10" config commit.gpgsign true; git -C "$P10" config gpg.program false
abre "$P10"
prova pre-push-do-projeto-nao-roda '[ ! -e "$TMP/prepush.rodou" ] && [ -n "$(git --git-dir="$R10" for-each-ref "$REF")" ]'
prova assinatura-obrigatoria-nao-impede '[ "$(naref "$P10")" = "$LOTE " ]'

# 11. remoto fora do ar: o commit fica local; a execução seguinte envia
R11="$TMP/r11.git"; remoto "$R11"; P11="$TMP/p11"; projeto_git "$P11" "$R11"
mv "$R11" "$R11.fora"
abre "$P11"
prova remoto-fora-grava-local '[ "$st" -eq 0 ] && [ "$(naref "$P11")" = "$LOTE " ] && bash "$TREF" "$P11" estado | grep -qx "enviado	nao"'
out="$(bash "$TREF" "$P11" sync 2>&1)"
prova remoto-fora-declara 'printf "%s" "$out" | grep -q "pendente de envio"'
mv "$R11.fora" "$R11"
abre "$P11"
prova remoto-de-volta-envia '[ -n "$(git --git-dir="$R11" for-each-ref "$REF")" ] && bash "$TREF" "$P11" estado | grep -qx "enviado	sim"'

# 12. chave desligada: nada exportado; a mudança de estado é registrada uma vez
R12="$TMP/r12.git"; remoto "$R12"; P12="$TMP/p12"; projeto_git "$P12" "$R12"
git -C "$P12" config user.name "Dev Local"; git -C "$P12" config user.email dev@local.invalid
printf '{"docsRoot": "docs", "telemetry": {"export": false}}\n' > "$P12/keelson.config.json"
abre "$P12"
CH="$(naref "$P12")"
prova desligada-so-o-marcador 'case "$CH" in chave--desligada-*.chave.tsv\ ) true ;; *) false ;; esac'
prova desligada-marcador-local 'git -C "$P12" show "$REF:${CH% }" | awk -F"\t" "NR == 3 && \$2 == \"desligada\" && \$3 == \"Dev Local\" && \$4 == \"dev@local.invalid\" && \$5 == \"local\" && \$6 == \"\" { a = 1 } END { exit !a }"'
prova desligada-marcador-enviado '[ -n "$(git --git-dir="$R12" for-each-ref "$REF")" ]'
n1="$(ncommits "$P12")"; abre "$P12"
prova desligada-registra-uma-vez '[ "$(ncommits "$P12")" = "$n1" ]'
prova desligada-pendentes-declara 'env -u KEELSON_SESSAO bash "$LG" "$P12" export --pendentes 2>&1 | grep -q "desligada na ficha"'
printf '{"docsRoot": "docs"}\n' > "$P12/keelson.config.json"
abre "$P12"
prova religada-registra-e-exporta 'naref "$P12" | grep -q "chave--ligada-" && naref "$P12" | grep -q "$LOTE"'
printf '{"docsRoot": "docs", "telemetry": {"export": false}}\n' > "$P12/keelson.config.json"
gt "$P12" -c user.name="Quem Commitou" -c user.email=quem@commit.invalid commit -q -am "desliga"
abre "$P12"
prova desligada-de-novo-por-commit 'f="$(git -C "$P12" ls-tree --name-only "$REF" | grep "chave--desligada-" | grep -v -- "-20")"; [ -n "$f" ] && git -C "$P12" show "$REF:$f" | awk -F"\t" "NR == 3 && \$3 == \"Quem Commitou\" && \$5 == \"commit\" && length(\$6) == 40 { a = 1 } END { exit !a }"'

# 13. Stop: roda uma vez e respeita o intervalo; a abertura de sessão roda sempre
R13="$TMP/r13.git"; remoto "$R13"; P13="$TMP/p13"; projeto_git "$P13" "$R13"
roda "{\"hook_event_name\": \"Stop\", \"cwd\": \"$P13\", \"session_id\": \"cccc3333-sessao-nova\"}" --sync "$HSTOP"
prova stop-sincroniza '[ "$(naref "$P13")" = "$LOTE " ] && [ "$st" -eq 0 ] && [ ! -s "$TMP/out" ]'
casa_com_lote "$P13" 20260907-100000-99990000 99990000-sessao-g 20260907-120000
roda "{\"hook_event_name\": \"Stop\", \"cwd\": \"$P13\", \"session_id\": \"cccc3333-sessao-nova\"}" --sync "$HSTOP"
prova stop-respeita-o-intervalo '[ "$(naref "$P13")" = "$LOTE " ]'
abre "$P13"
prova abertura-ignora-o-intervalo 'naref "$P13" | grep -q "20260907-100000-99990000--reported-20260907-120000.tsv"'

# 14. projeto em subpasta do repositório grava na subpasta da referência
R14="$TMP/r14.git"; remoto "$R14"; G14="$TMP/g14"; git clone -q "$R14" "$G14" 2>/dev/null
projeto "$G14/apps/um"; printf 'thoughts/\n' > "$G14/.gitignore"
gt "$G14" checkout -q -b main 2>/dev/null; gt "$G14" add -A && gt "$G14" commit -q -m base
abre "$G14/apps/um"
prova subpasta-na-referencia '[ "$(naref "$G14")" = "apps/um/$LOTE " ]'
dm="$(bash "$TREF" "$G14/apps/um" materializa --out "$TMP/mat14" 2>/dev/null)"
prova subpasta-materializa-a-do-projeto '[ "$(ls "$dm")" = "$LOTE" ]'

# 15. execução concorrente: quem chega depois não faz nada
R15="$TMP/r15.git"; remoto "$R15"; P15="$TMP/p15"; projeto_git "$P15" "$R15"
mkdir -p "$P15/.git/keelson-telemetry/lock"
out="$(bash "$TREF" "$P15" sync 2>&1)"
prova trava-segura-a-segunda-execucao 'printf "%s" "$out" | grep -q "outra execução em curso" && [ -z "$(naref "$P15")" ]'
# trava de execução morta (10+ min) é tomada
touch -t 202001010000 "$P15/.git/keelson-telemetry/lock"
out="$(bash "$TREF" "$P15" sync --sem-rede 2>&1)"
prova trava-morta-e-tomada '[ "$(naref "$P15")" = "$LOTE " ] && [ ! -d "$P15/.git/keelson-telemetry/lock" ]'

# 16. payload ilegível ou cwd inexistente → exit 0 em silêncio
roda 'isto nao e json' --sync
prova payload-ilegivel '[ "$st" -eq 0 ] && [ ! -s "$TMP/out" ]'
roda "{\"source\": \"startup\", \"cwd\": \"$TMP/nao-existe\"}" --sync
prova cwd-inexistente '[ "$st" -eq 0 ] && [ ! -s "$TMP/out" ]'

# 17. sem --sync: o hook volta já e a sincronização termina em segundo plano
roda "{\"source\": \"startup\", \"cwd\": \"$P15\", \"session_id\": \"cccc3333-sessao-nova\"}"
prova segundo-plano-silencio '[ "$st" -eq 0 ] && [ ! -s "$TMP/out" ]'
i=0; while [ -z "$(git --git-dir="$R15" for-each-ref "$REF")" ] && [ "$i" -lt 150 ]; do sleep 0.1; i=$((i + 1)); done
prova segundo-plano-grava-e-envia '[ -n "$(git --git-dir="$R15" for-each-ref "$REF")" ]'
i=0; while [ -d "$P15/.git/keelson-telemetry/lock" ] && [ "$i" -lt 100 ]; do sleep 0.1; i=$((i + 1)); done

# 18. textos sob chave (4.539): `exportTexts: false` exporta os eventos e registra a mudança uma vez
R18="$TMP/r18.git"; remoto "$R18"; P18="$TMP/p18"; projeto_git "$P18" "$R18"
git -C "$P18" config user.name "Dev Local"; git -C "$P18" config user.email dev@local.invalid
abre "$P18"
printf '{"docsRoot": "docs", "telemetry": {"exportTexts": false}}\n' > "$P18/keelson.config.json"
abre "$P18"
prova sem-texto-exporta-e-marca 'naref "$P18" | grep -q "$LOTE" && naref "$P18" | grep -q "chave--sem-texto-"'
prova sem-texto-marcador 'f="$(git -C "$P18" ls-tree --name-only "$REF" | grep "chave--sem-texto-")"; git -C "$P18" show "$REF:$f" | awk -F"\t" "NR == 3 && \$2 == \"sem-texto\" && \$5 == \"local\" { a = 1 } END { exit !a }"'
n1="$(ncommits "$P18")"; abre "$P18"
prova sem-texto-registra-uma-vez '[ "$(ncommits "$P18")" = "$n1" ]'
printf '{"docsRoot": "docs"}\n' > "$P18/keelson.config.json"
abre "$P18"
prova sem-texto-religa-registra 'naref "$P18" | grep -q "chave--ligada-"'
# migração: `export: false` legado segue "tudo desligado" mesmo com a chave nova ao lado
R19="$TMP/r19.git"; remoto "$R19"; P19="$TMP/p19"; projeto_git "$P19" "$R19"
printf '{"docsRoot": "docs", "telemetry": {"export": false, "exportTexts": true}}\n' > "$P19/keelson.config.json"
abre "$P19"
prova legado-false-segue-tudo-desligado '! naref "$P19" | grep -q "$LOTE" && naref "$P19" | grep -q "chave--desligada-"'

echo "---"
if [ "$fail" -gt 0 ]; then
  echo "telemetry-export: $fail de $total casos falharam"
  exit 1
fi
echo "telemetry-export: $total casos verdes"
exit 0
