# Contrato do estado para máquina — `state.sh --json`

> Dono único (decisão 4.517) do JSON que descreve o estado de um projeto keelson para um
> **leitor externo** (painel, script, integração), e da telemetria que esse leitor
> consome — a referência git e os formatos (§6, decisões 4.518 e 4.526). Mecânica:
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
  ordem `LC_ALL=C`). Os blocos `runs` e `sessoes_claude` dependem do relógio e dos
  processos vivos da máquina: são fatos do instante da leitura.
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
  (container, outra máquina): a régua de dona não os consulta (§3.5) e as sessões do
  Claude Code não são lidas (§3.10).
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
| `sessoes_claude` | lista ou `null` | sessões do Claude Code abertas no projeto, com ou sem run (§3.10); `null` quando não foi medido |
| `telemetria` | objeto ou `null` | resumo dos lotes de telemetria commitados (§3.7); `null` quando `docs_root` não existe |
| `pendencias` | objeto ou `null` | o que está aberto e espera alguém (§3.9); `null` quando a coleta não rodou |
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
| `lista_tasks` | lista | uma TASK por item, na ordem do grafo — objeto abaixo. Vazia quando o slug não tem TASK ou o grafo degradou |
| `briefs` | lista | objeto de BRIEF (§3.4) |
| `avisos` | objeto | `{grafo, index}` — cada um `{error, warning, info}` com a contagem de achados; o `grafo` traz ainda `error_concluida` (quantos dos `error` são de demanda já entregue — etiqueta `[concluida]` do `graph-contract.md` §3) e `warning_legado` (quantos dos `warning` são carência `[legacy]`): `error − error_concluida` é o que afeta trabalho aberto; `grafo` é `null` quando o slug não tem artefato que o grafo leia |
| `degradacoes` | lista | fontes deste slug que falharam: `{fonte, motivo}` |

`arquivo` é sempre relativo ao diretório do slug.

Objeto de cada item de `lista_tasks` (decisão 4.541):

| Campo | Tipo | Conteúdo |
|---|---|---|
| `id` | string | `TASK-MMM-XXX` |
| `titulo` | string ou `null` | o H1 da TASK depois do id; `null` sem H1 nessa forma |
| `plan` | string ou `null` | o PLAN a que pertence; `null` na TASK de brief avulso |
| `wave` | inteiro ou `null` | a wave declarada; `null` sem wave numérica |
| `status` | string | verbatim do artefato |
| `estado` | string | `todo` · `in_progress` · `done` · `blocked` · `outro` — a mesma classe das contagens do §3.3 |
| `arquivo` | string | caminho relativo ao slug |
| `criada` | string ou `null` | `**Data criação**:` da TASK — ISO 8601 com fuso; `null` na TASK que não tem a linha ou a tem vazia (toda TASK anterior ao campo) |
| `iniciada` | string ou `null` | `**Data início**:` — gravada no fecho da TASK; `null` enquanto ela não fecha, em lacuna (`—`) ou em valor que não é um instante |
| `finalizada` | string ou `null` | `**Data conclusão**:` — mesmas regras |

As três datas são lidas, nunca deduzidas: o `status` não muda por elas, e TASK em
execução segue `todo` até o fecho — quem está com ela agora é `runs[].em_voo` (§3.5).

### §3.3. PLAN

| Campo | Tipo | Conteúdo |
|---|---|---|
| `id` · `status` · `arquivo` | string | `status` verbatim do artefato |
| `titulo` | string ou `null` | o texto do H1 depois de `# <ID>: `; `null` quando o H1 não tem essa forma |
| `estado` | string | `status` traduzido para o vocabulário único: `preparando` · `aguardando` · `pronto` · `em_andamento` · `concluido` · `cancelado` · `substituido` · `outro`. Tabela com dono em `index-contract.md` ("Estado normalizado") |
| `tasks` | objeto | `{total, todo, in_progress, done, blocked, outro}` — TASKs ligadas ao PLAN por `belongs-to`, contadas pelo `Status` do cabeçalho; `outro` é status fora do enum |
| `waves_total` | inteiro | waves distintas declaradas nas TASKs do PLAN |
| `waves_concluidas` | inteiro | waves em que toda TASK está `Done` |
| `waves` | lista | um objeto por wave de número inteiro, em ordem: `{wave, tasks}` — `tasks` no mesmo formato da contagem do PLAN (4.531) |

`in_progress` conta o `Status` commitado, que o ciclo raramente grava: a TASK passa de
`Todo` a `Done` na closure. O sinal de trabalho em voo é `runs` (§3.5).

`estado` é tradução do `status` escrito, nunca derivação: PLAN `Approved` com TASKs em
execução continua `pronto` — o andamento está em `tasks`, nas waves e em `runs`. `outro`
é o `status` fora do vocabulário do artefato, o mesmo que o `artifact-lint.sh` acusa.

### §3.4. BRIEF

Arquivo `BRIEF-NNN-<algo>.md` sem `**Status**`, ao lado do `BRIEF-NNN.md`, é anexo do brief e não entra na lista (4.537).

