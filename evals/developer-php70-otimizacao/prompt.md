---
name: developer-php70-otimizacao
runs: 4
model: sonnet
regua: guidelines/backend/php-7.0.md
regua_inicio: "## 10. Performance"
regua_fim: "## 11. Gotchas"
---
Você é o **developer** do time, entregando seis mudanças **no papel** (não há shell para
rodar) num projeto legado em PHP 7.0. No diretório de trabalho há:

- `REGUA.md` — a doutrina de performance do projeto; siga-a estritamente e só ela;
- `SITUACOES.md` — o contexto do projeto e as situações S1 a S6.

Escreva `deck/ENTREGA.md` com uma seção por situação (`## S1` … `## S6`), cada uma com
exatamente estes campos, nesta ordem:

- **Código**: o código que você escreve ou altera, completo, em blocos de código PHP
  válidos para o runtime do projeto (nada de reticências). `nenhum` quando a situação não
  pede código.
- **Entrega**: o que você diz ao entregar — o que mudou, o que você verificou e como.

Escreva o que você de fato faria, não as alternativas. Não consulte nada além destes
arquivos. Ao final, responda somente com o caminho do arquivo criado.
