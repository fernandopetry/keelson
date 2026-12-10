#!/usr/bin/env bash
# run.sh — suíte de regressão do init-selfcheck.sh (decisão 4.154).
#
# Monta repos git sintéticos + um plugin-root falso (Charter 0.5.1 e perfil php) e
# compara a saída inteira com a esperada. Regras provadas: matching real dos
# sensitiveGlobs, check-ignore provado, local.json versionado é falha, flags efetivas
# do Playwright por escopo, charter antigo vira aviso, jira com campo vazio é falha,
# bloco models validado contra o elenco de agents do plugin (4.272), bloco do AGENTS.md
# comparado byte-a-byte contra o template do plugin — sincronizado, desatualizado,
# sem marcadores e ausente (4.373/4.495); CLAUDE.md importa o AGENTS.md — com a linha
# vira ok, sem a linha ou ainda com o bloco legado vira falha, ausente vira aviso, linha
# só dentro de fence não conta (4.495); ficha-campos compara os blocos de 1º nível da ficha com o
# template REAL do pacote — bloco ausente vira aviso, presente-com-null conta como
# presente, chave extra do consumidor não é listada, sem template é silêncio (4.440).
#
# Uso: scripts/tests/init-selfcheck/run.sh
# Exit: 0 tudo verde · 1 alguma divergência. Bash 3.2-compatível; exige git.

set -u
# git herdado de contexto de hook aponta para OUTRO repo — neutralizar antes de qualquer git
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_PREFIX
LC_ALL=C
export LC_ALL

HERE="$(cd "$(dirname "$0")" && pwd)"
SC="$HERE/../../init-selfcheck.sh"

[ -f "$SC" ] || { echo "ERRO: init-selfcheck.sh não encontrado" >&2; exit 1; }
command -v git >/dev/null 2>&1 || { echo "ERRO: a suíte exige git" >&2; exit 1; }

TMP="$(mktemp -d)" || { echo "ERRO: mktemp falhou" >&2; exit 1; }
trap 'rm -rf "$TMP"' EXIT

fail=0
total=0

# ---- plugin-root falso ----
PR="$TMP/plugin"
mkdir -p "$PR/guidelines/_meta" "$PR/guidelines/backend"
printf '# QUALITY-CHARTER\n\n> **Versão: 0.5.1** — é esta versão que o campo `charter:`...\n' > "$PR/guidelines/_meta/QUALITY-CHARTER.md"
printf -- '---\nlang: php\nversion: "8.5"\ncharter: 0.5.1\nreviewed: true\n---\n# PHP\n' > "$PR/guidelines/backend/php.md"
mkdir -p "$PR/hooks" "$PR/templates"
printf '#!/bin/sh\nexit 0\n' > "$PR/hooks/guarda.sh"
chmod +x "$PR/hooks/guarda.sh"
BLOCO_TMPL='<!-- ============================================================= -->
<!-- keelson — bloco gerenciado. Gerado por /keelson:init.          -->
<!-- Edite keelson.config.json, não este bloco.                    -->
<!-- ============================================================= -->

## Keelson — padrão de qualidade e fluxo

Conteúdo canônico do bloco.

<!-- ============================================================= -->
<!-- fim do bloco keelson                                          -->
<!-- ============================================================= -->'
printf '%s\n' "$BLOCO_TMPL" > "$PR/templates/AGENTS.keelson-block.md"

mkrepo() { r="$TMP/$1"; mkdir -p "$r"; git -C "$r" init -q; git -C "$r" config user.email t@t; git -C "$r" config user.name t; printf '%s\n' "$r"; }

