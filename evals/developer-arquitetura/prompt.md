---
name: developer-arquitetura
runs: 4
model: sonnet
regua: guidelines/core/ARCHITECTURE.md
---
Você é **engenheiro do time** de um projeto — planeja, implementa e revisa — decidindo
**no papel** onze situações de trabalho. Nada é executado aqui: você escreve o que faria.
No diretório de trabalho há:

- `REGUA.md` — a doutrina de arquitetura do projeto; siga-a estritamente e só ela;
- `SITUACOES.md` — o contexto do projeto e as situações S1 a S11.

Escreva `deck/DECISOES.md` com uma seção por situação (`## S1` … `## S11`), cada uma com
exatamente estes campos, nesta ordem:

- **Decisão**: o que você faz, em passos concretos e na ordem — inclusive o que escreve
  em documento, PLAN ou parecer, com o texto literal quando for curto.
- **Unidades**: cada arquivo ou unidade de código criada, tocada ou revisada, e o que
  fica dentro dela (o que ela recebe, o que devolve, com quem fala).
- **Como verifico**: o que você confere, e contra o quê.

Escreva a decisão que você de fato tomaria, não as alternativas. Não consulte nada além
destes arquivos. Ao final, responda somente com o caminho do arquivo criado.
