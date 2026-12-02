#!/usr/bin/env bash
# run.sh — suíte do scripts/doctrine-growth.sh (decisão 4.500).
# Repos git sintéticos em diretório temporário; nenhuma fixture versionada.
# Provado: sem marca, fora de repo git ou raiz inexistente → silêncio e exit 0 (o passo do
# check-release nunca falha por causa do medidor); crescimento abaixo do limiar → só a
# linha de resumo; acima → AVISO que nomeia quem mais cresceu, exit 0; arquivo novo
# grande não dispara (capacidade nova é contada à parte); arquivo removido é contado;
# --write-mark grava a árvore e --ref grava um commit; uso incorreto → exit 2; a lista
# de superfície é a do check-doctrine.sh menos os hooks; o check-release repassa o AVISO
# sem mudar o exit.
set -u
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_PREFIX
LC_ALL=C
export LC_ALL
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../../.." && pwd)"
DG="$ROOT/scripts/doctrine-growth.sh"
fail=0; total=0
ok()  { total=$((total + 1)); echo "ok   $1"; }
bad() { total=$((total + 1)); echo "FAIL $1"; fail=$((fail + 1)); }

bash -n "$DG" && ok "bash -n doctrine-growth.sh" || bad "bash -n doctrine-growth.sh"
[ -x "$DG" ] && ok "bit +x" || bad "doctrine-growth.sh sem bit +x"

TMP="$(mktemp -d)" || exit 1
trap 'rm -rf "$TMP"' EXIT
R="$TMP/repo"
G() { git -C "$R" -c user.email=t@t -c user.name=t "$@"; }
palavras() { # n → n palavras numa linha
  awk -v n="$1" 'BEGIN{for(i=1;i<=n;i++) printf "p%s", (i<n?" ":"\n")}'
}
novo() { # repo com 3 superfícies de 100 palavras cada e a marca gravada
  rm -rf "$R"; mkdir -p "$R/commands" "$R/agents" "$R/scripts" "$R/docs"
  git -C "$R" init -q -b main 2>/dev/null || { git -C "$R" init -q; git -C "$R" checkout -q -b main; }
  palavras 100 > "$R/commands/a.md"; palavras 100 > "$R/commands/b.md"; palavras 100 > "$R/agents/c.md"
  palavras 500 > "$R/docs/fora-da-superficie.md"
  G add -A; G commit -q -m base
  bash "$DG" --root "$R" --write-mark >/dev/null
}

# --- degradação: nada medido, nunca erro ---
rm -rf "$R"; mkdir -p "$R/commands"
out="$(bash "$DG" --root "$R" 2>&1)"; rc=$?
[ $rc -eq 0 ] && [ -z "$out" ] && ok "fora de repo git → silêncio, exit 0" || bad "fora de repo git: exit $rc [$out]"
out="$(bash "$DG" --root "$TMP/nao-existe" 2>&1)"; rc=$?
[ $rc -eq 0 ] && [ -z "$out" ] && ok "raiz inexistente → silêncio, exit 0" || bad "raiz inexistente: exit $rc [$out]"
novo; rm -f "$R/scripts/doctrine-growth-mark.tsv"
out="$(bash "$DG" --root "$R" 2>&1)"; rc=$?
[ $rc -eq 0 ] && [ -z "$out" ] && ok "sem marca → silêncio, exit 0" || bad "sem marca: exit $rc [$out]"

# --- marca recém-gravada: saldo zero ---
novo
out="$(bash "$DG" --root "$R" 2>&1)"; rc=$?
if [ $rc -eq 0 ] && printf '%s\n' "$out" | grep -q "existentes 300 → 300 palavras (+0.0%" && ! printf '%s\n' "$out" | grep -q '^AVISO'; then ok "marca recém-gravada → saldo zero, sem aviso"
else bad "marca recém-gravada: exit $rc [$out]"; fi
grep -q '^# marca: ' "$R/scripts/doctrine-growth-mark.tsv" && [ "$(grep -vc '^#' "$R/scripts/doctrine-growth-mark.tsv")" -eq 3 ] \
  && ok "marca lista só a superfície (3 arquivos; docs/ fora)" || bad "marca com conteúdo inesperado"

