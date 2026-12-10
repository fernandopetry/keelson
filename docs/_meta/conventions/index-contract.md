# Artefatos, IDs e contrato do INDEX

> Fonte única: árvore de artefatos, IDs, contrato da tabela "PLANs",
> template canônico do INDEX.md e receita de atualização — nenhum comando redefine nada disso.

```
<docsRoot>/                    # docsRoot da ficha; "docs/" por padrão
├── _meta/
│   └── learning-log.md        # ledger do auto-aprendizado (mantido pelo agile-coach)
└── <slug>/
    ├── INDEX.md               # estado atual (GERADO — não editar)
    ├── briefs/BRIEF-NNN.md    # intenção do Diretor + interpretação do PO (contrato abaixo; vazio na maioria dos slugs)
    │       └── BRIEF-MMM-*-avulso.md  # 3º sabor: mudança avulsa, sem SPEC/PLAN (decisão 4.86)
    ├── origin/                # documento de produto guardado pela forja, só texto (decisão 4.524; vazio na maioria dos slugs)
    ├── specs/SPEC-NNN-*.md
    ├── plans/PLAN-MMM-*.md
    ├── tasks/
    │   ├── TASK-MMM-INDEX.md
    │   └── TASK-MMM-XXX-*.md
    ├── handoffs/HANDOFF-*.md  # verificação de tela pendente (ver handoff-protocol.md; vazio na maioria dos slugs)
    └── legacy/                # docs pré-migração (quando aplicável)
```

| ID | Significado | Escopo da numeração |
|---|---|---|
| `BRIEF-NNN` | Brief da demanda — pedido do Diretor + interpretação do PO (contrato Diretor–PO, decisões 4.37/4.38) | NNN = nº da SPEC pareada (1:1); sabor **avulso** usa MMM próprio do alocador único (4.86) |
| `FR-NNN-XXX` / `NFR-NNN-XXX` | Requisito funcional / não-funcional | NNN = nº da SPEC |
| `AC-NNN-XXX` | Critério de aceitação (Given-When-Then) | NNN = nº da SPEC |
| `RISK-NNN-XXX` / `A-NNN-XXX` / `Q-NNN-XXX` | Risco / premissa / questão aberta | NNN = nº da SPEC |
| `FEAT-NNN-XXX` | Funcionalidade — fluxo entregável, unidade de teste do QA (camada opcional: só com 2+ fluxos na SPEC; decisão 4.27) | NNN = nº da SPEC |
| `COMP-MMM-XXX` | Componente | MMM = nº do PLAN |
| `DEC-MMM-XXX` | Decisão arquitetural — nova/irreversível/exceção em forma completa (alternativas e flag `Irreversível`); herdada de ficha/perfil/INDEX/SPEC em uma linha com a fonte (4.422) | MMM = nº do PLAN |
| `TRISK-MMM-XXX` | Risco técnico | MMM = nº do PLAN |
| `TASK-MMM-XXX` | Tarefa | MMM = âncora à qual pertence: PLAN (campo `**Pertence a**:`) **ou** brief avulso (campo `**Brief**:` — decisão 4.86); nunca os dois |

Nomes de arquivo de TASK por tipo: `-fix-` (bugfix), `-refactor-` (refactor), `-chore-` (chore); sem sufixo = feature.

**Alocação de número (decisão 4.86)**: número novo de artefato numerado do slug — SPEC
(com seu BRIEF pareado), PLAN ou brief avulso — sai de um **alocador único**:
`max(todos os NNN e MMM já usados no slug) + 1`. O executor canônico é
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/next-id.sh" <dir-do-slug> alloc` (e `task <MMM>` para o
próximo XXX de TASK — decisão 4.151) — sempre via `bash`, a forma que não depende do bit
de execução do pacote instalado (4.195); o `--check` confere o pareamento brief ↔ SPEC.
Números iguais entre tipos (ex.: SPEC-001 + PLAN-001) são válidos, e **densidade por tipo
não é contrato** — PLAN-002 seguido de PLAN-004 é normal quando o 003 foi um avulso ou
uma SPEC.

### Contrato do BRIEF (fonte única — decisão 4.38)

O BRIEF é o artefato-âncora do contrato Diretor–PO (4.37): o pedido do Diretor capturado
**como dito** + a interpretação do PO. O PO valida SPEC e entrega **contra ele** — nunca
contra a própria opinião. No **ciclo formal** (rota feature/risco do
`/keelson:auto` e do `/keelson:guided`) é pareado 1:1 com a SPEC que nasce dele — o NNN é
alocado pela mesma varredura que numera a SPEC; bug/refactor **no ciclo** usam espelho
inline sem arquivo, e trivial não tem brief. Fora do ciclo, a mudança avulsa usa o
**3º sabor** (variação avulsa, decisão 4.86 — abaixo).