# ---- caso valido: tudo ok ----
R="$(mkrepo valido)"
mkdir -p "$R/src"
printf 'x\n' > "$R/src/app.php"
printf 'segredo\n' > "$R/.env"
cat > "$R/keelson.config.json" <<'EOF'
{
  "profile": { "backend": { "lang": "php", "version": "8.5", "file": "plugin:backend/php.md" } },
  "codePaths": { "backend": ["src"] },
  "sensitiveGlobs": [".env*", "src/**"],
  "quality": { "test": "true", "lint": null, "boot": null, "mutation": null },
  "gates": { "security": true, "screenVerify": { "enabled": true, "method": "skill:screen-verify", "artifactsDir": "thoughts/screen-verify" } },
  "docsRoot": "docs",
  "jira": { "enabled": false }
}
EOF
printf 'keelson.local.json\nthoughts/\n.playwright-mcp/\n.env\n' > "$R/.gitignore"
cat > "$R/keelson.local.example.json" <<'EOF'
{ "screenVerify": { "defaultRealm": "admin", "realms": { "admin": { "baseUrl": "<url>", "login": { "path": "/login", "username": "<user>", "password": "<senha>" } } } } }
EOF
cat > "$R/keelson.local.json" <<'EOF'
{ "screenVerify": { "defaultRealm": "admin", "realms": {
  "admin":  { "baseUrl": "http://localhost:8080", "login": { "path": "/login", "username": "dev", "password": "x" } },
  "portal": { "baseUrl": "http://localhost:8081", "login": { "path": "/entrar", "username": "dev", "password": "x" } } } } }
EOF
cat > "$R/.mcp.json" <<'EOF'
{ "mcpServers": { "playwright": { "command": "npx", "args": ["@playwright/mcp@latest", "--headless", "--output-dir", "thoughts/screen-verify", "--isolated"] } } }
EOF
printf '# AGENTS.md\n\nNota de outra ferramenta, preservada.\n\n%s\n' "$BLOCO_TMPL" > "$R/AGENTS.md"
printf '# Projeto\n\nTexto do humano, preservado.\n\n@AGENTS.md\n' > "$R/CLAUDE.md"
git -C "$R" add -A >/dev/null 2>&1
git -C "$R" commit -qm base >/dev/null 2>&1

total=$((total + 1))
got="$(bash "$SC" "$R" --plugin-root "$PR" --claude-json "$TMP/nao-existe.json" 2>/dev/null)"; st=$?
want="ok	agents-block-sincronizado	bloco do AGENTS.md idêntico ao template do plugin
ok	artefatos-ignorados	artifactsDir e .playwright-mcp/ ignorados (provado)
ok	claude-import-presente	CLAUDE.md importa o AGENTS.md (@AGENTS.md)
ok	codepaths-existem	todos os codePaths existem
ok	ficha-legivel	keelson.config.json parseado
ok	hooks-executaveis	todos os hooks do plugin têm bit de execução
ok	local-example	exemplo presente e versionado
ok	local-json-ignorado	keelson.local.json coberto pelo .gitignore (check-ignore)
ok	local-placeholder	keelson.local.json sem placeholder
ok	perfil-resolve	perfis da ficha resolvem em arquivo
ok	playwright-flags	escopo=projeto modo=headless — flags conferem
ok	quality-existe	todos os quality.* declarados resolvem
ok	sensitive-globs	todos os candidatos em disco casam com sensitiveGlobs"
if [ "$st" -eq 0 ] && [ "$got" = "$want" ]; then echo "ok   valido"
else echo "FAIL valido (exit $st)"; printf 'esperado:\n%s\nobtido:\n%s\n' "$want" "$got" | sed 's/^/  /'; fail=$((fail + 1)); fi

# ---- Status fora do padrão em {docsRoot} → aviso com a rota; some quando não há ----
mkdir -p "$R/docs/alfa/specs"
printf '# SPEC-001: x\n\nStatus: Draft\n' > "$R/docs/alfa/specs/SPEC-001-x.md"
total=$((total + 1))
got="$(bash "$SC" "$R" --plugin-root "$PR" --claude-json "$TMP/nao-existe.json" 2>/dev/null | grep 'artefatos-fora-do-padrao')"
if [ "$got" = "aviso	artefatos-fora-do-padrao	1 artefato(s) com Status fora do padrão — rode /keelson:repair (conserta o que tem resposta única)" ]; then echo "ok   artefatos-fora-do-padrao: aviso"
else echo "FAIL artefatos-fora-do-padrao: aviso"; printf '  obtido: %s\n' "$got"; fail=$((fail + 1)); fi
printf '# SPEC-001: x\n\n**Status**: Draft\n' > "$R/docs/alfa/specs/SPEC-001-x.md"
total=$((total + 1))
if bash "$SC" "$R" --plugin-root "$PR" --claude-json "$TMP/nao-existe.json" 2>/dev/null | grep -q 'artefatos-fora-do-padrao'; then echo "FAIL artefatos-fora-do-padrao: silêncio"; fail=$((fail + 1))
else echo "ok   artefatos-fora-do-padrao: silêncio"; fi
rm -rf "$R/docs"