# --- abaixo do limiar (+9%) → resumo sem aviso ---
palavras 127 > "$R/commands/a.md"
out="$(bash "$DG" --root "$R" 2>&1)"; rc=$?
if [ $rc -eq 0 ] && printf '%s\n' "$out" | grep -q "(+9.0%, limiar 10%)" && ! printf '%s\n' "$out" | grep -q '^AVISO'; then ok "crescimento de 9% → resumo, sem aviso"
else bad "abaixo do limiar: exit $rc [$out]"; fi

# --- acima do limiar (+20%) → AVISO nomeando os maiores, exit 0 ---
palavras 150 > "$R/commands/a.md"; palavras 110 > "$R/agents/c.md"
out="$(bash "$DG" --root "$R" 2>&1)"; rc=$?
if [ $rc -eq 0 ] && printf '%s\n' "$out" | grep -q '^AVISO: a doutrina cresceu 20.0% em palavras' \
   && printf '%s\n' "$out" | grep -q 'Maiores: commands/a.md +50, agents/c.md +10$'; then ok "crescimento de 20% → AVISO com os maiores em ordem, exit 0"
else bad "acima do limiar: exit $rc [$out]"; fi

# --- arquivo novo grande não dispara; é contado à parte ---
novo; palavras 900 > "$R/commands/novo.md"; G add -A
out="$(bash "$DG" --root "$R" 2>&1)"
if printf '%s\n' "$out" | grep -q "novos: 1 arquivo(s), 900 palavras" && ! printf '%s\n' "$out" | grep -q '^AVISO'; then ok "arquivo novo de 900 palavras → contado à parte, sem aviso"
else bad "arquivo novo disparou ou não foi contado [$out]"; fi

# --- arquivo removido é contado e sai da base ---
novo; G rm -q commands/b.md
out="$(bash "$DG" --root "$R" 2>&1)"
printf '%s\n' "$out" | grep -q "existentes 200 → 200 palavras" && printf '%s\n' "$out" | grep -q "removidos: 1$" \
  && ok "arquivo removido → fora da base, contado" || bad "arquivo removido mal contado [$out]"

# --- --write-mark --ref grava o commit, não a árvore ---
novo; palavras 400 > "$R/commands/a.md"
bash "$DG" --root "$R" --write-mark --ref HEAD >/dev/null
grep -q "^commands/a.md	100$" "$R/scripts/doctrine-growth-mark.tsv" && ok "--ref grava o tamanho do commit" || bad "--ref gravou a árvore de trabalho"
bash "$DG" --root "$R" --write-mark >/dev/null
grep -q "^commands/a.md	400$" "$R/scripts/doctrine-growth-mark.tsv" && ok "--write-mark sem --ref grava a árvore" || bad "--write-mark não gravou a árvore"

# --- uso incorreto → exit 2 ---
bash "$DG" --root "$R" --ref HEAD >/dev/null 2>&1; [ $? -eq 2 ] && ok "--ref sem --write-mark → exit 2" || bad "--ref sem --write-mark aceito"
bash "$DG" --root "$R" --write-mark --ref nao-existe >/dev/null 2>&1; [ $? -eq 2 ] && ok "--ref inexistente → exit 2" || bad "--ref inexistente aceito"
bash "$DG" --frufru >/dev/null 2>&1; [ $? -eq 2 ] && ok "opção desconhecida → exit 2" || bad "opção desconhecida aceita"