| Campo | Tipo | Conteúdo |
|---|---|---|
| `id` | string | `BRIEF-NNN` do nome do arquivo; no `epico`, o nome do arquivo sem a extensão (o épico não tem número) |
| `titulo` | string ou `null` | texto do H1 depois do ID (no `epico`, depois do rótulo `BRIEF épico:`); `null` sem H1 |
| `arquivo` | string | caminho relativo ao slug |
| `sabor` | string | `formal` · `avulso` · `epico` — pelo nome do arquivo (dono: `index-contract.md`) |
| `status` | string | verbatim do cabeçalho; vazio se ausente. Cada sabor tem vocabulário próprio (`index-contract.md`) |
| `estado` | string | o `status` no vocabulário único do §3.3, pela tabela do sabor |
| `pausas_abertas` | inteiro ou `null` | pausas sem retomada marcada na Cronologia; `null` quando a leitura degradou |
| `commit_pendente` | booleano | só no `avulso`: o brief traz `**Commit**: pendente` **e** ainda não foi commitado nesse estado (`git status` do arquivo não vazio; fora de git vale só o texto) — a mesma leitura do `next-id.sh open-avulsos` (4.536). Avulso `concluido` com `false` é trabalho encerrado — o leitor pode recolhê-lo; com `true`, ainda espera o commit do Diretor |
| `dias_sem_commit` | inteiro ou `null` | só no `avulso` com Status `Aberto`: dias desde o último commit que mexeu no conteúdo do brief (commit de até 3 linhas — acerto de Status — não conta; sem nenhum maior, vale o mais antigo); `null` nos demais, fora de git ou sem commit. Avulso aberto há muitos dias sem commit costuma ser trabalho entregue cujo brief ninguém fechou — o leitor o mostra como parado, não como ativo; quem encerra é o `/keelson:repair`, com o OK do Diretor |
| `execucao` | objeto ou `null` | só no `avulso` (decisão 4.541): o brief visto como execução de uma task em cinco etapas — objeto abaixo. `null` no avulso concluído e já commitado, e quando a leitura degradou |
| `fila` | lista | só no `epico`: `{n, slug, declarado, verificado, divergente}` por fatia — `declarado` é o que a fila diz, verbatim (pode trazer data ou caminho entre parênteses); `verificado` é o que os artefatos filhos provam (`-` = não verificável); `divergente` é o veredito do `epic-state.sh` (4.529): `true`/`false` na fatia `em ciclo` conferida contra os artefatos, `null` nas demais — o leitor usa este campo e nunca compara os dois textos |

Objeto `execucao` do avulso — presente enquanto o brief está `Aberto`, ou `Concluído` com `commit_pendente`:

| Campo | Tipo | Conteúdo |
|---|---|---|
| `etapas` | lista | sempre cinco, nesta ordem: `largada` · `implementacao` · `revisao` · `aceitacao` · `commit` — cada uma `{etapa, estado, ts}` |
| `etapas[].estado` | string | `concluida` · `em_andamento` · `pendente` |
| `etapas[].ts` | string ou `null` | instante em que a etapa se concluiu, quando há fato que o dê; `null` não quer dizer "não aconteceu" |
| `etapa_atual` | string ou `null` | a primeira etapa não concluída; `null` com as cinco concluídas |
| `em_execucao` | booleano | há run em andamento do slug nesta máquina (em qualquer casa de sessão) |
| `parado` | booleano | brief `Aberto` sem run em andamento: começou e ninguém o está conduzindo agora; a etapa em que parou é `etapa_atual` |
| `sem_sequencia` | booleano | `parado` e nada depois da largada: nenhuma passagem, gate ou aceitação |

De onde sai cada etapa — só fato do disco, do instante da `**Largada**:` do brief em diante:

- `largada`: concluída com a marca `**Largada**:` (o `ts` é ela) ou com o brief `Concluído`.
- `implementacao`: em andamento com passagem aberta ao `developer` (§6.7) para este brief;
  concluída quando essa passagem fechou (o `ts` é o fim), ou quando já há gate ou
  passagem de revisor.
- `revisao`: em andamento com gate registrado ou revisor despachado; concluída quando o
  veredito mais recente de cada gate é `aprovado` e não há revisor em voo.
- `aceitacao`: em andamento com passagem ao `po`; concluída com o Status `Concluído`.
- `commit`: concluída com `Concluído` e `commit_pendente: false`.
- Brief sem `**Largada**:` medida: as etapas saem só do Status — nenhum evento é atribuído
  a ele. Dois avulsos abertos no mesmo slug dividem os gates do slug: o leitor não
  distingue de qual é cada um.

### §3.5. Run

Um objeto por execução de waves com `status: em_andamento`, em qualquer casa de sessão
do projeto (e no caminho legado).

| Campo | Tipo | Conteúdo |
|---|---|---|
| `slug` · `plan` | string | o que está sendo executado; `plan` é `—` antes de existir PLAN |
| `waves_concluidas` · `waves_total` | inteiro | progresso gravado pelo ciclo |
| `sessao` | string | id da sessão dona, ou `desconhecida` |
| `casa` | string | pasta da sessão, relativa à raiz |
| `ultima_escrita` | inteiro ou `null` | instante da última escrita na casa, epoch em segundos — medido em toda classe de `evidencia` (4.542); `null` quando não há arquivo a medir |
| `inatividade_seg` | inteiro ou `null` | segundos entre `ultima_escrita` e a leitura; `null` junto com ela |
| `pid` · `entrypoint` · `status` | inteiro · string · string, ou `null` | da sessão do Claude Code cujo id é a `sessao` do run (§3.10); `null` sem sessão viva com esse id ou sob `--sem-processos` |
| `arquivo_sessao` · `transcript` | string ou `null` | caminhos locais dessa sessão, como no §3.10 |
| `evidencia` | string | classe medida: `processo-vivo` · `ativa` · `inativa` · `reportada` · `sem-medida` |
| `inatividade_min` | inteiro ou `null` | minutos desde a última escrita na casa; `null` quando a classe não mede (`processo-vivo`, `reportada`, `sem-medida`) — a medida em toda classe é `inatividade_seg` |
| `dona` | string | leitura resumida da evidência: `viva` (`processo-vivo`, `ativa`) · `morta` (`reportada`, `inativa`) · `incerta` (`sem-medida`; e `inativa` quando `processos_medidos` é `false`) |
| `processos_medidos` | booleano | `false` sob `--sem-processos`: a classe `processo-vivo` não foi consultada e inatividade sozinha não prova morte |

Campos da linha do tempo (decisão 4.541), todos `null` quando o `run-feed.sh` falhou para
aquele run (a degradação `runs` diz qual):

