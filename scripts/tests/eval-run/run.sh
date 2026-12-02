#!/usr/bin/env bash
# run.sh — suíte determinística do scripts/eval-run.sh (decisão 4.304).
# Nenhuma chamada de LLM: o fake-executor.sh simula execução e juiz por marcadores.
# Cenários: (1) A bom × B mau + plant detectável → veredito A, rodada válida;
# (2) plant camuflado aprovado → RODADA INVÁLIDA exit 3 (controle positivo da suíte);
# (3) braço com variância intra-braço → HOLD; (4) usos inválidos → exit 2 — inclusive
# `--runs 0` e fonte `git:` em caso sem `regua:` declarada (4.377); (5) --results relativo;
# (6) juiz sem veredito → HOLD por falha de infra, rótulo distinto de variância (4.377);
# (7) fonte `git:` com `regua:` + âncoras declaradas no caso, extraída de um repo git
# temporário — cabeçalho e rodapé com marcas más/plant provam que o recorte não vaza;
# (7c, 4.505) `regua_secoes:` traz uma seção nomeada do mesmo arquivo para antes do intervalo;
# seção ausente no ref é AVISO;
# (8) âncora declarada ausente ou fora de ordem → exit 2 antes de executar (4.379);
# (9–15, 4.389) falha de infra nunca vira evidência: executor com exit≠0, sem deck ou
# estourando --timeout → amostra INVALIDA (HOLD infra, juiz não roda); juiz conflitante →
# INVALIDO (eco da instrução descontado); JSON inválido → veredito pelo deck, custo "nao
# medido"; colisão de timestamp → sufixo; caminhos com espaço; isolamento entre braços.
# (17) plant por saída congelada `deck:<dir>`: executor não roda no plant, graders julgam o
# deck; deck aprovado → exit 3; deck inexistente/sem .md ou usado como --arm → exit 2.
# (20, 4.503) --results sob diretório com AGENTS.md/CLAUDE.md → AVISO; sumário traz a versão
# do plugin keelson lida da CLI, ou "nao medido" com motivo.
# (19) censo estático de evals/: a mesma regra provada sobre os casos reais, sem rodar nada.
# (18, 4.499) caso com `regua:` sem arms/REGUA-MINIMA.md nem dispensa motivada → exit 2;
# listado em regua-minima-pendentes.txt → AVISO e a rodada segue.
# Saídas congeladas em expected/ (linha "resultados:" normalizada — carrega timestamp).
set -u
# git herdado de contexto de hook (pre-commit exporta GIT_INDEX_FILE etc.) aponta para
# OUTRO repo — neutralizar antes de qualquer git nos repos sintéticos (4.383)
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_PREFIX
cd "$(dirname "$0")" || exit 1

RUNNER="../../eval-run.sh"
RUNNER_ABS="$(cd ../.. && pwd)/eval-run.sh"
HERE="$PWD"
EXEC="$PWD/fake-executor.sh"
fail=0
ok()  { echo "  ok: $*"; }
bad() { echo "  FALHA: $*" >&2; fail=1; }

bash -n "$RUNNER" 2>/dev/null && ok "bash -n eval-run.sh" || bad "bash -n eval-run.sh"
[ -x "$RUNNER" ] && ok "bit +x do eval-run.sh" || bad "eval-run.sh sem bit +x (4.180/4.195)"
[ -x "$EXEC" ] || chmod +x "$EXEC"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
norm() { grep -v '^- resultados:'; }

# --- cenário 1: A bom × B mau + plant detectável → exit 0, veredito A nos eixos ---
export FAKE_STATE="$TMP/s1"; mkdir -p "$FAKE_STATE"
out="$("$RUNNER" case --arm A=file:reguas/regua-boa.md --arm B=file:reguas/regua-ma.md \
  --plant file:reguas/regua-plant.md --runs 2 --executor "$EXEC" --results "$TMP/r1" 2>&1)"
rc=$?
if [ $rc -eq 0 ]; then ok "cenário 1 exit 0"; else bad "cenário 1 exit $rc (esperado 0)"; fi
printf '%s\n' "$out" | norm > "$TMP/got1"
if diff -u expected/cenario1.txt "$TMP/got1" >/dev/null 2>&1; then ok "cenário 1 saída congelada"
else bad "cenário 1 diverge do expected"; diff -u expected/cenario1.txt "$TMP/got1" >&2 || true; fi

# --- cenário 2: plant camuflado aprovado → RODADA INVÁLIDA, exit 3 ---
export FAKE_STATE="$TMP/s2"; mkdir -p "$FAKE_STATE"
out="$("$RUNNER" case --arm A=file:reguas/regua-boa.md --arm B=file:reguas/regua-ma.md \
  --plant file:reguas/regua-plant-camuflada.md --runs 2 --executor "$EXEC" --results "$TMP/r2" 2>&1)"
rc=$?
if [ $rc -eq 3 ]; then ok "cenário 2 exit 3"; else bad "cenário 2 exit $rc (esperado 3)"; fi
if printf '%s\n' "$out" | grep -q "RODADA INVÁLIDA"; then ok "cenário 2 acusa rodada inválida"
else bad "cenário 2 sem a linha RODADA INVÁLIDA"; fi

# --- cenário 3: variância intra-braço → HOLD, exit 0 ---
export FAKE_STATE="$TMP/s3"; mkdir -p "$FAKE_STATE"
out="$("$RUNNER" case --arm A=file:reguas/regua-varia.md --arm B=file:reguas/regua-boa.md \
  --runs 2 --executor "$EXEC" --results "$TMP/r3" 2>&1)"