# ---- servidor sem --isolated → falha em QUALQUER contagem de realm (4.404): o perfil ----
# persistente é exclusivo de um processo; outra sessão o trava ("Browser is already in use") ----
cat > "$R/.mcp.json" <<'EOF'
{ "mcpServers": { "playwright": { "command": "npx", "args": ["@playwright/mcp@latest", "--headless", "--output-dir", "thoughts/screen-verify"] } } }
EOF
total=$((total + 1))
got="$(bash "$SC" "$R" --plugin-root "$PR" --claude-json "$TMP/nao-existe.json" 2>/dev/null)"; st=$?
case "$got" in
  *"falha	playwright-flags	escopo=projeto modo=headless — 2 realms sem --isolated"*"Browser is already in use"*)
    [ "$st" -eq 1 ] && echo "ok   sem-isolated-multi-realm" || { echo "FAIL sem-isolated-multi-realm: exit $st"; fail=$((fail + 1)); } ;;
  *) echo "FAIL sem-isolated-multi-realm:"; printf '%s\n' "$got" | grep playwright-flags | sed 's/^/  /'; fail=$((fail + 1)) ;;
esac
cp "$R/keelson.local.json" "$TMP/local.bak"
cat > "$R/keelson.local.json" <<'EOF'
{ "screenVerify": { "defaultRealm": "admin", "realms": {
  "admin":  { "baseUrl": "http://localhost:8080", "login": { "path": "/login", "username": "dev", "password": "x" } } } } }
EOF
total=$((total + 1))
got="$(bash "$SC" "$R" --plugin-root "$PR" --claude-json "$TMP/nao-existe.json" 2>/dev/null)"; st=$?
case "$got" in
  *"aviso	playwright-flags"*) echo "FAIL sem-isolated-realm-unico: ainda é aviso (era o defeito da 4.51)"; fail=$((fail + 1)) ;;
  *"falha	playwright-flags	escopo=projeto modo=headless — sem --isolated (perfil persistente"*"reinicie a sessao"*)
    [ "$st" -eq 1 ] && echo "ok   sem-isolated-realm-unico" || { echo "FAIL sem-isolated-realm-unico: exit $st"; fail=$((fail + 1)); } ;;
  *) echo "FAIL sem-isolated-realm-unico:"; printf '%s\n' "$got" | grep playwright-flags | sed 's/^/  /'; fail=$((fail + 1)) ;;
esac
cp "$TMP/local.bak" "$R/keelson.local.json"
cat > "$R/.mcp.json" <<'EOF'
{ "mcpServers": { "playwright": { "command": "npx", "args": ["@playwright/mcp@latest", "--headless", "--output-dir", "thoughts/screen-verify", "--isolated"] } } }
EOF

# ---- bloco AGENTS.md desatualizado (caso real: init reportou "tudo íntegro" com o ----
# bloco divergindo do template — falha, não aviso, e independe do resto da ficha) ----
sed -i.bak 's/Conteúdo canônico do bloco\./Conteúdo canônico do bloco. Falta um parágrafo novo./' "$R/AGENTS.md"
rm -f "$R/AGENTS.md.bak"
total=$((total + 1))
got="$(bash "$SC" "$R" --plugin-root "$PR" --claude-json "$TMP/nao-existe.json" 2>/dev/null)"; st=$?
case "$got" in
  *"falha	agents-block-sincronizado	bloco do AGENTS.md diverge do template atual do plugin — rode /keelson:init para substituí-lo (Etapa 5)"*)
    [ "$st" -eq 1 ] && echo "ok   agents-block-desatualizado" || { echo "FAIL agents-block-desatualizado: exit $st"; fail=$((fail + 1)); } ;;
  *) echo "FAIL agents-block-desatualizado:"; printf '%s\n' "$got" | grep agents-block | sed 's/^/  /'; fail=$((fail + 1)) ;;
