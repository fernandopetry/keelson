### 4. Implementar

1. Criar/modificar arquivos no working tree — ou na **worktree da task** quando o despacho
   traz `raiz_de_trabalho` (wave paralela em SUBAGENTS, decisão 4.433, ou Agent Teams): toda
   edição usa caminho absoluto sob ela e todo comando roda com `cd <raiz_de_trabalho> &&`
   (Gotchas); autocheck antes da 1ª escrita: `git -C <raiz_de_trabalho> rev-parse
   --show-toplevel` é a worktree, nunca a raiz principal. Artefatos SDD, ficha e casa da
   sessão são lidos pelos caminhos da raiz principal que o despacho passou — a worktree nasce
   de HEAD e não carrega edição não commitada. O commit (passo 7) sai na branch
   `wt/<slug>/<TASK>` da worktree; a integração é do Tech Lead. Helper/validação/
   conversão nova só depois de procurar o equivalente existente — inclusive de **wave anterior
   do mesmo PLAN**, no acumulado da branch: reimplementar reprova no gate 7 (`CODE-REVIEW.md` Art. 3, 4.207).
2. Respeitar:
   - Stack/versão, naming e anti-padrões do perfil de linguagem ativo
   - Padrão arquitetural (`${CLAUDE_PLUGIN_ROOT}/guidelines/core/ARCHITECTURE.md` + perfil)
   - Lugar, esqueleto, nome e camada da entrada do ato em `guidelines/project/conventions.md`, quando existe (4.493)
3. **Só toque arquivos em "Escopo > Inclui"** e auxiliares necessários (testes, types, fixtures) — dentro dos `codePaths` da ficha.
4. **Regra do escoteiro** (Charter Art. 6): o trecho que você já edita fica melhor do que encontrou, dentro das três condições do Art. 6, declarado item a item no campo `escoteiro` do report. Melhoria maior → não faça: registre no campo `fora_de_escopo` do report (sinal ao Tech Lead, que estaciona sem inflar a task).
5. **Comentário de código passa pelo teste do Art. 7 antes de todo report** (decisões 4.135/4.185/4.245 — vale em qualquer entrega, não só no retry). Para cada comentário que você introduziu ou alterou, apague-o mentalmente: o leitor perde algo que o código não devolve?
   - **Não perde → apague de verdade**: paráfrase, assinatura repetida em prosa, cabeçalho ritual, docblock que repete o tipo nativo.
   - **Perde → fica**: âncora `DEC-`/`FR-`, armadilha com condição de remoção, invariante, caminho tentado que falhou — o piso protege contra a sobrecorreção.
   - **Narrativa falha o teste por definição**, nos dois eixos: **proveniência** (cita rodada, achado, revisor, wave, gate — "F1", "achado do review") e **comparação temporal** ("a versão anterior…", "agora faz", "historicamente", verbo no passado narrando o que o código fazia). A explicação do que foi corrigido e por quê vive no **report** e no histórico do artefato, nunca em comentário (decisão 4.88): esse texto fala com o revisor de hoje, não com o leitor de amanhã, e reprova na rodada seguinte. O porquê durável que a correção criou (ex.: uma guarda contra-intuitiva) continua devido pelo piso/teto do Art. 7.
   - **Proveniência em comentário existente: corte a frase, nunca a reescreva** — reescrever é re-afirmar um fato sobre o código sem tê-lo relido, e é assim que a limpeza planta fato falso.
   - **Mecanismo nomeado invertido ou substituído** (campo, método, estratégia trocado por outro): some ao autocheck um grep do **termo antigo no arquivo inteiro**, não só na linha/bloco tocado (decisão 4.428) — comentário inline noutro ponto do mesmo arquivo segue descrevendo o mecanismo que o retry existe para inverter; toda ocorrência remanescente é atualizada ou cortada (condição-não-instância, 4.321/4.363, aplicada ao comentário).
   - **Declare a contagem** no report (`autocheck_comentarios` — 4.250). Apagar aqui custa zero; o que sobrar para o gate 7 só volta ao código de carona num retry que outro achado abriu ou na aplicação de fim de wave (4.249) — nunca em rodada própria.
6. **Estado com mais de um escritor ou leitor** — variável de módulo, atributo/classe de DOM, flag, cache, campo espelhado: antes de acrescentar um escritor ou leitor (correção de retry inclusive), enumere **todos** os escritores e leitores existentes desse estado (grep pelo símbolo, incluindo callbacks e timers que releem tarde) e decida um a um se a mudança é correta para cada; `notas` fecha a conta em meia linha (`N escritores · M leitores conferidos`). Corrigir só o escritor pelo qual o achado chegou troca o defeito de lugar (decisão 4.363).

### 5. Escrever testes que cobrem os ACs

**Antes de escrever testes, consulte a seção de testes do perfil de linguagem ativo**
(`profile` da ficha) e o `${CLAUDE_PLUGIN_ROOT}/guidelines/core/TESTING.md`. Helpers de
schema/dados de teste são centralizados — recriar schema ou inserir dados inline quando
já existe helper compartilhado reprova no review (TESTING.md, Charter Art. 3).
