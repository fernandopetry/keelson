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
scripts/state.sh <raiz-do-projeto> --json [--slug <slug>] [--docs-root <dir>] [--stale-min N] [--now <epoch>] [--sem-processos]
```

- `--json` é obrigatório: a flag nomeia o formato deste contrato.
- `--slug` restringe `slugs`, `runs` e as contagens de `telemetria` a um slug.
- `--docs-root` substitui o `docsRoot` da ficha. Sem a flag e sem ficha legível, assume
  `docs` e declara a degradação `ficha`.
- `--stale-min` é o limiar de inatividade da régua de dona (§3.5; default 20). `--now`
  fixa o "agora" dessa medida (teste).
- `--sem-processos` é para o leitor que não enxerga os processos da máquina do projeto
  (container, outra máquina): a régua de dona não os consulta (§3.5).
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
| `estimativa` | objeto ou `null` | estimativas gravadas nos BRIEFs e linhas de calibração do projeto (§3.8); `null` quando a leitura degradou |
| `degradacoes` | lista | fontes globais que falharam: `{fonte, motivo}` (§3.6) |

### §3.2. Slug

Slug é todo diretório de `docs_root` com `specs/`, `plans/`, `tasks/`, `briefs/` ou
`INDEX.md`.

| Campo | Tipo | Conteúdo |
|---|---|---|
| `slug` | string | nome do diretório |
| `titulo` | string ou `null` | o H1 do `INDEX.md` do slug; `null` sem INDEX ou sem H1 |
| `specs` | lista | `{id, titulo, status, estado, arquivo}` — `status` verbatim do artefato; `titulo` e `estado` como no §3.3 |
| `plans` | lista | objeto de PLAN (§3.3) |
| `tasks_sem_plan` | objeto | contagem (§3.3) das TASKs sem aresta `belongs-to` — as de brief avulso |
| `briefs` | lista | objeto de BRIEF (§3.4) |
| `avisos` | objeto | `{grafo, index}` — cada um `{error, warning, info}` com a contagem de achados; `grafo` é `null` quando o slug não tem artefato que o grafo leia |
| `degradacoes` | lista | fontes deste slug que falharam: `{fonte, motivo}` |

`arquivo` é sempre relativo ao diretório do slug.

### §3.3. PLAN

| Campo | Tipo | Conteúdo |
|---|---|---|
| `id` · `status` · `arquivo` | string | `status` verbatim do artefato |
| `titulo` | string ou `null` | o texto do H1 depois de `# <ID>: `; `null` quando o H1 não tem essa forma |
| `estado` | string | `status` traduzido para o vocabulário único: `preparando` · `aguardando` · `pronto` · `em_andamento` · `concluido` · `cancelado` · `substituido` · `outro`. Tabela com dono em `index-contract.md` ("Estado normalizado") |
| `tasks` | objeto | `{total, todo, in_progress, done, blocked, outro}` — TASKs ligadas ao PLAN por `belongs-to`, contadas pelo `Status` do cabeçalho; `outro` é status fora do enum |
| `waves_total` | inteiro | waves distintas declaradas nas TASKs do PLAN |
| `waves_concluidas` | inteiro | waves em que toda TASK está `Done` |

`in_progress` conta o `Status` commitado, que o ciclo raramente grava: a TASK passa de
`Todo` a `Done` na closure. O sinal de trabalho em voo é `runs` (§3.5).

`estado` é tradução do `status` escrito, nunca derivação: PLAN `Approved` com TASKs em
execução continua `pronto` — o andamento está em `tasks`, nas waves e em `runs`. `outro`
é o `status` fora do vocabulário do artefato, o mesmo que o `artifact-lint.sh` acusa.

### §3.4. BRIEF

| Campo | Tipo | Conteúdo |
|---|---|---|
| `arquivo` | string | caminho relativo ao slug |
| `sabor` | string | `formal` · `avulso` · `epico` — pelo nome do arquivo (dono: `index-contract.md`) |
| `status` | string | verbatim do cabeçalho; vazio se ausente. Cada sabor tem vocabulário próprio (`index-contract.md`) |
| `estado` | string | o `status` no vocabulário único do §3.3, pela tabela do sabor |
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
| `dona` | string | leitura resumida da evidência: `viva` (`processo-vivo`, `ativa`) · `morta` (`reportada`, `inativa`) · `incerta` (`sem-medida`; e `inativa` quando `processos_medidos` é `false`) |
| `processos_medidos` | booleano | `false` sob `--sem-processos`: a classe `processo-vivo` não foi consultada e inatividade sozinha não prova morte |

A régua de `evidencia` é a do `run-state.sh` (a mesma que decide a posse no `claim`);
`ativa`/`inativa` é o corte de `--stale-min`. `dona: morta` informa — assumir o run
continua sendo ato do `claim`, nunca do leitor.

### §3.6. Degradações

`fonte` é um de: `ficha` · `docs-root` · `slug` (o `--slug` pedido não existe) · `runs` ·
`telemetria` · `estimativa` (globais) · `grafo` · `grafo-check` · `index` · `pausa` · `epico` (por slug). `motivo` é texto livre para humano. Fonte degradada deixa
os campos que dependiam dela vazios ou `null`; os demais continuam valendo.

