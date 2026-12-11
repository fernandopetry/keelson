# Solução de problemas

Sintomas comuns, a causa provável e o que fazer.

## Instalação e comandos

### Os comandos `/keelson:*` não aparecem

O plugin não está carregado na sessão. Na ordem:

1. Confira a instalação em `/plugin`.
2. **Reinicie a sessão** do Claude Code — plugin recém-instalado ou recém-atualizado só
   entra em sessão nova.
3. Ainda nada? Reinstale: `/plugin marketplace add fernandopetry/keelson` e
   `/plugin install keelson@keelson`.

### Atualizei, mas o comportamento é o antigo

Esperado: **o update não vale para a sessão corrente**. Reinicie a sessão.

E lembre que são dois passos — atualizar o marketplace sozinho não atualiza o plugin
instalado. `/keelson:update` faz os dois na ordem certa.

Ainda antigo depois de reiniciar? Rode `/keelson:version`: ele mostra a versão que a
sessão **realmente carregou** e de onde. Se a origem for a **loja própria do Claude
Desktop**, o `/keelson:update` não alcança essa cópia — ele atualiza a loja da CLI
(`~/.claude/plugins`), e o app carrega o plugin de outro lugar. Atualize pelo gerenciador
de plugins do próprio app (re-sync do marketplace) e reabra a sessão.

### O comando reclama que não achou a ficha

Você está fora da raiz do repositório, ou o projeto ainda não foi configurado. Rode
`/keelson:init` **de dentro da raiz** do repositório consumidor (é lá que mora
`keelson.config.json`).

### Hook do plugin falha com `Permission denied`

Sintoma: erro repetido do tipo `/bin/sh: .../hooks/<nome>.sh: Permission denied` a cada
resposta (hooks de `Stop`) ou na compactação de contexto. O hook perdeu o bit de
execução no cache do plugin. Reparo imediato:

```
chmod +x ~/.claude/plugins/cache/keelson/keelson/<versão>/hooks/*.sh
```

Esse reparo **evapora no próximo update** do plugin. A correção durável viaja no
próprio pacote (versões ≥ 0.93.2 provam o bit no CI); rode `/keelson:update` — e o
`/keelson:init` também detecta o caso (item `hooks-executaveis` do self-check).

### O init disse que terminou, mas o perfil de linguagem não existe

Sintoma: a ficha aponta `profile.<role>.file` para um arquivo que não está no disco —
típico de rodada não-interativa que retornou enquanto o agente que gera o perfil ainda
rodava. A partir da versão `0.120.0` o init espera o agente terminar, prova que o
arquivo existe antes de gravar o caminho, e o relatório abre com
`Adoção: incompleta` quando algo ficou pendente. Reparo: atualize o plugin
(`/keelson:update`) e rode `/keelson:init` de novo — a Regra de merge preserva o que
você já configurou; confira no relatório o item de perfil do self-check.

### O init disse "tudo íntegro" mas o `AGENTS.md` está desatualizado

Sintoma: `/keelson:update` trouxe uma versão nova do plugin (um comando novo, um modo
novo), mas o bloco gerenciado do `AGENTS.md` do projeto não ganhou a atualização
correspondente — mesmo com o `/keelson:init` relatando adoção íntegra. O self-check
compara o bloco do projeto **byte-a-byte** contra o template do pacote (item
`agents-block-sincronizado`): divergência, marcadores ausentes ou `AGENTS.md` ausente
aparecem como `falha` no relatório, nunca como silêncio. Reparo: rode `/keelson:init` de novo — a Etapa 5 sempre substitui o bloco
pelo template atual (o bloco gerado nunca é "preservado" como um valor seu).

### O update disse "init esquecido em salto anterior"

Sintoma: `/keelson:update` terminou com "Veredito: exige /keelson:init" e a frase "sinal
de /keelson:init esquecido em salto anterior", mesmo com a linha do CHANGELOG dizendo
que nenhuma versão do salto exige. Não é contradição: a partir da versão `0.190.0` o
update **mede o projeto** contra a versão recém-instalada (bloco do `AGENTS.md`,
linha `@AGENTS.md` do `CLAUDE.md`, blocos da ficha) além de ler o CHANGELOG, e a medição achou uma
divergência que o salto de hoje não explica — quase sempre um `init` que ficou para
trás numa atualização anterior, às vezes um bloco editado à mão. As linhas logo acima
do veredito dizem qual item divergiu. Reparo: reinicie a sessão e rode `/keelson:init`;
a Regra de merge preserva o que é seu e o self-check do init repete a mesma medição.
Um `AGENTS.md` com conteúdo de outra ferramenta continua seu: o `init` só mexe dentro dos
marcadores do bloco keelson, e o self-check só compara o que está entre eles.

### O Claude não segue o bloco do keelson (o `AGENTS.md` não é lido)

Sintoma: o bloco está no `AGENTS.md`, mas a sessão age como se o keelson não existisse —
não lê a ficha, não despacha os agents. Causa quase certa: há um `CLAUDE.md` (ou um
`CLAUDE.local.md`) na pasta ou acima dela **sem a linha `@AGENTS.md`**. Com um desses
arquivos presente, o Claude Code lê só eles e ignora o `AGENTS.md`; a linha de import é o
que liga um ao outro. O self-check nomeia o caso (item `claude-import-presente`, `falha`)
e o `/keelson:update` mede o mesmo item. Reparo: rode `/keelson:init` (a Etapa 5.7
acrescenta a linha sem tocar no resto do arquivo) ou acrescente você mesmo `@AGENTS.md`
numa linha própria, fora de bloco de código, e reinicie a sessão. Se o bloco keelson
**ainda estiver dentro do `CLAUDE.md`**, o mesmo item acusa "migração incompleta": o
`init` move o bloco para o `AGENTS.md` e deixa o que é seu no lugar.

### Desliguei `gates.review` na ficha e o reviewer continuou rodando

Não é defeito. `gates.review` (e `gates.reviewThreshold`) governam a **cutucada de
encerramento**: o lembrete que bloqueia o fim da sessão quando há mudança de código
sem revisão **fora do ciclo**. A revisão do ciclo (gates 1–7 do `/keelson:implement`)
não é configurável — é parte do método. O efeito de cada campo está na
[Ficha do projeto](Ficha-do-projeto).

### O lembrete de revisão voltou depois de eu já ter revisado

A cutucada de encerramento (`review-guard`, e a irmã `security-guard` para mudança
sensível) só aparece em sessão que **editou código** (ou despachou um developer, ou rodou
`git` que escreve na árvore): sessão de `/keelson:update`, de triagem ou de leitura numa
branch cheia de commits de outras sessões não é cutucada. Quando aparece, ela olha o diff acumulado da branch — que cresce a cada correção quando o commit
fica para o fim, como no modo sob demanda. Ela cala quando o veredito do revisor está no
**ledger da sessão** (o Tech Lead anota o evento `gate` ao receber o report) e o diff de
código é o mesmo que ele revisou — a identidade do diff é marcada no despacho do revisor e
gravada no veredito, e é ela que a cutucada compara, não a data dos arquivos. Se voltou, ou o
conteúdo mudou depois do despacho (re-revise só o delta; o evento traz uma nota quando a
mudança aconteceu antes do registro) ou o veredito não foi anotado — anote-o e encerre.

Sem veredito anotado, o lembrete aparece **uma vez por estado do diff**: ele reconhece a
mudança pelo conteúdo dos arquivos de código, não pelo tamanho — trocar um valor mantendo
o mesmo número de linhas conta como mudança nova e o lembrete volta; editar só
documentação, fora dos `codePaths`, não o traz de volta; renomear um arquivo sem editá-lo
não conta como mudança.

### A sessão não encerra: "ciclo formal sem largada registrada"

Você (ou o agente) criou ou alterou SPEC, PLAN ou TASK nesta branch, mas nesta sessão
não existe run-state para o slug nem nenhum evento no ledger da sessão. É o sinal de um
ciclo conduzido "por fora" da mecânica — sem a largada, a guarda de waves nunca arma, os
lembretes de revisão não têm veredito para ler e o relatório final se reconstrói de
memória. Caso real: o `/keelson:auto` decidiu que uma feature era pequena demais para
"a mecânica pesada" e pulou ledger e run-state. Tamanho não dispensa a largada. Duas
saídas: registre a largada agora (`run-state.sh open` + os vereditos já emitidos no
ledger) e siga pelo protocolo; ou, se os artefatos não são de um ciclo (edição manual,
migração de legado, `/keelson:rebuild-index`), diga isso em uma linha — o lembrete
aparece uma vez por conjunto de arquivos e não volta para o mesmo conjunto.