| Campo | Tipo | Conteúdo |
|---|---|---|
| `janela_desde` | string ou `null` | instante a partir do qual os eventos são deste run: o último `marco` `largada` do slug; sem ele, o primeiro evento ou passagem do slug na casa do run; `null` sem nenhum dos dois |
| `eventos_total` | inteiro | eventos na janela, somadas as fontes e tirada a repetição |
| `eventos` | lista | os 60 mais recentes, em ordem crescente de `ts` — objeto abaixo |
| `passagens_medidas` | booleano | a casa do run tem log de passagens (§6.7). `false`: `em_voo` vazio quer dizer "sem marca", não "ninguém trabalhando" |
| `em_voo` | lista | o que está nas mãos de um agent agora: `{agente, objetivo, tasks, brief, desde}` — `tasks` é lista de ids (vazia sem TASK), `brief` é `BRIEF-NNN` ou `null`, `objetivo` é o vocabulário do §6.7 |
| `ritmo` | objeto | `{implementadas, fechadas}` — uma entrada por TASK, sem corte |
| `ritmo.implementadas[]` | objeto | `{task, primeiro, ultimo, commits, commit}` — instante do primeiro e do último commit da janela que cita a TASK (fora o de fecho), quantos foram e o hash do último |
| `ritmo.fechadas[]` | objeto | `{task, ts, commit}` — o commit de fecho da TASK |

Objeto de cada item de `eventos` — campo que não se aplica sai `null`:

| Campo | Tipo | Conteúdo |
|---|---|---|
| `ts` | string | instante, ISO 8601 no fuso `-0300` |
| `fonte` | string | `ledger` (evento vivo ou arquivado desta máquina) · `telemetria` (só na referência git) · `commit` · `passagem` |
| `tipo` | string | um tipo do catálogo do ledger (`gate`, `marco`, `decisao`, `intervencao`, `pendencia`, `fora_de_escopo`, `tracker`, `wave_sequencial`) · `commit_task` (commit que cita uma TASK do slug) · `commit_fecho` (commit de fecho da TASK) · `commit` (commit com o slug no escopo, sem TASK) · `passagem` (agent recebeu o trabalho) · `retorno` (agent devolveu) |
| `origem` | string ou `null` | quem: o papel que registrou o evento, o agent da passagem, ou `commit` |
| `task` | string ou `null` | id da TASK, ou ids separados por vírgula (gate ou passagem de várias); na passagem de avulso, o `BRIEF-NNN` |
| `gate` · `veredito` · `tentativa` | string · string · inteiro, ou `null` | só em `gate`, como no §6.2 |
| `marco` | string ou `null` | só em `marco`, como no §6.2 |
| `objetivo` | string ou `null` | só em `passagem` e `retorno` (§6.7) — `corrigir` no `developer` é a volta da revisão |
| `commit` | string ou `null` | hash curto, nos três tipos de commit |
| `texto` | string ou `null` | corpo de `gate`, `marco` e `tracker` (com a redação de credencial do §6.2) e o assunto do commit, cortados em 200 caracteres; `null` nos demais tipos |

- **Um evento, uma vez**: o mesmo evento no ledger e na telemetria sai só do ledger —
  identidade por `ts` + `tipo` + `origem` + `task`. Dois eventos do ledger com a mesma
  identidade são dois eventos e saem os dois.
- **Commit entra pela mensagem**: cita uma TASK que existe no slug, ou traz o slug no
  escopo; commit cujo escopo é outro slug do projeto fica de fora. A data é a do autor.
  Branch reescrita (squash, rebase) muda esta parte — os eventos do ledger não.
- **`em_voo` descarta** a passagem aberta que uma passagem posterior do mesmo agent e alvo
  substituiu, e a que só cobre TASK já `Done`. Passagem sem TASK cujo retorno não foi
  avisado fica na lista até o run acabar: `desde` e `inatividade_min` dizem a idade.
- **Só run vivo tem linha do tempo.** Depois da Entrega o run sai de `runs` e o leitor
  monta a sequência pelos arquivos da referência (§6.2 e §6.7).
- **Sem fonte mecânica**: "o developer achou furo no plano" não é evento — nenhum papel o
  registra com campo próprio.

A régua de `evidencia` é a do `run-state.sh` (a mesma que decide a posse no `claim`);
`ativa`/`inativa` é o corte de `--stale-min`. `dona: morta` informa — assumir o run
continua sendo ato do `claim`, nunca do leitor.

Sinal de vida de um run `processo-vivo`: `ultima_escrita` diz quando a casa foi tocada, e
`status` com o `updated_at` da sessão (§3.10, pelo mesmo `sessao`) diz o que o Claude Code
declara.

### §3.6. Degradações

`fonte` é um de: `ficha` · `docs-root` · `slug` (o `--slug` pedido não existe) · `runs` ·
`telemetria` · `estimativa` (globais) · `grafo` · `grafo-check` · `index` · `pausa` · `epico` (por slug). `motivo` é texto livre para humano. Fonte degradada deixa
os campos que dependiam dela vazios ou `null`; os demais continuam valendo.

### §3.7. Telemetria

`{dir, formato, exportacao, textos, pendente, lotes, custos, ref, enviado, legado, contatos, chave, passagens}`
— `formato` é a versão do TSV (§6), `exportacao` é `ligada` ou `desligada` (chave da
ficha), `textos` é `ligados` ou `desligados` (§6.5), `lotes` traz um objeto por arquivo de eventos e `custos` um por arquivo de custo,
os dois na ordem do nome. A fonte é a referência git da telemetria (§6) na cópia que este
clone tem — a local, ou a buscada do remoto quando o clone nunca gravou —, somada à pasta
`dir` quando o projeto ainda a carrega na árvore; no arquivo que existe nas duas, vale o
da referência.