### §3.7. Telemetria

`{dir, formato, exportacao, pendente, lotes, custos}` — `dir` é a pasta lida (relativa à
raiz), `formato` a versão do TSV (§6), `exportacao` é `ligada` ou `desligada` (chave da
ficha), `lotes` traz um objeto por arquivo de eventos e `custos` um por arquivo de custo,
os dois na ordem do nome.

`pendente` mede o que existe no ledger desta máquina e ainda não está em `dir` — `null`
quando a medida degradou:

| Campo | Tipo | Conteúdo |
|---|---|---|
| `lotes` · `eventos_em_lotes` | inteiro | lotes já arquivados sem TSV, e seus eventos. Somem na próxima abertura de sessão no projeto, no próximo fecho de ciclo, ou com `ledger.sh <raiz> export --all` |
| `sessoes_abertas` · `eventos_abertos` | inteiro | sessões com evento ainda não arquivado (inclui a que está trabalhando agora), e seus eventos. Sessão parada cuja foto (§6) está em dia não conta |
| `custos` | inteiro | lotes arquivados com log de janela e sem arquivo de custo. Somem pelo mesmo `export --all` |

Objeto de cada item de `lotes`:

| Campo | Tipo | Conteúdo |
|---|---|---|
| `arquivo` | string | nome do TSV dentro de `dir` |
| `provisorio` | booleano | `true` no arquivo de eventos ainda não reportados (`--ativos`) |
| `abandonada` | booleano | `true` na foto de sessão parada sem relatório (`--abandonada`, §6) — os eventos dela ainda podem reaparecer num lote |
| `eventos` | inteiro | linhas de evento do arquivo |
| `primeiro` · `ultimo` | string ou `null` | menor e maior `ts` do arquivo |
| `por_tipo` | objeto | contagem por tipo do catálogo do ledger; `outro` é tipo fora dele |
| `gates` | objeto | `{aprovado, reprovado, parcial, pendente, sem_veredito}` — eventos `gate` pelo campo `veredito` |

Objeto de cada item de `custos` — número não medido sai `null`, nunca `0`:

| Campo | Tipo | Conteúdo |
|---|---|---|
| `arquivo` | string | nome do arquivo de custo dentro de `dir`; o prefixo antes de `.custo.tsv` é o lote de eventos correspondente |
| `lote` | string ou `null` | arquivo de eventos do mesmo lote; `null` quando o lote só tinha log de janela |
| `slugs` | lista | `{slug, eventos}` — os slugs dos eventos desse lote, na ordem do nome. Um item: o custo é daquela demanda. Mais de um: a sessão trabalhou em várias e o custo é do conjunto — a divisão entre elas não é medida |
| `pico_tokens` | inteiro ou `null` | maior janela de contexto da main session no lote |
| `papeis` | lista | `{papel, tokens, spawns, segundos, chamadas}` por tipo de agent despachado — soma dos picos, despachos, duração somada e chamadas de ferramenta |

Com `--slug`, as contagens de `lotes` consideram só os eventos daquele slug e o lote sem
evento dele sai da lista; `custos` traz só os lotes que tocaram o slug. O resumo serve à visão
geral; o leitor que precisa da linha do tempo lê os TSVs de `dir` pelo formato do §6.

### §3.8. Estimativa

`{previstas, calibracao, ilegiveis}` — o que está escrito, sem recálculo. Faixa é par
`[mínimo, máximo]`; valor único repete o número; campo ilegível sai `null`.

| Campo | Tipo | Conteúdo |
|---|---|---|
| `previstas` | lista | um objeto por BRIEF com seção `## Estimativa`: `{slug, arquivo, waves, tasks, total_h, confianca}` — `confianca` é `alta` · `media` · `baixa` ou `null`. Bloco com veredito "não estimável" sai `{slug, arquivo, nao_estimavel: true}` |
| `calibracao` | lista | um objeto por linha de `guidelines/project/estimates.md`: `{data, slug, previsto: {waves, tasks, total_h}, realizado: {waves, tasks, parede_min, trabalho_min}, intervencoes, desvio}` — `parede_min` e `trabalho_min` são a duração medida em minutos, lida dos rótulos `parede` e `trabalho`; `desvio` é a meia linha de prosa da própria linha |
| `ilegiveis` | inteiro | blocos e linhas que parecem do formato e não casam com ele |

Com `--slug`, as duas listas trazem só aquele slug. Duração escrita fora da forma
`<H>h<MM>min` (decimal, faixa, sem rótulo) sai `null`.

## §4. Fontes — quem é dono de cada fato