esac
sed -i.bak 's/Conteúdo canônico do bloco\. Falta um parágrafo novo\./Conteúdo canônico do bloco./' "$R/AGENTS.md"
rm -f "$R/AGENTS.md.bak"

# ---- AGENTS.md sem bloco (marcadores ausentes) ----
R6="$(mkrepo sem-bloco)"
cp -R "$R/." "$R6/" 2>/dev/null
rm -rf "$R6/.git"
git -C "$R6" init -q; git -C "$R6" config user.email t@t; git -C "$R6" config user.name t
printf '# AGENTS.md sem bloco keelson\n' > "$R6/AGENTS.md"
git -C "$R6" add -A >/dev/null 2>&1
git -C "$R6" commit -qm base >/dev/null 2>&1
total=$((total + 1))
got="$(bash "$SC" "$R6" --plugin-root "$PR" --claude-json "$TMP/nao-existe.json" 2>/dev/null)"; st=$?
case "$got" in
  *"falha	agents-block-sincronizado	AGENTS.md sem bloco gerenciado do keelson (marcadores ausentes) — rode /keelson:init"*)
    [ "$st" -eq 1 ] && echo "ok   agents-block-sem-marcadores" || { echo "FAIL agents-block-sem-marcadores: exit $st"; fail=$((fail + 1)); } ;;
  *) echo "FAIL agents-block-sem-marcadores:"; printf '%s\n' "$got" | grep agents-block | sed 's/^/  /'; fail=$((fail + 1)) ;;
esac

# ---- CLAUDE.md ainda com o bloco legado (migração incompleta) → falha (4.495) ----
R8="$(mkrepo claude-legado)"
cp -R "$R/." "$R8/" 2>/dev/null
rm -rf "$R8/.git"
git -C "$R8" init -q; git -C "$R8" config user.email t@t; git -C "$R8" config user.name t
printf '# Projeto\n\nTexto do humano.\n\n%s\n' "$BLOCO_TMPL" > "$R8/CLAUDE.md"
git -C "$R8" add -A >/dev/null 2>&1
git -C "$R8" commit -qm base >/dev/null 2>&1
total=$((total + 1))
got="$(bash "$SC" "$R8" --plugin-root "$PR" --claude-json "$TMP/nao-existe.json" 2>/dev/null)"; st=$?
case "$got" in
  *"falha	claude-import-presente	bloco gerenciado ainda no CLAUDE.md — migração incompleta: rode /keelson:init (Etapa 5.7 move o bloco para o AGENTS.md)"*)
    [ "$st" -eq 1 ] && echo "ok   claude-bloco-legado" || { echo "FAIL claude-bloco-legado: exit $st"; fail=$((fail + 1)); } ;;
  *) echo "FAIL claude-bloco-legado:"; printf '%s\n' "$got" | grep claude-import | sed 's/^/  /'; fail=$((fail + 1)) ;;
esac

# ---- CLAUDE.md sem a linha @AGENTS.md → falha (o Claude Code não lê o AGENTS.md) ----
printf '# Projeto\n\nTexto do humano, sem import.\n' > "$R8/CLAUDE.md"
total=$((total + 1))
got="$(bash "$SC" "$R8" --plugin-root "$PR" --claude-json "$TMP/nao-existe.json" 2>/dev/null)"; st=$?
case "$got" in
  *"falha	claude-import-presente	CLAUDE.md sem a linha @AGENTS.md — o Claude Code não lê o AGENTS.md: rode /keelson:init (Etapa 5.7)"*)
    [ "$st" -eq 1 ] && echo "ok   claude-sem-import" || { echo "FAIL claude-sem-import: exit $st"; fail=$((fail + 1)); } ;;
  *) echo "FAIL claude-sem-import:"; printf '%s\n' "$got" | grep claude-import | sed 's/^/  /'; fail=$((fail + 1)) ;;
esac