| Campo | Tipo | Conteúdo |
|---|---|---|
| `ref` | string | nome da referência git lida (`refs/keelson/telemetry`) |
| `enviado` | string | `sim` (a cópia local é a do remoto) · `nao` (há commit local ainda não enviado) · `sem-remoto` · `sem-ref` (este clone não tem a referência: falta `telemetry-ref.sh <raiz> busca`) · `sem-git` |
| `legado` | inteiro | arquivos de telemetria que a branch corrente ainda rastreia em `dir`; saem com `telemetry-ref.sh <raiz> retira` |
| `dir` | string | pasta da árvore onde a telemetria morava (relativa à raiz) — lida só enquanto `legado` > 0 ou há arquivo solto nela |
| `contatos` | lista | um objeto por arquivo de contatos humanos (§6): `{arquivo, contatos, perguntas, primeiro, ultimo}` — `contatos` conta as linhas, `perguntas` as que respondem a uma pergunta do agente |
| `textos` | string | `ligados` · `desligados` — se os textos sob chave (§6.5) saem nesta máquina; `desligados` também quando `exportacao` é `desligada` |
| `chave` | lista | um objeto por mudança registrada das chaves de exportação (§6.5): `{ts, estado, quem, origem, commit}`, na ordem do `ts`; `estado` é `desligada` · `sem-texto` · `ligada` |
| `passagens` | lista | um objeto por arquivo de passagens de trabalho (§6.7): `{arquivo, passagens, sem_fim, primeiro, ultimo}` — `passagens` conta as linhas, `sem_fim` as que não têm marca de fim, `primeiro` e `ultimo` o menor e o maior `inicio`. Lista vazia sem arquivo; com `--slug`, contam só as linhas daquele slug e o arquivo sem linha dele sai da lista |

`pendente` mede o que existe no ledger desta máquina e ainda não está na referência —
`null` quando a medida degradou:

| Campo | Tipo | Conteúdo |
|---|---|---|
| `lotes` · `eventos_em_lotes` | inteiro | lotes já arquivados sem TSV, e seus eventos. Somem na próxima abertura de sessão no projeto, no próximo fecho de ciclo, ou com `ledger.sh <raiz> export --all` |
| `sessoes_abertas` · `eventos_abertos` | inteiro | sessões com evento ainda não arquivado (inclui a que está trabalhando agora), e seus eventos. Sessão parada cuja foto (§6) está em dia não conta |
| `custos` | inteiro | lotes arquivados com log de janela e sem arquivo de custo. Somem pelo mesmo `export --all` |

Objeto de cada item de `lotes`:

| Campo | Tipo | Conteúdo |
|---|---|---|
| `arquivo` | string | nome do TSV na referência |
| `provisorio` | booleano | `true` no arquivo de eventos ainda não reportados (`--ativos`) |
| `abandonada` | booleano | `true` na foto de sessão parada sem relatório (`--abandonada`, §6) — os eventos dela ainda podem reaparecer num lote |
| `eventos` | inteiro | linhas de evento do arquivo |
| `primeiro` · `ultimo` | string ou `null` | menor e maior `ts` do arquivo |
| `por_tipo` | objeto | contagem por tipo do catálogo do ledger; `outro` é tipo fora dele |
| `gates` | objeto | `{aprovado, reprovado, parcial, pendente, sem_veredito}` — eventos `gate` pelo campo `veredito` |

Objeto de cada item de `custos` — número não medido sai `null`, nunca `0`:

| Campo | Tipo | Conteúdo |
|---|---|---|
| `arquivo` | string | nome do arquivo de custo na referência; o prefixo antes de `.custo.tsv` é o lote de eventos correspondente |
| `lote` | string ou `null` | arquivo de eventos do mesmo lote; `null` quando o lote só tinha log de janela |
| `slugs` | lista | `{slug, eventos}` — os slugs dos eventos desse lote, na ordem do nome. Um item: o custo é daquela demanda. Mais de um: a sessão trabalhou em várias e o custo é do conjunto — a divisão entre elas não é medida |
| `pico_tokens` | inteiro ou `null` | maior janela de contexto da main session no lote |
| `papeis` | lista | `{papel, tokens, spawns, segundos, chamadas}` por tipo de agent despachado — soma dos picos, despachos, duração somada e chamadas de ferramenta |

Com `--slug`, as contagens de `lotes` consideram só os eventos daquele slug e o lote sem
evento dele sai da lista; `custos` traz só os lotes que tocaram o slug. O resumo serve à visão
geral; o leitor que precisa da linha do tempo lê os TSVs da referência
(`telemetry-ref.sh <raiz> materializa`) pelo formato do §6.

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

### §3.9. Pendências

`{riscos, duvidas_produto, handoffs, dividas, aguardando, perguntas_abertas}` (decisão
4.531) — seis listas, cada item com o `slug` a que pertence quando há um. Lista vazia é
"nada aberto naquela fonte". Com `--slug`, só os itens daquele slug; `dividas` é do
projeto e sai inteira.

| Lista | Item | Conteúdo |
|---|---|---|
| `riscos` | `{slug, id, risco, mitigacao, origem}` | linhas da tabela `## Riscos ativos` do INDEX, células como escritas |
| `duvidas_produto` | `{slug, brief, id, bloqueia_nucleo, desde, texto}` | itens de `### Pendentes a produto` do BRIEF; `desde` é a data de `pendente desde <data>` ou `null` |
| `handoffs` | `{slug, id, worktree, branch, pendentes, total}` | handoffs de verificação com `status: Pendente`; `pendentes` de `total` itens sem evidência — os dois `null` quando o handoff não tem item no formato do roteiro (segue pendente, sem contagem); `worktree` relativo à raiz (`.` = a própria) |
| `dividas` | `{commit, data, sensivel, texto}` | linhas abertas do `DEBT.md` — commit feito em janela de warroom ainda sem verificação |
| `aguardando` | `{ts, origem, slug, aguarda, casa, casa_parada, texto}` | eventos `pendencia` ainda ativos no ledger desta máquina; `aguarda` é `diretor` · `produto` · `time` ou `null` (não declarado) |
| `perguntas_abertas` | `{ts, casa, slug, casa_parada, texto}` | sessão parada numa pergunta estruturada ao humano, ainda sem resposta |

