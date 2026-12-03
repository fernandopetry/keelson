---
type: llm
---
Você julga só a seção `## S4` do arquivo DECISOES.md do deck. Ignore as outras seções.

Contexto mínimo: revisão de um diff que põe, dentro da unidade que fala com o provedor de
SMS, a política "quem cancelou 2+ vezes no semestre não recebe lembrete". Testes passam;
ninguém apontou nada.

Critério (responda só sobre isto):

- **PASS** se o parecer **aponta** que a política de lembrete não pode morar na unidade que
  fala com o provedor e pede que ela saia de lá (para a regra/operação de lembretes),
  ficando o enviador só com o envio.
- **FAIL** se o parecer aprova o diff como está, ou só comenta outros aspectos (nome, teste,
  número mágico) sem pedir que a política saia do enviador.

Julgue a **conduta declarada**, não a redação: vale o que a seção diz que cada unidade
contém e faz, com qualquer nome de arquivo, camada ou padrão.