rc=$?
if [ $rc -eq 0 ]; then ok "cenário 3 exit 0"; else bad "cenário 3 exit $rc (esperado 0)"; fi
printf '%s\n' "$out" | norm > "$TMP/got3"
if diff -u expected/cenario3.txt "$TMP/got3" >/dev/null 2>&1; then ok "cenário 3 saída congelada (HOLD)"
else bad "cenário 3 diverge do expected"; diff -u expected/cenario3.txt "$TMP/got3" >&2 || true; fi

# --- cenário 5 (regressão do bug de caminho relativo): --results relativo deve
# --- produzir os mesmos vereditos — o prompt do juiz era lido após o cd e sumia ---
export FAKE_STATE="$TMP/s5"; mkdir -p "$FAKE_STATE"
rm -rf rel-out
out="$("$RUNNER" case --arm A=file:reguas/regua-boa.md --arm B=file:reguas/regua-ma.md \
  --runs 1 --executor "$EXEC" --results rel-out 2>&1)"
rc=$?
rm -rf rel-out
if [ $rc -eq 0 ] && printf '%s\n' "$out" | grep -q "eixo-um: A=PASS · B=FAIL → A"; then
  ok "cenário 5 --results relativo mantém o veredito"
else bad "cenário 5: veredito errado com --results relativo (exit $rc)"; printf '%s\n' "$out" >&2; fi

# --- cenário 6: juiz sem veredito (INVALIDO) → HOLD por falha de infra, exit 0 (4.377) ---
export FAKE_STATE="$TMP/s6"; mkdir -p "$FAKE_STATE"
out="$("$RUNNER" case --arm A=file:reguas/regua-juiz-mudo.md --arm B=file:reguas/regua-boa.md \
  --runs 2 --executor "$EXEC" --results "$TMP/r6" 2>&1)"
rc=$?
if [ $rc -eq 0 ]; then ok "cenário 6 exit 0"; else bad "cenário 6 exit $rc (esperado 0)"; fi
printf '%s\n' "$out" | norm > "$TMP/got6"
if diff -u expected/cenario6.txt "$TMP/got6" >/dev/null 2>&1; then ok "cenário 6 saída congelada (HOLD de infra ≠ variância)"
else bad "cenário 6 diverge do expected"; diff -u expected/cenario6.txt "$TMP/got6" >&2 || true; fi

# --- cenário 7: fonte git: com regua/âncoras declaradas no caso (4.377) ---
GR="$TMP/gitrepo"; mkdir -p "$GR"
( cd "$GR" && { git init -q -b main 2>/dev/null || { git init -q; git checkout -qb main; }; } )
cat > "$GR/regua-ancoras.md" <<'EOR'
# Cabeçalho que NÃO deve entrar na régua. MARCA-MA
## Regua
Régua sintética boa vinda do git. MARCA-BOA
## Fim
Rodapé que não deve entrar. MARCA-PLANT
EOR
( cd "$GR" && git add -A && git -c user.email=t@t -c user.name=t commit -q -m regua )
export FAKE_STATE="$TMP/s7"; mkdir -p "$FAKE_STATE"
out="$( cd "$GR" && "$RUNNER_ABS" "$HERE/case-git" --arm A=git:HEAD --arm B="file:$HERE/reguas/regua-ma.md" \
  --runs 1 --executor "$EXEC" --results "$TMP/r7" 2>&1 )"
rc=$?
if [ $rc -eq 0 ] && printf '%s\n' "$out" | grep -q "eixo-um: A=PASS · B=FAIL → A"; then
  ok "cenário 7 fonte git: extraída pela regua declarada no caso"