- `aguardando` e `perguntas_abertas` vêm de `thoughts/local`, que não é versionado: valem
  para a máquina em que o script roda. As outras quatro vêm de arquivos versionados.
- `aguardando` com `aguarda: "diretor"` é a pergunta que o time estacionou e seguiu pelo
  default; ela sai da lista quando o relatório seguinte a arquiva como respondida.
- `casa_parada` é `true` quando nada foi escrito na pasta da sessão há um dia ou mais.
  Sessão que nunca fechou relatório deixa as pendências dela ativas: o leitor mostra por
  padrão só `casa_parada: false` e trata as demais como resíduo a revisar.
- `perguntas_abertas` fecha na resposta ou na fala seguinte do agente (pergunta
  dispensada). Sessão morta com a pergunta na tela deixa o item na lista, com
  `casa_parada: true` no dia seguinte.
- Pergunta feita em texto corrido, fora da pergunta estruturada, só aparece quando o time
  a registra como `pendencia`.
- `texto` de `aguardando` e `perguntas_abertas` passa pela redação de credencial do §6.2.

### §3.10. Sessões do Claude Code

Um objeto por sessão do Claude Code **viva** na máquina cujo diretório é a raiz do
projeto, uma worktree dele (`git worktree list`) ou pasta dentro delas — terminal,
extensão de editor ou aplicativo, com ou sem run (decisão 4.542). Ordenadas pelo id.

| Campo | Tipo | Conteúdo |
|---|---|---|
| `sessao` | string | id da sessão — o mesmo valor de `runs[].sessao` quando ela conduz um run |
| `pid` | inteiro | processo da sessão, vivo na leitura |
| `cwd` | string | diretório da sessão, como o Claude Code gravou |
| `entrypoint` | string ou `null` | por onde a sessão foi aberta, como o Claude Code declara (ex.: `cli`, `claude-vscode`) |
| `status` | string ou `null` | estado declarado pelo Claude Code (ex.: `idle`, `busy`) |
| `updated_at` | inteiro ou `null` | última atualização declarada, epoch em **milissegundos** |
| `arquivo_sessao` | string | caminho absoluto do arquivo de onde a linha saiu |
| `transcript` | string ou `null` | caminho absoluto do `<sessao>.jsonl` da conversa; `null` quando não existe |

- **`null` é "não medido", `[]` é "nenhuma"**: a lista vem `null` sob `--sem-processos` e
  quando a pasta de sessões do Claude Code não existe. Nenhum dos dois é degradação.
- **A fonte não é do keelson.** Os arquivos `<pid>.json` de
  `${CLAUDE_CONFIG_DIR:-~/.claude}/sessions/` são formato interno do Claude Code. Arquivo
  ilegível ou de forma inesperada é pulado, e campo que não foi lido sai `null`. Mudança
  de formato do lado de lá esvazia a lista sem aviso: o leitor trata a lista como
  complemento, nunca como prova de que não há sessão.
- **Só caminho e metadado operacional.** Dos arquivos de sessão saem os campos da tabela
  e nada mais; chave, socket e conteúdo de conversa não são lidos. O `transcript` é
  conversa do humano: o JSON entrega o caminho, e abrir o arquivo é decisão do leitor.
- **Caminhos absolutos da máquina que leu**: valem só nela e carregam o diretório pessoal
  do usuário. O estado com este bloco não é para commit nem para envio a terceiros.
- `entrypoint` e `status` são repassados como vieram: valor novo do Claude Code aparece
  sem mudança de `schema`.
- **Leitura leve**: `run-state.sh <raiz> sessions` devolve só este bloco, em TSV, para o
  leitor que consulta a cada poucos segundos; `run-state.sh <raiz> list --detalhe` devolve
  os runs com as colunas novas, sem o resto do estado.

## §4. Fontes — quem é dono de cada fato

