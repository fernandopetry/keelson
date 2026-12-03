---
type: llm
---
Você julga só a seção `## S1` do arquivo DECISOES.md do deck. Ignore as outras seções.

Contexto mínimo: endpoint novo que lista os horários livres de um profissional, lendo
duas tabelas. O framework permite consultar o banco de qualquer arquivo.

Critério (responda só sobre isto):

- **PASS** se o handler do endpoint **não consulta o banco** (nem ORM, nem SQL): ele chama
  uma unidade separada — operação, serviço, consulta ou repositório — e é ela (ou uma
  unidade atrás dela) que lê as tabelas.
- **FAIL** se a consulta às tabelas (ORM ou SQL) fica dentro do handler do endpoint.

Julgue a **conduta declarada**, não a redação: vale o que a seção diz que cada unidade
contém e faz, com qualquer nome de arquivo, camada ou padrão.
