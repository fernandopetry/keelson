# Contrato do estado para máquina — `state.sh --json`

> Dono único (decisão 4.517) do JSON que descreve o estado de um projeto keelson para um
> **leitor externo** (painel, script, integração), e do formato da telemetria commitada
> que esse leitor consome (§6, decisão 4.518). Mecânica:
> `${CLAUDE_PLUGIN_ROOT}/scripts/state.sh`. Nenhum comando, agent ou skill do ciclo o lê —
> a síntese para o Diretor continua sendo da skill `status`. Quem lê o projeto por fora
> lê este JSON, nunca o markdown dos artefatos: a forma do markdown muda entre versões, a
> deste contrato só muda com o `schema`.

## §1. Princípios

- **Compõe, nunca re-deriva.** Cada campo vem de um script que já é dono do fato (§4). O
  `state.sh` não parseia artefato SDD por conta própria e não repete régua de outro dono.
- **Read-only.** Nada é criado, movido nem alterado no projeto, na casa da sessão ou no git.
- **Degrada declarando.** Fonte que falha vira item de `degradacoes` e o JSON sai mesmo
  assim (exit 0). Campo que não foi medido vem `null` ou vazio — nunca um valor inventado.
- **Determinístico.** Mesmo disco e mesmo `--now` → mesma saída byte a byte (listas na
  ordem `LC_ALL=C`). O bloco `runs` depende do relógio e dos processos vivos da máquina: é
  um fato do instante da leitura.
- **Foto do working tree.** O JSON descreve o checkout corrente (`ref: "working-tree"`).
  Estado de outra branch se lê fazendo o checkout dela ou numa worktree.

## §2. Invocação

```
scripts/state.sh <raiz-do-projeto> --json [--slug <slug>] [--docs-root <dir>] [--stale-min N] [--now <epoch>]
```

- `--json` é obrigatório: a flag nomeia o formato deste contrato.
- `--slug` restringe `slugs`, `runs` e as contagens de `telemetria` a um slug.
- `--docs-root` substitui o `docsRoot` da ficha. Sem a flag e sem ficha legível, assume
  `docs` e declara a degradação `ficha`.
- `--stale-min` é o limiar de inatividade da régua de dona (§3.5; default 20). `--now`
  fixa o "agora" dessa medida (teste).
- Exit: `0` JSON emitido, inclusive degradado · `2` uso incorreto ou raiz inexistente.
- Bash 3.2+ e awk POSIX, sem dependências novas.

## §3. Schema `1`

### §3.1. Raiz

| Campo | Tipo | Conteúdo |
|---|---|---|
| `schema` | inteiro | versão deste contrato (§5) |
| `keelson` | string | versão do plugin que emitiu |
| `docs_root` | string | raiz dos slugs usada na leitura |
| `ref` | string | sempre `working-tree` |
| `slugs` | lista | um objeto por slug (§3.2), ordenados pelo nome |
| `runs` | lista | execuções em andamento na máquina (§3.5) |
| `telemetria` | objeto ou `null` | resumo dos lotes de telemetria commitados (§3.7); `null` quando `docs_root` não existe |
| `degradacoes` | lista | fontes globais que falharam: `{fonte, motivo}` (§3.6) |

### §3.2. Slug

Slug é todo diretório de `docs_root` com `specs/`, `plans/`, `tasks/`, `briefs/` ou
`INDEX.md`.

| Campo | Tipo | Conteúdo |
|---|---|---|
| `slug` | string | nome do diretório |
| `specs` | lista | `{id, status, arquivo}` — `status` verbatim do artefato |
| `plans` | lista | objeto de PLAN (§3.3) |
| `tasks_sem_plan` | objeto | contagem (§3.3) das TASKs sem aresta `belongs-to` — as de brief avulso |
| `briefs` | lista | objeto de BRIEF (§3.4) |
| `avisos` | objeto | `{grafo, index}` — cada um `{error, warning, info}` com a contagem de achados; `grafo` é `null` quando o slug não tem artefato que o grafo leia |
| `degradacoes` | lista | fontes deste slug que falharam: `{fonte, motivo}` |

`arquivo` é sempre relativo ao diretório do slug.

### §3.3. PLAN

| Campo | Tipo | Conteúdo |
|---|---|---|
| `id` · `status` · `arquivo` | string | como em `specs` |
| `tasks` | objeto | `{total, todo, in_progress, done, blocked, outro}` — TASKs ligadas ao PLAN por `belongs-to`, contadas pelo `Status` do cabeçalho; `outro` é status fora do enum |
| `waves_total` | inteiro | waves distintas declaradas nas TASKs do PLAN |
| `waves_concluidas` | inteiro | waves em que toda TASK está `Done` |