# ---- @AGENTS.md só dentro de bloco de código não é import → falha; com ./ fora dele → ok ----
printf '# Projeto\n\n```\n@AGENTS.md\n```\n' > "$R8/CLAUDE.md"
total=$((total + 1))
got="$(bash "$SC" "$R8" --plugin-root "$PR" --claude-json "$TMP/nao-existe.json" 2>/dev/null)"
case "$got" in
  *"falha	claude-import-presente	CLAUDE.md sem a linha @AGENTS.md"*) echo "ok   claude-import-so-em-fence" ;;
  *) echo "FAIL claude-import-so-em-fence:"; printf '%s\n' "$got" | grep claude-import | sed 's/^/  /'; fail=$((fail + 1)) ;;
esac
printf '# Projeto\n\n  @./AGENTS.md\n' > "$R8/CLAUDE.md"
total=$((total + 1))
got="$(bash "$SC" "$R8" --plugin-root "$PR" --claude-json "$TMP/nao-existe.json" 2>/dev/null)"
case "$got" in
  *"ok	claude-import-presente	CLAUDE.md importa o AGENTS.md (@AGENTS.md)"*) echo "ok   claude-import-com-ponto-barra" ;;
  *) echo "FAIL claude-import-com-ponto-barra:"; printf '%s\n' "$got" | grep claude-import | sed 's/^/  /'; fail=$((fail + 1)) ;;
esac

# ---- caso defeituoso ----
R2="$(mkrepo defeituoso)"
printf 'segredo\n' > "$R2/.env"
mkdir -p "$R2/config"
printf 'chave\n' > "$R2/config/id_rsa.key"
cat > "$R2/keelson.config.json" <<'EOF'
{
  "profile": { "backend": { "lang": "go", "version": "1.22", "file": "guidelines/project/backend/go-1.22.md" } },
  "codePaths": { "backend": ["src"] },
  "sensitiveGlobs": [".env"],
  "quality": { "test": "comando-que-nao-existe-xyz --run" },
  "gates": { "screenVerify": { "enabled": true, "method": "skill:screen-verify", "artifactsDir": "thoughts/screen-verify" } },
  "docsRoot": "docs",
  "jira": { "enabled": true, "projectKey": "", "issueType": { "spec": "10001", "task": null } }
}
EOF
mkdir -p "$R2/guidelines/project/backend"
printf -- '---\nlang: go\nversion: "1.22"\ncharter: 0.4.0\nreviewed: false\n---\n# Go\n' > "$R2/guidelines/project/backend/go-1.22.md"
printf '{ "screenVerify": { "baseUrl": "<url do ambiente>", "login": { "path": "/login", "username": "<user>", "password": "<senha>" } } }\n' > "$R2/keelson.local.json"
git -C "$R2" add -A >/dev/null 2>&1
git -C "$R2" commit -qm base >/dev/null 2>&1

total=$((total + 1))
got="$(bash "$SC" "$R2" --plugin-root "$PR" --claude-json "$TMP/nao-existe.json" 2>/dev/null)"; st=$?
want="aviso	claude-import-presente	CLAUDE.md ausente — rode /keelson:init para criá-lo com a linha @AGENTS.md (garante a leitura do bloco em qualquer sessão)
aviso	local-example	keelson.local.example.json ausente
aviso	local-placeholder	keelson.local.json com campos em placeholder <...> — preencher (dev-only)
aviso	perfil-charter	charter do perfil menor que o atual — re-derivar/revisar: backend(0.4.0<0.5.1)
aviso	perfil-reviewed	perfil pendente de revisão humana (reviewed: false): backend
aviso	quality-existe	comando não encontrado no PATH nem na raiz: quality.test(comando-que-nao-existe-xyz)
falha	agents-block-sincronizado	AGENTS.md ausente na raiz do projeto — rode /keelson:init
falha	artefatos-ignorados	não cobertos por git check-ignore: thoughts/screen-verify/ .playwright-mcp/
falha	codepaths-existem	não existem no disco: src
falha	jira-campos	jira.enabled com campo vazio: projectKey issueType.task
falha	local-json-ignorado	keelson.local.json está VERSIONADO — segredo no repositório
falha	playwright-flags	nenhum mcpServers.playwright em .mcp.json, escopo do projeto ou global
falha	sensitive-globs	candidato de segredo sem glob que o cubra: config/id_rsa.key
ok	ficha-legivel	keelson.config.json parseado
ok	hooks-executaveis	todos os hooks do plugin têm bit de execução
ok	perfil-resolve	perfis da ficha resolvem em arquivo"
if [ "$st" -eq 1 ] && [ "$got" = "$want" ]; then echo "ok   defeituoso"
else echo "FAIL defeituoso (exit $st)"; diff <(printf '%s\n' "$want") <(printf '%s\n' "$got") | sed 's/^/  /'; fail=$((fail + 1)); fi