### A sessão não encerra: "dívida de verificação do warroom"

Existe linha aberta no `DEBT.md` (raiz da sua pasta de documentação) e nenhuma janela de
warroom ativa nesta sessão — sobrou dívida de uma janela anterior, ou de outra sessão,
sem `/keelson:warroom close`. O lembrete aparece **uma vez** por conjunto de linhas
abertas e some quando elas fecham. Duas saídas: `/keelson:warroom close` roda os gates
sobre o diff acumulado e fecha o que passar; ou, linha a linha, `scripts/warroom.sh
<raiz> settle <hash> resolvida|assumida "<nota>"` do plugin — `assumida` é você dizendo
que aceita a dívida, com motivo. Se a cutucada vier num repositório onde você nunca usou
warroom, alguém commitou um `DEBT.md` com linha aberta: veja o histórico do arquivo.

## Gates que reprovam

### O gate de testes reprova, mas os testes passam na minha mão

O `quality.test` da [ficha](Ficha-do-projeto) não é o comando real do projeto — o gate
está rodando outra coisa (ou nada). Corrija na ficha e rode de novo. Mesma causa vale para
`lint`, `typecheck` e `build`.

### A entrega parou por mutantes sobreviventes

A suíte passou, mas o comando `quality.mutation` da [ficha](Ficha-do-projeto) saiu com
erro — mutantes sobreviveram além do threshold que **você** configurou no próprio
comando. Vale tanto no fecho do `/keelson:auto` quanto no `/keelson:integrate` (que
reaproveita, com dispensa declarada, uma rodada verde do ciclo quando o código não
mudou desde ela). Isso significa que existe comportamento que pode regredir sem que teste algum
acuse: o report lista os sobreviventes. Dois caminhos legítimos: fortalecer as asserções
dos testes apontados, ou recalibrar o threshold no comando da ficha (decisão sua — o
keelson não define score mínimo). Remover o campo desliga o gate por completo: ele é
opt-in.

Dois falsos que parecem mutante morto e não são: o instrumento leu um **cache do
fonte anterior** (bytecode Python em `__pycache__`, cache do runner, artefato de build)
e "matou" um mutante que nunca executou — desligue ou purgue o cache no próprio comando
da ficha, como o `/keelson:mutation-setup` compõe; e o mutante que **só morre numa
ordem de execução** escolhida à mão — em estado compartilhado entre testes, a prova
vale na ordem real do runner, a mesma do CI.

### O validator acusou colisão de arquivo entre TASKs da mesma wave

O lint achou o mesmo arquivo declarado no "Escopo > Inclui" de duas ou mais TASKs da
mesma wave do mesmo PLAN. TASKs da mesma wave são candidatas a rodar em paralelo —
duas delas editando o mesmo arquivo é receita para uma sobrescrever o trabalho da
outra. O conserto certo é na decomposição, antes de implementar: mover uma das TASKs
para outra wave (declarando a dependência entre elas) ou redesenhar o corte para que
cada uma tenha seus próprios arquivos. Nasce como WARNING porque a detecção lê os
caminhos escritos nos bullets — e também o nome de arquivo citado sem diretório
(`RegistroRepository.php`), que casa pelo nome com outra citação na mesma wave; quando o
achado diz "casada pelo nome", confira o diretório antes de concluir que é o mesmo
arquivo. Item descrito só em prosa (sem caminho nem nome de arquivo) não entra na conta
— achado ausente não garante que não há colisão, então a conferência na hora de
implementar continua valendo.

### O lint acusou "consumidora não serializada atrás da criadora"

Um critério de pronto (ou um passo do roteiro do gate 9) de uma TASK cita, entre crases,
um símbolo — um `data-testid`, uma chave, um helper — que aparece no "Escopo > Inclui" de
outra TASK do mesmo PLAN, na mesma wave ou numa anterior, e a primeira não declara
`Depende de` a segunda. Como TASKs da mesma wave podem rodar em paralelo, o critério da
consumidora só passa se a irmã já tiver criado o símbolo — e nada garante essa ordem. O
conserto é na decomposição: declarar `Depende de` a criadora (a consumidora desce para a
wave seguinte) ou, quando o símbolo é um contrato combinado entre as duas, listá-lo também
no Inclui da consumidora. Uma nota em prosa no Contexto não resolve, porque ninguém a lê
na hora de paralelizar. É WARNING porque o lint não sabe quem cria o símbolo — se ele já
existe no repositório, a irmã só o usa e o achado pode ficar como está; o `task-validator`
escala quando o símbolo nasce na irmã.

### O lint acusou "símbolo sem criadora única" entre TASKs

Um mesmo símbolo entre crases — um helper, uma função, uma constante — aparece no
"Escopo > Inclui" de duas ou mais TASKs do mesmo PLAN, e nenhuma delas é a dona: não há
uma TASK que todas as outras declarem em `Depende de`. Na prática, duas TASKs vão criar o
mesmo helper (duplicata, ou colisão de escrita se rodarem em paralelo), e isso só aparece
na revisão de código. O conserto é na decomposição: uma TASK cria o símbolo e o carrega no
Inclui; as outras o citam em `Depende de` e descem para a wave seguinte (uma cadeia de
`Depende de` também serve). Símbolo que o PLAN já fixa entre crases — um contrato congelado
numa DEC — é compartilhado por desenho e não dispara. É WARNING porque
o lint não sabe se o símbolo já existe — quando ele já está no repositório e as TASKs só o
usam, o achado pode ficar como está; o `task-validator` escala quando o símbolo nasce
numa delas.

### O lint acusou "grep recursivo sobre diretório inteiro" num critério

Um critério de ausência ("o nome antigo não aparece mais") usa `grep -r` sobre um
diretório inteiro citado sem caminho (`backend`, `.`). Esse comando lê também cache,
`vendor/` e autoload gerado — o nome antigo sobrevive ali depois do código estar certo, e
o critério nunca fica verde. Troque por `git grep -w <símbolo> -- <diretório-fonte>`: só
arquivos rastreados e palavra inteira (sem casar `removeX` quando o alvo é `moveX`), ou
aponte a subárvore (`backend/src`). É WARNING; o `task-validator` escala quando o
critério é de ausência.

### O lint acusou `task-contrato-sem-ancora` num critério de tela

Um critério de TASK fixa um fato do contrato entre servidor e tela — `status 422`,
`HTTP 201`, `success: false` — sem dizer de onde esse fato veio. O PLAN e a SPEC dizem o
que o servidor *deveria* devolver; o que ele devolve hoje está no código da rota, da
Action ou do DTO. Critério fixado do PLAN põe gerador e developer na mesma crença, e a
tela nasce certa contra um servidor que responde outra coisa. Cite `arquivo:linha` da
fonte na mesma linha do critério (`app/Http/Actions/SalvarConfig.php:42`). É WARNING; o
`task-validator` escala quando a rota já existe no repositório. Rota que nasce na própria
TASK fica no aviso.

### O lint acusou "git diff contra a branch default com esperado vazio" num critério

Um critério de ausência ("esta TASK não tocou `src/Legacy/`") usa `git diff main...HEAD`
e espera saída vazia. Numa branch de feature esse intervalo inclui tudo que as waves
anteriores já mudaram, então a saída nunca fica vazia e o critério reprova a implementação
certa. O intervalo responde "a branch nunca tocou isso", não "esta TASK não tocou isso".
Ancore na base da TASK: `git diff <SHA do commit-pai>..HEAD -- <caminho>`. É WARNING; o
`task-validator` escala quando a TASK está em wave 2 ou posterior.

### O validator acusou "comando contradiz critério" numa TASK

O lint achou, na mesma TASK, um comando de verificação usando `--group <tag>` e outra
linha proibindo exatamente essa tag (ex.: a lição do projeto diz "prova de segurança
nunca leva `@group skip-migration`" e o comando do critério prescreve
`--group skip-migration`). O developer executa o comando literal, então o comando vence
a prosa em silêncio — corrija o lado errado antes de implementar: ou o comando (caso
típico), ou a proibição, se ela não se aplica a este contexto. Escrever "nasce sem
`--group <tag>`" é proibição, não comando: essa menção não dispara o aviso. Nasce como WARNING; o
`task-validator` escala para ERROR quando a proibição é uma lição real do projeto que o
comando viola (decisão 4.215).

### A geração de TASKs (ou o validator) acusou um filtro de suíte sem filiação real