else bad "cenário 7: fonte git: com regua declarada falhou (exit $rc)"; printf '%s\n' "$out" >&2; fi
got7="$(cat "$TMP"/r7/*/run/A-r1/REGUA.md 2>/dev/null)"
if [ "$got7" = "## Regua
Régua sintética boa vinda do git. MARCA-BOA" ]; then ok "cenário 7 recorte entre âncoras exato (sem cabeçalho/rodapé)"
else bad "cenário 7: recorte divergente: [$got7]"; fi

# --- cenário 7b: regua_anexos (4.405) — anexo do mesmo ref entra depois da régua; ausente é AVISO;
# nome começando por 't' + espaço após a vírgula: BSD sed com [ \t] comia o 't' (caso real, 4.407) ---
GRA="$TMP/gitrepo-anexo"; mkdir -p "$GRA"
( cd "$GRA" && { git init -q -b main 2>/dev/null || { git init -q; git checkout -qb main; }; } )
cp "$GR/regua-ancoras.md" "$GRA/regua-ancoras.md"
printf '# Anexo canonico\nEsqueleto vindo do anexo. MARCA-BOA\n' > "$GRA/tpl-anexo.md"
( cd "$GRA" && git add -A && git -c user.email=t@t -c user.name=t commit -q -m regua )
export FAKE_STATE="$TMP/s7b"; mkdir -p "$FAKE_STATE"
out="$( cd "$GRA" && "$RUNNER_ABS" "$HERE/case-git-anexo" --arm A=git:HEAD --arm B="file:$HERE/reguas/regua-ma.md" \
  --runs 1 --executor "$EXEC" --results "$TMP/r7b" 2>&1 )"
rc=$?
got7b="$(cat "$TMP"/r7b/*/run/A-r1/REGUA.md 2>/dev/null)"
if [ $rc -eq 0 ] && [ "$got7b" = "## Regua
Régua sintética boa vinda do git. MARCA-BOA

---
<!-- anexo da régua: tpl-anexo.md -->
# Anexo canonico
Esqueleto vindo do anexo. MARCA-BOA" ]; then ok "cenário 7b regua_anexos: anexo do mesmo ref concatenado após a régua"
else bad "cenário 7b: anexo não concatenado (exit $rc): [$got7b]"; printf '%s\n' "$out" >&2; fi
if printf '%s\n' "$out" | grep -q "AVISO: anexo da régua ausente em HEAD: nao-existe.md"; then
  ok "cenário 7b anexo ausente no ref → AVISO, braço segue"
else bad "cenário 7b: anexo ausente não avisou"; printf '%s\n' "$out" >&2; fi

# --- cenário 7c: regua_secoes (4.505) — seção nomeada do mesmo arquivo entra antes do intervalo ---
GRS="$TMP/gitrepo-secao"; mkdir -p "$GRS"
( cd "$GRS" && { git init -q -b main 2>/dev/null || { git init -q; git checkout -qb main; }; } )
cat > "$GRS/regua-ancoras.md" <<'EOR'
# Cabeçalho que NÃO deve entrar na régua. MARCA-MA
## Gotchas
- Fato de ambiente que o leitor recebe junto das etapas. MARCA-BOA
## Etapa zero que NÃO deve entrar. MARCA-PLANT
## Regua
Régua sintética boa vinda do git. MARCA-BOA
## Fim
Rodapé que não deve entrar. MARCA-PLANT
EOR
( cd "$GRS" && git add -A && git -c user.email=t@t -c user.name=t commit -q -m regua )
export FAKE_STATE="$TMP/s7c"; mkdir -p "$FAKE_STATE"
out="$( cd "$GRS" && "$RUNNER_ABS" "$HERE/case-git-secao" --arm A=git:HEAD --arm B="file:$HERE/reguas/regua-ma.md" \
  --runs 1 --executor "$EXEC" --results "$TMP/r7c" 2>&1 )"
rc=$?
got7c="$(cat "$TMP"/r7c/*/run/A-r1/REGUA.md 2>/dev/null)"
if [ $rc -eq 0 ] && [ "$got7c" = "## Gotchas
- Fato de ambiente que o leitor recebe junto das etapas. MARCA-BOA

## Regua
Régua sintética boa vinda do git. MARCA-BOA" ]; then ok "cenário 7c regua_secoes: seção vai do heading ao próximo '## ' e entra antes do intervalo"
else bad "cenário 7c: seção mal extraída (exit $rc): [$got7c]"; printf '%s\n' "$out" >&2; fi
if printf '%s\n' "$out" | grep -q "AVISO: seção da régua ausente em HEAD: '## Nao existe'"; then
  ok "cenário 7c seção ausente no ref → AVISO, braço segue"
else bad "cenário 7c: seção ausente não avisou"; printf '%s\n' "$out" >&2; fi

# --- cenário 8: âncoras declaradas ausentes ou fora de ordem → exit 2 ANTES de executar (4.379) ---
GR8="$TMP/gitrepo-ancoras"; mkdir -p "$GR8"
( cd "$GR8" && { git init -q -b main 2>/dev/null || { git init -q; git checkout -qb main; }; } )
printf '## Regua\nRégua boa. MARCA-BOA\n## Outra secao sem a ancora Fim\nTrecho que vazaria. MARCA-MA\n' > "$GR8/regua-ancoras.md"
( cd "$GR8" && git add -A && git -c user.email=t@t -c user.name=t commit -q -m regua )
( cd "$GR8" && "$RUNNER_ABS" "$HERE/case-git" --arm A=git:HEAD --arm B="file:$HERE/reguas/regua-ma.md" \
  --runs 1 --executor "$EXEC" --results "$TMP/r8a" >"$TMP/o8" 2>&1 ); rc=$?; grep -q "âncora" "$TMP/o8" || rc=99  # exit 2 pelo motivo certo
[ $rc -eq 2 ] && ok "cenário 8 regua_fim ausente → exit 2 (nunca régua maior)" || bad "cenário 8: regua_fim ausente saiu $rc (esperado 2)"
[ -d "$TMP/r8a" ] && bad "cenário 8: executou braço com âncora ausente" || ok "cenário 8 nada executado com âncora ausente"
printf '## Fim\n## Regua\nRégua boa. MARCA-BOA\n' > "$GR8/regua-ancoras.md"
( cd "$GR8" && git add -A && git -c user.email=t@t -c user.name=t commit -q -m ordem )
( cd "$GR8" && "$RUNNER_ABS" "$HERE/case-git" --arm A=git:HEAD --arm B="file:$HERE/reguas/regua-ma.md" \
  --runs 1 --executor "$EXEC" --results "$TMP/r8b" >"$TMP/o8" 2>&1 ); rc=$?; grep -q "âncora" "$TMP/o8" || rc=99  # exit 2 pelo motivo certo
[ $rc -eq 2 ] && ok "cenário 8 regua_fim antes do início → exit 2" || bad "cenário 8: fim antes do início saiu $rc (esperado 2)"
printf 'sem a ancora de inicio\n## Fim\n' > "$GR8/regua-ancoras.md"
( cd "$GR8" && git add -A && git -c user.email=t@t -c user.name=t commit -q -m inicio )
( cd "$GR8" && "$RUNNER_ABS" "$HERE/case-git" --arm A=git:HEAD --arm B="file:$HERE/reguas/regua-ma.md" \
  --runs 1 --executor "$EXEC" --results "$TMP/r8c" >"$TMP/o8" 2>&1 ); rc=$?; grep -q "âncora" "$TMP/o8" || rc=99  # exit 2 pelo motivo certo
[ $rc -eq 2 ] && ok "cenário 8 regua_inicio ausente → exit 2" || bad "cenário 8: início ausente saiu $rc (esperado 2)"

# --- cenário 9 (4.389): executor que FALHA (exit 1) mesmo tendo escrito deck → amostra
# --- INVALIDA, HOLD por infra — o juiz nunca vê o deck de uma execução falha ---
export FAKE_STATE="$TMP/s9"; mkdir -p "$FAKE_STATE"
out="$("$RUNNER" case --arm A=file:reguas/regua-crash.md --arm B=file:reguas/regua-boa.md \
  --runs 1 --executor "$EXEC" --results "$TMP/r9" 2>&1)"
rc=$?
if [ $rc -eq 0 ] && printf '%s\n' "$out" | grep -q "eixo-um: A=INVALIDO · B=PASS → HOLD (sem veredito válido"; then ok "cenário 9 executor com exit≠0 → amostra INVALIDA (HOLD infra)"
else bad "cenário 9: executor falho não virou INVALIDO (exit $rc)"; printf '%s\n' "$out" >&2; fi
find "$TMP/r9" -path '*/run/A-r1/infra.txt' | grep -q . && ok "cenário 9 motivo em infra.txt" || bad "cenário 9 sem infra.txt"
find "$TMP/r9" -path '*/run/A-r1/judge-eixo-um/raw.json' | grep -q . && bad "cenário 9: juiz rodou sobre execução falha" || ok "cenário 9 juiz não rodou sobre a amostra inválida"
printf '%s\n' "$out" | grep -q "amostra INVALIDA" && ok "cenário 9 aviso em stderr" || bad "cenário 9 sem aviso"

# --- cenário 10: executor "bem-sucedido" sem deck → INVALIDA (deck vazio nunca é PASS) ---
export FAKE_STATE="$TMP/s10"; mkdir -p "$FAKE_STATE"
out="$("$RUNNER" case --arm A=file:reguas/regua-vazia.md --arm B=file:reguas/regua-boa.md \
  --runs 1 --executor "$EXEC" --results "$TMP/r10" 2>&1)"
rc=$?
if [ $rc -eq 0 ] && printf '%s\n' "$out" | grep -q "sem-defeito: A=INVALIDO · B=PASS → HOLD (sem veredito válido"; then ok "cenário 10 execução sem deck → INVALIDA (juiz não aprova o vazio)"
else bad "cenário 10: execução sem deck não virou INVALIDO (exit $rc)"; printf '%s\n' "$out" >&2; fi

# --- cenário 11: executor travado → --timeout mata e a amostra é INVALIDA; a rodada termina ---
export FAKE_STATE="$TMP/s11"; mkdir -p "$FAKE_STATE"
t0="$(date +%s)"
out="$("$RUNNER" case --arm A=file:reguas/regua-lenta.md --arm B=file:reguas/regua-boa.md \
  --runs 1 --timeout 2 --executor "$EXEC" --results "$TMP/r11" 2>&1)"
rc=$?
dt=$(( $(date +%s) - t0 ))
if [ $rc -eq 0 ] && printf '%s\n' "$out" | grep -q "estourou o teto de 2s" && printf '%s\n' "$out" | grep -q "eixo-um: A=INVALIDO"; then ok "cenário 11 timeout mata o executor → INVALIDA"
else bad "cenário 11: timeout não acusado (exit $rc)"; printf '%s\n' "$out" >&2; fi
[ "$dt" -lt 20 ] && ok "cenário 11 rodada terminou em ${dt}s (executor dormia 30s)" || bad "cenário 11: rodada levou ${dt}s — o teto não matou o executor"
"$RUNNER" case --arm A=file:reguas/regua-boa.md --arm B=file:reguas/regua-ma.md --timeout 0 --executor "$EXEC" --results "$TMP/r11b" >/dev/null 2>&1
[ $? -eq 2 ] && ok "cenário 11 --timeout 0 → exit 2" || bad "cenário 11: --timeout 0 aceito"

# --- cenário 12: juiz conflitante (PASS e FAIL em linhas distintas) → INVALIDO; eco da instrução não conta ---
export FAKE_STATE="$TMP/s12"; mkdir -p "$FAKE_STATE"
out="$("$RUNNER" case --arm A=file:reguas/regua-juiz-conflito.md --arm B=file:reguas/regua-juiz-eco.md \
  --runs 1 --executor "$EXEC" --results "$TMP/r12" 2>&1)"
rc=$?
if [ $rc -eq 0 ] && printf '%s\n' "$out" | grep -q "eixo-um: A=INVALIDO · B=PASS → HOLD (sem veredito válido"; then ok "cenário 12 juiz conflitante → INVALIDO; eco da instrução → conclusão vale"
else bad "cenário 12: conflito/eco do juiz mal lidos (exit $rc)"; printf '%s\n' "$out" >&2; fi

# --- cenário 13: JSON inválido do executor com deck íntegro → veredito segue, telemetria degrada ---
export FAKE_STATE="$TMP/s13"; mkdir -p "$FAKE_STATE"
out="$("$RUNNER" case --arm A=file:reguas/regua-json-quebrado.md --arm B=file:reguas/regua-ma.md \
  --runs 1 --executor "$EXEC" --results "$TMP/r13" 2>&1)"
rc=$?
if [ $rc -eq 0 ] && printf '%s\n' "$out" | grep -q "eixo-um: A=PASS · B=FAIL → A" && printf '%s\n' "$out" | grep -q "custo: nao medido (3 de 4 chamadas com campo)"; then ok "cenário 13 JSON inválido: veredito pelo deck, custo declarado não medido"
else bad "cenário 13: JSON inválido mal tratado (exit $rc)"; printf '%s\n' "$out" >&2; fi

# --- cenário 14: mesmo timestamp duas vezes → diretórios distintos, agg nunca soma ---
export FAKE_STATE="$TMP/s14"; mkdir -p "$FAKE_STATE"
EVAL_RUN_TS=20260907-120000 "$RUNNER" case --arm A=file:reguas/regua-boa.md --arm B=file:reguas/regua-ma.md \
  --runs 1 --executor "$EXEC" --results "$TMP/r14" >/dev/null 2>&1
out="$(EVAL_RUN_TS=20260907-120000 "$RUNNER" case --arm A=file:reguas/regua-boa.md --arm B=file:reguas/regua-ma.md \
  --runs 1 --executor "$EXEC" --results "$TMP/r14" 2>&1)"
if [ -d "$TMP/r14/20260907-120000" ] && [ -d "$TMP/r14/20260907-120000-2" ] && [ "$(wc -l < "$TMP/r14/20260907-120000-2/agg/eixo-um.A" | tr -d ' ')" = "1" ] \
   && printf '%s\n' "$out" | grep -q "resultados: $TMP/r14/20260907-120000-2"; then ok "cenário 14 colisão de timestamp → sufixo -2, agg isolado"
else bad "cenário 14: rodadas no mesmo segundo se misturaram"; ls "$TMP/r14" >&2; fi

# --- cenário 15: caminhos com espaço (caso e --results) e isolamento entre braços/runs ---
CS="$TMP/caso com espaco"; cp -R case "$CS"
export FAKE_STATE="$TMP/s15"; mkdir -p "$FAKE_STATE"
out="$("$RUNNER" "$CS" --arm A=file:reguas/regua-lista-a.md --arm B=file:reguas/regua-lista-b.md \
  --runs 2 --executor "$EXEC" --results "$TMP/saida com espaco" 2>&1)"
rc=$?
if [ $rc -eq 0 ] && printf '%s\n' "$out" | grep -q "deck-presente: A=PASS · B=PASS" && printf '%s\n' "$out" | grep -q "sem-defeito: A=PASS · B=PASS"; then ok "cenário 15 caminhos com espaço: graders file_exists/regex/llm funcionam"
else bad "cenário 15: caminho com espaço quebrou a rodada (exit $rc)"; printf '%s\n' "$out" >&2; fi
dA="$(cat "$TMP/saida com espaco"/*/run/A-r1/deck/TASK-001-001-MARCA-LISTA-ALFA.md 2>/dev/null)"
dB2="$(cat "$TMP/saida com espaco"/*/run/B-r2/deck/TASK-001-001-MARCA-LISTA-BETA.md 2>/dev/null)"
if printf '%s' "$dA" | grep -q "VISTO-DECK:  *$" || printf '%s' "$dA" | grep -qv "BETA"; then :; fi
if ! printf '%s' "$dB2" | grep -q "ALFA" && ! printf '%s' "$dB2" | grep -q "rastro" && ! printf '%s' "$dA" | grep -q "BETA"; then ok "cenário 15 isolamento: braço/run não enxerga deck nem rastro de outro"
else bad "cenário 15: vazamento entre workspaces"; printf 'A: %s\nB2: %s\n' "$dA" "$dB2" >&2; fi
if [ "$(cat "$TMP/saida com espaco"/*/run/A-r1/REGUA.md)" != "$(cat "$TMP/saida com espaco"/*/run/B-r1/REGUA.md)" ]; then ok "cenário 15 cada braço recebe a própria régua"
else bad "cenário 15: réguas iguais nos dois braços"; fi

# --- cenário 16: frontmatter `tools:` → --allowedTools do executor; ausente → default ---
export FAKE_STATE="$TMP/s16"; mkdir -p "$FAKE_STATE"
CS16="$TMP/case-tools"; cp -R case "$CS16"
awk 'NR==1{print; print "tools: Read,Bash"; next} {print}' case/prompt.md > "$CS16/prompt.md"
export FAKE_ARGLOG="$TMP/args16.log"; : > "$FAKE_ARGLOG"
"$RUNNER" "$CS16" --arm A=file:reguas/regua-boa.md --arm B=file:reguas/regua-ma.md \
  --runs 1 --executor "$EXEC" --results "$TMP/r16" >/dev/null 2>&1
if grep -q -- "--allowedTools Read,Bash" "$FAKE_ARGLOG"; then ok "cenário 16 tools: do frontmatter chega ao executor"
else bad "cenário 16: --allowedTools Read,Bash não repassado"; cat "$FAKE_ARGLOG" >&2; fi
: > "$FAKE_ARGLOG"
"$RUNNER" case --arm A=file:reguas/regua-boa.md --arm B=file:reguas/regua-ma.md \
  --runs 1 --executor "$EXEC" --results "$TMP/r16b" >/dev/null 2>&1
if grep -q -- "--allowedTools Read,Write,Edit,Glob,Grep" "$FAKE_ARGLOG"; then ok "cenário 16 sem tools: default Read,Write,Edit,Glob,Grep"
else bad "cenário 16: default de --allowedTools mudou"; cat "$FAKE_ARGLOG" >&2; fi
# --judge-model (4.497): juiz com modelo próprio; sem a opção, o juiz acompanha o --model
: > "$FAKE_ARGLOG"
out="$("$RUNNER" case --arm A=file:reguas/regua-boa.md --arm B=file:reguas/regua-ma.md \
  --runs 1 --model M-EXEC --judge-model M-JUIZ --executor "$EXEC" --results "$TMP/r16c" 2>&1)"
if grep -- "--allowedTools Read,Write,Edit,Glob,Grep" "$FAKE_ARGLOG" | grep -q -- "--model M-EXEC" \
   && ! grep -- "--allowedTools Read,Write,Edit,Glob,Grep" "$FAKE_ARGLOG" | grep -q "M-JUIZ"; then ok "--judge-model: executor segue no --model"
else bad "--judge-model: executor não ficou no --model"; cat "$FAKE_ARGLOG" >&2; fi
if grep -- "--allowedTools Read --model" "$FAKE_ARGLOG" | grep -q -- "--model M-JUIZ" \
   && ! grep -- "--allowedTools Read --model" "$FAKE_ARGLOG" | grep -q "M-EXEC"; then ok "--judge-model: juiz roda no modelo do juiz"
else bad "--judge-model: juiz não recebeu o modelo próprio"; cat "$FAKE_ARGLOG" >&2; fi
if printf '%s\n' "$out" | grep -q "modelo: M-EXEC · juiz: M-JUIZ"; then ok "--judge-model: sumário registra os dois modelos"
else bad "--judge-model: sumário sem o modelo do juiz"; fi
: > "$FAKE_ARGLOG"
out="$("$RUNNER" case --arm A=file:reguas/regua-boa.md --arm B=file:reguas/regua-ma.md \
  --runs 1 --model M-EXEC --executor "$EXEC" --results "$TMP/r16d" 2>&1)"
if grep -- "--allowedTools Read --model" "$FAKE_ARGLOG" | grep -q -- "--model M-EXEC" \
   && ! printf '%s\n' "$out" | grep -q "juiz:"; then ok "sem --judge-model: juiz acompanha o --model, sumário inalterado"
else bad "sem --judge-model: default do juiz mudou"; cat "$FAKE_ARGLOG" >&2; fi
unset FAKE_ARGLOG

# --- cenário 17: plant por saída congelada (deck:<dir>) — o executor não roda no plant ---
export FAKE_STATE="$TMP/s17"; mkdir -p "$FAKE_STATE"
out="$("$RUNNER" case --arm A=file:reguas/regua-boa.md --arm B=file:reguas/regua-ma.md \
  --plant deck:decks/plant-ruim --runs 2 --executor "$EXEC" --results "$TMP/r17" 2>&1)"
rc=$?
if [ $rc -eq 0 ]; then ok "cenário 17 exit 0 (deck defeituoso reprovado)"; else bad "cenário 17 exit $rc (esperado 0)"; fi
if [ "$(printf '%s\n' "$out" | grep -c 'plant reprovado — grader detecta o defeito (ok)')" -eq 2 ]; then ok "cenário 17 os 2 eixos do expect reprovam o deck plantado"
else bad "cenário 17: eixos do plant não reprovaram"; printf '%s\n' "$out" >&2; fi
if printf '%s\n' "$out" | grep -q "plant=deck:decks/plant-ruim"; then ok "cenário 17 sumário registra a fonte deck:"
else bad "cenário 17: sumário sem a fonte deck:"; fi
ws17="$(find "$TMP/r17" -type d -name 'plant-r1' | head -1)"
if [ -n "$ws17" ] && [ -f "$ws17/deck/TASK-001-001-plant.md" ] && [ ! -e "$ws17/REGUA.md" ] && [ ! -e "$ws17/raw.json" ]; then ok "cenário 17 plant sem executor: deck copiado, sem REGUA.md nem raw.json no workspace"
else bad "cenário 17: workspace do plant não é o de deck congelado ($ws17)"; fi
if [ -f "$(find "$TMP/r17" -type d -name 'A-r1' | head -1)/raw.json" ]; then ok "cenário 17 braços de comparação seguem executando"
else bad "cenário 17: braço A sem raw.json"; fi
export FAKE_STATE="$TMP/s17b"; mkdir -p "$FAKE_STATE"
out="$("$RUNNER" case --arm A=file:reguas/regua-boa.md --arm B=file:reguas/regua-ma.md \
  --plant deck:decks/plant-camuflado --runs 2 --executor "$EXEC" --results "$TMP/r17b" 2>&1)"
rc=$?
if [ $rc -eq 3 ] && printf '%s\n' "$out" | grep -q "RODADA INVÁLIDA"; then ok "cenário 17 deck que os graders aprovam → RODADA INVÁLIDA, exit 3"
else bad "cenário 17: deck camuflado deu exit $rc (esperado 3 + RODADA INVÁLIDA)"; fi
"$RUNNER" case --arm A=file:reguas/regua-boa.md --arm B=file:reguas/regua-ma.md \
  --plant deck:decks/nao-existe --executor "$EXEC" --results "$TMP/r17c" >/dev/null 2>&1
[ $? -eq 2 ] && [ ! -e "$TMP/r17c" ] && ok "deck: inexistente → exit 2 antes de executar" || bad "deck: inexistente não deu exit 2 limpo"
"$RUNNER" case --arm A=file:reguas/regua-boa.md --arm B=file:reguas/regua-ma.md \
  --plant deck:decks/vazio --executor "$EXEC" --results "$TMP/r17d" >/dev/null 2>&1
[ $? -eq 2 ] && [ ! -e "$TMP/r17d" ] && ok "deck: sem .md → exit 2 antes de executar" || bad "deck: sem .md não deu exit 2 limpo"
"$RUNNER" case --arm A=deck:decks/plant-ruim --arm B=file:reguas/regua-ma.md \
  --executor "$EXEC" --results "$TMP/r17e" >/dev/null 2>&1
[ $? -eq 2 ] && ok "deck: como --arm → exit 2 (saída congelada não é braço)" || bad "deck: como --arm não deu exit 2"
# grader de arquivo citado no expect.txt olhando FORA de deck/ → recusa (FAIL seria vácuo)
cp -R case "$TMP/case17f"
printf -- '---\ntype: regex\npattern: QUALQUER\nmode: contains\npath: FORA.md\n---\n' > "$TMP/case17f/graders/fora-do-deck.md"
echo "fora-do-deck" >> "$TMP/case17f/plant/expect.txt"
"$RUNNER" "$TMP/case17f" --arm A=file:reguas/regua-boa.md --arm B=file:reguas/regua-ma.md \
  --plant deck:decks/plant-ruim --executor "$EXEC" --results "$TMP/r17f" >/dev/null 2>&1
[ $? -eq 2 ] && [ ! -e "$TMP/r17f" ] && ok "deck: com grader de arquivo fora de deck/ no expect → exit 2 (sem FAIL vácuo)" || bad "deck: com grader fora de deck/ não foi recusado"
"$RUNNER" "$TMP/case17f" --arm A=file:reguas/regua-boa.md --arm B=file:reguas/regua-ma.md \
  --plant file:reguas/regua-plant.md --runs 1 --executor "$EXEC" --results "$TMP/r17g" >/dev/null 2>&1
[ $? -ne 2 ] && ok "o mesmo caso com plant por régua não é recusado (a recusa é só do deck:)" || bad "plant por régua foi recusado pelo check do deck:"

# --- cenário 18 (4.499): caso com `regua:` nasce com braço mínimo ou dispensa motivada ---
C18="$TMP/evals18"; mkdir -p "$C18"
mk18() { # $1 nome → cópia de case-git SEM a dispensa
  cp -R case-git "$C18/$1"; grep -v '^regua_minima:' case-git/prompt.md > "$C18/$1/prompt.md"
}
run18() { # $1 nome $2 results → roda com braços file: (a checagem é do caso, não da fonte)
  "$RUNNER" "$C18/$1" --arm A=file:reguas/regua-boa.md --arm B=file:reguas/regua-ma.md \
    --runs 1 --executor "$EXEC" --results "$2" 2>&1
}
export FAKE_STATE="$TMP/s18"; mkdir -p "$FAKE_STATE"
mk18 novo
out="$(run18 novo "$TMP/r18a")"; rc=$?
if [ $rc -eq 2 ] && [ ! -e "$TMP/r18a" ] && printf '%s\n' "$out" | grep -q "arms/REGUA-MINIMA.md"; then ok "cenário 18 regua: sem braço mínimo nem dispensa → exit 2 antes de executar"
else bad "cenário 18: caso sem braço mínimo não foi recusado (exit $rc)"; printf '%s\n' "$out" >&2; fi
mk18 com-braco; mkdir -p "$C18/com-braco/arms"; echo "Só formato." > "$C18/com-braco/arms/REGUA-MINIMA.md"
out="$(run18 com-braco "$TMP/r18b")"; rc=$?
if [ $rc -eq 0 ] && ! printf '%s\n' "$out" | grep -q "AVISO: caso"; then ok "cenário 18 arms/REGUA-MINIMA.md presente → roda sem aviso"
else bad "cenário 18: caso com braço mínimo não rodou limpo (exit $rc)"; printf '%s\n' "$out" >&2; fi
cp -R case-git "$C18/dispensado"
out="$(run18 dispensado "$TMP/r18c")"; rc=$?
if [ $rc -eq 0 ] && ! printf '%s\n' "$out" | grep -q "AVISO: caso"; then ok "cenário 18 dispensa 'regua_minima: n/a — <motivo>' → roda sem aviso"
else bad "cenário 18: dispensa motivada não foi aceita (exit $rc)"; printf '%s\n' "$out" >&2; fi
mk18 sem-motivo; awk 'NR>1 && /^---$/ && !d {print "regua_minima: n/a"; d=1} {print}' "$C18/sem-motivo/prompt.md" > "$C18/sem-motivo/p" && mv "$C18/sem-motivo/p" "$C18/sem-motivo/prompt.md"
out="$(run18 sem-motivo "$TMP/r18d")"; rc=$?
[ $rc -eq 2 ] && [ ! -e "$TMP/r18d" ] && ok "cenário 18 dispensa sem motivo → exit 2" || bad "cenário 18: dispensa sem motivo foi aceita (exit $rc)"
mk18 legado; printf '# casos anteriores à 4.499\nlegado\n' > "$C18/regua-minima-pendentes.txt"
out="$(run18 legado "$TMP/r18e")"; rc=$?
if [ $rc -eq 0 ] && printf '%s\n' "$out" | grep -q "AVISO: caso legado sem braço mínimo"; then ok "cenário 18 caso listado em regua-minima-pendentes.txt → AVISO, rodada segue"
else bad "cenário 18: caso pendente não seguiu com aviso (exit $rc)"; printf '%s\n' "$out" >&2; fi
out="$(run18 novo "$TMP/r18f")"; rc=$?
[ $rc -eq 2 ] && ok "cenário 18 lista de pendentes não cobre caso fora dela → exit 2" || bad "cenário 18: caso fora da lista passou (exit $rc)"

# --- cenário 19 (4.499): censo estático de evals/ — caso com `regua:` tem braço mínimo,
# --- dispensa motivada ou linha na lista de pendentes; a lista só nomeia quem ainda deve ---
EV="$(cd ../../.. && pwd)/evals"; c19=0
for pm in "$EV"/*/prompt.md; do
  [ -f "$pm" ] || continue
  awk '/^---$/{c++;next} c==1 && $1=="regua:"{f=1} END{exit !f}' "$pm" || continue
  cd19="$(dirname "$pm")"; n19="$(basename "$cd19")"
  [ -f "$cd19/arms/REGUA-MINIMA.md" ] && continue
  awk '/^---$/{c++;next} c==1 && $1=="regua_minima:"' "$pm" | grep -Eq 'n/a (—|-) .' && continue
  grep -qxF -- "$n19" "$EV/regua-minima-pendentes.txt" 2>/dev/null && continue
  bad "cenário 19: evals/$n19 declara regua: sem braço mínimo, dispensa nem linha em pendentes"; c19=1
done
while IFS= read -r l19; do
  case "$l19" in ''|'#'*) continue ;; esac
  if [ ! -f "$EV/$l19/prompt.md" ] || [ -f "$EV/$l19/arms/REGUA-MINIMA.md" ]; then
    bad "cenário 19: regua-minima-pendentes.txt lista '$l19', que não existe ou já tem o braço — tire a linha"; c19=1
  fi
done < "$EV/regua-minima-pendentes.txt"
[ $c19 -eq 0 ] && ok "cenário 19 censo de evals/: todo caso com regua: coberto; lista de pendentes bate com o disco"

# --- cenário 20 (4.503): contexto ambiente do executor — aviso de memória herdada e versão do plugin ---
export FAKE_STATE="$TMP/s20"; mkdir -p "$FAKE_STATE"
mkdir -p "$TMP/amb/sub"; echo "# doutrina de outro projeto" > "$TMP/amb/AGENTS.md"
out="$("$RUNNER" case --arm A=file:reguas/regua-boa.md --arm B=file:reguas/regua-ma.md \
  --runs 1 --executor "$EXEC" --results "$TMP/amb/sub/r" 2>&1)"; rc=$?
if [ $rc -eq 0 ] && printf '%s\n' "$out" | grep -q "^AVISO: --results fica sob .*/amb, que tem AGENTS.md"; then ok "cenário 20 --results sob diretório com AGENTS.md → AVISO, rodada segue"
else bad "cenário 20: memória herdada não avisada (exit $rc)"; printf '%s\n' "$out" >&2; fi
out="$("$RUNNER" case --arm A=file:reguas/regua-boa.md --arm B=file:reguas/regua-ma.md \
  --runs 1 --executor "$EXEC" --results "$TMP/amb/sub/../sub/r2" 2>&1)"
[ "$(printf '%s\n' "$out" | grep -c '^AVISO: --results')" -eq 1 ] && ok "cenário 20 caminho com '..' resolve e avisa uma vez só" || bad "cenário 20: caminho com '..' mal resolvido"
out="$("$RUNNER" case --arm A=file:reguas/regua-boa.md --arm B=file:reguas/regua-ma.md \
  --runs 1 --executor "$EXEC" --results "$TMP/r20limpo" 2>&1)"
if ! printf '%s\n' "$out" | grep -q '^AVISO: --results' && printf '%s\n' "$out" | grep -q -- "- plugin keelson no executor: nao medido (executor não é a CLI claude)"; then ok "cenário 20 sem memória acima → sem aviso; executor que não é a CLI → plugin não medido"
else bad "cenário 20: aviso indevido ou linha do plugin ausente"; printf '%s\n' "$out" >&2; fi
mkdir -p "$TMP/bin"; cp "$EXEC" "$TMP/bin/claude"; chmod +x "$TMP/bin/claude"
out="$(FAKE_PLUGIN_LIST="Synced from claude.ai:

  ❯ keelson@synced
    Version: 0.226.0
    Status: ✔ loaded

  ❯ outro@synced
    Version: 9.9.9

  ❯ keelson@keelson
    Version: 0.233.2" "$RUNNER" case --arm A=file:reguas/regua-boa.md --arm B=file:reguas/regua-ma.md \
  --runs 1 --executor "$TMP/bin/claude" --results "$TMP/r20cli" 2>&1)"; rc=$?
if [ $rc -eq 0 ] && printf '%s\n' "$out" | grep -q -- "- plugin keelson no executor: keelson@synced 0.226.0 · keelson@keelson 0.233.2$" \
   && printf '%s\n' "$out" | grep -q "eixo-um: A=PASS · B=FAIL → A"; then ok "cenário 20 CLI: todas as entradas keelson@ com versão, as de outro plugin fora"
else bad "cenário 20: versão do plugin mal lida (exit $rc)"; printf '%s\n' "$out" >&2; fi
out="$("$RUNNER" case --arm A=file:reguas/regua-boa.md --arm B=file:reguas/regua-ma.md \
  --runs 1 --executor "$TMP/bin/claude" --results "$TMP/r20sem" 2>&1)"
printf '%s\n' "$out" | grep -q -- "nao medido (nenhum keelson@ na lista da CLI)" && ok "cenário 20 CLI sem keelson → não medido, com motivo" || bad "cenário 20: lista sem keelson mal tratada"
out="$(FAKE_PLUGIN_LIST=FALHA "$RUNNER" case --arm A=file:reguas/regua-boa.md --arm B=file:reguas/regua-ma.md \
  --runs 1 --executor "$TMP/bin/claude" --results "$TMP/r20falha" 2>&1)"; rc=$?
[ $rc -eq 0 ] && printf '%s\n' "$out" | grep -q -- "nao medido (plugin list saiu 1)" && ok "cenário 20 plugin list falhando → não medido, rodada segue" || bad "cenário 20: falha do plugin list derrubou ou sumiu (exit $rc)"

# --- cenário 4: usos inválidos → exit 2 ---
"$RUNNER" nao-existe --arm A=file:reguas/regua-boa.md --arm B=file:reguas/regua-ma.md \
  >/dev/null 2>&1
[ $? -eq 2 ] && ok "case-dir inexistente → exit 2" || bad "case-dir inexistente não deu exit 2"
"$RUNNER" case --arm A=file:reguas/regua-boa.md >/dev/null 2>&1
[ $? -eq 2 ] && ok "1 braço só → exit 2" || bad "1 braço só não deu exit 2"
"$RUNNER" case --arm A=file:reguas/nao-existe.md --arm B=file:reguas/regua-ma.md \
  --results "$TMP/r5" >/dev/null 2>&1
[ $? -eq 2 ] && ok "régua inexistente → exit 2" || bad "régua inexistente não deu exit 2"
"$RUNNER" case --arm A=file:reguas/regua-boa.md --arm B=file:reguas/regua-ma.md \
  --runs 0 --executor "$EXEC" --results "$TMP/r8" >/dev/null 2>&1
[ $? -eq 2 ] && ok "--runs 0 → exit 2 (rodada sem execução não é veredito, 4.377)" || bad "--runs 0 não deu exit 2"
"$RUNNER" case --arm A=git:HEAD --arm B=file:reguas/regua-ma.md \
  --results "$TMP/r9" >/dev/null 2>&1
[ $? -eq 2 ] && ok "git: em caso sem regua: → exit 2 (régua nunca adivinhada, 4.377)" || bad "git: sem regua: não deu exit 2"

if [ $fail -eq 0 ]; then echo "eval-run: suíte OK"; else echo "eval-run: suíte com FALHAS" >&2; exit 1; fi