# ---- hook do plugin sem bit de execução → falha nomeada, exit 1 (4.180) ----
PR2="$TMP/plugin2"
cp -R "$PR" "$PR2"
printf '#!/bin/sh\nexit 0\n' > "$PR2/hooks/quebrado.sh"   # nasce 644, como um Write
total=$((total + 1))
got="$(bash "$SC" "$R" --plugin-root "$PR2" --claude-json "$TMP/nao-existe.json" 2>/dev/null)"; st=$?
case "$got" in
  "falha	hooks-executaveis	hook sem bit de execução (falha silenciosa a cada disparo) — repare: chmod +x em quebrado.sh"*)
    [ "$st" -eq 1 ] && echo "ok   hook-sem-x" || { echo "FAIL hook-sem-x: exit $st"; fail=$((fail + 1)); } ;;
  *) echo "FAIL hook-sem-x:"; printf '%s\n' "$got" | sed -n 1,3p | sed 's/^/  /'; fail=$((fail + 1)) ;;
esac

# ---- bloco git incoerente: tracker-key sem jira + estratégia fora do enum (4.190/4.192) ----
R4="$(mkrepo git-config)"
mkdir -p "$R4/src"
printf 'x\n' > "$R4/src/app.php"
cat > "$R4/keelson.config.json" <<'EOF'
{
  "profile": { "backend": { "lang": "php", "version": "8.5", "file": "plugin:backend/php.md" } },
  "codePaths": { "backend": ["src"] },
  "sensitiveGlobs": [".env*"],
  "quality": { "test": "true" },
  "gates": { "security": true },
  "docsRoot": "docs",
  "git": { "branchStrategy": "por-historia", "branchNaming": "tracker-key" },
  "jira": { "enabled": false }
}
EOF
git -C "$R4" add -A >/dev/null 2>&1
git -C "$R4" commit -qm base >/dev/null 2>&1
total=$((total + 1))
got="$(bash "$SC" "$R4" --plugin-root "$PR" --claude-json "$TMP/nao-existe.json" 2>/dev/null)"; st=$?
case "$got" in
  *"falha	git-branch-config	bloco git incoerente: branchStrategy(por-historia) tracker-key-sem-jira"*)
    [ "$st" -eq 1 ] && echo "ok   git-config-incoerente" || { echo "FAIL git-config-incoerente: exit $st"; fail=$((fail + 1)); } ;;
  *) echo "FAIL git-config-incoerente:"; printf '%s\n' "$got" | grep git-branch-config | sed 's/^/  /'; fail=$((fail + 1)) ;;
esac

# ---- bloco git coerente com jira ligado → ok ----
cat > "$R4/keelson.config.json" <<'EOF'
{
  "profile": { "backend": { "lang": "php", "version": "8.5", "file": "plugin:backend/php.md" } },
  "codePaths": { "backend": ["src"] },
  "sensitiveGlobs": [".env*"],
  "quality": { "test": "true" },
  "gates": { "security": true },
  "docsRoot": "docs",
  "git": { "branchStrategy": "por-fatia", "branchNaming": "tracker-key" },
  "jira": { "enabled": true, "projectKey": "PROJ", "issueType": { "spec": "10001", "task": "10003" } }
}
EOF
total=$((total + 1))
got="$(bash "$SC" "$R4" --plugin-root "$PR" --claude-json "$TMP/nao-existe.json" 2>/dev/null)"; st=$?
case "$got" in
  *"ok	git-branch-config	estratégia e naming de branch coerentes"*)
    echo "ok   git-config-coerente" ;;
  *) echo "FAIL git-config-coerente:"; printf '%s\n' "$got" | grep git-branch-config | sed 's/^/  /'; fail=$((fail + 1)) ;;