O comando de verificação do critério nomeia um arquivo de teste e um filtro que não
batem: `--group <tag>` num arquivo que não carrega a anotação `@group <tag>`; um arquivo
que carrega um grupo excluído por padrão na configuração do PHPUnit, citado por um
comando sem `--group` desse grupo; ou `--testsuite <nome>` numa suíte que não existe ou
que não contém o arquivo. Em qualquer um deles o comando roda zero testes daquele
arquivo e o "N > 0" fica verde sem provar o alvo. Desde a 0.180.0 a conferência é
mecânica: o script `suite-filter-check.sh` abre o arquivo real e a configuração do
runner, e o `/keelson:tasks` o roda antes do validator — o achado nasce como WARNING
com a TASK e a linha. O conserto é no critério, antes de implementar: ajuste o valor do
filtro à filiação real, e dê um comando a cada filiação quando o critério cobre arquivos
de grupos ou suítes diferentes. Só arquivo que já existe entra na conta; arquivo que a
própria TASK vai criar é n/a. Só o PHPUnit é coberto; noutro runner o script cala e a
conferência segue por leitura. Se o achado parecer errado (grupo herdado de uma classe
avó, grupo vindo de trait), confira o arquivo e siga: é WARNING, nunca bloqueio. A flag
citada sozinha sob negação ("nasce **sem** `--group <tag>`") não é lida como comando.

### O validator acusou "AC visível sem carregador" numa TASK

Um critério de aceitação promete algo que o usuário vê (um nome legível num painel, uma
mensagem na tela), mas todos os critérios de pronto que o citam param num objeto de
domínio ou num mock — provam que o campo existe, não que ele chega à tela. Só aparece
quando a ficha tem `gates.screenVerify` ou `quality.e2e` ativos. Dois consertos, os dois
no critério: o teste de gate 1 passa a exercitar o leitor real que monta o que a tela
mostra (o caso de uso ou o controller), e a parte de renderização ganha um carregador
nomeado — um teste E2E, ou um passo no Roteiro do gate 9 da TASK de tela — com a nota
inline de cobertura parcial na forma que o `/keelson:tasks` já usa.

Se a ficha tem `quality.e2e`, o carregador esperado é o teste E2E, um por critério de
aceitação: ele prova a tela na própria wave, enquanto o Roteiro só prova no fecho da
funcionalidade, waves depois. Escolher o Roteiro mesmo assim é permitido, mas pede um
motivo escrito ao lado (um fluxo que o runner não alcança, por exemplo); sem o motivo o
validator avisa "carregador fora do default".

### O fecho diz "lição sem destino" mas eu vi a lição ser escrita

O fecho só aceita "roteada" quando `scripts/lessons.sh <raiz> show <id>` encontra a
lição — o `id` é o nome do arquivo em `guidelines/project/lessons/` (o heading e um
trecho dele também servem). Causas comuns: a lição foi escrita fora da morada (na raiz
de `guidelines/project/`, ou num `lessons.md` novo em vez de arquivo próprio), ou o
arquivo nasceu sem frontmatter — nesse caso o script avisa `WARNING nao-parseavel` e
ainda a encontra. Rode `lessons.sh <raiz> list --estado todas` para ver o que o acervo
contém de fato e mova a lição para o formato do `core/WORKFLOW.md`.

### O gate 1 reprovou um teste que passa: "grupo excluído da suíte default"

O teste existe e passa quando rodado isolado, mas carrega um grupo/tag/marcador que a
configuração default do runner exclui (ex.: `@group` listado nas exclusões do
`phpunit.xml`) — ou seja, ele nunca executa na rodada que o time olha. O gate 1
confronta o marcador de cada teste novo com as exclusões da config e trata o caso como
achado bloqueante (decisão 4.226; caso de campo: provas de segurança de 2 waves
inertes). Correção típica: remover o grupo do teste-prova ou movê-lo para um grupo que
a suíte default seleciona; a evidência pedida é uma rodada com a configuração default do
runner restrita ao arquivo do teste novo, listando-o executado — não a suíte inteira.

### A suíte inteira roda muitas vezes numa mesma wave

Não devia. Cada developer roda só a rodada **filtrada** ao escopo da tarefa, uma vez antes
de tocar no código (baseline) e uma vez ao final; a suíte completa roda uma vez na largada
da implementação e uma vez na entrega. Um vermelho que já existia fora do escopo aparece na
largada, com destino declarado, e não como "regressão" no fim. Se você vê a completa rodando
a cada tarefa, ou uma "segunda rodada para ter certeza", é desvio da régua — cite a seção
"Verificação forte e única" do `TESTING.md` na conversa.

### Rodei o keelson sem humano (`claude -p`, CI) e ele parou com trabalho pela metade

Numa sessão sem humano, ninguém "acorda" o keelson quando um agente em segundo plano
termina: se o turno encerra esperando, a execução acaba ali. Desde a 4.439 a guarda de
waves detecta esse modo (`CLAUDE_CODE_ENTRYPOINT` do SDK) e bloqueia o encerramento
enquanto houver tarefa em voo, mandando colher o resultado no mesmo turno. Se você viu o
sintoma numa versão anterior, é isso; se vê ainda hoje, o comando despachou algo em segundo
plano fora do ciclo formal — relate.

### O revezamento do `auto-epic` parou antes da última fatia

`/keelson:auto-epic <slug> status` diz o motivo em uma linha. `fatia N não avançou`
significa que a sessão daquela fatia encerrou sem marcar a fila como entregue — por
desenho, quando algo exigia você: uma pendência que a próxima fatia consumiria, um conflito
ao sincronizar a branch com a main, a base da branch fora da default, ou uma decisão de
última instância. O detalhe está no relatório da fatia em
`thoughts/local/epic-run/<slug>/RESUMO.md` e no estado de execução que a sessão fechou.
O próprio `status`, parado, mostra o fim desse relatório. Rode `/keelson:auto-epic <slug>`
de novo: se a fatia parou esperando uma decisão sua (`aguarda-diretor`), ele mostra a
pergunta e roda o `/keelson:continue` com você presente antes de relançar; se parou por
outro motivo, o revezamento a retoma. `falhou N vezes por infraestrutura` é rede ou API
fora do ar: o `stderr` da fatia diz qual; relance quando a causa passar. `morto — driver
sumiu sem registrar fim` é o processo encerrado por fora (máquina reiniciada, `kill`); a
fatia em curso fica como qualquer sessão que caiu e o mesmo comando a retoma.
`posse-incerta` significa que a sessão que conduzia a fatia foi tocada há menos de vinte
minutos e pode estar viva: espere, ou confirme que ela morreu quando o comando perguntar.
Se o pré-voo recusou lançar (`estratégia por-fatia`, `árvore suja`, `thoughts/ não está
no .gitignore`, `fila com aviso`), o motivo diz o que resolver — nada disso se contorna.
`fila com aviso` vem com a fatia e a causa: um estado fora do vocabulário da fila, ou uma
barra vertical `|` crua dentro de uma célula da tabela (escreva `\|`, como em qualquer
tabela markdown). Corrija o texto do brief épico, commite e lance de novo.
`nenhum BRIEF épico não-concluído` significa que o slug não tem épico em andamento: a
demanda única segue pelo `/keelson:auto`; para decompor, `/keelson:specify-epic`.

### A sessão morreu no meio da suíte e a retomada disse "nada a fazer"

Duas causas conhecidas. Uma rodada longa em primeiro plano sem teto pode morrer com a
sessão (o `timeout` do GNU não existe no macOS — o keelson usa o teto do próprio comando
ou roda a suíte em segundo plano e espera a notificação). E, ao reabrir a sessão, o
harness pergunta "continue de onde parou": desde a 4.436 o keelson injeta o run em andamento
nesse momento e retoma a etapa apontada, ou pede que você digite `/keelson:continue <slug>`
se o run é de outra sessão. Se a closure do Jira ficou pela metade, `/keelson:jira-sync
<slug> --dry-run` mostra o que a reconciliação vai alinhar.

### O relatório do gate de segurança diz `ferramentas_indisponiveis: gitleaks`

Não é reprovação. O gate de segurança varre os arquivos de cada rodada com uma
ferramenta de segredos (`gitleaks`) e, quando o perfil da linguagem nomeia, com uma de
análise estática; se a ferramenta não está instalada na máquina, o relatório declara a
lacuna nesse campo em vez de fingir que varreu — o resultado do gate continua sendo
decidido só por vulnerabilidade real. Para fechar a lacuna, instale a ferramenta
(`brew install gitleaks`, ou o pacote do seu sistema) e a próxima rodada passa a
varrer de verdade. Casamento em fixture ou exemplo legítimo? Uma allowlist no
`.gitleaks.toml` do projeto resolve — o revisor lê a allowlist como fato, não ignora
o achado por conta própria.