| Campo | Fonte | Dono da régua |
|---|---|---|
| `docs_root` | `ficha.sh --get docsRoot` | ficha do projeto |
| `specs`, `plans`, contagens, waves | `graph.sh --format=tsv` | `graph-contract.md` |
| `titulo` | H1 do `INDEX.md`, da SPEC e do PLAN, lido pelo próprio `state.sh` | `index-contract.md` (forma do H1 de cada artefato) |
| `estado` | tradução do `status` no `state.sh` | `index-contract.md` ("Estado normalizado") |
| `avisos.grafo` | `graph.sh --check` | `graph-contract.md` |
| `avisos.index` | `index-check.sh` | `index-contract.md` |
| `briefs[].pausas_abertas` | `pause.sh report` | `index-contract.md` (Cronologia) |
| `briefs[].fila` | `epic-state.sh` | `index-contract.md` (variação épico) |
| `runs` | `run-state.sh list` | `sdd-conventions.md` ("Estado de run") para as chaves; cabeçalho do `scripts/run-state.sh` para a régua de evidência |
| `telemetria` | arquivos de `ledger.sh export` | §6 deste contrato (formato); `sdd-conventions.md` ("Ledger de sessão") para o catálogo de eventos |
| `telemetria.custos` | `context-cost.sh --facts`, gravado pelo `ledger.sh export` | §6 deste contrato (formato); `report-contract.md` para o que cada grandeza mede |
| `estimativa` | `estimate-facts.sh` | `estimate-contract.md` (§3 bloco, §4 linha de calibração) |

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
- **Foto de sessão parada** (decisão 4.520): `<casa>--abandonada.tsv`, mesmo formato. O
  `export --all` a grava para a sessão que não é a corrente, tem evento não reportado,
  e está sem escrita há um dia ou mais (`--abandonada-dias N` muda o prazo) — run ou
  war room que ela deixou aberto não a segura. A sessão não é arquivada nem marcada: se
  ela voltar a trabalhar, o `export --all` dela remove a foto, e o relatório gera o lote
  normal. Entre os
  dois momentos o mesmo evento pode estar na foto e num lote — o leitor que soma eventos
  descarta a foto da casa que já tem lote com o mesmo `ts` e `texto`.
- **Foto ou provisório, nunca os dois** (decisão 4.521): o `export --all --ativos` decide
  uma vez por sessão — parada ganha a foto, as demais o provisório — e remove da pasta o
  arquivo do outro tipo que tenha sobrado. O leitor que encontra os dois para a mesma
  sessão (pasta escrita por versão anterior) fica com o provisório. O nome antes de
  `--abandonada`, `--ativos` ou `--reported-` é a sessão: é por ele que se casam os arquivos.
- **Custo do lote** (decisão 4.520): `<casa>--reported-<aaaammdd-hhmmss>.custo.tsv`, ao
  lado do lote que tinha log de janela. Linha 1 `# keelson-telemetry-custo<TAB>1`, linha 2
  o cabeçalho, seis colunas sempre presentes — `fato papel tokens spawns segundos chamadas`
  — e `-` no que não foi medido. Três fatos: `pico` (tokens = maior janela da main
  session), `papel` (um por tipo de agent: tokens somados, despachos, segundos e chamadas
  de ferramenta) e `espera` (spawns = intervalos entre turnos, segundos = soma deles,
  chamadas = pares medidos). O arquivo não tem coluna de evento: o leitor que percorre
  `*.tsv` separa os `.custo.tsv` pelo nome ou pela linha 1.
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
  entrega a série completa — lotes de todas as sessões, o provisório das abertas e a foto das paradas — fora do
  repositório, sem commit e sem depender de fecho. É idempotente: pode rodar a cada leitura.
- **Ação de pendência**: o leitor que oferece um botão para `pendente.lotes` executa
  `ledger.sh <raiz> export --all --ineditos`; os arquivos novos ficam à espera de commit. O mesmo
  comando resolve `pendente.custos` e fotografa a sessão parada; a sessão que está
  trabalhando agora segue em `sessoes_abertas` até o relatório dela.
- **Quando o export roda** (decisão 4.525): na abertura de cada sessão — o hook
  `telemetry-export` chama `export --all --ineditos` em segundo plano, em todo projeto
  com ficha e ledger, sem escrever no contexto — e em todo fecho de ciclo. O hook não
  commita nem arquiva sessão: os arquivos ficam na pasta à espera do próximo commit de
  telemetria.
- **`--ineditos`**: o export não cria, regrava nem remove o arquivo cujo nome alguma
  branch local ou remota já carrega. Arquivo não commitado com o caminho de um commitado
  em outra branch faz o git recusar merge, pull e checkout. O lote nessa situação segue
  em `pendente.lotes` na branch que ainda não o recebeu, até o merge ou o fecho dela.
  A foto de sessão parada que já foi commitada só é atualizada ou removida pelo fecho
  que commita. Usa a flag todo chamador que escreve sem commitar: o hook, o
  `/keelson:report`, o `/keelson:implement` avulso e a ação de pendência do leitor.
- **Plataforma**: bash 3.2+ e awk POSIX — macOS e Linux, os dois provados no CI. No Windows
  roda sob Git Bash ou WSL, sem prova de CI.
- **Desligar**: `telemetry.export: false` na ficha. O `export` sem `--out` passa a não
  escrever nada; `--out` explícito continua valendo.