| Campo | Fonte | Dono da régua |
|---|---|---|
| `docs_root` | `ficha.sh --get docsRoot` | ficha do projeto |
| `specs`, `plans`, contagens, waves | `graph.sh --format=tsv` | `graph-contract.md` |
| `titulo` | H1 do `INDEX.md`, da SPEC, do PLAN e do BRIEF, lido pelo próprio `state.sh` | `index-contract.md` (forma do H1 de cada artefato) |
| `estado` | tradução do `status` no `state.sh` | `index-contract.md` ("Estado normalizado") |
| `avisos.grafo` | `graph.sh --check` | `graph-contract.md` |
| `avisos.index` | `index-check.sh` | `index-contract.md` |
| `briefs[].pausas_abertas` | `pause.sh report` | `index-contract.md` (Cronologia) |
| `briefs[].fila` | `epic-state.sh` | `index-contract.md` (variação épico) |
| `runs` | `run-state.sh list` | `sdd-conventions.md` ("Estado de run") para as chaves; cabeçalho do `scripts/run-state.sh` para a régua de evidência |
| `runs[].ultima_escrita`, `.inatividade_seg`, `.pid`, `.entrypoint`, `.status`, `.arquivo_sessao`, `.transcript` | `run-state.sh list --detalhe` | cabeçalho do `scripts/run-state.sh` (colunas depois da 10ª) |
| `sessoes_claude` | `run-state.sh sessions` | cabeçalho do `scripts/run-state.sh`; §3.10 deste contrato. O formato de origem é do Claude Code |
| `lista_tasks` | nós `TASK` do `graph.sh --format=tsv`; datas e título de `task-dates.sh list` | `graph-contract.md`; cabeçalho do `scripts/task-dates.sh` e o template da TASK |
| `briefs[].execucao` | `run-feed.sh … avulso` | cabeçalho do `scripts/run-feed.sh`; §3.4 deste contrato |
| `runs[].eventos`, `.em_voo`, `.ritmo` | `run-feed.sh … run` (ledger, telemetria, `passagem.sh`, `git log`) | cabeçalho do `scripts/run-feed.sh`; §3.5 e §6.7 deste contrato; `commit-convention.md` para a forma do commit |
| `telemetria` | arquivos de `ledger.sh export` | §6 deste contrato (formato); `sdd-conventions.md` ("Ledger de sessão") para o catálogo de eventos |
| `telemetria.custos` | `context-cost.sh --facts`, gravado pelo `ledger.sh export` | §6 deste contrato (formato); `report-contract.md` para o que cada grandeza mede |
| `estimativa` | `estimate-facts.sh` | `estimate-contract.md` (§3 bloco, §4 linha de calibração) |
| `pendencias.riscos`, `.duvidas_produto` | INDEX e BRIEF, lidos pelo próprio `state.sh` | `index-contract.md` (tabela de riscos; seção `## Perguntas` do BRIEF) |
| `pendencias.handoffs` | `handoff-scan.sh` | `handoff-protocol.md` |
| `pendencias.dividas` | `warroom.sh open-debts` | `warroom-contract.md` |
| `pendencias.aguardando`, `.perguntas_abertas` | `ledger.sh pending` | `sdd-conventions.md` ("Ledger de sessão"); cabeçalho do `hooks/contact-marker.sh` |

Fato que falta a um leitor entra aqui pela fonte: o script dono passa a emiti-lo e este
contrato o expõe. Leitor que parseia markdown por fora perde a garantia do §5.

## §5. Versionamento

- **Aditivo não muda o `schema`**: campo novo, valor novo em `evidencia` ou `fonte`. O
  leitor ignora o que não conhece.
- **Quebra incrementa o `schema`**: campo removido ou renomeado, tipo trocado, enum de
  `sabor` ou `dona` alterado, mudança de significado de um campo existente. A entrada do
  CHANGELOG da leva nomeia a quebra.
- O leitor confere `schema` antes de ler e recusa versão maior que a que conhece.

## §6. Telemetria — a referência git e o formato dos arquivos

Dono único (decisões 4.518 e 4.526) do que leva o ledger de sessão para o git. O ledger
continua local e não versionado; a telemetria é o derivado dele, gravado numa referência
git própria — fora da árvore, do índice e do histórico das branches do projeto.

### §6.1. Onde mora e quem grava

- **Onde**: a referência `refs/keelson/telemetry` do repositório do projeto. Cada commit
  dela carrega todos os arquivos de telemetria, soltos na raiz; projeto que mora numa
  subpasta do repositório grava na mesma subpasta dentro da referência. Nenhum arquivo
  de telemetria entra em `<docsRoot>/`: varredura, lint ou teste do projeto sobre a
  árvore não os encontra, e merge, squash, rebase e troca de branch não os tocam.
- **Dono da mecânica**: `scripts/telemetry-ref.sh <raiz> <ação>`.

| Ação | Efeito |
|---|---|
| `sync [--sem-rede] [--se-antigo <min>]` | busca a cópia do remoto, une com a local, exporta o que falta do ledger, grava um commit na referência e o envia. Sem mudança, não cria commit |
| `busca` | traz a referência do remoto para `refs/keelson/telemetry-origin`, sem gravar nada local — é o passo do leitor em outro clone |
| `materializa --out <pasta>` | escreve os arquivos da referência em `<pasta>` e imprime o diretório com os deste projeto |
| `estado` | fatos em TSV: `ref`, `local`, `origem`, `remoto`, `enviado`, `legado` |
| `retira` | tira do índice e do disco os arquivos que a branch corrente ainda rastreia em `<docsRoot>/_meta/telemetry/` e que a referência já carrega; o commit da remoção é de quem chamou |

- **Sem tocar o projeto**: o `sync` usa índice e pasta de trabalho próprios, dentro do
  diretório git (`keelson-telemetry/`); `git status` do projeto sai igual antes e depois.
- **Envio**: `git push` só dessa referência, para o remoto `origin`, sem rodar os hooks de
  `pre-push` do projeto — o que sobe não é código e não passa pela suíte dele —, sem pedir
  credencial no terminal e com tempo limite. O commit usa identidade fixa `keelson`, sem
  assinatura: máquina sem `user.name` ou com assinatura obrigatória grava igual.
- **Duas máquinas**: envio recusado por a cópia do remoto ter andado → busca, une e tenta
  de novo, até três vezes. A união é por arquivo: o que só um lado tem entra; o que um
  lado apagou depois da base comum sai; arquivo alterado nos dois fica com o local.
- **Sem remoto, sem rede ou envio recusado**: o commit fica local, `enviado` sai `nao` e a
  próxima execução envia. Projeto sem git: nada é gravado e o `sync` declara em uma linha.
- **Clone não traz a referência**: `git clone` e `git fetch` comuns ignoram
  `refs/keelson/*`. O leitor em outro clone roda `busca` antes de ler.
- **Quando roda**: na abertura de cada sessão (hook `telemetry-export`, em segundo plano,
  sem escrever no contexto), no fim de turno quando a última execução tem meia hora ou
  mais, e em todo fecho de ciclo (`ledger.sh <raiz> export --all`). Basta a ficha.
- **Telemetria que ainda está na árvore**: arquivo de `<docsRoot>/_meta/telemetry/` que
  alguma branch local ou remota carrega é copiado para a referência; o arquivo solto, não
  rastreado, é copiado e removido do disco. O rastreado sai pela ação `retira`, no fecho
  do ciclo de cada branch.