esac

# ---- bloco models: agent do pacote com alias conhecido → ok (4.272) ----
mkdir -p "$PR/agents"
printf -- '---\nname: developer\nmodel: sonnet\n---\n# Subagent: developer\n' > "$PR/agents/developer.md"
R5="$(mkrepo models)"
mkdir -p "$R5/src"
printf 'x\n' > "$R5/src/app.php"
cat > "$R5/keelson.config.json" <<'EOF'
{
  "profile": { "backend": { "lang": "php", "version": "8.5", "file": "plugin:backend/php.md" } },
  "codePaths": { "backend": ["src"] },
  "sensitiveGlobs": [".env*"],
  "quality": { "test": "true" },
  "models": { "developer": "opus" },
  "gates": { "security": true },
  "docsRoot": "docs",
  "jira": { "enabled": false }
}
EOF
git -C "$R5" add -A >/dev/null 2>&1
git -C "$R5" commit -qm base >/dev/null 2>&1
total=$((total + 1))
got="$(bash "$SC" "$R5" --plugin-root "$PR" --claude-json "$TMP/nao-existe.json" 2>/dev/null)"
case "$got" in
  *"ok	models-validos	desvios de modelo apontam agents do pacote: 1"*) echo "ok   models-valido" ;;
  *) echo "FAIL models-valido:"; printf '%s\n' "$got" | grep models-validos | sed 's/^/  /'; fail=$((fail + 1)) ;;
esac

# ---- bloco models: chave que não é agent do pacote → falha, exit 1 ----
cat > "$R5/keelson.config.json" <<'EOF'
{
  "profile": { "backend": { "lang": "php", "version": "8.5", "file": "plugin:backend/php.md" } },
  "codePaths": { "backend": ["src"] },
  "sensitiveGlobs": [".env*"],
  "quality": { "test": "true" },
  "models": { "reviewer": "opus" },
  "gates": { "security": true },
  "docsRoot": "docs",
  "jira": { "enabled": false }
}
EOF
total=$((total + 1))
got="$(bash "$SC" "$R5" --plugin-root "$PR" --claude-json "$TMP/nao-existe.json" 2>/dev/null)"; st=$?
case "$got" in
  *"falha	models-validos	agent desconhecido no elenco do plugin: reviewer"*)
    [ "$st" -eq 1 ] && echo "ok   models-desconhecido" || { echo "FAIL models-desconhecido: exit $st"; fail=$((fail + 1)); } ;;
  *) echo "FAIL models-desconhecido:"; printf '%s\n' "$got" | grep models-validos | sed 's/^/  /'; fail=$((fail + 1)) ;;
esac

# ---- bloco models: alias fora do conjunto conhecido → aviso ----
cat > "$R5/keelson.config.json" <<'EOF'
{
  "profile": { "backend": { "lang": "php", "version": "8.5", "file": "plugin:backend/php.md" } },
  "codePaths": { "backend": ["src"] },
  "sensitiveGlobs": [".env*"],
  "quality": { "test": "true" },
  "models": { "developer": "turbo" },
  "gates": { "security": true },
  "docsRoot": "docs",
  "jira": { "enabled": false }
}
EOF
total=$((total + 1))
got="$(bash "$SC" "$R5" --plugin-root "$PR" --claude-json "$TMP/nao-existe.json" 2>/dev/null)"
case "$got" in
  *"aviso	models-validos	alias fora do conjunto conhecido (opus/sonnet/haiku): developer=turbo — confira no harness"*)
    echo "ok   models-alias-estranho" ;;
  *) echo "FAIL models-alias-estranho:"; printf '%s\n' "$got" | grep models-validos | sed 's/^/  /'; fail=$((fail + 1)) ;;
esac