# --- superfície = pathspec do check-doctrine.sh menos os hooks ---
globs() { awk '/ls-files -- \\$/{f=1;next} f{print} f && /2>\/dev\/null/{exit}' "$1" | grep -o "'[^']*'" | tr -d "'" | sort; }
a="$(globs "$DG")"; b="$(globs "$ROOT/scripts/check-doctrine.sh" | grep -v 'hooks/\*\.sh$')"
[ -n "$a" ] && [ "$a" = "$b" ] && ok "superfície igual à do check-doctrine.sh (sem hooks)" \
  || { bad "superfície divergiu do check-doctrine.sh"; printf 'growth:\n%s\ndoctrine:\n%s\n' "$a" "$b" >&2; }

# --- as duas listas do script (árvore × --ref) dão o mesmo conjunto, com subpastas ---
novo; mkdir -p "$R/skills/x" "$R/templates/artifacts" "$R/commands/sub" "$R/guidelines/core" "$R/guidelines/backend" "$R/docs/_meta/conventions" "$R/hooks"
for f in AGENTS.md skills/x/SKILL.md templates/artifacts/T.md templates/b.md commands/sub/n.md guidelines/core/g.md guidelines/backend/perfil.md docs/_meta/conventions/c.md hooks/h.sh commands/nao.txt; do palavras 5 > "$R/$f"; done
G add -A; G commit -q -m subpastas
bash "$DG" --root "$R" --write-mark >/dev/null; grep -v '^#' "$R/scripts/doctrine-growth-mark.tsv" > "$TMP/l-arvore"
bash "$DG" --root "$R" --write-mark --ref HEAD >/dev/null; grep -v '^#' "$R/scripts/doctrine-growth-mark.tsv" > "$TMP/l-ref"
if cmp -s "$TMP/l-arvore" "$TMP/l-ref" && [ "$(wc -l < "$TMP/l-ref" | tr -d ' ')" -eq 10 ] \
   && ! grep -qE 'perfil\.md|hooks/|nao\.txt|fora-da' "$TMP/l-ref"; then ok "lista da árvore = lista do --ref (subpastas dentro; perfil, hook e não-md fora)"
else bad "listas árvore × --ref divergem"; diff "$TMP/l-arvore" "$TMP/l-ref" >&2; cat "$TMP/l-ref" >&2; fi

# --- check-release repassa o AVISO sem mudar o exit ---
novo; mkdir -p "$R/.claude-plugin"
printf '{\n  "version": "0.1.0"\n}\n' > "$R/.claude-plugin/plugin.json"
printf '{\n  "metadata": { "version": "0.1.0" }\n}\n' > "$R/.claude-plugin/marketplace.json"
printf '## Status\n\n`0.1.0`\n' > "$R/README.md"
printf '# Changelog\n\n## [0.1.0] — 2026-01-01\n\nRe-init: none\n' > "$R/CHANGELOG.md"
printf "MIRRORS=''\n" > "$R/scripts/publish-wiki.sh"
palavras 200 > "$R/commands/a.md"
out="$(bash "$ROOT/scripts/check-release.sh" --root "$R" 2>&1)"; rc=$?
if [ $rc -eq 0 ] && printf '%s\n' "$out" | grep -q '^AVISO: a doutrina cresceu' && printf '%s\n' "$out" | grep -q 'check-release: tudo certo'; then ok "check-release repassa o AVISO e segue exit 0"
else bad "check-release com crescimento: exit $rc"; printf '%s\n' "$out" >&2; fi
rm -f "$R/scripts/doctrine-growth-mark.tsv"
out="$(bash "$ROOT/scripts/check-release.sh" --root "$R" 2>&1)"; rc=$?
[ $rc -eq 0 ] && printf '%s\n' "$out" | grep -q 'sem marca — passo pulado' && ok "check-release sem marca → passo pulado, exit 0" || { bad "check-release sem marca: exit $rc"; printf '%s\n' "$out" >&2; }

echo "---"
if [ "$fail" -gt 0 ]; then echo "doctrine-growth: $fail de $total casos falharam"; exit 1; fi
echo "doctrine-growth: $total casos verdes"
exit 0
