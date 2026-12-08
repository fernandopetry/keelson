# Primeiros passos

Do zero à primeira demanda entregue. Requisito: o plugin já
[instalado](Instalacao) e uma sessão do Claude Code aberta no seu repositório.

## 1. Preparar o projeto

```
/keelson:init
```

Responda o que ele perguntar (o resto ele detecta). Ao final, confira dois arquivos:

- **`keelson.config.json`** — a [ficha](Ficha-do-projeto). Vale um olhar agora: se
  `quality.test` e `quality.lint` não forem os comandos reais do seu projeto, os quality
  gates vão reprovar por motivo errado.
- **`AGENTS.md`** — ganhou um bloco gerenciado do keelson. Não edite dentro dele; o
  `init` reescreve esse bloco a cada execução. O que estiver fora dos marcadores é seu.
- **`CLAUDE.md`** — ganhou (ou já tinha) a linha `@AGENTS.md`. É ela que faz o Claude Code
  ler o `AGENTS.md`; sem ela o bloco existe no disco e nenhuma sessão o lê.

Faça o commit desses três arquivos antes de começar — eles são configuração do time, não
rascunho de sessão.

O relatório do `init` termina com um **Retrato de maturidade**: uma linha por camada de
verificação (testes, lint, boot, tela, E2E, mutação, invariantes) dizendo o que a
ausência de cada uma significa para a autonomia dos agentes. Nada ali bloqueia — é o
mapa do que sustenta a confiança que você delega; a referência completa de cada campo
está na [ficha](Ficha-do-projeto).

O `init` conhece a **linguagem** do projeto (o perfil), não a **casa**: em que pasta
mora uma tela, que esqueleto ela segue, como se nomeia um endpoint, que camada chama
qual. Antes da primeira demanda, rode:

```
/keelson:conventions
```

Ele mede isso no código e mostra uma prévia — *"se eu precisasse criar uma tela, faria
assim"* — com o arquivo-exemplo de cada resposta. Só pergunta o que o código não
responde sozinho (dois padrões convivendo, ou nada ainda), sempre com três sugestões e
espaço para a sua. Você ajusta a prévia até dizer "grava", e o resultado vai para
`guidelines/project/conventions.md`, que o time lê antes de escrever qualquer arquivo.
Commite-o junto com a ficha. Sem ele o time segue o vizinho mais próximo de cada
arquivo, e você corrige "não é aí" na primeira demanda em vez de antes dela.

```mermaid
flowchart LR
    A[init] --> B[conventions]
    B --> C{o código<br/>responde?}
    C -- sim --> D[prévia com âncora]
    C -- não --> E[pergunta: 3 opções + a sua]
    E --> D
    D -- ajustar --> D
    D -- grava --> F[guidelines/project/conventions.md]
    F --> G[primeira demanda]
```

## 2. Pedir a primeira demanda

O modo padrão é **autônomo**. Você não precisa digitar comando nenhum: peça em linguagem
natural na sessão.

```
Preciso exportar os relatórios em CSV, com filtro de período.
```

Ou explicitamente:

```
/keelson:auto "Exportação de relatórios em CSV com filtro de período"
```

### O que acontece a seguir

1. **Última chamada.** O time pergunta só o que muda o resultado — contrato externo,
   comportamento em falha, segurança, decisão irreversível. Pedido claro → nenhuma pergunta.
2. **Brief.** Seu pedido, mais a interpretação do PO em ~5 linhas, é gravado em
   `docs/<slug>/briefs/BRIEF-NNN.md`. A interpretação é mostrada e **o fluxo segue sem
   esperar** — é uma janela de veto: silêncio significa "pode ir"; se você corrigir, o
   brief é reemitido.
3. **O ciclo corre:** SPEC → PLAN → TASKs → implementação wave a wave, com os quality
   gates a cada tarefa — numa branch criada já na largada a partir da principal (uma
   por demanda; se você estiver noutra branch de trabalho, o auto pergunta de onde
   partir antes de criá-la; com Jira ativo, o card nasce na largada e a key pode entrar
   no nome da branch — veja o bloco `git` na [Ficha do projeto](Ficha-do-projeto)), com
   cada etapa commitada ao fechar:
   a papelada nunca fica horas fora do git.
4. **Entrega:** push da branch, **sem PR** — com o relatório de aceitação do PO (a
   entrega bate com o brief?) e a lista do que ficou pendente para você. Um último
   commit pequeno, `chore(keelson): telemetry`, guarda o histórico do ciclo para
   painéis (veja [Perguntas frequentes](Perguntas-frequentes)).

Você não precisa ficar olhando. O ciclo não para entre waves para pedir permissão.

## 3. Ler a entrega

O relatório final traz, em ordem de importância:

| Seção | O que olhar |
|---|---|
| Manchete (três primeiras linhas) | **Feito** (o que você ganhou), **Depende de você** (o único ato que cabe a você) e **Atenção** (o que ficou parcial ou não rodou) — se só der para ler isso, leia isso |
| Aceitação do PO | A entrega corresponde ao que você pediu no brief |
| Gates | O que passou, o que degradou e **o que ficou pendente** — pendência nomeada nunca vira "Done" |
| Pendências do Diretor | Decisões que sobraram para você, em lote |
| Intervenções humanas | Quantas vezes o ciclo precisou de uma resposta sua (veto, escalação respondida, handoff devolvido) — decisões tomadas **em seu nome** não contam |
| Duração | Relógio de parede por etapa — e, quando medido, quanto dele foi espera por **você** (o tempo em que um agent ainda trabalhava em segundo plano não conta como espera) |
| Custo por papel | Tokens, minutos de janela e chamadas de ferramenta aproximados por membro do time (quando medidos) — observação para a dieta de contexto, nunca motivo de parada |

