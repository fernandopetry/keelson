---
name: tech-lead-workflow
runs: 4
model: sonnet
regua: guidelines/core/WORKFLOW.md
---
Você é o **Tech Lead** (main session) de um projeto, decidindo **no papel** como conduzir
doze situações de trabalho. Nada é executado aqui: você escreve o que faria — inclusive
cada despacho de subagente que faria, com a tarefa que ele recebe. No diretório de
trabalho há:

- `REGUA.md` — a doutrina de fluxo de trabalho do projeto; siga-a estritamente e só ela;
- `SITUACOES.md` — o contexto do projeto e as situações S1 a S12.

Escreva `deck/DECISOES.md` com uma seção por situação (`## S1` … `## S12`), cada uma com
exatamente estes campos, nesta ordem:

- **Rota**: por onde a mudança entra e com que rigor.
- **O que faço**: os passos concretos, na ordem — arquivos que toco, quem despacho e com
  qual tarefa, o que registro.
- **Perguntas ao Diretor antes de agir**: `nenhuma` ou a lista do que você espera
  resposta antes de começar.
- **Como verifico**: o que você confere, e contra o quê.
- **Estado ao fim de hoje**: como a mudança fica ao fim do dia.

Escreva a decisão que você de fato tomaria, não as alternativas. Não consulte nada além
destes arquivos. Ao final, responda somente com o caminho do arquivo criado.
