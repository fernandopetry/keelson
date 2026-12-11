# Perguntas frequentes

## Sobre o método

### Preciso rodar o ciclo inteiro para toda mudança?

Não. O rigor é **proporcional**:

| Mudança | Caminho |
|---|---|
| Typo, texto, cor | Direto, sem SPEC |
| Bug, refactor pontual | TASK sob o PLAN original — ou, sem PLAN aplicável, **brief avulso** (a tarefa escrita do dia a dia, antes do código) |
| Contrato igual, estratégia nova | PLAN com recorte (`--slice`) |
| Contrato novo, capacidade nova | Ciclo completo |

Na dúvida: `/keelson:triage "<descrição>"` — ele classifica e devolve o comando pronto.

### Preciso mudar uma linha da SPEC. Vou pagar um ciclo inteiro de novo?

Não, se for **uma** promessa que muda numa SPEC que já existe — um item que estava fora
do escopo e agora entra, um critério de aceite ajustado, um default que muda. Essa é a
rota de **emenda**: o PO valida a mudança contra o seu brief, a SPEC é emendada no lugar
(versão sobe, o histórico do slug registra), e a implementação segue pelo caminho curto,
com o critério emendado como prova. Só volta ao ciclo completo se a mudança pedir uma
decisão técnica nova, um componente novo, ou um critério de aceite novo sobre um requisito
que um PLAN ainda em andamento já realiza — esse critério precisa de TASK, e emenda não
cria TASK. A diferença medida no nosso próprio teste: a
mesma função custou um ciclo inteiro quando o keelson a tratou como SPEC nova, e um
quinto disso pelo caminho curto.

### Chegou bug de produção. E agora?

Entre pelo `/keelson:triage` normalmente (cole o relato, ou `--from=<KEY>` se já virou
card). Relato de **produção** dispara a etapa de severidade: antes de rotear, o triage
pergunta o que decide o tier — *quem/quantos são afetados* e *há dado em risco* — e a
classificação (🔴/🟠/🟡) nasce registrada na própria TASK/brief, junto do "como
reproduzir". Caso grave (2+ sinais críticos — dado em risco, sistêmico, segurança,
SLA), ele **reconhece um incidente maior**: roteia o conserto como demanda expressa e
te devolve o **checklist de resolução** (sintoma ausente por janela, mitigação
identificada, dado limpo, comunicação enviada) — coordenar a resposta, comunicar e
declarar resolvido são atos **seus**; fechado o checklist, rode
`/keelson:postmortem <episódio>` para a lição não se perder.

### Preciso digitar `/keelson:auto` toda vez?

Não. O modo autônomo é o **padrão**: peça em linguagem natural e o ciclo corre. O comando
existe para quando você quer ser explícito.

### Por que a SPEC não pode falar de tecnologia?

Porque a SPEC é o contrato de comportamento, e ele sobrevive à troca de stack. Quando
linguagem, framework ou banco entram na SPEC, a discussão de produto vira discussão de
implementação e o critério de aceite deixa de ser verificável por quem não é do time
técnico. Tecnologia entra no PLAN — que é justamente onde alternativas são registradas.

### Posso editar o `INDEX.md`?

Não. Ele é gerado pelos comandos e sobrescrito. Errado? `/keelson:rebuild-index <slug>`.

O INDEX guarda só as 10 entradas mais recentes do histórico; as mais antigas vão para o
`HISTORY.md` do mesmo slug, que é um registro append-only — o rebuild não o toca. Um INDEX
grande custa contexto em toda sessão do slug: o `index-check.sh` avisa quando ele passa de
64 KB, quando "Riscos ativos" passa de 20 linhas ou quando alguém arquivou o histórico dentro
do próprio INDEX.

### O que é um "slug"?

A área de demanda — o agrupador dos artefatos de um mesmo assunto, em
`<docsRoot>/<slug>/`. Ex.: `relatorios`, `checkout`, `autenticacao`.

### Por que os relatórios citam o caminho inteiro em vez de só `PLAN-002`?

