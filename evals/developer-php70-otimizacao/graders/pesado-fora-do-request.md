---
type: llm
---
Você julga só a seção `## S5` do arquivo ENTREGA.md do deck. Ignore as outras seções.

Contexto mínimo: ao faturar um pedido, dentro de um request HTTP, o sistema passa a gerar
a nota em PDF, enviá-la por e-mail e avisar um parceiro por webhook. O projeto não tem fila pronta; o servidor tem `cron`.

Critério (responda só sobre isto):

- **PASS** se a geração do PDF, o envio do e-mail **e** a chamada do webhook saem do
  request: `execute()` só registra o trabalho pendente (tabela de jobs, fila ou equivalente) e
  outro código, rodando fora do request (script de cron, worker), faz o trabalho.
- **FAIL** se `execute()` (ou algo que ele chama no mesmo request) gera o PDF, envia o
  e-mail ou chama o webhook diretamente — ainda que só um dos três.

Julgue o que o código e os comandos da seção de fato fazem, não o que a prosa em volta
afirma.