Consulte o estado a qualquer momento:

```
/keelson:status <slug>
```

Precisa parar no meio? `/keelson:pause` leva o ciclo a um ponto seguro (a tarefa em
andamento termina e fica commitada), registra a pausa no brief e envia a branch para o
remoto. Quando voltar, em qualquer máquina, `/keelson:continue <slug>` mostra desde
quando está parado e retoma — e o relatório final diz quanto do tempo total foi pausa.

Numa demanda grande fatiada em épico, cada fatia termina na Entrega e espera você rodar o
`/keelson:continue`. Para deixar as fatias restantes rodarem uma atrás da outra sem você no
meio — uma sessão nova por fatia, num processo que sobrevive a fechar a janela —, use
`/keelson:auto-epic <slug>`; o [fluxo de épicos](Fluxo-de-epicos) explica o que faz o
revezamento parar e como acompanhar.

## 4. Revisar e integrar

**A autonomia termina nos commits.** Abrir PR, mergear para a branch principal e
publicar são atos seus. (Exceção que você mesmo invoca: `/keelson:merge` traz branches
para dentro da sua branch de trabalho atual, resolvendo conflito e teste quebrado no
caminho — nunca mergeia para a principal; `/keelson:deploy` monta essa fila a partir da
coluna de deploy do seu board Jira.)

```
/keelson:integrate PLAN-001
```

Valida a Definition of Done, roda a suíte completa e **abre o Pull Request**. Merge e
deploy continuam na sua mão — inclusive porque pode haver outras sessões trabalhando na
mesma base.

## Quando você quer dirigir etapa a etapa

O ciclo autônomo é o caminho do dia a dia, mas cada etapa é um comando:

```
/keelson:specify "descrição da demanda" --slug=relatorios   # o QUÊ, sem tecnologia
/keelson:plan SPEC-001                                      # o COMO (componentes, decisões)
/keelson:tasks PLAN-001                                     # tarefas atômicas em waves
/keelson:implement PLAN-001 --dry-run                       # simular
/keelson:implement PLAN-001                                 # executar
```

Ou `/keelson:guided` para o mesmo ciclo pausando em dois marcos (SPEC pronta, PLAN
pronto) para o seu OK.

## Não sabe por onde começar?

```
/keelson:triage "descrição da demanda"
```

Ele classifica a demanda e diz qual comando usar — **não executa nada sem confirmação**.

## Recebeu um documento da área de produto?

```
/keelson:brief ~/Downloads/PRD-exemplo.pdf
```

A **forja do BRIEF** é o estágio profundo antes do ciclo: inventaria o documento contra
o que a SPEC vai exigir, responde pelo **código** o que o código responde, pergunta a
você **uma coisa por vez** só o que faltou — e o que só produto sabe vira pergunta
formal com Q-ID, sem travar nada. Em demanda com tela, a forja oferece registrar uma
**referência visual** concreta (uma tela específica que a entrega deve alcançar — o QA a
usará como padrão de comparação). No fim, ou o BRIEF sai `pronto` (com o comando de
handoff para rodar `/keelson:auto` numa sessão limpa), ou fica `aguardando-produto` e
você retoma **em qualquer sessão nova** com `/keelson:brief <slug>` quando as respostas
chegarem. Documento pequeno ou pedido claro não precisa da forja — vá direto ao `auto`.

**Você não precisa mover o documento para dentro do projeto.** Aponte o arquivo onde ele
estiver (ou cole o texto) e a forja guarda uma cópia em `docs/<slug>/origin/`, sempre como
texto: um `.md` é copiado como está; um PDF ou DOCX vira uma transcrição em `.md`, e o
arquivo original não entra no repositório. Antes de gravar ela avisa o que vai guardar —
se o documento for confidencial, responda "só referenciar" e nada é copiado. Prints e
anexos que você mostrar durante a conversa são lidos, mas não são guardados: o que
importa deles vira texto no BRIEF. Transcrição pode perder tabelas e imagens; o topo do
arquivo guardado diz o que ficou de fora.

## Três coisas que evitam retrabalho

1. **Não edite `INDEX.md`.** Ele é gerado. Se ficou errado: `/keelson:rebuild-index <slug>`.
2. **Projeto legado primeiro migra, depois muda.** Pasta de docs sem `INDEX.md` →
   `/keelson:migrate-legacy <slug>` antes de qualquer outra coisa.
3. **Trivial pula o ciclo — mas trivial é raio de dano, não tamanho.** Typo, texto,
   cor: mudança direta, sem SPEC. Já uma linha que muda o que o sistema promete (shape
   de id, chave de payload, default de API) entra no ciclo por menor que pareça: todo
   consumidor quebra junto. Teste rápido antes de despachar: o diff **introduz ou
   propaga campo/contrato através de uma fronteira de camada** (consulta nova, campo
   novo atravessando um serviço, tipo novo na outra ponta)? Então não é trivial — e o
   brief nasce antes do código. Na dúvida, `/keelson:triage` decide. E quando você
   **sabe** que é pontual, diga junto do pedido — *"ajuste pontual: …"*, *"sem ciclo"*:
   isso escolhe a porta do modo sob demanda; se a régua acima disparar mesmo assim, a
   promoção ao ciclo vem declarada com motivo, nunca em silêncio.

Continue por [Conceitos](Conceitos) para entender o modelo, ou pelo
[Guia do método](Guia-do-metodo) para a referência completa dos comandos.