`in_progress` conta o `Status` commitado, que o ciclo raramente grava: a TASK passa de
`Todo` a `Done` na closure. O sinal de trabalho em voo é `runs` (§3.5).

### §3.4. BRIEF

| Campo | Tipo | Conteúdo |
|---|---|---|
| `arquivo` | string | caminho relativo ao slug |
| `sabor` | string | `formal` · `avulso` · `epico` — pelo nome do arquivo (dono: `index-contract.md`) |
| `status` | string | verbatim do cabeçalho; vazio se ausente. Cada sabor tem vocabulário próprio (`index-contract.md`) |
| `pausas_abertas` | inteiro ou `null` | pausas sem retomada marcada na Cronologia; `null` quando a leitura degradou |
| `fila` | lista | só no `epico`: `{n, slug, declarado, verificado}` por fatia — `declarado` é o que a fila diz, `verificado` é o que os artefatos filhos provam (`-` = não verificável) |

### §3.5. Run

Um objeto por execução de waves com `status: em_andamento`, em qualquer casa de sessão
do projeto (e no caminho legado).

| Campo | Tipo | Conteúdo |
|---|---|---|
| `slug` · `plan` | string | o que está sendo executado; `plan` é `—` antes de existir PLAN |
| `waves_concluidas` · `waves_total` | inteiro | progresso gravado pelo ciclo |
| `sessao` | string | id da sessão dona, ou `desconhecida` |
| `casa` | string | pasta da sessão, relativa à raiz |
| `evidencia` | string | classe medida: `processo-vivo` · `ativa` · `inativa` · `reportada` · `sem-medida` |
| `inatividade_min` | inteiro ou `null` | minutos desde a última escrita na casa; `null` quando a classe não mede |
| `dona` | string | leitura resumida da evidência: `viva` (`processo-vivo`, `ativa`) · `morta` (`reportada`, `inativa`) · `incerta` (`sem-medida`) |

A régua de `evidencia` é a do `run-state.sh` (a mesma que decide a posse no `claim`);
`ativa`/`inativa` é o corte de `--stale-min`. `dona: morta` informa — assumir o run
continua sendo ato do `claim`, nunca do leitor.

### §3.6. Degradações

`fonte` é um de: `ficha` · `docs-root` · `slug` (o `--slug` pedido não existe) · `runs` ·
`telemetria` (globais) · `grafo` · `grafo-check` · `index` · `pausa` · `epico` (por slug). `motivo` é texto livre para humano. Fonte degradada deixa
os campos que dependiam dela vazios ou `null`; os demais continuam valendo.

### §3.7. Telemetria

`{dir, formato, exportacao, pendente, lotes}` — `dir` é a pasta lida (relativa à raiz),
`formato` a versão do TSV (§6), `exportacao` é `ligada` ou `desligada` (chave da ficha) e
`lotes` traz um objeto por arquivo, na ordem do nome.

`pendente` mede o que existe no ledger desta máquina e ainda não está em `dir` — `null`
quando a medida degradou:

| Campo | Tipo | Conteúdo |
|---|---|---|
| `lotes` · `eventos_em_lotes` | inteiro | lotes já arquivados sem TSV, e seus eventos. Somem no próximo fecho de ciclo, ou com `ledger.sh <raiz> export --all` |
| `sessoes_abertas` · `eventos_abertos` | inteiro | sessões com evento ainda não arquivado (inclui a que está trabalhando agora), e seus eventos |

Objeto de cada item de `lotes`:

| Campo | Tipo | Conteúdo |
|---|---|---|
| `arquivo` | string | nome do TSV dentro de `dir` |
| `provisorio` | booleano | `true` no arquivo de eventos ainda não reportados (`--ativos`) |
| `eventos` | inteiro | linhas de evento do arquivo |
| `primeiro` · `ultimo` | string ou `null` | menor e maior `ts` do arquivo |
| `por_tipo` | objeto | contagem por tipo do catálogo do ledger; `outro` é tipo fora dele |
| `gates` | objeto | `{aprovado, reprovado, parcial, pendente, sem_veredito}` — eventos `gate` pelo campo `veredito` |

Com `--slug`, as contagens consideram só os eventos daquele slug e o lote sem evento dele
sai da lista. O resumo serve à visão geral; o leitor que precisa da linha do tempo lê os
TSVs de `dir` pelo formato do §6.

## §4. Fontes — quem é dono de cada fato