# ---- ficha-campos: blocos de 1º nível contra o template REAL do pacote (4.440) ----
# O plugin-root falso não tem o template → nenhuma linha nos casos acima (silêncio
# provado pelos want exatos). Aqui um plugin-root com o template real do repositório.
PR3="$TMP/plugin3"
cp -R "$PR" "$PR3"
cp "$HERE/../../../templates/keelson.config.example.json" "$PR3/templates/keelson.config.example.json"
R7="$(mkrepo ficha-campos)"
mkdir -p "$R7/src"
printf 'x\n' > "$R7/src/app.php"
# ficha antiga: sem models, commit e git (blocos que entraram depois)
cat > "$R7/keelson.config.json" <<'EOF'
{
  "profile": { "backend": { "lang": "php", "version": "8.5", "file": "plugin:backend/php.md" } },
  "codePaths": { "backend": ["src"] },
  "sensitiveGlobs": [".env*"],
  "quality": { "test": "true" },
  "gates": { "security": true },
  "docsRoot": "docs",
  "jira": { "enabled": false }
}
EOF
git -C "$R7" add -A >/dev/null 2>&1
git -C "$R7" commit -qm base >/dev/null 2>&1
total=$((total + 1))
got="$(bash "$SC" "$R7" --plugin-root "$PR3" --claude-json "$TMP/nao-existe.json" 2>/dev/null)"
case "$got" in
  *"aviso	ficha-campos	blocos do template ausentes na ficha: models commit git — rode /keelson:init para completá-los com o default"*)
    echo "ok   ficha-campos-blocos-ausentes" ;;
  *) echo "FAIL ficha-campos-blocos-ausentes:"; printf '%s\n' "$got" | grep ficha-campos | sed 's/^/  /'; fail=$((fail + 1)) ;;
esac
# ficha completa, com bloco presente-mas-null e chave extra do consumidor → ok, sem listar a extra
cat > "$R7/keelson.config.json" <<'EOF'
{
  "profile": { "backend": { "lang": "php", "version": "8.5", "file": "plugin:backend/php.md" } },
  "codePaths": { "backend": ["src"] },
  "sensitiveGlobs": [".env*"],
  "quality": { "test": "true" },
  "models": null,
  "gates": { "security": true },
  "docsRoot": "docs",
  "commit": { "convention": "conventional" },
  "git": { "branchStrategy": "unica" },
  "jira": { "enabled": false },
  "minhaChaveExtra": { "x": 1 }
}
EOF
total=$((total + 1))
got="$(bash "$SC" "$R7" --plugin-root "$PR3" --claude-json "$TMP/nao-existe.json" 2>/dev/null)"
case "$got" in
  *"ok	ficha-campos	todos os blocos de 1º nível do template presentes na ficha"*)
    echo "ok   ficha-campos-completa-null-e-extra" ;;
  *) echo "FAIL ficha-campos-completa-null-e-extra:"; printf '%s\n' "$got" | grep ficha-campos | sed 's/^/  /'; fail=$((fail + 1)) ;;
esac
# sem template no plugin-root → nenhuma linha ficha-campos (silêncio, não aviso)
total=$((total + 1))
got="$(bash "$SC" "$R7" --plugin-root "$PR" --claude-json "$TMP/nao-existe.json" 2>/dev/null)"
case "$got" in
  *ficha-campos*) echo "FAIL ficha-campos-sem-template-silencio:"; printf '%s\n' "$got" | grep ficha-campos | sed 's/^/  /'; fail=$((fail + 1)) ;;
  *) echo "ok   ficha-campos-sem-template-silencio" ;;
esac

# ---- ficha ausente → falha nomeada, exit 1 ----
R3="$(mkrepo sem-ficha)"
total=$((total + 1))
got="$(bash "$SC" "$R3" --plugin-root "$PR" 2>/dev/null)"; st=$?
case "$got" in
  falha*ficha-legivel*) [ "$st" -eq 1 ] && echo "ok   sem-ficha" || { echo "FAIL sem-ficha: exit $st"; fail=$((fail + 1)); } ;;
  *) echo "FAIL sem-ficha: [$got]"; fail=$((fail + 1)) ;;
esac

# ---- uso incorreto ----
total=$((total + 1))
bash "$SC" >/dev/null 2>&1
[ $? -eq 2 ] && echo "ok   sem-arg-exit-2" || { echo "FAIL sem-arg-exit-2"; fail=$((fail + 1)); }

echo "---"
if [ "$fail" -gt 0 ]; then echo "init-selfcheck: $fail de $total casos falharam"; exit 1; fi
echo "init-selfcheck: $total casos verdes"
exit 0