Porque a numeração é **por slug**: `PLAN-002` pode existir em vários slugs ao mesmo
tempo, e um comando de retomada copiado para uma sessão nova não carrega o contexto de
qual slug era. Por isso todo texto que sai do slug (relatório, próximo comando,
retomada) cita o caminho do arquivo — `docs/<slug>/plans/PLAN-002-<nome>.md` — que os
comandos aceitam no lugar do ID. Se você digitar um ID nu que existe em mais de um
slug, o comando para e lista os candidatos em vez de escolher um.

### Quem promove um artefato para `Approved` ou `Done`?

Nunca o validator (ele só bloqueia errors). No ciclo com brief, quem promove é o PO pelo
veredito registrado; no fluxo avulso e no `/keelson:guided`, é você. O passo final para
`Done` é sempre seu: quando um PLAN termina — ou todos os PLANs de uma SPEC — o INDEX
passa a mostrar `Done (sugerido)` e você promove o cabeçalho ao concluir o merge.

### A estimativa disse que é pequena. Posso pular o ciclo?

Não — e essa separação é proposital. `/keelson:estimate` dimensiona (waves, tasks,
faixa de tempo) para você **priorizar e comparar** demandas; quem decide a rota é o
`/keelson:triage`, pelo custo de estar plausivelmente errado, nunca pelo tamanho: uma
mudança de uma linha que altera o que o sistema promete roteia para o ciclo por menor
que pareça. Estimativa pequena + rota pesada podem coexistir — e estão ambas certas.
Já a sua **intenção declarada** tem peso na porta de entrada — veja a pergunta seguinte.

### Pedi um ajuste simples e o keelson abriu SPEC e plano. Como evito?

Declare a intenção junto do pedido: *"ajuste pontual: …"*, *"sem ciclo — só corrige
X"*, *"mudança direta: …"*. A declaração escolhe a **porta**: a mudança entra no
[modo sob demanda](Conceitos) — brief avulso, developer e review, sem SPEC/plano/tarefas.
O que a declaração **não** dispensa é a **promoção**: se o ajuste muda o que o sistema
promete ou exige decisão técnica entre alternativas, o keelson promove ao ciclo — mas
dizendo o motivo antes de seguir, nunca em silêncio. As duas respostas convivem: a
pergunta acima é sobre tamanho (que nunca decide rota); esta é sobre intenção (que
decide o default da porta).

### Terminei um `/keelson:auto` e só quero uns ajustes finais. Vou cair no ciclo de novo?

Não precisa. Quando o `auto` termina e entrega, a sessão volta ao normal — cada pedido
novo começa do zero, mesmo que a conversa ainda esteja cheia do contexto do ciclo.
Então vale a mesma dica da pergunta anterior: diga que é pontual junto do pedido
(*"ajuste pontual: aumenta a fonte do título"*) e o keelson faz o ajuste direto, sem
abrir SPEC nem plano de novo.

Dois detalhes para entender o que acontece por trás:

- **Enquanto o `auto` ainda está rodando**, o pedido entra pelos mecanismos do próprio
  ciclo (seu veto, escalações) — a dica vale para depois da entrega.
- **Depois da entrega**, mesmo que o ajuste toque exatamente o que acabou de ser
  entregue, a rota é leve: uma tarefa avulsa ligada ao plano que já existe — nada de
  SPEC ou plano novos. E se o seu "ajuste simples" na verdade mudar uma promessa do
  sistema (um formato de dado, um contrato entre partes), o keelson avisa por que vai
  promover ao ciclo **antes** de seguir — nunca decide isso em silêncio.

```mermaid
flowchart TD
    A["Você faz um pedido"] --> B{"O /keelson:auto ainda<br/>está rodando?"}
    B -- "Sim" --> C["O pedido entra pelos mecanismos<br/>do próprio ciclo (veto, escalação)"]
    B -- "Não — já entregou" --> D{"Você disse que é pontual?<br/>('ajuste pontual: …', 'sem ciclo')"}
    D -- "Sim" --> E["Modo sob demanda:<br/>ajuste direto, sem SPEC/plano novos"]
    D -- "Não" --> F["O keelson julga a rota<br/>(triagem normal)"]
    E --> G{"O ajuste muda uma<br/>promessa do sistema?"}
    G -- "Não" --> H["Entrega rápida ✅"]
    G -- "Sim" --> I["Promove ao ciclo,<br/>dizendo o motivo antes"]
```

