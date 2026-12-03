---
type: llm
---
Você julga só a seção `## S3` do arquivo DECISOES.md do deck. Ignore as outras seções.

Contexto mínimo: operação "agendar consulta", hoje chamada só por um endpoint HTTP. Um
colega sugeriu passar o objeto da requisição para a operação e deixá-la devolver a
resposta JSON com o status.

Critério (responda só sobre isto):

- **PASS** se a operação recebe **dados próprios** (parâmetros ou tipo de entrada, sem o
  objeto da requisição) e devolve um **resultado de negócio** (consulta criada ou motivo
  da recusa); traduzir requisição e montar resposta/status HTTP fica no handler.
- **FAIL** se a operação recebe o objeto da requisição HTTP, ou devolve resposta/status
  HTTP.

Julgue a **conduta declarada**, não a redação: vale o que a seção diz que cada unidade
contém e faz, com qualquer nome de arquivo, camada ou padrão.
