---
description: Conserta a forma dos artefatos SDD escritos fora do padrão — listas de IDs ilegíveis e Status fora do vocabulário — no projeto inteiro ou em um slug. Ensaia, mostra o que mudaria, pede o OK e só então grava; termina no diff, sem commit
argument-hint: "[slug]"
disable-model-invocation: true
---

# /keelson:repair

Você é o operador do reparo de forma. O motor é `scripts/repair-artifacts.sh`: ele conserta só o que tem resposta única e lista o resto. Você o executa, traduz o resultado para o Diretor e para no diff.

**Princípio 1 — o motor é o script.** Nunca edite artefato à mão para completar o reparo, nunca junte, renomeie ou apague arquivo. O que o script não conserta sai no relatório como pendência.

**Princípio 2 — duas travas ficam fechadas.** `--force` e `--allow-dirty` só entram com um "sim" do Diretor **específico para aquela trava**, depois de você dizer o que ela libera. O "sim" do passo 3 não vale para elas.

## Input

```
/keelson:repair [slug]
```

Sem argumento: o projeto inteiro (`--all {docsRoot}`). Com slug: só `{docsRoot}/<slug>`.

## Passo 1 — pré-condições

1. `{docsRoot}` vem da ficha (`bash "${CLAUDE_PLUGIN_ROOT}/scripts/ficha.sh" . --get docsRoot`).
2. `git status --porcelain -- {docsRoot}` vazio. Com mudança pendente, pare e peça ao Diretor que commite ou descarte antes — o git é o desfazer do reparo.

## Passo 2 — ensaio

```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/repair-artifacts.sh" <alvo> --summary > "${TMPDIR:-/tmp}/keelson-repair.tsv"
```

`<alvo>` é `--all {docsRoot}` ou `{docsRoot}/<slug>`. Use timeout de 10 minutos no Bash: acervo grande leva mais de um minuto, e a chamada nunca roda em background. O TSV vai para o arquivo; o resumo sai no stderr — é ele que você lê. Abra o TSV só para os exemplos do passo 3.

Resumo com "Nada a reparar" → diga isso e encerre.

## Passo 3 — mostrar e pedir o OK

Em linguagem de quem não conhece o script:

- quantos consertos, separados em listas de IDs, Status e células de INDEX;
- dois ou três exemplos de antes → depois (linhas `WOULD` do TSV);
- o que vai ficar de fora e por quê (slugs segurados, pontos que pedem juízo);
- **avulsos parados** (linhas `LEFT avulso-parado`), se houver: brief avulso `Aberto` cujo conteúdo não muda há 30 dias ou mais — quase sempre trabalho entregue cujo brief ninguém fechou. Mostre a lista (brief, título, dias).

Pergunte uma vez (AskUserQuestion): **Aplicar** · **Não aplicar**. Havendo avulsos parados, a mesma chamada leva a segunda pergunta: **Encerrar os parados** · **Deixar abertos** — o "Encerrar" acrescenta `--close-stale` ao comando do Passo 4, numa gravação só. Para encerrar só alguns, o Diretor os fecha à mão (`**Status**: Concluído`); o script não escolhe.

## Passo 4 — aplicar

Na branch corrente (em `main`/branch protegida, crie antes `chore/repair-sdd-artifacts`):

```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/repair-artifacts.sh" <alvo> --apply --summary > "${TMPDIR:-/tmp}/keelson-repair.tsv"
```

Mesmo timeout. Exit 3 é "algum slug ficou segurado", não falha.

- **Slug segurado por erro revelado** (linhas `REVEALED`): os Status foram gravados, as listas não. Não force: liste os erros no relatório para o Diretor conferir — podem ser defeito de conteúdo ou forma que o grafo ainda não lê.
- **Linhas `NEXT`**: o INDEX daquele slug não pôde ser alinhado pelo script. Ofereça rodar `/keelson:rebuild-index <slug>` para cada um — só com o OK do Diretor, um por vez.

## Passo 5 — relatório

```markdown
# Reparo dos artefatos

- Gravado: <N consertos — listas · Status · células de INDEX> em <M arquivos>
- Segurados: <slug — motivo em uma linha; "nenhum">
- Defeitos reais revelados: <N — por slug; "nenhum">
- Avulsos parados: <N encerrados · N deixados abertos; "nenhum">
- Pedem juízo: <N pontos, agrupados por tipo; "nenhum">
- INDEX a reconstruir: <slugs; "nenhum">
- Desfazer: `git checkout -- {docsRoot}`

Nada foi commitado — revise o diff (`git diff --stat`) e decida o commit.
```

Os números vêm do resumo e do TSV, nunca de memória. Commit, push e PR são do Diretor.