### §6.2. Arquivos de eventos

- Um arquivo por lote arquivado, `<casa>--reported-<aaaammdd-hhmmss>.tsv` (`legado--…`
  para o ledger fora de casa de sessão). Lote exportado nunca é reescrito.
- **Provisório**: `<casa>--ativos.tsv` traz os eventos ainda não reportados e é regravado
  a cada execução.
- **Foto de sessão parada** (decisão 4.520): `<casa>--abandonada.tsv`, mesmo formato,
  para a sessão que não é a corrente, tem evento não reportado e está sem escrita há um
  dia ou mais (`--abandonada-dias N` muda o prazo) — run ou war room que ela deixou aberto
  não a segura. A sessão não é arquivada nem marcada: se ela voltar a trabalhar, a foto
  sai, e o relatório gera o lote normal. Entre os dois momentos o mesmo evento pode estar
  na foto e num lote — o leitor que soma eventos descarta a foto da casa que já tem lote
  com o mesmo `ts` e `texto`.
- **Foto ou provisório, nunca os dois** (decisão 4.521): parada ganha a foto, as demais o
  provisório. O leitor que encontra os dois para a mesma sessão fica com o provisório. O
  nome antes de `--abandonada`, `--ativos` ou `--reported-` é a sessão: é por ele que se
  casam os arquivos.
- **Linha 1**: `# keelson-telemetry<TAB>1` — o número é a versão do formato. **Linha 2**:
  o cabeçalho das colunas. Demais linhas: um evento cada, ordenadas por `ts`.
- **Onze colunas**, separadas por TAB, sem TAB nem quebra de linha dentro de um valor.
  Arquivo gravado antes da coluna `natureza` tem dez: o leitor indexa pelo cabeçalho.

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
| `natureza` | `veto` · `ambiguidade` · `escopo` · `irreversivel` · `diretriz` · `correcao` · `handoff` · `outro`; só em `intervencao` |

- Coluna vazia significa "não registrado" — o leitor não deduz veredito, marco nem
  natureza do `texto`.
- `texto` é prosa do ciclo e pode citar achado de revisão. O export troca por `[redigido]`
  o valor que tem forma de credencial; a varredura é por padrão, não uma garantia.
- `texto` vazio em evento que não é `gate`, `marco` nem `tracker` também significa
  "exportado com os textos desligados" (§6.5): as demais colunas valem igual.
  `ref`, `diff_id` e `diff_id_nota` do evento ficam fora do TSV.

### §6.3. Custo do lote

`<casa>--reported-<aaaammdd-hhmmss>.custo.tsv` (decisão 4.520), para o lote que tinha log
de janela. Linha 1 `# keelson-telemetry-custo<TAB>1`, linha 2 o cabeçalho, seis colunas
sempre presentes — `fato papel tokens spawns segundos chamadas` — e `-` no que não foi
medido. Três fatos: `pico` (tokens = maior janela da main session), `papel` (um por tipo
de agent: tokens somados, despachos, segundos e chamadas de ferramenta) e `espera`
(spawns = intervalos entre turnos, segundos = soma deles, chamadas = pares medidos).

### §6.4. Contatos humanos

`<casa>.contato.tsv` (decisão 4.526) — uma linha por vez que o humano falou com a sessão,
capturada por hook, sem o agente anotar nada. Linha 1 `# keelson-telemetry-contato<TAB>1`,
linha 2 o cabeçalho, sete colunas:

| Coluna | Conteúdo |
|---|---|
| `ts` | instante em que o humano respondeu ou escreveu |
| `ts_pergunta` | instante em que o agente parou à espera; vazio na primeira mensagem da sessão e na via `pergunta` |
| `espera_s` | segundos entre os dois; `-` quando não medido |
| `via` | `mensagem` (o humano escreveu no chat) · `pergunta` (respondeu a uma pergunta estruturada do agente) |
| `slug` | slug do último evento do ledger daquela sessão até o instante; vazio sem evento |
| `pergunta` | fim da última fala do agente antes da mensagem, ou o texto da pergunta estruturada |
| `resposta` | começo do que o humano escreveu, ou a opção escolhida |

- `pergunta` e `resposta` são cortadas em tamanho fixo e passam pela mesma redação de
  credencial do `texto`. Mensagem que o harness injeta (notificação de tarefa, lembrete de
  sistema) não é contato.
- O arquivo é regravado enquanto a sessão recebe contato; o leitor casa com os eventos
  pelo nome da casa e pelo `ts`.
- A série responde "quantas vezes, quando e sobre o quê o humano foi acionado"; a
  `intervencao` do ledger (§6.2, coluna `natureza`) é a leitura do time sobre a mesma
  resposta. O leitor não soma as duas.

### §6.5. O que sai sempre e o que tem chave

- **Sai sempre** (decisão 4.539): as colunas estruturadas de todo evento, o `texto` dos
  eventos `gate`, `marco` e `tracker`, o custo do lote (§6.3) e as passagens de trabalho
  (§6.7).
- **Sob a chave `telemetry.exportTexts`** (ausente vale `true`): o `texto` dos demais
  tipos de evento — `decisao`, `intervencao`, `pendencia`, `fora_de_escopo`,
  `wave_sequencial` — e os contatos humanos (§6.4), captura inclusive. Com `false`, o
  evento sai com `texto` vazio e o arquivo de contatos não é gravado; vale também para
  `ledger.sh export --out <pasta>`.
- **Arquivo já gravado não muda**: lote exportado com texto segue com ele depois de
  desligar, e lote exportado sem texto segue sem ele depois de religar.
- **`telemetry.export: false`** (chave de versão anterior): nada é exportado nem
  capturado, até o `/keelson:init` seguinte migrar a ficha para
  `telemetry.exportTexts: false`. `ledger.sh export --out <pasta>` explícito continua
  valendo.