### O gate de comportamento (9) ficou pendente

O keelson **não finge** que verificou. A pendência vem com a causa nomeada:

| Causa | O que fazer |
|---|---|
| Runtime de browser ausente | `npx playwright install chromium` (Linux: `--with-deps`) |
| Servidor MCP não configurado | Configure o `@playwright/mcp` e **reinicie a sessão** |
| `Browser is already in use for …, use --isolated` | Outra sessão está segurando o perfil do browser — veja [abaixo](#a-verificação-de-tela-morreu-com-browser-is-already-in-use) |
| Credencial ausente | Preencha o `keelson.local.json` (realm, `baseUrl`, login de dev) |
| App fora do ar | Suba a aplicação, ou preencha `quality.boot` para que o gate saiba subir |
| Ambiente sem tela (worktree, nuvem) | O ciclo gera um [handoff de verificação](Handoff-de-verificacao); feche-o com `/keelson:verify-handoff` numa sessão com tela |
| Sessão sem Playwright MCP (o app Desktop expõe outro painel de browser, que o keelson não usa) | Rode o gate 9 numa sessão da CLI com o `@playwright/mcp` configurado — a sonda no painel errado não prova nada, e o `qa` re-sonda |
| Permissão de ambiente (a plataforma negou a ação, ex.: preencher a senha) | A negativa literal vai no handoff; execute ou autorize a ação na sua máquina — repetir não converge |

Uma entrega com handoff aberto é **parcial** até o handoff ser fechado — isso é
intencional.

### A verificação de tela morreu com "Browser is already in use"

O erro completo é `Browser is already in use for <pasta do perfil>, use --isolated to run
multiple instances of the same browser`. Ele não significa que o browser não está
instalado: o servidor Playwright MCP está de pé, mas foi configurado **sem `--isolated`**,
e sem essa flag o perfil do browser é uma pasta no disco que só um processo pode abrir.
A primeira sessão que a abriu (outra janela do Claude, o Codex, um gate rodando em
paralelo) segura o perfil até fechar; todas as outras recebem esse erro, e repetir a
chamada não ajuda.

O reparo é acrescentar `--isolated` ao servidor e **reiniciar a sessão**:

- no `.mcp.json` do projeto, na lista `args` do servidor `playwright`;
- ou, se o servidor está no seu escopo pessoal, `claude mcp remove playwright -s user` e
  o `add` de novo com a flag (o comando completo está na
  [instalação](Instalacao)).

Com `--isolated` o perfil vive em memória e cada sessão tem o seu. Desde a 0.166.0 o
`/keelson:init` reprova o servidor sem a flag em qualquer configuração, então rodar o
init de novo mostra o item exato a corrigir.

### A verificação de tela parou com "trabalho concorrente"

Antes de confiar no que a tela mostra, a verificação confere que ninguém está
escrevendo no código durante o exercício: ela captura o estado do repositório ao
começar e ao terminar. Se um arquivo do que estava sendo verificado mudou no meio, o
resultado não vale para commit nenhum — em vez de fingir verde, o gate para e reporta
parcial. Espere quem estava escrevendo terminar (ou pause a outra sessão) e rode a
verificação de novo.

### O validator marcou ERROR e travou a promoção

`ERROR` bloqueia mesmo: SPEC/PLAN não vai a `Approved`, TASK vira `Blocked`. Ou você
corrige o artefato, ou registra um **override consciente** — um bloco declarado no próprio
artefato, no formato definido pelo protocolo dos validators. Não existe "ignorar em
silêncio".

### O perfil de linguagem está marcado como não revisado

Perfil gerado nasce `reviewed: false` de propósito. Ele funciona, mas você deve lê-lo e
assinar embaixo. Se discordar de alguma regra, edite o perfil no seu projeto — ele é seu.

## Artefatos e estado

### O `INDEX.md` está errado ou desatualizado

Não corrija à mão: ele é gerado e a próxima execução sobrescreve.

```
/keelson:rebuild-index <slug>
```

Ele faz backup do INDEX atual antes. Se apontar inconsistências críticas (FRs órfãos,
PLAN sem SPEC), pergunta antes de prosseguir.

> Achados de migração legada vêm do `legacy/TRIAGE-*.md`. **O que não estiver no TRIAGE se
> perde no rebuild** — se você anotou algo direto no INDEX, mova para o TRIAGE antes.
> O `HISTORY.md` do slug fica de fora: o rebuild não o lê nem o apaga, e se o INDEX antigo
> tinha uma seção de arquivo do histórico, as entradas migram para lá antes da reconstrução.

### Um slug antigo não é reconhecido pelos comandos

Pasta de docs sem `INDEX.md` é slug legado:

```
/keelson:migrate-legacy <slug>
```

Migre **antes** de qualquer outra coisa naquele slug. A migração não cria SPECs
retroativas — o histórico keelson começa ali.

### O lint acusa `task-marca-nao-timestamp` numa TASK

Os campos `Data início` e `Data conclusão` do histórico de execução de uma TASK guardam
a marca de relógio medida (data **e hora**, com fuso — ex.: `2026-09-01T14:03:22-0300`).
O aviso aparece quando o campo foi preenchido com outra coisa: uma explicação em texto
("não medida na abertura"), ou só a data sem hora. Esse conteúdo parece honesto, mas
inutiliza a medição — o [relógio do ciclo](Conceitos) não consegue derivar a duração e
descarta a TASK da conta.

Como resolver: se a marca real existe em algum lugar (a marca de despacho que o
`ledger.sh` grava na casa da sessão e a closure lê, ou o commit da TASK),
grave-a no formato completo; se o instante se perdeu de vez, deixe o campo **vazio** ou
com um `—` — a lacuna honesta é a ausência, nunca uma frase no lugar do valor.

### O lint acusa `task-criterio-esperado-placeholder` numa TASK

O aviso conta os critérios cuja saída esperada traz um `N` no lugar do número — `OK (N
tests)`, `N > 0`. Não é erro e não trava nada: quem redige a TASK não tem shell, então o
comando é conferido (o alvo existe, o filtro bate com o arquivo real) mas não executado, e
o número fica em aberto de propósito. Quem o preenche é o developer, na primeira ação da
TASK: ele roda o comando antes de tocar em qualquer arquivo e registra o resultado como
baseline no report.

Como ler: o número de avisos diz quantos critérios dependem dessa primeira execução. Se
um item com placeholder vier **sem comando nenhum**, aí sim é defeito (critério sem
verificação executável) e o validator reprova por essa outra regra.

### O validator acusa `spec-ac-fora-gwt` em ACs que já estão em Given-When-Then

O aviso é sobre **vocabulário**, não sobre estrutura: o lint procura as palavras "dado",
"quando" e "então" no corpo do critério de aceitação. Um AC escrito com Given/When/Then em
inglês tem a forma certa e reprova mesmo assim — o nome do padrão é em inglês, a SPEC é em
português.

Como resolver: reescreva o corpo do AC com as três palavras em português ("Dado …, quando …,
então …"). A partir da 0.149.0 o template da SPEC traz o exemplo; SPECs antigas com o aviso
acumulado continuam válidas — é WARNING, não trava a promoção sozinho.

### O lint acusa `plan-dec-irreversivel-enum` numa DEC escrita como `não.`

O campo `Irreversível` de uma DEC é um enum de dois valores — `sim` ou `não` — porque é
propagado ao `INDEX.md`. Até a 0.148.0, um ponto final depois do valor caía no ERROR de enum
e travava a promoção do PLAN. A partir da 0.149.0, pontuação no fim do valor é desvio de
forma: vira WARNING `plan-dec-irreversivel-forma`, que o `plan-validator` corrige sozinho
(auto-fix), como já fazia com `SIM` em maiúsculas.

Como resolver numa versão anterior: apague a pontuação depois do valor. Valor fora de
`sim`/`não` continua ERROR — aí a DEC precisa de resposta, não de formato.

### Apareceu senha em trace, screenshot ou contexto de erro do E2E

A saída de execução da suíte E2E autenticada é **material sensível**: o setup de login
digita a credencial, e qualquer captura ativa naquele momento a grava. O setup guiado
atual (`/keelson:e2e-setup`) já gera o esqueleto com `trace: 'off'` e `screenshot: 'off'`
nos projects de setup — se o seu foi gerado antes disso, re-rode o comando (modo reparo)
ou aplique os dois `off` à mão. Duas coisas não mudam com config: o contexto de erro de
uma falha sempre carrega snapshot da página (credencial inclusa), então a pasta de saída
(`thoughts/e2e/`) precisa estar gitignored **comprovadamente** (`git check-ignore`); e
essa saída nunca deve virar artefato publicado de CI.

### A sessão não encerra o turno

Há um ciclo em andamento. O hook de wave lê o arquivo de estado da execução
(`run-state-<slug>.md`, na pasta da sessão `thoughts/local/sessions/<...>/` — ou
direto em `thoughts/local/` em instalações antigas) **fora do contexto do modelo**
e bloqueia o encerramento enquanto o status for `em_andamento`. O arquivo nasce na largada do
ciclo, não só na implementação: SPEC, PLAN e TASKs também são cobertos. Ou deixe o ciclo
terminar, ou peça explicitamente para parar — aí o estado é encerrado com o motivo registrado.

### O bloqueio cita um ciclo que não é desta sessão

Acontece quando várias sessões keelson trabalham em paralelo no mesmo projeto: o
arquivo de estado que bloqueou o encerramento foi escrito por **outra** sessão, que
ainda está viva. Cada arquivo carrega o campo `sessao:` com o id de quem o escreveu;
quando ele aponta outra sessão, a mensagem do bloqueio muda — em vez de "continue ou
encerre", ela instrui a **não tocar** no ciclo alheio (continuar entraria no trabalho
da outra sessão; encerrar apagaria o checkpoint dela no meio de uma tarefa), fazer um
inventário rápido e relatar o achado a você. É o comportamento esperado: nenhuma
sessão continua nem encerra o ciclo de outra. Se a sessão dona realmente morreu e o
arquivo ficou órfão, rode `/keelson:continue <slug>` na sessão atual: ele mede a
evidência de morte com uma régua mecânica — a casa da sessão dona já foi reportada, ou
nenhum arquivo dela foi tocado há 20 minutos ou mais, e nenhum processo vivo carrega o
id dela — e só então assume o ciclo, movendo o estado para a sessão atual e anotando de
quem era e por quê. Sem essa evidência (a dona escreveu há pouco, ou há processo vivo
com o id dela), ele não assume: inventaria e pergunta a você, que pode mandar assumir
mesmo assim.

Uma exceção é reconhecida sozinha desde a 0.130.0: um **ajudante da própria sessão
dona** (um subagent ou teammate que ela despachou) não é "outra sessão" — o guard
identifica o parentesco pelo processo e deixa o ajudante encerrar em paz, sem
inventário nem alarme. Se você ainda vê um ajudante gastando turnos "provando" que o
ciclo não é dele, atualize o plugin (`/keelson:update`).

## Ciclo e comportamento do time

### O ciclo parou no meio, sem erro e sem pergunta

A sessão ficou em silêncio depois de dizer que "aguarda" um agent, e nada aconteceu por
muito tempo. A causa mais comum: o Tech Lead mandou uma mensagem a um agent que **já tinha
devolvido o resultado**. Um agent acorda a sessão uma vez, quando termina; uma mensagem
enviada depois disso pode até ser processada por ele, mas a resposta não acorda ninguém.
Digite `continue`: o ciclo retoma dos artefatos em disco, e o Tech Lead re-despacha o agent
com o que faltava. Desde a versão 0.151.0 o arquivo de estado do ciclo existe desde a
largada e o hook de wave bloqueia esse encerramento com a instrução de re-despachar — se
o problema aparece, o plugin está desatualizado (`/keelson:update`).

### Digitei um comando no meio de um ciclo e ele não rodou

Mensagem enviada **enquanto o time trabalha** entra numa fila e chega como texto dentro do
turno — não como comando. Para comandos comuns o modelo compensa e segue o fluxo, mas
comandos **humano-only** (`/keelson:postmortem`, `/keelson:e2e-setup`, `/keelson:mutation-setup`…)
são bloqueados por desenho quando o modelo tenta invocá-los por você: você verá algo como
*"digite o comando numa mensagem própria"*. Não é defeito: espere o turno terminar e envie
o comando **sozinho, numa mensagem nova** — aí ele roda como comando de verdade.

### Pedi uma coisa e veio outra

Leia o **brief** (`<docsRoot>/<slug>/briefs/BRIEF-NNN.md`): é contra ele que o PO valida a
entrega. Se a interpretação do PO estava torta, é aí que se corrige — a correção reemite o
brief. A janela de veto existe justamente para isso; se você não estava olhando na hora,
corrija e reemita.

### Pedi um ajuste simples e o keelson pediu revisão de SPEC

Antes de mudar um valor padrão ou um comportamento, o modo avulso procura esse valor
nos documentos vivos da capacidade (SPEC e PLAN). Se ele aparece como **mitigação de um
risco** — por exemplo, uma caixa que nasce desmarcada porque a especificação decidiu
proteger quem usa computador compartilhado — ele não é preferência de interface: é um
controle. Mudá-lo exige atualizar a especificação junto (requisito, critério e risco no
mesmo commit), com o risco restante aceito por quem decide. Se a queixa era "ninguém
usa a opção", o conserto costuma ser de percepção (posição, moldura, texto) — isso não
custa risco nenhum e não mexe em documento.

### O ciclo fez perguntas demais / de menos

- Perguntas demais antes da largada: o pedido tinha ambiguidade crítica. Use
  `/keelson:refine` para lapidar a ideia antes, ou seja mais específico no pedido.
- Nenhuma pergunta e o resultado saiu torto: ambiguidade menor vira premissa `[assumido]`
  no artefato. Revise as premissas na SPEC — elas ficam explícitas.
- Quer aprovar etapa a etapa: `/keelson:guided`.

### O pedido é grande demais

Dois ou mais recursos independentes, dois ou mais slugs prováveis, um roadmap numa frase:

```
/keelson:specify-epic "<pedido grande>"
```

O PM decompõe em demandas priorizadas e **você confirma a decomposição** — depois cada
demanda segue seu próprio ciclo.

### Uma mudança pequena está levando horas em rodadas de review

O sintoma: reviewer acha algo, developer corrige, a correção reabre os gates, e as
últimas rodadas discutem só comentários — que o próprio processo gerou. Isso tem régua
de **convergência**: re-review é sobre o **delta** da correção (nunca o diff inteiro de
novo); um gate que reprova duas vezes **escala para você** em vez de seguir sozinho — e,
quando o revisor já nomeou a correção (arquivo, mudança e o teste que a prova), a sessão
aplica essa correção uma única vez e entrega o resultado pronto: você confirma ou manda
reverter o commit, em vez de escolher entre consertar e deixar o defeito no código; e
correção que só muda comentário/doc não reabre os gates de comportamento. Se uma sessão entrar nesse loop mesmo assim, mande
parar e fechar declarando o estado dos gates — e rode `/keelson:postmortem`: a mensagem
ao mantenedor é o caminho de correção do processo.

### O despacho ao scribe foi recusado: "pacote de correção … `modo:` fora do enum"

O sintoma: no meio de um ciclo, a sessão tenta mandar um pacote de correção ao `scribe`
(ajustes vindos do validator, do PO ou de um gate) e o hook `agent-guard` recusa a chamada
uma vez, dizendo que o `modo:` declarado não é `edits` nem `reescrita` — ou que o pacote
veio sem `modo:`.

O que acontece: o pacote de correção carrega dois eixos diferentes, e eles não se misturam.
O campo `modo:` é o **modo de escrita** do scribe e só tem dois valores: `edits` (poucos
ajustes, todos ancorados, sem mexer na estrutura) ou `reescrita` (qualquer outro caso). Já
"fatos × julgamento" é outra pergunta — decide como o artefato é **revalidado** depois
(só lint e grafo, ou validator de novo) — e nunca vira valor de `modo:`. Um valor como
`modo: julgamento` faria o scribe parar antes de ler o pacote e devolver o campo como
dúvida; o hook recusa antes, para não gastar o despacho.

```mermaid
flowchart LR
  P['pacote de correção'] --> M{'modo: edits ou reescrita?'}
  M -- sim --> S['scribe aplica']
  M -- outro valor ou ausente --> H['agent-guard recusa 1×']
  H --> C['corrija o campo e refaça']
  S --> R{'só fatos do lint?'}
  R -- sim --> L['lint + grafo']
  R -- não --> V['validator delta-scoped']
```

O conserto: refaça a chamada com `modo: edits` ou `modo: reescrita`, escolhido pelo tamanho
e pelas âncoras do pacote. Repetir a chamada idêntica passa pelo hook, mas o scribe para do
mesmo jeito — o despacho é gasto à toa. Se a recusa apareceu num despacho que **não** era
pacote de correção (uma redação que citou `modo:` em outro sentido), repita a chamada: o
aviso não se repete para a mesma chamada.

### O despacho ao developer foi recusado: "brief avulso sem o recorte de lições"

O sintoma: numa mudança pontual (modo sob demanda), a sessão escreve o brief avulso, manda o
`developer` implementar e o hook `agent-guard` recusa a chamada uma vez, pedindo a seção
`## Lições aplicáveis` no brief.

O que acontece: no ciclo, as lições do projeto chegam ao developer como critério da TASK.
No modo sob demanda não há TASK — o brief é o único papel entre quem pede e quem codifica.
Se ele não traz as lições que casam com os arquivos da mudança, o developer repete o erro
que o projeto já registrou, e o gate acha depois, numa rodada a mais. Por isso o brief
avulso tem a seção, preenchida pela saída compacta do `lessons.sh match`, copiada inteira
(nunca uma escolha a olho pelos títulos): as lições que casam por caminho e por classe, as
transversais que couberem e a lista das que ficaram de fora, por id. Acervo sem nada que
case → escreva `nenhuma`.

```mermaid
flowchart LR
  P['brief avulso'] --> M{'## Lições aplicáveis presente?'}
  M -- sim --> D['developer lê cada id com show']
  M -- não --> H['agent-guard recusa 1×']
  H --> C['cole a saída do match --compact e refaça']
```

O conserto: rode `bash "${CLAUDE_PLUGIN_ROOT}/scripts/lessons.sh" . match --paths <arquivos do
brief, separados por vírgula> --compact --max-bytes 40000`, cole a saída na seção e refaça a
chamada. Se o despacho **não** era de brief avulso (uma TASK que só cita um brief), repita a
chamada: o aviso não se repete para a mesma chamada. Caminho do brief que o hook não encontra
no projeto deixa a chamada passar — a cobrança só vale quando ele consegue ler o arquivo.

### Um `git stash` foi recusado: "stash-guard … muta a árvore de trabalho compartilhada"

O sintoma: no meio de um ciclo, um agent (ou a própria sessão) tenta rodar `git stash`,
`git stash pop` ou `git stash apply` e o hook `stash-guard` recusa, apontando para a forma
que não toca em nada.

O que acontece: a pilha de stash é **uma por repositório**. Quem dá `pop` recebe o topo da
pilha — que pode ser um stash seu, de outra sessão, ou de outra branch. E `push`, `drop` e
`clear` mexem no que outro ator ainda está lendo. Por isso o keelson trata a árvore de
trabalho como recurso compartilhado: comparar antes e depois é `git stash create` (fotografa
sem mover) mais uma worktree, ou `git diff > arquivo.patch`. `create`, `list` e `show`
passam sem ruído.

O que fazer: nada, na maior parte das vezes — o agent lê a recusa e usa a forma certa. Se
**você** quer mesmo mexer na pilha (é o seu stash, você sabe o que tem nele), repita o
comando prefixado com `KEELSON_ALLOW_STASH=1`. No seu terminal o hook nunca age; ele só vê
comandos emitidos pelo modelo.

### Os papéis ficaram "mudos" numa sessão com Agent Teams

O sintoma: você usa o recurso experimental **Agent Teams** do Claude Code
(`CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1`, com ou sem tmux) e, no meio de um ciclo,
os papéis (PO, analistas, revisores) parecem não devolver parecer nenhum — ou a
sessão sugere dar mais ferramentas aos agents "para conseguirem responder".

O que acontece: com Agent Teams habilitado, um subagent que recebe **nome** vira um
*teammate* — uma sessão separada que não devolve o resultado automaticamente a quem
chamou; ela responde por mensagem (`SendMessage`), canal que o Claude Code garante
até para agents somente-leitura. Fora do tmux a conversão é invisível (o teammate
roda dentro do próprio terminal), o que torna o sintoma mais confuso. Não é preciso
— nem correto — dar Bash ou Write a nenhum papel para "destravar" a resposta.

O conserto: conduza o ciclo na **sessão principal**, nunca de dentro de uma pane de
teammate; e atualize o plugin (`/keelson:update`) — desde a versão 0.128.0 os
comandos despacham os papéis sem nome, o que impede a conversão acidental, e desde a
0.130.0 um guard **bloqueia** o despacho nomeado no ato (uma vez; a mensagem explica
como refazer). Se você quer o modo teams de verdade, ele é opt-in:
`/keelson:implement --force-mode=teams` — nesse modo, cada despacho precisa terminar
instruindo o papel a devolver o parecer por `SendMessage` antes de ficar ocioso, e o
guard deixa passar a chamada nomeada repetida. Dois improvisos que não funcionam:
pedir o parecer **por arquivo** (arquivo em pasta temporária pode nem ser visível
entre agents, por causa do sandbox) e inventar um veredito para gate que ficou mudo —
gate sem parecer é gate que não rodou, e é assim que deve ser declarado.

Dois sintomas irmãos, do mesmo episódio: um papel "mudo" **não está necessariamente
perdido** — ele pode estar trabalhando, ou ter entregado e a mensagem se perdido.
Redespachar outro no lugar sem conferir se o processo original morreu costuma terminar
em trabalho duplicado (aconteceu em campo: duas revisões completas da mesma coisa).
E papel despachado **com nome** vira um processo que fica vivo esperando mensagem
mesmo depois de entregar — se ao fim de uma sessão dessas você vê vários processos
`claude` pendurados consumindo CPU, é isso: pode encerrá-los; processo vivo depois da
entrega não é sinal de trabalho em curso.

Uma nota para versões recentes do Claude Code (2.1.224 em diante): o mesmo
`SendMessage` que os papéis usam para devolver parecer também alcança **outras
sessões do Claude Code na sua máquina** — sessões passam a poder trocar mensagens
entre si. Duas consequências práticas. Primeira: se você quiser conter as mensagens
vindas de outras sessões, configure o **lado receptor** (`crossSessionInbound` no
settings, com `hold` ou `refuse`); não crie uma regra de *deny* para `SendMessage` —
ela bloqueia também o canal dos papéis e reproduz o sintoma dos "papéis mudos" desta
seção. Segunda: mensagem que chega de outra sessão **não é ordem** — se ela pedir
para encerrar um ciclo, assumir um trabalho em andamento ou mudar de rumo, a sessão
trata como achado e escala a você; quem decide é sempre o humano.

## Jira

### Quero saber o que o keelson vai fazer com o quadro antes de rodar um ciclo

Rode o ensaio:

```
/keelson:jira-preview
```

Ele não escreve nada no Jira. Lê a sua [ficha](Ficha-do-projeto) e o mapa do projeto,
consulta o quadro e mostra, para cada tipo de demanda (várias funcionalidades,
funcionalidade única, mudança avulsa), que cards nasceriam, embaixo de qual card, e o que
acontece com eles a cada etapa do ciclo. No fim vem uma tabela do que está configurado e
do que falta, com o comando que resolve cada item.

Cada linha diz de onde veio: **medido** (o Jira respondeu agora), **mapa** (está na sua
configuração, mas o Jira não confirmou) ou **só a prova viva fecha** (não havia card
naquela coluna para testar a passagem). Para fechar essas últimas, rode
`/keelson:jira-preview --live`: depois da sua confirmação, ele cria poucos cards de teste
marcados `[keelson-ensaio]`, move de verdade e compara com o previsto. Quando uma
passagem entre colunas não acontece, o relatório mostra em que coluna o card parou e para
quais colunas o Jira deixava ir dali; leve isso ao `/keelson:init jira`, que corrige a
ordem das colunas no mapa. Os cards de teste
ficam no quadro — fechar ou apagar é com você —, e notificações e automações do quadro
disparam para eles como para qualquer card.

O ensaio prova a configuração e o fluxo do quadro. Ele não prova que a sincronização vai
rodar em cada etapa de um ciclo real, nem cobre o Jira fora do ar no meio do trabalho;
para isso continua valendo a seção "O ciclo terminou e o Jira não soube de nada", abaixo.

### O `/keelson:deploy` parou dizendo que o conector é obrigatório

É o comportamento esperado, e é a única parte do keelson em que o Jira não é
*best-effort*: o board é o insumo da fila, então sem conector não há o que montar. A
mensagem traz a resposta literal da sondagem (ex.: `atlassianUserInfo: not
authorized`). Autorize o conector Atlassian na sessão e rode de novo; nada foi
buscado nem mesclado. Se a mensagem fala de `jira.enabled`, a integração está
desligada na ficha — `/keelson:init jira` liga.

### A fila do `/keelson:deploy` veio vazia, mas o board tem cards na coluna

Três causas, todas declaradas no output: a coluna lida não é a que você esperava
(confira a linha `Fila de merge` no mapa do projeto, ou passe `--status=`); as issues
estão com flag de impedimento (própria ou herdada do épico) e aparecem na seção
"Excluídas por flag"; ou nenhuma branch casa com o padrão da ficha
(`git.branchNaming`: `tracker-key` espera `feat/<KEY>-…`, `slug` espera o nome exato
`<KEY>`) — elas aparecem em "Sem branch correspondente".

### O ciclo terminou e o Jira não soube de nada

A sincronização é *best-effort*: ela nunca bloqueia o ciclo, mas **sempre registra**. Uma
linha no `INDEX.md` do slug diz o motivo do pulo e a evidência da sondagem. Para
reconciliar depois:

```
/keelson:jira-sync <slug>
```

É idempotente — pode rodar quantas vezes quiser. Use `--dry-run` para ver a projeção antes.

### A criação de issues falhou por campo obrigatório ou hierarquia

- **Campo obrigatório:** o sync consulta o *createmeta* antes de criar em lote, então você
  ouve isso antes da primeira criação. Preencha o mapa de campos (`jira.mapFile`).
- **Hierarquia que não aninha:** o Jira só liga níveis estritamente adjacentes. O
  `/keelson:init` valida o seu mapeamento de tipos e avisa qual perna não fecha, com o tipo
  correto.

### O quadro mudou e o sync usa IDs velhos

Workflow reordenado, coluna nova, tipo de card renomeado ou removido: a configuração
gravada na ficha e no mapa não se atualiza sozinha (o init preserva o que existe). Rode:

```
/keelson:init jira
```

O escopo re-descobre tipos e workflow no Jira real e **compara com o que está gravado** —
cada divergência (ID que não existe mais, status novo fora do trilho) vira aviso e
sugestão comentada no mapa. Nada é sobrescrito: você confirma o que muda. O mesmo comando
serve para ligar o Jira num projeto que adotou o keelson sem ele.

### A Story ficou concluída no fim do ciclo

Isso é bug, não sucesso. O estado-alvo ao fim do ciclo é: sub-tasks concluídas, Story na
coluna de "pronto para QA" esperando você, Epic intocado. Concluir a Story é **ato seu**
(`/keelson:jira-sync <slug> --phase finish-dev`, ou na mão).

### Um teste do meu projeto falha por causa de um arquivo em `_meta/telemetry`

**Sintoma:** uma verificação do seu projeto que varre a pasta de documentação — busca por
nome proibido, lint de texto, checagem de links — acusa um arquivo `.tsv` dentro de
`<docsRoot>/_meta/telemetry/`.

**Causa:** versões anteriores do keelson gravavam ali o histórico do ciclo, com o texto
curto de cada evento. A versão atual guarda esse histórico fora das branches, mas os
arquivos que a sua branch já carregava continuam nela até serem removidos.

**O que fazer:**

1. Atualize o plugin e abra uma sessão no projeto — o conteúdo da pasta é copiado para
   o lugar novo sozinho.
2. Remova a pasta da branch:

   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/scripts/telemetry-ref.sh" . retira
   git commit -m "chore(keelson): telemetry" -- <docsRoot>/_meta/telemetry
   ```

   O comando só retira o que já está guardado no lugar novo; o que ainda não foi
   copiado fica, e ele avisa. Não quer rodar à mão? O fecho da próxima entrega faz o
   mesmo.
3. Repita em cada branch viva que ainda carregue a pasta — ou deixe o merge da
   principal levar a remoção até elas.

### O painel não mostra a telemetria de um projeto

**Sintoma:** o painel abre o projeto e o histórico está vazio ou parado numa data antiga.

**Como diagnosticar:** na raiz do projeto, rode
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/telemetry-ref.sh" . estado` e leia a linha `enviado`:

| Valor | O que significa | O que fazer |
|---|---|---|
| `sem-ref` | este clone nunca buscou a referência — `git clone` e `git fetch` comuns não a trazem | `telemetry-ref.sh . busca` (é o que o painel deve rodar antes de ler) |
| `nao` | há histórico gravado nesta máquina que ainda não subiu — sem rede, sem permissão de escrita, ou o servidor recusou | `ledger.sh . export --all` e leia a linha `telemetria:` que ele imprime |
| `sem-remoto` | o repositório não tem `origin` | o histórico fica só nesta máquina até existir um remoto |
| `sem-git` | o projeto não é um repositório git | sem git não há onde guardar; os eventos ficam no ledger local |
| `sim` | está tudo enviado | o painel precisa buscar de novo |

Servidor git com regra que só aceita `refs/heads/*` e `refs/tags/*` recusa o envio: a
linha `telemetria:` mostra `pendente de envio` em toda execução. Nesse caso libere
`refs/keelson/*` no servidor: sem isso o histórico fica só nesta máquina.

### A telemetria está ativa e o worklog não apareceu no card

Cheque nesta ordem:

1. **A ficha tem os campos?** `jira.telemetry` só existe a partir da 0.96.0 e exige
   re-rodar `/keelson:init` após o update; o default é `false` — ligar é decisão sua.
2. **O report do fecho tem a linha `Telemetria:`?** Com telemetria ativa ela é
   obrigatória (worklog publicado · falhou com motivo · sem marca de largada). A linha
   diz exatamente o que aconteceu; a ausência dela é defeito do report — reporte ao
   mantenedor.
3. **`sem marca de largada`** significa que a rota não registrou a hora de início
   (brief avulso antigo, anterior à marca `**Largada**:`) — o worklog é "medido, nunca
   estimado", então sem marca ele não é publicável. Demandas novas registram a marca
   sozinhas.
4. **Permissão**: o autor do worklog é a conta do conector — ela precisa da permissão
   "Work on issues" no projeto. E telemetria por pessoa exige conector por usuário;
   conta de serviço compartilhada faz tudo sair com o mesmo autor.

### Apareceu um worklog somando o ciclo inteiro além dos worklogs por etapa

Versões anteriores à 0.107.1 podiam publicar, no fecho, um worklog largada→fim — que é
a soma das etapas já lançadas, duplicando a agregação de tempo. Desde a 4.234 o worklog
do fecho cobre só o trecho da entrega; o total do ciclo vive no comentário de contadores
e na linha `Duração` do report, nunca em worklog. Se aconteceu: exclua (ou edite) o
lançamento do ciclo completo no card — os worklogs por etapa já contêm o tempo real.

### O report não trouxe a linha `Custo por papel` (ou veio sem algum agente)

A linha existe desde a 0.109.0 (decisão 4.239) e é **telemetria**: medida ou omitida,
nunca estimada — a ausência dela **não** é defeito quando não há o que medir. Fonte:
o hook `window-marker` grava tokens por subagent — e, desde a 0.152.0, a duração e as
chamadas de ferramenta de cada janela, mais o início de cada turno — no log de janela da
pasta da sessão (`window.log` em `thoughts/local/sessions/<...>/`; instalações antigas
usam `thoughts/local/session-window.log`) a cada Stop, e `scripts/context-cost.sh`
compõe o ranking no fecho (minutos e chamadas só aparecem para os spawns que o
harness mediu; parcial vem marcado `em N medidos`). A mesma fonte alimenta a cauda
`espera entre turnos` da linha `Duração` e a cauda `janelas` da `Cronologia` do brief. Se subagents
rodaram e a linha saiu vazia mesmo assim, as causas prováveis: plugin anterior à
0.109.0 durante parte do ciclo (rode `/keelson:update`); hook sem `python3` no PATH
(ele degrada em silêncio, por desenho); ou o formato interno do transcript do harness
mudou — nesse caso o parser ignora as linhas em vez de inventar número: reporte ao
mantenedor com a versão do Claude Code. Num ciclo que rodou no modo teams (opt-in,
`--force-mode=teams`), a linha vem acompanhada de uma `cobertura:` avisando que o
ranking mede só os papéis despachados como subagents — trabalho de teammates fica
fora da medição por enquanto. O número é observação para a dieta de
contexto — o ciclo nunca para nem encolhe por causa dele.

### A linha `Duração` veio sem a cauda `pausas`, ou com `piso`

A cauda existe desde a 0.162.0 e é telemetria: medida ou omitida. Ela só aparece quando
o brief tem marca de pausa ou de retomada na `Cronologia` — a pausa é escrita pelo
`/keelson:pause`, a retomada pelo `/keelson:continue` quando você confirma. Ciclo que
nunca parou, ou que parou e voltou sem esses comandos, fecha sem a cauda: nada foi
medido. `piso` na cauda quer dizer que a retomada foi marcada mas a parada não (a
sessão caiu, ou você pediu para parar em linguagem natural): o tempo parado foi contado
do último commit da branch, que é o instante mais tardio que se prova — o real pode ser
maior. `sem retomada marcada` é o inverso: houve `pause`, mas o trabalho recomeçou sem
passar pelo `continue`. Quer o número exato? Pare pelo `pause` e volte pelo `continue`.

### A marca de retomada foi parar no brief errado

Até a 0.179.0 a retomada sem brief explícito ia para o brief ativo de maior número do
slug — e um brief já entregue cujo `Status` nunca foi promovido continua "ativo" para
essa regra, então a marca podia cair nele em vez de no brief que estava em pausa. Desde
a 0.180.0 a retomada procura primeiro o brief com pausa aberta (o do épico inclusive) e
só sem nenhum cai na regra antiga; quando há mais de um candidato, o comando avisa e
nomeia os briefs. Se ainda assim o alvo não for o certo, passe `--brief <caminho>` ao
script de pausa. Brief entregue com `Status` velho é sinal de fecho incompleto: promova
o campo ao fechar (`Aceito` no brief formal, `Concluído` no avulso).

### A entrega não trouxe a linha `Forja` (ou veio sem alguma etapa)

A linha existe desde a 0.123.0 e é **telemetria**: medida ou omitida, nunca estimada —
a ausência não é defeito quando não há o que medir. Ela só aparece em rota que teve
etapa de forja (specify → plan → tasks) e se alimenta da cauda de telemetria que o
ciclo anexa à `Cronologia` do brief ao fechar cada etapa: quantas voltas de correção o
documento precisou depois da validação, quanto custou cada janela de escrita (minutos e
linhas, quando o ciclo mediu — desde a 0.137.0; desde a 0.152.0 os minutos vêm do hook
`window-marker`, que mede cada janela de subagent, e não mais do relógio à mão do
condutor) e quais classes de achado apareceram.
Etapa sem relatório de validação fica sem cauda — e sai da linha; janela sem medição
fica sem o parêntese de custo. O número é observação para
melhorar a escrita dos documentos ao longo do tempo; o ciclo nunca para nem muda de
rota por causa dele.

### O lembrete do Jira apareceu enquanto as TASKs ainda estavam sendo escritas

Não acontece mais: o `jira-guard` fica em silêncio enquanto um `scribe` ou um `tracker-sync`
está rodando em segundo plano — as TASKs do fan-out são sincronizadas depois que todas
existem, e o sync em voo ainda vai gravar as keys. Ele volta a cobrar assim que esses
agentes reportam. TASK de brief avulso com `**Jira**: n/a — <motivo>` só satisfaz o lembrete
quando a ficha tem `jira.issueType.standalone` nulo (avulsos não sincronizam); com o tipo
preenchido, o avulso sincroniza como sub-tarefa e o `n/a` continua sendo cobrado.

### A linha do Jira no relatório diz "em voo"

O relatório de entrega não espera mais o sync final do Jira: se o agente de sync ainda não
respondeu quando o relatório sai, a linha traz `em voo` e o comando que mede o estado
(`/keelson:jira-sync <slug> --dry-run`). Quando o sync responde, o keelson publica um
**adendo** com a linha medida e grava uma linha no histórico do slug. Se a sessão fechou
antes disso, rode o comando de medição — nada se perde, só chega depois.

### O `jira.<PROJECT>.md` está crescendo com listas de issues

O mapa é **config, nunca ledger**: as três seções do protocolo (Campos, Etapas/Colunas,
Trilho do board) mais notas de manutenção — e só. Se ele acumulou seções por SPEC com a
árvore de issues criada (keys, sub-tarefas, estado do quadro), isso é contaminação de
alguma sessão antiga que virou "convenção" do arquivo: nada na doutrina manda anotar ali,
e a informação já vive nos artefatos SDD (linhas `**Jira**:`) e no próprio Jira. **Pode
podar sem perder nada.** O `/keelson:init` aponta o problema
(`mapa com registro de execução — config, não ledger`), mas a poda é sua — o arquivo é
do humano. Atenção a notas do próprio mapa que pedem a anotação ("lacuna declarada"):
lacuna de ledger não é lacuna, é o sintoma se perpetuando.

### O painel mostra centenas de avisos e "Status fora do padrão" em trabalho antigo

Documentos escritos em versões antigas do keelson (ou editados à mão) costumam ter dois
desvios de forma: listas de IDs escritas como faixa ou com `;` (`FR-001-001..005`,
`FR-001-001; NFR-001-002`) e `Status` com texto a mais (`Aceito (com ressalvas…)`,
`Concluído (2026-08-12)`). O conteúdo está certo, mas os scripts não conseguem ler o
campo, e cada campo ilegível gera mais dois ou três avisos em cascata.

Há um comando para isso:

```
/keelson:repair
```

Ele primeiro **ensaia**, sem gravar nada, e mostra quantos consertos faria, com exemplos
de antes e depois. Só grava depois do seu "sim". Ao terminar, deixa o diff para você
revisar — não faz commit. Para reparar um slug só, passe o nome dele
(`/keelson:repair pedidos`). Para desfazer tudo, `git checkout -- docs`.

Quatro coisas que você pode ver no relatório:

- **Slug segurado**: consertar as listas daquele slug faria aparecer um erro real que o
  campo ilegível estava escondendo (por exemplo, uma referência a um requisito que não
  existe). Nesse slug o `Status` é corrigido e as listas ficam como estavam, à espera da
  sua decisão.
- **Pontos que pedem juízo**: campo com texto solto no lugar de IDs, por exemplo. O
  comando não adivinha; lista para você.
- **Avulsos parados**: brief avulso que continua `Aberto` e cujo conteúdo não muda há 30
  dias ou mais. Quase sempre é trabalho entregue cujo brief ninguém fechou. O comando mostra a
  lista e pergunta se encerra todos; ele nunca encerra sozinho.
- **INDEX a reconstruir**: o comando acerta sozinho a célula de `Status` do INDEX quando
  ela repetia o valor antigo. Quando o INDEX já estava diferente do documento, ele
  oferece rodar o `/keelson:rebuild-index` daquele slug.

O `/keelson:init` avisa quando encontra `Status` fora do padrão, com o número de
documentos, então você não precisa lembrar de procurar.

Quem integra por máquina (um painel, um script) chama o motor direto —
`bash <keelson>/scripts/repair-artifacts.sh --all docs`, que só grava com `--apply`.

Brief avulso que estava como `Emitido` vira `Aberto` quando o documento não traz prova de
que a mudança fechou. Se o trabalho já foi entregue, troque para `Concluído` à mão.

## Nada disso resolveu

- `/keelson:status <slug>` mostra o estado real do slug.
- `/keelson:review` roda a doutrina sobre um diff avulso, mesmo sem artefato SDD.
- `/keelson:postmortem`, no fim da sessão, investiga **por que** o processo deixou passar e
  gera a mensagem pronta para o mantenedor do plugin.
- Bug ou lacuna no próprio keelson: abra uma
  [issue](https://github.com/fernandopetry/keelson/issues).

### A wave parou com "conflito ao integrar as worktrees"

Nas waves paralelas (ficha com `quality.worktreeBootstrap`), cada TASK é implementada numa
árvore própria e o Tech Lead integra tudo na branch de trabalho antes dos gates. Quando duas
TASKs tocaram as mesmas linhas, o ensaio de merge acusa conflito e **nada é integrado**: a
branch de trabalho fica limpa, e as worktrees e as branches `wt/<slug>/TASK-…` ficam vivas
para você. Resolva o conflito à mão (merge de cada `wt/*` na ordem das TASKs) ou apague as
branches e redespache as TASKs em sequência; depois, `/keelson:continue` retoma pela integração.

### O developer voltou `Blocked` por ambiente logo depois de a wave começar

Numa wave paralela, a worktree nova não tem dependências instaladas nem `.env` — é o comando
`quality.worktreeBootstrap` da ficha que a prepara. Se ele falhou (ou falta algo que só existe
no seu checkout principal), o keelson desfaz as worktrees e roda a wave sequencial, declarando o
motivo. Ajuste o comando para deixar a árvore pronta sozinha (instalação, `.env` de teste,
serviços próprios); copiar o `.env` real ou pular hooks não é solução aceita.