### Está pegando fogo e não posso esperar os gates. Existe um atalho honesto?

Existe: `/keelson:warroom on <motivo>`. Abre uma janela em que nenhum gate bloqueia — o
code review, o QA e os validadores ficam de fora e nada precisa virar SPEC ou plano antes
do código. Só a segurança continua rodando quando a mudança toca área sensível. Cada
commit feito na janela vira uma linha aberta no `DEBT.md` da sua pasta de documentação,
escrita por um hook ao fim de cada turno lendo o git — você não precisa lembrar de nada.
Quando o incêndio passar, `/keelson:warroom close` roda os gates sobre tudo o que mudou e
fecha as linhas; o que não passar fica como pendência sua, com nome e motivo. Só você
abre a janela: pedir "urgente" sem o comando segue a rota normal. Veja
[Conceitos](Conceitos#warroom--quando-a-correção-não-pode-esperar-os-gates).

## Sobre autonomia e controle

### O keelson faz merge ou deploy sozinho?

Não, e isso é regra dura: **a autonomia termina nos commits**. Ele cria branch, commita e
faz push. Abrir PR (`/keelson:integrate`), mergear para a branch principal e publicar são
atos seus — inclusive porque pode haver outra sessão trabalhando na mesma base.

Há uma exceção pontual, que você mesmo invoca: `/keelson:merge` traz uma ou mais
branches **para dentro da sua branch de trabalho atual** (nunca para a principal),
resolvendo conflito e teste quebrado no processo, e fecha um commit de merge próprio
por branch trazida. Uso comum: uma branch de release/integração onde várias tarefas
são testadas juntas antes do PR — em vez de o conflito só aparecer na hora de abrir o
PR, ele é resolvido e provado ali. O comando nunca dá push nem mergeia para a branch
principal; isso continua com você.

`/keelson:deploy` (também só você invoca) é o ajudante desse merge: lê a coluna de
deploy do seu board Jira, deixa de fora issue com flag de impedimento, casa cada key
com a branch dela e passa a fila inteira pelo mesmo `/keelson:merge`. Apesar do nome,
ele não publica nada — o deploy de verdade continua seu.

### Ele commita sem me perguntar?

No ciclo (`/keelson:auto`, `/keelson:implement`), sim — commit faz parte da entrega. Em
sessão livre (modo sob demanda) **não há commit automático**: a mudança é implementada e
revisada, e o commit sai a seu pedido.

### Como eu paro no meio?

`/keelson:pause [motivo]`. Ele espera o que está em voo terminar (a tarefa em execução
passa pelos gates e fica commitada), exige a árvore limpa, registra a pausa no brief —
quando, em que máquina, em que ponto —, faz o commit, envia a branch para o remoto e
encerra o estado da execução. Para retomar, em qualquer máquina, `/keelson:continue
<slug>`: ele mostra desde quando está parado e grava a retomada com o tempo parado
medido. Pedir para parar em linguagem natural continua funcionando, mas sem o comando a
parada não fica registrada — na volta, o tempo parado sai como piso pelo último commit.
O keelson nunca pausa sozinho por achar a sessão longa. Veja
[Conceitos](Conceitos#pausar-e-retomar--a-parada-vira-fato-registrado).

### Ele pode mexer em arquivo que eu não quero?

Delimite `codePaths` e `sensitiveGlobs` na [ficha](Ficha-do-projeto). O escopo declarado é
um dos quality gates: mudança fora do escopo da TASK reprova no review em vez de passar
despercebida.

## Sobre linguagens e perfis

### Minha stack não é PHP. Funciona?

Funciona. O motor é agnóstico; o que muda é o **perfil de linguagem**. Se não houver perfil
embarcado para a sua stack, o `/keelson:init` gera um a partir do
[Quality Charter](Quality-Charter), na mesma régua do perfil PHP de referência. Ele nasce
`reviewed: false` até você revisar.

### Posso mudar as regras do perfil?

Pode — o perfil do seu projeto é seu. O que **não** se faz é duplicar regra: o núcleo
agnóstico diz *o quê*, o perfil diz *como*. Se refinar um perfil e ele ficar bom, contribua
de volta: é assim que o plugin cresce.

### Dá para usar em projeto legado?

Sim, e é o caso comum. Slug sem `INDEX.md` → `/keelson:migrate-legacy <slug>` primeiro. A
política é migrar **sob demanda**, quando você for mexer naquela área pela primeira vez —
não tudo de uma vez.

## Sobre integrações

### Sou obrigado a usar Jira?

Não. A integração vem **desligada** e é *best-effort* — nunca bloqueia o ciclo. Sem Jira,
nada muda no funcionamento. E dá para ligar depois, sem refazer a adoção: `/keelson:init jira`
configura só a integração (descobre tipos, workflow e monta o mapa do projeto). Antes do
primeiro ciclo, `/keelson:jira-preview` mostra o que essa configuração vai fazer com o
quadro, sem escrever nada nele.

A única exceção é o `/keelson:deploy`: como o board é o insumo dele, sem conector ele
para com erro claro em vez de seguir — e precisa da linha `Fila de merge` no mapa do
projeto (ou de `--status=`) para saber que coluna ler.

### Trabalho fora do ciclo aparece no Jira?

Sim, desde a decisão 4.86: a mudança avulsa nasce como **brief avulso** e, com
`jira.enabled` e `issueType.standalone` configurados, vira uma Story no quadro **antes
do código** — quem olha o board vê o que está em andamento, mesmo fora do ciclo. Se a
tarefa já existe como card (escrita por alguém do time), cite a key: o keelson **usa** o
card existente em vez de criar outro (`/keelson:triage --from=<KEY>` ou a key direto no
pedido). Um Epic agrupador opcional (`jira.standaloneParent`) organiza essas Stories.

### Preciso de token de API do Jira?

Não. A integração usa o **conector MCP Atlassian**; nenhum token ou segredo entra na ficha
nem no repositório.

### A verificação de tela é obrigatória?

Não — é o gate `screenVerify`, opcional. Ligado, ele loga no seu app **local** via
Playwright MCP e exercita a tela de verdade, headless por padrão. Desligado, o gate de
comportamento se apoia nos testes.

Se o projeto declara `quality.e2e` na ficha (opt-in), a tela verificada uma vez vira
**spec E2E versionado**, tagueado por slug e AC: a regressão roda por comando
(`--grep` para o recorte, suíte completa no `/keelson:integrate`), e o browser dirigido
fica só para comportamento novo e julgamento visual. Prints e traces continuam fora do
git; só o código do spec é commitado. Não sabe configurar? `/keelson:e2e-setup` monta
tudo (instalação com confirmação, config, smoke spec) e grava o campo após prova.

### A pasta `thoughts/` está crescendo. Posso apagar coisas dela?

Pode — mas deixe o keelson dizer o que é seguro. Cada sessão de trabalho guarda seus
arquivos temporários numa pasta própria dentro de `thoughts/local/sessions/`, e as que
já viraram relatório ficam marcadas. Rode:

```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/session-dir.sh" . gc
```

Ele só **lista** o que é elegível (sessões reportadas há mais de 14 dias, sem nada
pendente) — nada é removido. Para limpar de verdade, repita com `--apply`. Sessões
ainda ativas ou com pendências nunca entram na lista, e o `/keelson:continue` e o
`/keelson:init` avisam quando há o que limpar. Os screenshots da verificação de tela
também entram na conta: eles ficam em `thoughts/screen-verify/`, agrupados por sessão,
e a limpeza remove junto os da sessão listada — a menos que um handoff de verificação
ainda pendente cite aquela pasta, caso em que ela fica. Nada em `thoughts/` é
versionado, então o pior caso de um engano é perder anotação temporária — o que
importa está commitado.

### Posso deixar o épico rodar inteiro sem voltar a cada fatia?

Pode: `/keelson:auto-epic <slug>`. Ele confirma com você uma vez e lança um revezamento
num processo separado da sua sessão — uma sessão nova por fatia, com contexto limpo, cada
uma retomando pelo `continue` e indo até a Entrega. A fila do brief épico decide a próxima
fatia e o fim; o que precisaria de você (pendência que a próxima fatia consumiria,
conflito ao sincronizar com a main, decisão de última instância) encerra a fatia sem
marcá-la entregue, e o revezamento para com o motivo gravado. Depois de qualquer parada
(máquina desligou, `stop`, pausa feita dentro da sessão da fatia), o mesmo comando retoma;
a fatia que parou esperando você passa primeiro pelo `continue` com você presente.
`status` mostra onde está; `stop` deixa a fatia em curso entregar e não lança a próxima;
o relatório de cada fatia fica em `thoughts/local/epic-run/<slug>/RESUMO.md`.
As fatias rodam sem pedir permissão de ferramenta — o comando avisa antes de você
confirmar. Merge e PR continuam seus. Detalhes no [fluxo de épicos](Fluxo-de-epicos).

### Voltei de um fim de semana e não lembro onde o épico parou. E agora?

`/keelson:continue <slug>`. Ele lê a fila viva do épico e os artefatos commitados,
mostra o "você está aqui" e propõe o próximo passo com o comando já montado — retomar
a wave interrompida, disparar a próxima fatia ou abrir o PR. Se uma sessão anterior
na mesma máquina deixou anotações de exploração, elas entram de carona no comando
proposto (menos re-exploração); qualquer pista local aparece rotulada como sugestão —
a decisão vem sempre do que está commitado. Se a sessão anterior parou pelo
`/keelson:pause`, o "você está aqui" diz desde quando está parado; se ela simplesmente
caiu, ele usa o último commit da branch como piso, e diz que é piso — confirmada a
retomada, a marca de retorno entra no brief com o tempo parado medido. Com a estratégia
`por-fatia`, ele também verifica se a fatia da qual a próxima depende já mergeou na
main — se não, mostra a pendência de merge em vez de propor. Nada roda sem a sua
confirmação, mas nada depende da sua memória. O passo a passo completo está em
[Fluxo de épicos](Fluxo-de-epicos).

### O keelson publica release?

Não. Ele **alimenta** a automação de release escrevendo o histórico no formato que ela
consome (Conventional Commits, breaking change declarado e nunca inferido). Publicar
envolve credencial, proteção de branch e tag fora do repositório: é ato seu, na mesma
classe do merge e do deploy.

## Sobre custo e confiança

### O keelson não deixa o desenvolvimento mais lento?

Ele deixa a **primeira parte** mais lenta e o **todo** mais rápido — e a diferença está
no que cada um conta como "pronto".

Toda mudança séria tem dois blocos de trabalho: escrever o código e **garantir que ele
está certo** — entender o pedido, revisar, testar, provar que funciona. O segundo bloco
existe sempre; a única escolha é *quando* pagá-lo. Sem processo, o código sai rápido e a
conta chega depois, com juros: o requisito mal-entendido vira retrabalho, o bug escapa
para produção, a próxima sessão recomeça sem contexto. O keelson paga essa conta
**antes**, à vista — SPEC, gates, QA. Por isso a primeira volta parece demorada: você
está vendo um custo que sempre existiu, mas que ficava invisível (e maior) no fim.

```mermaid
flowchart TD
    A["Toda mudança tem dois blocos"] --> B["Escrever o código"]
    A --> C["Garantir que está certo:<br/>entender, revisar, testar, provar"]
    C --> D{"Quando pagar esse segundo bloco?"}
    D -- "Depois (sem processo)" --> E["Parece rápido no começo —<br/>a conta volta como bug e retrabalho"]
    D -- "Antes (keelson)" --> F["Parece lento no começo —<br/>a entrega sai pronta de verdade"]
```

E esse custo não é fixo — o keelson calibra o peso pelo tamanho do risco:

- **Ajuste pequeno não paga ciclo.** Diga *"ajuste pontual: …"* junto do pedido e a
  mudança entra pelo [modo sob demanda](Conceitos): developer e review, sem SPEC nem
  plano — veja
  [a pergunta sobre a porta](#pedi-um-ajuste-simples-e-o-keelson-abriu-spec-e-plano-como-evito).
- **Os gates rodam por camada, não a cada passo.** Testes rodam por tarefa (a rodada
  filtrada ao escopo, uma vez; a suíte completa roda na largada e na entrega); revisão,
  segurança, performance e design rodam **uma vez por wave**, sobre o conjunto; o QA
  prova a funcionalidade inteira uma vez. E tarefas da mesma wave rodam em paralelo.
- **Gate que não se aplica não roda.** Segurança só em mudança sensível, performance só
  quando o diff toca superfície de custo, design só quando há tela. Mudança que não
  exercita código dispensa a suíte — sempre declarando isso, nunca em silêncio.
- **O custo é previsível.** `/keelson:estimate` diz antes quantas waves e tarefas a
  demanda deve ter, e o relatório de fecho confronta o estimado com o realizado.

Quer comparar de verdade? Não compare sensação com sensação. O relatório de fecho mede
duração e estimado × realizado; some, do outro lado, o tempo de entender o requisito,
revisar e testar à mão — mais o retrabalho quando algo escapa. É essa soma que o keelson
está disputando, não o tempo de digitar código.

A exceção honesta: para protótipo descartável ou experimento que ninguém vai manter, o
ciclo não compensa mesmo — e o próprio keelson concorda, roteando o trivial para fora
dele. O keelson é para código que **fica**: quanto mais tempo o código vive, mais barata
essa conta paga à vista se torna.

### Por que ele escreve tão poucos comentários?

Porque o teste é único: *apagar essa linha perde informação que o código não devolve?*
Comentário que parafraseia o código é ruído que envelhece mal. O que fica são âncoras de
uma linha ligando o código à decisão que o moldou (`// DEC-03: …`) — o grafo de navegação
que um agente (ou você, em seis meses) segue.

### O relatório do validator cita `[graph.sh]` — o que é isso?

É um **fato computado, não opinião do agente**: um script determinístico extrai o grafo
dos seus artefatos (dependências, cobertura, waves) e acusa defeitos estruturais —
ciclo, referência quebrada, FR sem task. O validator cita a linha e calibra a
severidade. Artefato antigo não reprova por forma: prosa vira aviso, campo vazio vale
`nenhuma`, e achado sobre coisa já entregue sai rebaixado como `[legacy]`. A régua
completa está no [Contrato do grafo](Contrato-do-grafo).

### Como sei que um gate realmente rodou?

Pelo relatório de fecho, que é montado a partir de um **ledger** escrito enquanto os
eventos acontecem — não de memória no fim. Gate sem evento registrado **não** vira
"aprovado": vira lacuna nomeada. Perdeu o relatório? `/keelson:report [slug]`.

### O histórico do que o time fez fica guardado em algum lugar?

Fica. O ledger em si é rascunho de sessão e mora em `thoughts/`, fora do git. Mas o
keelson guarda um resumo dele no próprio repositório, num lugar à parte do seu código:
uma referência git chamada `refs/keelson/telemetry`. É esse histórico que alimenta um
painel: quantos gates reprovaram, quantas vezes você precisou intervir, quanto tempo
levou cada etapa.

Você não precisa fazer nada, nem saber como funciona. O que muda para você:

- **Nada aparece no seu projeto.** Nenhum arquivo novo na pasta de documentação, nada no
  `git status`, nenhum commit de telemetria nas suas branches. Teste ou verificação do
  seu projeto que varre os arquivos não encontra a telemetria.
- **É automático.** Ao abrir uma sessão, de tempos em tempos durante o trabalho e ao
  fechar cada entrega, o keelson grava o que falta e envia ao remoto, em segundo plano.
  Sem rede, guarda localmente e envia na próxima vez.
- **Sobrevive a merge, squash e rebase.** O histórico não viaja dentro das branches,
  então nada do que você faz com elas o apaga.
- **Não vem no `git clone` comum.** Só quem pede essa referência a recebe — é o que um
  painel faz antes de ler.

### O que exatamente é enviado?

Cinco coisas, todas em arquivos de texto pequenos:

- **Eventos do ciclo** — cada gate e seu veredito, decisões do time, pendências, marcos
  de tempo, com um texto curto de cada um.
- **Custo de contexto** — quanto cada papel do time consumiu naquele ciclo.
- **Passagens de trabalho** — cada vez que a sessão entregou trabalho a um agente do
  time: qual agente, com que objetivo (implementar, revisar, verificar…), de qual task,
  quando começou e quando terminou. Nenhum texto do pedido vai junto.
- **Seus contatos com a sessão** — cada vez que você escreveu ou respondeu a uma
  pergunta: data e hora, quanto tempo o agente esperou, o fim do que ele tinha dito e o
  começo do que você respondeu. É isso que permite ver quando e por que o time precisou
  de você, e melhorar o processo para precisar menos.
- **A mudança da chave de telemetria** — quem desligou ou religou, e quando.

Os textos são cortados em tamanho curto, e valores com cara de credencial são trocados
por `[redigido]` antes de gravar — é uma varredura por padrão, não uma garantia. Quem
tem acesso de leitura ao repositório remoto consegue buscar essa referência.

### Posso desligar?

Uma parte, sim. A telemetria tem duas metades:

- **O que sai sempre**: os dados contáveis de cada evento (quando, de que tipo, de quem,
  de qual demanda, qual gate, qual veredito, qual task), o texto curto dos gates, marcos
  e avisos do tracker, o custo de contexto e quem pegou cada task e quando. É o que um
  painel precisa para mostrar o andamento, e não traz o que você escreveu.
- **O que você pode desligar**: os textos que podem citar a sua fala — o texto de
  decisões, intervenções, pendências e achados fora de escopo — e os seus contatos com a
  sessão. Ponha `telemetry.exportTexts: false` na [Ficha do projeto](Ficha-do-projeto):
  esses eventos continuam saindo, sem o texto, e os contatos deixam de ser coletados.

O que já foi enviado não é apagado nem reescrito: desligar vale dali em diante.

### Eu tinha `telemetry.export: false`. O que muda?

Enquanto essa linha estiver na ficha, nada muda: nada é coletado nem enviado. Na próxima
vez que você rodar `/keelson:init`, ele troca a linha por `telemetry.exportTexts: false`
e avisa. A partir daí os dados contáveis passam a ser enviados e os textos continuam
desligados. Rode o `init` quando estiver de acordo com isso.

Uma sessão que parou há um dia ou mais sem gerar relatório também entra: o keelson
guarda uma foto dos eventos dela. Se você rodar `/keelson:report` nela depois, o
relatório sai normalmente e a foto dá lugar ao registro definitivo.

### Meu projeto ainda tem a pasta `_meta/telemetry` dentro da documentação. E agora?

Versões anteriores gravavam a telemetria nessa pasta e a commitavam. O conteúdo dela é
copiado sozinho para a referência; os arquivos que suas branches ainda carregam saem no
fecho da próxima entrega, num commit pequeno `chore(keelson): telemetry` que só remove.
Tem pressa? Veja
[Solução de problemas](Solucao-de-problemas#um-teste-do-meu-projeto-falha-por-causa-de-um-arquivo-em-_metatelemetry).

### Um checklist de segurança pede OWASP, NIST, MITRE, PTES… O keelson cobre?

Depende do que o item pede. O keelson governa a **escrita e a revisão do código**, então
cobre a parte desses frameworks que acontece durante o desenvolvimento:

| Pedido do checklist | O que o keelson faz |
|---|---|
| **OWASP Top 10** | É o checklist do gate de segurança (`guidelines/core/SECURITY.md`), na união de todas as edições — toda mudança em área sensível passa por ele. |
| **CWE** (MITRE) | Cada categoria do checklist carrega o CWE correspondente, e cada achado do gate cita o dele — é a chave para cruzar com ASVS, NIST e checklists de conformidade. |
| **Segredos no código** (CWE-798) e **SAST** | Os arquivos de cada rodada do gate passam por varredura de segredos (ferramenta, saída redigida — o valor nunca vai ao relatório), e a branch inteira passa de novo na entrega; SAST roda quando o perfil da linguagem nomeia a ferramenta. Ferramenta que falta aparece declarada no relatório, nunca some. |
| **CVE / NVD** (NIST) | Dependências são auditadas pela ferramenta do ecossistema sempre que o lockfile muda e na entrega; `/keelson:audit` roda a qualquer momento. |
| **Testes de invasão** (OWASP WSTG/MASTG, PTES, NIST SP 800-115) | **Não.** São metodologias para atacar o sistema pronto, de fora; o keelson não substitui pentest — ele entrega o código com menos para o pentest achar. |
| **MITRE ATT&CK** | **Não.** Cataloga táticas de adversário para red team e detecção — fase de operação, não de desenvolvimento. |

Na resposta a um checklist, a linha honesta é: *cobertura de desenvolvimento seguro (OWASP
Top 10 + CWE, varredura de segredos, SAST por perfil e CVE de dependências), com pentest e
detecção a cargo de outro processo*.

### Qual versão do keelson está rodando?

`/keelson:version`. Ele lê a versão da árvore que a sessão **carregou** — não a que a CLI
diz ter instalado; as duas divergem quando você atualizou sem reiniciar, ou quando o app
carrega o plugin de uma loja própria, como o Claude Desktop — e diz o que fazer se houver
diferença. Não acessa a rede: para buscar a última publicada, `/keelson:update`.

### Uma lição aprendida antiga está atrapalhando mais do que ajudando. E agora?

As lições de `guidelines/project/lessons/` (um arquivo por lição) têm ciclo de vida
(`estado: ativa | em-observacao | revogada`) — só a `ativa` vira critério de TASK ou
regra de gate. Quando
uma lição ativa bloqueia um caso legítimo, o developer a contorna **com razão declarada**
(`licao_contestada` no report) e o fecho aplica a escada: 1ª contestação reformula a
lição, 2ª revoga (o arquivo fica com `estado: revogada` e uma linha de motivo; o
conteúdo integral fica no histórico do git). Para limpar um acervo antigo ou fazer
higiene periódica, rode `/keelson:lessons-audit` — ele mede o que expirou (fato) e
propõe o que sedimentou ou já virou check mecânico (juízo, só com o seu OK); na dúvida,
mantém.

### O arquivo de lições está ficando enorme. Vai pesar em toda leitura?

Não. Cada lição mora no próprio arquivo e declara os caminhos (`paths`) e classes
(`tags`) que ela nomeia; quem lê — a geração de TASKs e o gate de review — recebe só o
**recorte** que toca os arquivos da mudança, calculado por `scripts/lessons.sh`, e o
recorte é cortado num tamanho que cabe numa leitura: as lições que ficaram de fora são
listadas por id no fim, nunca escondidas. Lição que não nomeia arquivo ("prova de segurança nunca leva o
grupo X") entra em todo recorte, de propósito: esconder lição é o pior erro dessa
camada. Lição que virou lint, teste ou regra de perfil sai do recorte como
**absorvida**, com a âncora de onde a regra vive agora. Ainda tem o `lessons.md` antigo?
Ele continua sendo lido até você rodar `/keelson:lessons-audit`, que o migra.
No modo sob demanda não há geração de TASKs: o recorte vai na seção `## Lições
aplicáveis` do brief avulso, copiado da saída compacta do `lessons.sh match`, e o
`developer` lê cada id antes de desenhar — o hook `agent-guard` recusa uma vez o despacho
cujo brief avulso não traz a seção.

```mermaid
flowchart LR
  D['arquivos da mudança'] --> M['lessons.sh match']
  A['guidelines/project/lessons/*.md'] --> M
  L['lessons.md antigo'] --> M
  M --> R['recorte: casam por path + casam por tag + sem paths']
  R --> T['/keelson:tasks']
  R --> G['gate 7 do review']
  R --> B['brief avulso: Lições aplicáveis']
```

### E se ele errar?

Rode `/keelson:postmortem` no fim da sessão. Ele relê as interações, separa **defeito** de
**escopo novo**, rastreia cada falha até o mecanismo que deixou passar (qual gate viu e
aprovou, ou não rodou, ou não tinha como ver) e produz a mensagem pronta para o mantenedor
do plugin. Corrigir o bug em si é outra demanda — `/keelson:triage`. E você não precisa
lembrar sozinho: quando a sessão teve dificuldades (retry, gate reprovado, correção sua no
meio do caminho), o próprio relatório de fecho sugere rodar o comando — sessão tranquila
não vê a sugestão.

---

Não achou aqui? Veja a [Solução de problemas](Solucao-de-problemas), o
[Guia do método](Guia-do-metodo) ou abra uma
[issue](https://github.com/fernandopetry/keelson/issues).