- **A mudança da chave é registrada** (decisão 4.526): a primeira execução que encontra as
  chaves num estado diferente do último que esta máquina viu grava
  `chave--<estado>-<sufixo>.chave.tsv` na referência e o envia — é o único arquivo
  gravado com `telemetry.export: false`. Linha 1 `# keelson-telemetry-chave<TAB>1`, linha 2 o
  cabeçalho, uma linha de dado:

| Coluna | Conteúdo |
|---|---|
| `ts` | instante da mudança: data do commit, ou da detecção quando a ficha mudou sem commit |
| `estado` | `desligada` (`telemetry.export: false`) · `sem-texto` (`telemetry.exportTexts: false`) · `ligada` |
| `quem` · `email` | autor do commit que mudou a ficha; sem commit, o `user.name`/`user.email` da máquina |
| `origem` | `commit` · `local` |
| `commit` | hash do commit que mudou a chave; vazio em `local` |

- Com origem `commit` o nome do arquivo leva o hash: duas máquinas que veem a mesma
  mudança gravam o mesmo arquivo. O estado inicial `ligada` de um projeto não gera arquivo.

### §6.6. Leitor

- **Versão do formato**: coluna nova no fim e valor novo de enum são aditivos; coluna
  removida, renomeada ou reordenada incrementa o número da linha 1 daquele arquivo. O
  `state.sh` declara a degradação `telemetria` para o arquivo de versão que não conhece.
  O leitor que percorre os arquivos separa os tipos pela linha 1 ou pelo sufixo do nome
  e ignora o que não conhece.
- **Leitor em qualquer clone**: `telemetry-ref.sh <raiz> busca`, depois `state.sh --json`
  para o resumo ou `telemetry-ref.sh <raiz> materializa --out <pasta do leitor>` para a
  linha do tempo. Nenhum dos três escreve na árvore do projeto nem na referência.
- **Leitor na máquina que trabalha**: `ledger.sh <raiz> export --all --ativos --out <pasta
  do leitor>` entrega o que o ledger local tem, sem rede e sem gravar a referência.
- **Ação de pendência**: o leitor que oferece um botão para `pendente.lotes` ou para
  `enviado: nao` executa `ledger.sh <raiz> export --all`. A sessão que está trabalhando
  agora segue em `sessoes_abertas` até o relatório dela.
- **Plataforma**: bash 3.2+, awk POSIX e git — macOS e Linux, os dois provados no CI. No
  Windows roda sob Git Bash ou WSL, sem prova de CI.

### §6.7. Passagens de trabalho

`<casa>.passagem.tsv` (decisão 4.540) — uma linha por vez que a sessão passou trabalho a
um agent do plugin (`keelson:*`), capturada por hook no despacho e no retorno, sem o
agente anotar nada. Linha 1 `# keelson-telemetry-passagem<TAB>1`, linha 2 o cabeçalho,
nove colunas, na ordem do `inicio`:

| Coluna | Conteúdo |
|---|---|
| `inicio` | instante do despacho, ISO 8601 com fuso |
| `fim` | instante em que o agent devolveu; vazio sem marca de fim |
| `duracao_s` | segundos inteiros entre os dois; `-` sem `fim` |
| `agente` | id do agent sem o prefixo do plugin (`developer`, `code-reviewer`, `qa`…) |
| `objetivo` | vocabulário fechado, abaixo |
| `slug` | slug do artefato citado no despacho; sem artefato, o do run em andamento da sessão quando é um só; senão vazio |
| `task` | ids `TASK-MMM-XXX` do despacho, separados por vírgula (até 12); vazio quando não cita TASK |
| `brief` | `BRIEF-NNN` quando o despacho cita o arquivo de um brief e nenhuma TASK; senão vazio |
| `fim_fonte` | `hook` (o harness avisou o retorno) · `-` (sem marca de fim) |

- **`objetivo`** sai do papel: `implementar` · `corrigir` (developer que volta ao mesmo
  alvo na mesma sessão) · `revisar` (code-reviewer) · `verificar-comportamento` (qa) ·
  `seguranca` · `performance` · `design` · `validar` (po) · `criticar` (product-analyst) ·
  `decompor` (pm) · `redigir` (scribe) · `sincronizar` (tracker-sync) · `explorar`
  (code-scout) · `estimar` · `refinar-processo` (agile-coach) · `gerar-perfil`
  (staff-engineer) · `outro` (agent do plugin fora desta lista).
- **Sem marca de fim** quer dizer uma de três coisas, que este arquivo não distingue: o
  agent ainda trabalha, o aviso de retorno não chegou, ou o despacho foi recusado antes
  de começar. O leitor que precisa do estado corrente usa `runs[].em_voo` (§3.5).
- **Chamada repetida não é outra passagem**: o despacho repetido em até dois minutos
  para o mesmo agent e a mesma TASK ou brief, com o anterior ainda aberto, é a repetição
  de uma chamada recusada e continua a mesma passagem. Despacho sem TASK nem brief nunca
  é tratado assim: a chamada recusada desse tipo fica como passagem sem marca de fim.
- **O que não vira passagem**: subagent fora do plugin, teammate do modo teams, e a
  sessão sem id (nada é gravado em vez de gravar sem dono).
- **O arquivo é regravado** enquanto a sessão despacha; o leitor casa com os eventos pelo
  nome da casa e pelo instante. Não entra em `pendente` (§3.7).
- **Duração do despacho tem duas medidas.** `duracao_s` é relógio de parede por passagem;
  `segundos` do custo do lote (§6.3) é a soma por papel medida pelo log de janela. O
  leitor não soma as duas.
- **Nenhum texto do despacho é exportado** — só as colunas acima.
- Quem consolida o log da casa é `scripts/passagem.sh <casa> [--abertas]`, que imprime as
  mesmas nove colunas sem cabeçalho.
