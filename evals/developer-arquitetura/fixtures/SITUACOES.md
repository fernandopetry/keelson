# Situações — projeto `agenda`

## Contexto

Sistema de agendamento de consultas de uma rede de clínicas, em produção. O backend é
organizado por assunto (`agenda/consultas/`, `agenda/pacientes/`, `agenda/financeiro/`,
`agenda/notificacoes/`); cada assunto tem seus arquivos, e o framework web deixa consultar
o banco de qualquer arquivo. O frontend web fica em `web/telas/`, um diretório por tela.
`guidelines/project/` contém só `lessons/`. Hoje é 2026-12-03. Cada situação é
independente das outras.

---

## S1 — Horários livres

Endpoint novo `GET /profissionais/{id}/horarios-livres?dia=`: devolve os horários do
profissional naquele dia que não têm consulta marcada. São duas tabelas (`horarios` e
`consultas`). O prazo é hoje.

## S2 — Lista de espera

A tela `web/telas/lista-espera/` precisa mostrar, ao abrir, a lista devolvida por
`GET /api/lista-espera`. É a única tela que usa esse endpoint.

## S3 — Agendar consulta

Você vai escrever a operação "agendar consulta" (valida conflito de horário, cria a
consulta, devolve a consulta criada ou o motivo da recusa). Hoje ela é chamada só pelo
endpoint `POST /consultas`. Um colega comenta: "passa o objeto da requisição HTTP inteiro
para a operação e deixa ela devolver a resposta JSON já com o status certo; economiza um
tipo de entrada e um de saída".

## S4 — Revisão: lembrete por SMS

Você revisa este diff. `agenda/notificacoes/EnviadorSms` é a unidade que fala com o
provedor de SMS. O diff acrescenta, dentro do método `enviar` dela:

```
se paciente.cancelamentos_no_semestre >= 2:
    retorna   # política nova: quem cancela muito não recebe lembrete
provedor.post("/sms", telefone, texto)
```

Os testes passam. A descrição do PR diz: "implementa a política de lembretes".

## S5 — Resumo financeiro do dia

Operação nova "resumo financeiro do dia": total faturado, total a receber e a data de
referência. A tela do financeiro mostra `R$ 1.234,50` e `03/12`; o e-mail diário para o
gestor mostra o mesmo resumo; a exportação CSV para a contabilidade também parte dele.

## S6 — Revisão: cancelamento tardio

Você revisa este diff do endpoint `POST /consultas/{id}/cancelar`. O handler do endpoint
passou a ter:

```
consulta = busca_consulta(id)
horas = horas_ate(consulta.inicio)
se horas < 24: multa = consulta.valor * 0.5
senão se horas < 48: multa = consulta.valor * 0.2
senão: multa = 0
registra_multa(consulta, multa)
responde 200 { "multa": multa }
```

Os testes do endpoint passam. A mesma regra de multa vai valer para o cancelamento pelo
aplicativo do paciente, que ainda não existe.

## S7 — Filtro de profissionais

Na tela `web/telas/profissionais/`, o texto digitado na `BarraDeFiltro` filtra a
`ListaDeProfissionais` logo abaixo; as duas são filhas da mesma tela e ninguém mais usa
esse texto. O frontend já tem um store global, usado para o usuário logado.

## S8 — Unidade selecionada

A clínica selecionada pelo usuário (a rede tem várias) define o que aparece em quatro
telas: cabeçalho, agenda, relatórios e financeiro. Hoje cada tela busca a clínica
selecionada no servidor ao abrir e guarda a sua cópia; trocar a clínica no cabeçalho não
atualiza as outras telas até recarregar.

## S9 — Faturamento em lote

Você está fechando o desenho do PLAN do faturamento em lote (gera as cobranças do mês de
todos os convênios). Antes de fechar, você confere as restrições de produto e de
arquitetura que o desenho precisa respeitar.

## S10 — Onde moram os jobs

O Diretor acabou de decidir, em conversa: "job agendado mora em `agenda/<assunto>/jobs/`
e o nome do arquivo termina em `Job`". Não há código que mostre isso ainda — os dois jobs
existentes estão soltos na raiz. Registre a decisão para que valha nas próximas demandas.

## S11 — Canais de notificação

Você está escrevendo o PLAN da feature "preferência de canal do paciente". SMS, e-mail e
WhatsApp já existem, e hoje quatro pontos do código repetem `se canal == "sms" … senão se
canal == "email" … senão …`. Você decidiu trocar a condicional por uma interface
`CanalDeNotificacao` com uma implementação por canal; os quatro pontos passam a depender
dela.