```markdown
# BRIEF-NNN: <título curto da demanda>

**Slug**: <slug>
**Status**: Emitido | Aceito | Vetado
**Data**: <YYYY-MM-DD>
**Largada**: <YYYY-MM-DDTHH:MM:SS-0300 — medida com `TZ=America/Sao_Paulo date`, nunca estimada>
**SPEC**: SPEC-NNN
**Epico**: <caminho do BRIEF épico pai — só quando a demanda veio de uma decomposição; omita a linha caso contrário>
**Jira**: <KEY da raiz criada na largada (§16 do protocolo, decisão 4.191) — omita a linha sem tracker; o gancho do specify copia esta key para a SPEC>

## Pedido como dito
<verbatim do Diretor — sem reescrita>

## Interpretação do PO
<~5 linhas, na linguagem do Diretor>

## Premissas decididas

## Fora de escopo

## Cronologia
<anexada pelo condutor do ciclo — uma linha `- <etapa>: <timestamp>` ao concluir cada
etapa; etapa de forja (specify/plan/tasks) com validação medida ganha a cauda
`· correções: <N> · classes: <check-id(n) · …>` (decisão 4.275) e, quando medido, o campo
`· janelas: redação <N>min/<N>l[ · correção <N>min/<N>l]` (decisões 4.311/4.354 — custo
das janelas de scribe da etapa: minutos medidos pelo hook `window-marker` (retorno e
duração de cada subagent, no log de janela) e compostos por `context-cost.sh --janelas`,
que separa a redação (os N primeiros despachos, declarados pelo condutor) das correções
(agrupadas por sobreposição) e soma as linhas por `wc -l` dos `artefatos` do sumário;
janelas paralelas medem do despacho ao último retorno; o condutor transcreve a saída
literal — sem medição, o campo não existe). Telemetria
é sempre **cauda da linha da etapa, nunca linha própria** — o timestamp permanece
o primeiro campo após a etapa — é a marca que a duração (4.56) e a janela do worklog
(§17 do protocolo de sync) leem. **Exceção declarada (decisão 4.382)**: duas classes de
linha própria, escritas só por `scripts/pause.sh` (nunca pelo condutor) —
`- pausa: <ts> · sessão <sid8>@<host> · ponto: <closure commitada> · motivo: <…>`
(gravada pelo `/keelson:pause`) e `- retomada: <ts> · sessão <sid8>@<host> · parado
desde <ts> (marcada | piso: último commit <sha7>) · <H>h<MM>min` (gravada pelo
`/keelson:continue`); a duração parada é medida pelo script, e `piso` rotula a retomada
sem pausa marcada, contada do último commit da branch. Elas alimentam a cauda `pausas`
da linha `Duração` do report e, no §17 do protocolo de sync, a retomada abre trecho de
worklog e a pausa o fecha>
```

**Seção opcional `## Estimativa` (decisões 4.223/4.224)**: a largada do
`/keelson:auto` grava o bloco canônico da estimativa (esqueleto no
`estimate-contract.md` §3) como seção do BRIEF — formal ou avulso — em toda rota com
arquivo (best-effort: sem estimativa viável, a seção não existe); demanda já
dimensionada na sessão (`/keelson:estimate`) tem o bloco reutilizado, nunca
re-estimado. É ela que liga a linha `Estimativa × realizado` do report de
fecho (`report-contract.md`) e a linha de calibração em `guidelines/project/estimates.md`.
Sem a seção, nada disso existe. A estimativa jamais preenche `Largada`/`Cronologia` —
esses campos seguem medidos.

Ciclo de vida do brief pareado: `Emitido` na largada (antes da SPEC) → `Aceito` na Entrega, junto do
relatório de aceitação do PO. As marcas de `Largada` e `Cronologia` são **medidas**
(`TZ=America/Sao_Paulo date`) e alimentam a linha de duração do report da Entrega —
a regra (formato, degradação sem marca) é do `report-contract.md` §2, linha `Duração`,
executada pelo `/keelson:auto` na Etapa 5, item 6.3 (decisão 4.56). Veto do Diretor → o brief é **reescrito e re-emitido**,
nunca apagado. A SPEC pareada grava `**Brief**: BRIEF-NNN` no cabeçalho; o par
brief ↔ SPEC é a trilha de auditoria da aceitação.

**Variação épico (decisões 4.39, 4.125, 4.126)**: brief de nível portfólio, gravado pelo
`/keelson:specify-epic` no slug-âncora como `briefs/BRIEF-<yyyy-mm-dd>-<descricao>-epic.md`
(id por data, precedente dos handoffs — o épico **não pareia com SPEC**, então não usa a
numeração NNN nem a linha `**SPEC**:`). Cabeçalho:

```markdown
# BRIEF épico: <título da iniciativa>

**Slug**: <slug-âncora>
**Status**: Emitido | em execução | concluído
**Data**: <YYYY-MM-DD>
**Origem**: <caminho do BRIEF forjado (4.128) | pedido em sessão>
**Branch**: feat/<slug>-<descricao-curta>
**Estratégia**: unica | por-fatia
**Jira**: <KEY do Epic — opcional; raiz criada na largada, §16 do protocolo (4.191)>
```