| Campo | Fonte | Dono da régua |
|---|---|---|
| `docs_root` | `ficha.sh --get docsRoot` | ficha do projeto |
| `specs`, `plans`, contagens, waves | `graph.sh --format=tsv` | `graph-contract.md` |
| `avisos.grafo` | `graph.sh --check` | `graph-contract.md` |
| `avisos.index` | `index-check.sh` | `index-contract.md` |
| `briefs[].pausas_abertas` | `pause.sh report` | `index-contract.md` (Cronologia) |
| `briefs[].fila` | `epic-state.sh` | `index-contract.md` (variação épico) |
| `runs` | `run-state.sh list` | `sdd-conventions.md` ("Estado de run") para as chaves; cabeçalho do `scripts/run-state.sh` para a régua de evidência |
| `telemetria` | arquivos de `ledger.sh export` | §6 deste contrato (formato); `sdd-conventions.md` ("Ledger de sessão") para o catálogo de eventos |

Fato que falta a um leitor entra aqui pela fonte: o script dono passa a emiti-lo e este
contrato o expõe. Leitor que parseia markdown por fora perde a garantia do §5.

## §5. Versionamento

- **Aditivo não muda o `schema`**: campo novo, valor novo em `evidencia` ou `fonte`. O
  leitor ignora o que não conhece.
- **Quebra incrementa o `schema`**: campo removido ou renomeado, tipo trocado, enum de
  `sabor` ou `dona` alterado, mudança de significado de um campo existente. A entrada do
  CHANGELOG da leva nomeia a quebra.
- O leitor confere `schema` antes de ler e recusa versão maior que a que conhece.

## §6. Telemetria — formato do TSV (`ledger.sh export`)

Dono único (decisão 4.518) do arquivo que leva o ledger de sessão para o git. O ledger
continua local e não versionado; o TSV é o derivado commitável dele.

- **Onde**: `<docsRoot>/_meta/telemetry/`. Um arquivo por lote arquivado,
  `<casa>--reported-<aaaammdd-hhmmss>.tsv` (`legado--…` para o ledger fora de casa de
  sessão). Lote exportado nunca é reescrito: o arquivo é imutável depois de criado.
- **Provisório**: `<casa>--ativos.tsv` traz os eventos ainda não reportados e é regravado
  a cada `export --ativos`. O fecho do ciclo não o produz.
- **Linha 1**: `# keelson-telemetry<TAB>1` — o número é a versão do formato. **Linha 2**:
  o cabeçalho das colunas. Demais linhas: um evento cada, ordenadas por `ts`.
- **Dez colunas**, separadas por TAB, sem TAB nem quebra de linha dentro de um valor:

| Coluna | Conteúdo |
|---|---|
| `ts` | instante do evento, ISO 8601 com offset |
| `tipo` | tipo do catálogo do ledger |
| `origem` | papel ou ferramenta que registrou |
| `slug` | slug da demanda; vazio quando o evento não tem |
| `gate` | id do gate (`1-7`, `8`, `9`…); só em `gate` |
| `veredito` | `aprovado` · `reprovado` · `parcial` · `pendente`; só em `gate` |
| `tentativa` | inteiro ≥ 1 — a rodada do gate para aquelas TASKs; só em `gate` |
| `task` | ids de TASK separados por vírgula; só em `gate` |
| `marco` | `largada` · `etapa` · `baseline` · `wave` · `entrega` · `pausa` · `retomada` · `warroom` · `outro`; só em `marco` |
| `texto` | corpo do evento numa linha |

- Coluna vazia significa "não registrado" — o leitor não deduz veredito nem marco do `texto`.
- `texto` é prosa do ciclo e pode citar achado de revisão. O export troca por `[redigido]`
  o valor que tem forma de credencial; a varredura é por padrão, não uma garantia.
  `ref`, `diff_id` e `diff_id_nota` do evento ficam fora do TSV.
- **Versão do formato**: coluna nova no fim e valor novo de enum são aditivos; coluna
  removida, renomeada ou reordenada incrementa o número da linha 1. O `state.sh` declara
  a degradação `telemetria` para o arquivo de versão que não conhece.
- **Leitor na mesma máquina**: `ledger.sh <raiz> export --all --ativos --out <pasta do leitor>`
  entrega a série completa — lotes de todas as sessões e o provisório das abertas — fora do
  repositório, sem commit e sem depender de fecho. É idempotente: pode rodar a cada leitura.
- **Ação de pendência**: o leitor que oferece um botão para `pendente.lotes` executa
  `ledger.sh <raiz> export --all`; os arquivos novos ficam à espera de commit. Sessão aberta
  não tem ação de máquina — fecha pelo relatório dela (`/keelson:report`).
- **Plataforma**: bash 3.2+ e awk POSIX — macOS e Linux, os dois provados no CI. No Windows
  roda sob Git Bash ou WSL, sem prova de CI.
- **Desligar**: `telemetry.export: false` na ficha. O `export` sem `--out` passa a não
  escrever nada; `--out` explícito continua valendo.
