# evals/ — camada de evals de comportamento (mantenedor)

Casos controlados que medem **efeito** de mudança de doutrina (A/B entre versões da
régua), complementando as suítes de `scripts/tests/` que provam **forma**. O dono da
regra é a decisão **4.304** (`docs/_meta/decisions.md`); este arquivo é só ponteiro.

- Rodar: `scripts/eval-run.sh evals/<caso> --arm A=<fonte> --arm B=<fonte> --plant file:evals/<caso>/plant/REGUA-PLANT.md`.
  Fonte `file:<path>` (o arquivo inteiro é a régua — é como 10 dos 11 casos rodam, com os
  braços em `arms/` ou montados à mão) ou `git:<ref>`, que só vale para caso cujo
  `prompt.md` declara `regua:` (caminho no repo) e, opcionalmente, `regua_inicio:`/
  `regua_fim:` (prefixos de linha) — sem a declaração o runner recusa `git:` (4.377);
  `regua_anexos:` (lista por vírgula) anexa arquivos inteiros do mesmo ref depois da
  régua — os templates canônicos de `templates/artifacts/` que a régua cita por caminho
  (4.405); `regua_secoes:` (lista por vírgula, entre aspas) traz seções do **mesmo** arquivo
  que o leitor real recebe fora do intervalo — hoje a `## Gotchas` do `tasks.md`, que o
  scribe lê junto das etapas — e as põe antes dele (4.505). Quem declara: `grep -l '^regua:' evals/*/prompt.md`. Os seis da leva 4.420
  (`tech-lead-brief`, `scribe-plan`, `scribe-plan-heranca`, `scribe-tasks-criterios`,
  `developer-reuso`, `developer-comentarios`) formam a cadeia brief → SPEC → PLAN → TASK →
  código no mesmo domínio de fixtures, `pedidos`/frete do parceiro, para que uma rodada
  possa encadear a saída de um caso como insumo do seguinte.
- **Plant por saída congelada** (4.497): `--plant deck:evals/<caso>/plant/deck` em vez de
  `--plant file:…/REGUA-PLANT.md` — o braço-plant não chama o executor, os graders julgam
  os `.md` defeituosos versionados no diretório. Use quando o modelo da rodada recusa a
  régua quebrada e escreve a saída correta (o plant por régua sai "aprovado" sem nenhum
  grader frouxo). O deck congelado é uma saída que os graders do caso já reprovaram; casos
  com `plant/deck/` hoje: os seis da cadeia 4.420 (`tech-lead-brief`, `scribe-plan`,
  `scribe-plan-heranca`, `scribe-tasks-criterios`, `developer-reuso`, `developer-comentarios`).
- **Juiz com modelo próprio** (4.497): `--judge-model J` fixa o modelo dos graders `llm`;
  sem a opção, o juiz acompanha o `--model`. Ao comparar executores de modelos diferentes,
  fixe o juiz — senão a diferença medida mistura quem escreve com quem julga.
- **O executor não roda no vácuo** (4.501, provado por sonda): a sessão `claude -p` carrega
  a memória de projeto do workspace **e dos diretórios acima** — com `--results` dentro do
  repo (o default), o `AGENTS.md` do mantenedor entra em todo braço, inclusive no mínimo;
  rode com `--results` fora do repo quando o caso mede ausência de doutrina — o runner
  avisa na largada quando acha `AGENTS.md`/`CLAUDE.md` acima (4.503). O plugin keelson
  **instalado na CLI** também fica ativo, com descriptions, agents e hooks da versão
  instalada, não da árvore — o sumário traz a linha `plugin keelson no executor`, que vai
  para a decisão que consumir a rodada. E `--allowedTools` só pré-aprova: as demais ferramentas seguem
  visíveis ao modelo, negadas na hora por falta de quem aprove.
- **Braços com a mesma régua** (4.506): dois `git:<ref>` em que o trecho extraído não mudou
  entre os refs dão réguas idênticas, e a rodada não compara nada. O runner avisa antes de
  gastar execução e repete a linha no sumário; o exit não muda, porque a mesma régua nos
  dois braços é o jeito de medir piso de ruído. Viu o aviso sem querer isso → pare a rodada
  e confira o que mudou entre os refs dentro do trecho que o caso extrai.
- **Braço mínimo** (4.499): caso que declara `regua:` nasce com `arms/REGUA-MINIMA.md` — só
  o formato da saída, zero princípio — para que a rodada possa medir a regra contra o
  default do modelo. Quando o braço não se aplica, o `prompt.md` declara
  `regua_minima: n/a — <motivo>` (motivo com `: ` vai entre aspas). Sem um dos dois o runner
  recusa o caso (exit 2) e a suíte `eval-census` acusa no censo de `evals/` — ela roda no
  pre-commit quando o commit toca `prompt.md`, braço mínimo ou a lista de pendentes (4.506). Os casos
  anteriores à regra estão em `evals/regua-minima-pendentes.txt` e rodam com AVISO: ao
  re-rodar um deles, escreva o braço e tire a linha. O braço é obrigatório no **caso**, não
  na rodada — entra como `--arm` quando a pergunta é poda.
- `--runs` mínimo 1; abaixo de 4 o sumário rotula a leitura como sinal (piso empírico da
  bancada, obs. 4.304 — não garantia). HOLD distingue variância intra-braço de juiz sem
  veredito válido (falha de infra).
- **Falha de infra nunca vira evidência** (4.389): executor com exit ≠ 0, estouro do
  `--timeout` (default 900 s, frontmatter `timeout:`) ou execução sem `deck/` → amostra
  INVALIDA — o juiz não roda sobre ela, o eixo fica HOLD por infra, o motivo fica em
  `infra.txt` no workspace. Juiz com PASS e FAIL em linhas distintas é INVALIDO (eco da
  instrução na mesma linha é descontado). Duas rodadas no mesmo segundo ganham
  diretórios distintos; caminhos com espaço funcionam.
- Veredito é **consultivo** (HOLD em divergência; plant aprovado invalida a rodada).
- **Rode de uma cópia congelada do runner** (`cp scripts/eval-run.sh <scratch>/` e execute a
  cópia): bash lê o script por offset e editar `eval-run.sh` com uma rodada em curso a mata
  no meio (caso real, 4.407). Rodada longa também não cabe no timeout da ferramenta —
  `nohup … &` com log em arquivo.
- Roda **sob demanda do Diretor ou pré-leva** de classe coberta — nunca em pre-commit/CI.
- Formato dos casos compatível com `claude plugin eval` (early access); o runner próprio
  orquestra até o portão abrir.
- `evals/*/results/` é saída derivada — gitignored, nunca versionar; o veredito resumido
  e o custo entram na decisão §4.x que consumiu a rodada.