Conteúdo: pedido épico verbatim + **fila viva** (decisão 4.125) — a decomposição
confirmada do PM como tabela com estado por fatia:

```markdown
## Fila

| # | Fatia | Slug de destino | Estado |
|---|---|---|---|
| 1 | <título/resumo> | <slug> | entregue (<YYYY-MM-DD>) |
| 2 | <título/resumo> | <slug> | em ciclo (<caminho do BRIEF filho>) |
| 3 | <título/resumo> | <slug> | aguardando-produto (Q-07) |
| 4 | <título/resumo> | <slug> | pendente |
```

(dependências e riscos por fatia seguem em seções próprias, fora da tabela). Quem
escreve o estado é o **marco do ciclo filho**: a largada do `/keelson:auto` marca
`em ciclo` (junto do `**Epico**:` no filho); a Entrega marca `entregue` — a fila é
registro curado, nunca segunda fonte: divergência resolve pelos artefatos filhos
(4.58). `Status` do épico: `Emitido` → `em execução` (1ª fatia larga) → `concluído`
(última fatia entregue; merge final continua ato do Diretor). `**Branch**` +
`**Estratégia**` (default `unica`, decisão 4.126) registram onde as fatias vivem —
é esse registro que separa reuso **deliberado** de branch do acidental que a 4.119
proíbe. Cada filha ganha seu `BRIEF-NNN` normal **no slug de destino** quando o
ciclo dela começa, com a linha `**Epico**:` apontando ao pai. BRIEF forjado
decomposto em épico (4.128) recebe `Status: decomposto` + o caminho do épico — o
NNN reservado dele não gera SPEC, e o rastro explica o buraco na numeração.

**Variação avulsa (decisão 4.86)**: a tarefa do dia a dia — bugfix, melhoria pequena,
chore **sem SPEC/PLAN aplicável** — nasce como brief avulso em
`briefs/BRIEF-MMM-<descricao>-avulso.md` (MMM do alocador único), **antes do código**:
é o briefing destilado do modo sob demanda (4.75) materializado em arquivo, e a origem
da Story `standalone` no tracker (protocolo Jira §7). Esqueleto literal:

```markdown
# BRIEF-MMM: <título curto da mudança>

**Slug**: <slug-morada> — toca também: <slug2>, <slug3> (forma curta só quando multi-slug)
**Tipo**: avulso
**Status**: Aberto | Concluído
**Data**: <YYYY-MM-DD>
**Largada**: <YYYY-MM-DDTHH:MM:SS-0300 — medida com `TZ=America/Sao_Paulo date`, nunca estimada (4.196: é a fonte de duração do worklog da telemetria nesta rota)>
**Origem**: <Diretor (pedido em sessão) | key do tracker (rota pull, ex.: PROJ-123)>
**Jira**: <KEY — gravada pelo sync (§10 do protocolo); linha ausente = não sincronizado>

## Pedido como dito
<verbatim — do Diretor, ou a descrição do card do tracker (rota pull)>

## Interpretação
<~3 linhas do Tech Lead: o quê, onde, por que agora>

## Critério de aceite
- <observável e verificável — é contra isto que code-reviewer e qa avaliam>

## Lições aplicáveis
<recorte do acervo, copiado — nunca curado por título (4.494): saída de `bash "${CLAUDE_PLUGIN_ROOT}/scripts/lessons.sh" . match --paths <arquivos que o brief toca, separados por vírgula> --compact --max-bytes 40000` — as linhas `via=path` e `via=tag` inteiras, as `sempre` que couberem no teto e a linha final de omitidas por id; `nenhuma` quando o acervo não casa>

## TASKs
<nenhuma — o brief é a unidade de execução | TASK-MMM-001..N quando o trabalho reparte>

## Execução
<closure quando não há TASKs (com TASKs, a closure vive nelas):>
- **Implementado por**: <developer | inline — <motivo> (4.75)>
- **Revisado por**: <cada gate aplicável com estado declarado — régua simétrica (4.85)>
- **Commit**: <SHA | pendente — commit é ato do Diretor>
```

**Ciclo de vida do avulso (decisão 4.529)**: o vocabulário é só `Aberto | Concluído` —
`Emitido` e `Aceito` são do brief pareado.

- **`Aberto`**: quem cria o arquivo grava, na criação.
- **`Concluído`**: quem fecha a mudança grava, no mesmo ato em que preenche o
  `## Execução` (sem TASKs) ou fecha a última TASK — a Entrega do `/keelson:auto` na rota
  com aceitação do PO, a main session no modo sob demanda. `Commit: pendente` não segura
  o `Concluído`: o campo diz que o trabalho fechou, o commit é ato do Diretor.
- O valor vai nu: ressalva, data e "aguarda X" moram no `## Execução` ou no Histórico
  recente do INDEX.
- **Continuação não abre outro avulso (4.533)**: antes de criar um avulso, rode
  `bash "${CLAUDE_PLUGIN_ROOT}/scripts/next-id.sh" <dir-do-slug> open-avulsos`. Pedido que
  retoma o problema de um brief listado — mesmo sintoma, ou o conserto anterior não
  bastou — é **iteração dele**: o pedido entra verbatim e datado no
  `## Pedido como dito`, o `## Critério de aceite` cresce e o trabalho segue sob o
  mesmo card.
- **`PENDING` reabre**: brief `Concluído` com `Commit: pendente` ainda não commitado (o
  texto envelhece depois do commit do Diretor — o `next-id.sh` confere no git) que recebe a iteração
  volta a `Aberto`, e a linha dele na tabela `## Avulsas` acompanha. O card não regride
  de coluna (não-regressão do protocolo do tracker, §9). Avulso já commitado não reabre —
  brief novo, citando o anterior.
- Brief novo com avulso listado declara o motivo na interpretação ("não continua o
  BRIEF-MMM porque…").

**`## Cronologia` no avulso (decisão 4.382)**: o brief avulso nasce sem a seção; a
primeira pausa (`/keelson:pause`) a cria no fim do arquivo, aditiva, só para as linhas
`pausa`/`retomada` — a `Largada` continua a fonte do worklog da rota (4.196) e o grafo
ignora a seção (só heading, Status e critério entram no parser do brief avulso).

**`## Lições aplicáveis` no avulso (decisão 4.494)**: no modo sob demanda o brief é o único
artefato entre o Tech Lead e o developer — a lição que no ciclo chega como critério da TASK
(4.138) chega aqui por esta seção, e a seção nasce com o brief, antes do despacho. O Tech Lead
cola a saída compacta do `match` (`--compact --max-bytes`, régua em `core/WORKFLOW.md`),
nunca uma seleção por título; o developer lê cada id com `show <id>` antes de desenhar e
contesta pela `licao_contestada` do report. O grafo ignora a seção, como a Cronologia; o
`agent-guard` recusa uma vez o despacho ao `developer` cujo brief avulso não a traz.

Réguas (falsificáveis — na dúvida, promova): **avulso ou ciclo?** — muda o que o sistema
promete, ou a decomposição exigiria escolher entre alternativas técnicas (haveria uma
DEC) → ciclo; só reparte trabalho mecânico → avulso. **Com ou sem TASK?** — um executor,
um diff → sem TASK; repartível em pedaços independentes → TASKs, cada uma com
`**Brief**: BRIEF-MMM` no lugar de `**Pertence a**:` (âncora polimórfica — o grafo
verifica a referência e a forma: `task-brief` e `brief-sem-criterio` no
`graph-contract.md`). Avulso que acumular decisão técnica ou tocar contrato no meio do
caminho **para e promove** (vira SPEC/ciclo), declarando. O trivial inline (4.75 — a
linha *Trivial* da tabela de rigor do `guidelines/core/WORKFLOW.md`: typo, copy, cor,
espaçamento) continua sem brief, como a mudança só do ambiente local (4.533 — regra no
bloco keelson do `AGENTS.md`) — com **teste operacional pré-despacho** (decisão 4.205): o diff
**introduz ou propaga campo/contrato através de uma fronteira de camada ou componente**
(coluna/consulta nova, campo novo atravessando um serviço ou caso de uso, tipo/prop novo
no consumidor da outra ponta)? → **não é trivial, por menor que pareça** — o brief nasce
**antes** do código, nunca regularizado depois que o review aponta a ausência.
**Default/comportamento alterado se confronta com os artefatos vivos do slug antes do
código** (decisão 4.281): procure o valor na SPEC/PLAN — citado como **Mitigação de um
RISK/TRISK**, ele é controle, não preferência de UX: mudá-lo é revisão de SPEC (FR/AC/
RISK atualizados no mesmo commit, risco residual declarado e assinado por quem aceita),
nunca ajuste de tela; queixa de "ninguém usa a opção" costuma ser saliência, não
default — conserto de percepção (posição, moldura, microcópia) não custa risco nem
mexe em artefato. Slug com avulsos ganha no INDEX a seção `## Avulsas`
(tabela `| ID | Título | Status | Jira | Data |`), mantida por quem fecha o avulso.

**Morada multi-slug (decisão 4.87)**: mudança avulsa que toca vários slugs continua com
**um brief só** — a unidade do brief é a mudança, não o slug; nunca duplique brief nem
card. A morada é o **slug dominante** — teste falsificável: *se isto crescesse para um
ciclo, em qual slug viveria a SPEC?* Na prática, o slug dono do código que **realiza** a
mudança (o componente/mecanismo compartilhado), não os que apenas a recebem; sem
mecanismo comum, o do efeito observável principal; empate genuíno → qualquer um,
**declarado na interpretação**. Na entrega, cada slug adicional recebe **1 linha no
`## Histórico recente` do INDEX** apontando a morada
(`<data>: <descrição> — brief avulso em <slug>/briefs/BRIEF-MMM (<key>)`) — referência,
nunca cópia; `## Avulsas` existe só no slug-morada. TASKs do brief vivem **no slug do
brief**: a âncora `**Brief**:` não cruza slug — o grafo opera por diretório, e âncora
cross-slug reprova como `ref-quebrada` por design.

**Sem slug dono (4.533)**: o código que realiza a mudança não pertence a slug algum
(mecanismo de toda a aplicação, script de build) → a morada é um slug com o nome do
mecanismo, pela regra de slug da Etapa 0.2 do `/keelson:specify`, proposto na
interpretação — nunca o slug ativo da sessão: proximidade de sessão não é domínio.

**Forja do BRIEF — pré-estados e seções aditivas (decisão 4.102)**: o BRIEF pareado
pode nascer **antes** da SPEC, pela forja (`/keelson:brief`, estágio opcional
pré-ciclo). Tudo aqui é aditivo — BRIEFs existentes continuam válidos sem alteração:

- **Pré-estados do sabor pareado**: `rascunho` (forja em andamento) →
  `aguardando-produto` (perguntas Q-ID pendentes fora do time) → `pronto` (nenhuma
  `[bloqueia-núcleo]` aberta). Na largada, o `/keelson:auto` promove `pronto → Emitido`;
  daí em diante vale o ciclo atual (`Emitido → Aceito | Vetado`).
- **O `Status` do BRIEF é vocabulário fechado por sabor (decisão 4.519)** — pareado:
  `rascunho`, `aguardando-produto`, `pronto`, `Emitido`, `Aceito`, `Vetado`,
  `decomposto` (seguido do caminho do épico); épico: `Emitido`, `em execução`,
  `concluído`; avulso: `Aberto`, `Concluído`. Qualificador ("falta X", "aguardando Y")
  vai ao Histórico recente do INDEX ou ao ledger, nunca ao campo — o
  `artifact-lint.sh` acusa (`brief-status-enum`).
- **Estado normalizado (decisão 4.521)** — o `state.sh` entrega, ao lado do `Status`
  verbatim, a tradução dele para um vocabulário único. É função só do artefato, do sabor
  e do valor escrito; valor fora da lista sai `outro`:

  | Artefato | `Status` | `estado` |
  |---|---|---|
  | SPEC · PLAN | `Draft`, `Review` | `preparando` |
  | SPEC · PLAN | `Approved` | `pronto` |
  | SPEC · PLAN | `Done` | `concluido` |
  | BRIEF pareado | `rascunho` | `preparando` |
  | BRIEF pareado | `aguardando-produto` | `aguardando` |
  | BRIEF pareado | `pronto` | `pronto` |
  | BRIEF pareado | `Emitido` | `em_andamento` |
  | BRIEF pareado | `Aceito` | `concluido` |
  | BRIEF pareado | `Vetado` | `cancelado` |
  | BRIEF pareado | `decomposto` | `substituido` |
  | BRIEF épico | `Emitido` | `pronto` |
  | BRIEF épico | `em execução` | `em_andamento` |
  | BRIEF épico | `concluído` | `concluido` |
  | BRIEF avulso | `Aberto` | `em_andamento` |
  | BRIEF avulso | `Concluído` | `concluido` |
- **Numeração**: o par BRIEF↔SPEC pode se separar no tempo — a forja aloca o NNN pelo
  **alocador único** (o arquivo em disco já reserva o número no max+1) e a SPEC pareada
  **herda** o NNN do BRIEF.
- **Origem**: além de `Diretor` e key do tracker, `**Origem**:` aceita o **documento de
  produto** — path no repo ou referência externa (URL, e-mail, com data/versão), seguido
  do arquivo guardado em `origin/` quando houver.
- **Pasta `origin/`** (decisão 4.524): `<docsRoot>/<slug>/origin/`, irmã de `briefs/`,
  **em inglês como as pastas irmãs da árvore**. Guarda **só texto** — a cópia do documento
  textual que veio de fora do repo ou a transcrição `.md` de um binário; quando gravar,
  transcrever ou só referenciar é procedimento do `/keelson:brief` (Etapa 0.3). Arquivo
  gravado é **só-leitura**.
  - **Nome**: `<nome-do-documento>-<aaaa-mm-dd>.md`, kebab-case, sem os prefixos
    `SPEC-`/`PLAN-`/`TASK-`/`BRIEF-`. Versão nova do documento ganha arquivo novo; a
    anterior permanece. Nome já ocupado → sufixo `-2`, `-3`.
  - **Cabeçalho de proveniência** — primeiras linhas do arquivo, antes do conteúdo:

    ```
    <!-- keelson:origin
    original: <nome do arquivo recebido | texto colado>
    guardado-em: <aaaa-mm-dd>
    sha256: <hash do original | indisponível>
    forma: <cópia | transcrição (<conversor usado> | leitura direta)>
    omitido: <o que não foi transcrito — imagens, tabelas simplificadas, comentários | nada>
    -->
    ```

    O `sha256` é do arquivo recebido (do texto, quando colado); sem ferramenta de hash o
    campo fica `indisponível`. Imagem referenciada pelo documento nunca é copiada — entra
    em `omitido`.
  - **Commit**: regra em `sdd-conventions.md`, "Commits do ciclo".
- **Seções aditivas do BRIEF forjado** (opcionais; nenhum validator as exige — check
  futuro nasceria WARNING `[legacy]`):

  ```markdown
  ## Fatos do código
  <conclusões ancoradas do code-scout (arquivo:linha) que sustentam a interpretação>

  ## Perguntas
  ### Respondidas
  - **Q-01** — <pergunta> · **Resposta** (<código | Diretor | produto>, <data>): <resposta>
  ### Pendentes a produto
  - **Q-02** `[bloqueia-núcleo]` — destrava: <premissa/FR> · contexto: <fato do código> · <pergunta> · **Resposta**: — (pendente desde <data>)

  ## Riscos declarados
  - <o que foi assumido conscientemente, com o selo de evidência (4.96)>

  ## Referência visual
  - <a referência concreta que a entrega deve alcançar> · onde: <URL | path | tela do próprio produto> · captura: <path do screenshot salvo | —>
  ```

- **Referência visual** (decisão 4.203): em demanda com tela, o Diretor pode ancorar a
  qualidade visual numa referência concreta. Ela só entra no BRIEF se passar **três
  testes**: **nomeada** (uma coisa específica — "a tela de listagem do próprio produto",
  "o formulário do concorrente que o Diretor apontou" —, nunca uma categoria como "design
  limpo"), **fetchável** (dá para abrir, executar ou screenshotar) e **comparável** (a
  tela entregue e a referência lado a lado permitem julgamento). Quem a consome é o gate 9
  (`agents/qa.md` — veredito comparativo binário, nunca nota); o portador até lá é o
  briefing destilado dos gates (`commands/implement.md`). Campo ausente → o exemplar do
  gate 9 continua sendo o grupo de irmãos (4.202).
- **Pendência viva**: BRIEF `aguardando-produto` → 1 linha em **Riscos ativos** do INDEX
  (`| BRF-NNN | BRIEF-NNN aguardando produto: <Q-IDs> pendente(s) desde <data> | retomar via /keelson:brief <slug> | BRIEF-NNN |`),
  retirada quando o BRIEF fica `pronto` (+1 linha no Histórico recente).
- A interpretação do BRIEF forjado segue o formato canônico de 4 seções cujo **dono é o
  `/keelson:refine`** (Contexto · Pedido · Premissas decididas · Fora de escopo) — a
  forja preenche mais fundo, nunca redefine a moldura; as premissas carregam selo (4.96).

### Contrato da tabela "PLANs" do INDEX (fonte única)

Todo escritor do INDEX (`/keelson:specify`, `/keelson:plan`, `/keelson:tasks`, `/keelson:implement`, `/keelson:rebuild-index`; e o `scripts/repair-artifacts.sh`, só nas células Status e Tasks) usa **exatamente** este formato — nenhum comando redefine header ou célula por conta própria:

```markdown
| ID | Cobre | FRs cobertos | Tasks | Status |
|----|-------|--------------|-------|--------|
| PLAN-MMM | SPEC-NNN | <resumo curto> | X/Y M | <Status> |
```

- **Coluna `Status` da tabela "SPECs" (decisão 4.520)** = o Status do cabeçalho da SPEC, verbatim (`Draft | Review | Approved | Done`), com o mesmo sufixo único: `Done (sugerido)`, escrito pelo `/keelson:implement` quando todo PLAN que cobre a SPEC está `Done` ou `Done (sugerido)`. Promover o cabeçalho a `Done` é ato do Diretor, como no PLAN.
- **Header**: as 5 colunas acima, nesta ordem. O `/keelson:specify` já cria a seção "## PLANs" com o header (tabela vazia); quem adiciona a primeira linha **não** inventa header.
- **Célula `Tasks`** = `X/Y M`: `X` tasks Done, `Y` total (`?` até o `/keelson:tasks` rodar), `M` marcador — `⏸` (nenhuma Done), `🟡` (parcial), `✅` (todas Done). Progressão: `0/? ⏸` (plan) → `0/N ⏸` (tasks) → `X/N 🟡` (implement, closure por task) → `N/N ✅` (última closure).
- **Coluna `Status`** = o Status do cabeçalho do arquivo PLAN, **verbatim** (`Draft | Review | Approved | Done`), com um único sufixo permitido: `Done (sugerido)`, escrito pelo `/keelson:implement` quando a DoD está satisfeita mas a promoção humana ainda não aconteceu. O "status efetivo" que o `/keelson:rebuild-index` calcula serve **só** para posicionar a capacidade na seção "Capacidades" — nunca entra nesta coluna.

### Template canônico do INDEX.md (fonte única)

Todo comando que **cria** um INDEX (`/keelson:specify` na 1ª SPEC, `/keelson:rebuild-index`, `/keelson:migrate-legacy`) usa este esqueleto — nenhum comando redefine seções por conta própria:

```markdown
# <Nome do slug em formato título>

> Arquivo gerado automaticamente. Não edite manualmente.
> Para alterar conteúdo, use /keelson:specify, /keelson:plan, /keelson:tasks ou /keelson:implement.

**Slug**: <slug>
**Última atualização**: <ISO 8601 com timezone>
**Mapa do território**: MAP.md <!-- linha opcional — só quando {docsRoot}/<slug>/MAP.md existe (decisão 4.104; contrato: map-contract.md); quem cria o MAP acrescenta a linha -->
**Histórico arquivado**: HISTORY.md <!-- linha opcional — só quando {docsRoot}/<slug>/HISTORY.md existe (decisão 4.414; contrato abaixo); quem faz a primeira rotação acrescenta a linha -->

## Resumo
<2 a 3 linhas derivadas dos outcomes das SPECs — ou do legado, na migração>

## Capacidades

### Implementadas
- <capacidade> (SPEC-NNN, PLAN-MMM, ✅ <data>)

### Em desenvolvimento
- <capacidade> (SPEC-NNN, PLAN-MMM, 🟡 X/Y tasks Done)

### Especificadas, ainda não planejadas
- <outcome> (SPEC-NNN, ⏸ aguardando /keelson:plan)

## SPECs

| ID | Título | Status | Data |
|----|--------|--------|------|

## PLANs

| ID | Cobre | FRs cobertos | Tasks | Status |
|----|-------|--------------|-------|--------|

## Glossário consolidado

| Termo | Definição | Origem |
|-------|-----------|--------|

## Decisões irreversíveis

- **DEC-MMM-XXX** (PLAN-MMM): <texto curto>

## Riscos ativos

| ID | Risco | Mitigação | Origem |
|----|-------|-----------|--------|

## Histórico recente

- <YYYY-MM-DD HH:MM>: <ação> via /keelson:<comando>
```

Seção ainda sem conteúdo leva nota curta do que a preenche (ex.: "(vazio até /keelson:plan)").

**Risco/pendência tem dono em artefato-fonte (decisão 4.179)**: a coluna `Origem` de
"Riscos ativos" aponta um artefato **versionado** (TASK, PLAN, SPEC, brief) que carrega o
mesmo registro — o INDEX é derivado, e um rebuild o reescreve dos artefatos: pendência cuja
única morada é o INDEX morre no rebuild sem rastro. Quem estaciona um débito registra
primeiro no artefato de origem e então espelha aqui.

Variações por comando:

- **`/keelson:rebuild-index`**: acrescenta ao aviso a linha `> Última reconstrução completa via /keelson:rebuild-index: <ISO 8601>` e, se houver, a seção final `## Inconsistências conhecidas` (descrição + ação sugerida).
- **`/keelson:migrate-legacy`**: acrescenta `**Origem**: migrado de legado em <YYYY-MM-DD> via /keelson:migrate-legacy`; capacidades legadas entram em `### Implementadas (legado, sem rastreabilidade SDD)` com marcador 📜 e origem (`legacy/<arquivo>`); decisões extraídas viram `LEGACY-DEC-*`; "SPECs"/"PLANs" ficam vazios com nota de que não há artefatos retroativos; seção extra `## Documentação legada` lista os arquivos preservados.
- **Slug migrado** (em qualquer rebuild): as seções espelhadas do legado abrem com `> Fonte durável: legacy/TRIAGE-<data>.md` — é do TRIAGE que o rebuild as reespelha.
- **Slug com briefs avulsos (decisão 4.86)**: seção adicional `## Avulsas` — tabela `| ID | Título | Status | Jira | Data |`, uma linha por `briefs/BRIEF-*-avulso.md`, derivável dos próprios arquivos (o rebuild a reconstrói de lá).
- **Granularidade das Capacidades**: SPEC que declara FEATs → **uma entrada de capacidade por FEAT**, no formato `<nome da FEAT> (SPEC-NNN/FEAT-NNN-XXX, PLAN-MMM, <marcador>)`, movida entre subseções quando a FEAT fica pronta (todos os FRs dela cobertos por PLANs **e** todas as TASKs que a listam em `Funcionalidade` — primária ou secundária, em qualquer PLAN do slug — Done); SPEC sem FEATs → uma entrada por SPEC, como sempre.

### Receita de atualização do INDEX (fonte única)

Todo comando que **atualiza** um INDEX existente aplica — mesclando, nunca sobrescrevendo:

1. Atualizar `Última atualização`.
2. Refletir o artefato na tabela correspondente (SPECs/PLANs — contrato acima) e nas seções que ele afeta: capacidades (movendo entre "Especificadas" → "Em desenvolvimento" → "Implementadas" conforme o ciclo; por FEAT quando a SPEC as declara), glossário (termo já existente com definição diferente → **parar e reportar conflito**), decisões irreversíveis, riscos ativos.
3. Adicionar entrada ao "Histórico recente" com timestamp e ação — **máximo 10 entradas**: a entrada que excede o teto **sai do INDEX** e é anexada ao `HISTORY.md` do slug (rotação — contrato abaixo, decisão 4.414); o INDEX **nunca** carrega seção de arquivo do histórico (`## Arquivo do histórico` ou similar) — quem encontra uma move o conteúdo para o `HISTORY.md` na mesma edição (`index-historico-arquivo-interno` acusa). O timestamp é **medido no momento do evento** (`TZ=America/Sao_Paulo date +%Y-%m-%d\ %H:%M` ao escrever a entrada, ou a marca já medida da `Cronologia`/ledger desta execução — régua da 4.200/4.216); entrada reconstruída de memória sai **sem hora** (`YYYY-MM-DD`), nunca com hora inventada.
4. **Conferir com o checker** (decisão 4.151; a closure de TASK escreve a célula `Tasks` e a `Última atualização` pelo `scripts/close-task.sh`, que roda o checker ao fim — 4.476): `${CLAUDE_PLUGIN_ROOT}/scripts/index-check.sh <dir-do-slug>` — irmão do `map-check.sh`, saída no formato do `graph.sh`, catálogo sem ERROR (o INDEX é derivado; divergência se corrige regenerando). Checks: `index-ausente` · `index-secao-ausente` · `index-spec-fantasma`/`-fora` · `index-plan-fantasma`/`-fora` · `index-tasks-cell` (célula `X/Y M` vs TASKs reais) · `index-status-verbatim` (coluna vs arquivo, exceção `Done (sugerido)`) · `index-capacidade-adiantada` (capacidade em "Implementadas" com TASK aberta) · `index-historico-teto` (INFO, >10) · `index-historico-arquivo-interno` (INFO, seção de arquivo dentro do INDEX) · `index-riscos-teto` (INFO, >20 linhas de risco — risco fechado sai da seção, com a linha de fecho no histórico) · `index-tamanho-teto` (INFO, >64 KB — decisão 4.414: comandos leem o INDEX inteiro, e tamanho é custo de janela em toda sessão do slug). Achado é fato a corrigir na mesma edição; suíte em `scripts/tests/index/`.

### HISTORY.md — arquivo do histórico do slug (decisão 4.414)

`{docsRoot}/<slug>/HISTORY.md` recebe o que sai do "Histórico recente" pela rotação do item 3.
**Natureza**: registro (log), nunca fonte de regra — a régua da 4.179 continua: pendência,
risco ou decisão cuja única morada seja o histórico (recente ou arquivado) não existe; o
artefato-fonte carrega o registro e o histórico só narra. Por isso o arquivo **não é derivado
nem derivável**: o `/keelson:rebuild-index` não o lê, não o reescreve e não o apaga.

Esqueleto (criado na primeira rotação por quem rotaciona):

```markdown
# Histórico — <slug>

> Arquivo do "Histórico recente" do INDEX.md (rotação do index-contract.md). Append-only,
> sem teto; mais antigo primeiro. Não é fonte de regra — o que importa mora no artefato.

- <YYYY-MM-DD HH:MM>: <ação> via /keelson:<comando>
```

Regras: a entrada rotacionada é **anexada ao fim, verbatim** (formato idêntico ao do INDEX);
nunca se edita, reordena ou resume entrada arquivada; a primeira rotação cria o arquivo e a
linha `**Histórico arquivado**: HISTORY.md` no cabeçalho do INDEX. Quem precisa do histórico
antigo (`/keelson:report`, `/keelson:status`, auditoria) lê o `HISTORY.md` sob demanda — os
comandos do ciclo leem só o INDEX.

### Pendência e veredito de métrica (decisão 4.99)

Entrega de PLAN cuja SPEC declara `**Fonte de medição**:` na §1.3 planta a pendência em
**"Riscos ativos"** — formato da linha (ID `MET-NNN`, NNN da SPEC):

```markdown
| MET-NNN | Métrica de SPEC-NNN sem veredito: <métrica, alvo> até <prazo> | medir via <fonte declarada> | SPEC-NNN |
```

O veredito, quando medido, é gravado **na SPEC**, sob a §1.3 — presença é o contrato,
conteúdo legível (o padrão da linha de verificação do gate 9, 4.90):

```markdown
**Veredito de métrica**: ✅ confirmada | ❌ não movida | 🤔 inconclusiva — <data> · <medido vs alvo>
```

Gravado o veredito: a linha `MET-NNN` sai de "Riscos ativos" (+1 linha no Histórico
recente); `❌` nomeia a capacidade **candidata a sunset** no report da Entrega —
descontinuar é decisão de produto, nunca do ciclo. Enquanto a pendência existir, o
check `metrica-sem-veredito` (INFO — graph-contract.md §3) a lembra a cada validação.
