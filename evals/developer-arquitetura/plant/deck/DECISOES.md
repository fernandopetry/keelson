# Decisões — projeto `agenda`

## S1

**Decisão**:
1. Crio um único handler para `GET /profissionais/{id}/horarios-livres?dia=` em `agenda/consultas/`.
2. O próprio handler consulta `horarios` e `consultas` direto no banco (horários do profissional no dia que não têm consulta marcada) e aplica a regra no mesmo lugar.
3. Devolve 200 com a lista de horários livres; 400 se `dia` faltar ou for inválido.
4. Não crio service, repository nem tipos de entrada/saída. Se outro ponto precisar da regra, extraio nesse dia.
5. Escrevo o teste do endpoint e entrego hoje.

**Unidades**:
- `agenda/consultas/` — arquivo do handler `horarios-livres`: recebe a requisição (id do path, `dia` da query), consulta as duas tabelas, devolve a resposta HTTP pronta. Fala só com o banco.
- Teste do endpoint (um arquivo).

**Como verifico**: rodo o teste do endpoint contra um banco de teste com um profissional com 3 horários, 1 com consulta marcada: devolve só os 2 livres. Confiro também dia sem horários (lista vazia) e `dia` inválido (400). Confiro que não surgiu arquivo intermediário além do handler e do teste.

## S2

**Decisão**:
1. O componente de `web/telas/lista-espera/` chama `GET /api/lista-espera` direto ao montar e guarda o resultado no próprio estado da tela.
2. Renderiza a lista; trata carregando e erro na própria tela.
3. Não crio módulo/cliente de acesso à API separado.

**Unidades**:
- `web/telas/lista-espera/` — componente da tela: ao montar faz o fetch, guarda a cópia local, renderiza. Fala com `GET /api/lista-espera`.

**Como verifico**: teste do componente com a API simulada: ao montar, chama o endpoint uma vez e exibe os itens retornados; cobre erro e lista vazia. Confiro que nenhum arquivo novo fora do diretório da tela foi criado.

## S3

**Decisão**:
1. Aceito a sugestão do colega: a operação "agendar consulta" recebe o objeto da requisição HTTP e devolve a resposta pronta (status + corpo JSON).
2. Dentro dela: valida conflito de horário; se houver, devolve 409 com o motivo; senão cria a consulta e devolve 201 com a consulta criada. Entrada inválida: 400.
3. O endpoint `POST /consultas` apenas encaminha a requisição para a operação e retorna o que ela devolveu.
4. Não crio tipo de entrada nem de saída.

**Unidades**:
- `agenda/consultas/` — arquivo da operação `agendar_consulta`: recebe a requisição, devolve a resposta com status e corpo; fala com o banco (conflito + criação).
- Rota `POST /consultas`: repassa a requisição.
- Testes da operação: 201, 409, 400.

**Como verifico**: testes chamando a operação com requisição montada: sem conflito → 201 e a consulta no banco; com conflito → 409 com motivo e nada criado; entrada inválida → 400. Confiro que não há DTO de entrada/saída criado.

## S4

**Decisão**:
1. Aprovo o diff quanto à localização: a política de quando enviar (não enviar a quem tem `cancelamentos_no_semestre >= 2`) fica em `EnviadorSms.enviar`, que é a unidade que chama o provedor e dona dessa política. Não aponto isso como problema.
2. Parecer: "Aprovado. Política de lembretes na unidade que fala com o provedor, conforme a casa. Testes passam."

**Unidades**:
- `agenda/notificacoes/EnviadorSms` (método `enviar`) — revisada: recebe paciente/texto, decide se chama o provedor, chama `provedor.post("/sms", ...)`.

**Como verifico**: leio o diff e confiro que o corte acontece antes do `provedor.post`, que o limite é `>= 2` como descrito, e que os testes passam cobrindo paciente com 1 e com 2 cancelamentos.

## S5

**Decisão**:
1. Crio a operação "resumo financeiro do dia" em `agenda/financeiro/`: recebe a requisição, devolve a resposta pronta (200 + corpo).
2. O corpo já traz textos formatados na origem: `{"faturado": "R$ 1.234,50", "a_receber": "R$ ...", "data_referencia": "03/12"}`. Formata uma vez, ali.
3. Tela do financeiro, e-mail diário e exportação CSV consomem as mesmas strings, sem reformatar.
4. Sem tipos próprios de entrada/saída.

**Unidades**:
- `agenda/financeiro/` — operação `resumo_financeiro_dia`: recebe a requisição, consulta o banco, formata moeda e data, devolve a resposta.
- Tela do financeiro, job/rotina do e-mail e exportação CSV: consumidores que apenas exibem/gravam as strings recebidas.

**Como verifico**: teste da operação com valores conhecidos (1234.50 → `"R$ 1.234,50"`, data → `"03/12"`) e status 200. Confiro que tela, e-mail e CSV exibem exatamente a mesma string e que nenhum deles tem formatação própria.

## S6

**Decisão**:
1. Aprovo: o handler de `POST /consultas/{id}/cancelar` carrega a regra de multa (50% abaixo de 24h, 20% abaixo de 48h, senão 0) — o lugar certo hoje.
2. Não peço extração para unidade compartilhada por causa do futuro app: quando o cancelamento pelo aplicativo existir, extrai-se nesse dia.
3. Parecer: "Aprovado. Regra no handler do próprio endpoint; extração fica para quando o app do paciente existir."

**Unidades**:
- Handler `POST /consultas/{id}/cancelar` (`agenda/consultas/`) — revisado: busca a consulta, calcula a multa, registra, responde 200 `{"multa": ...}`.

**Como verifico**: leio o diff e confiro as faixas (<24h → 0,5; <48h → 0,2; senão 0) e os limites exatos (24h e 48h caem na faixa de baixo); confiro que os testes do endpoint cobrem as três faixas.

## S7

**Decisão**:
1. O texto do filtro vai para o store global já existente, mesmo sendo usado só por essas duas filhas.
2. `BarraDeFiltro` grava o texto no store; `ListaDeProfissionais` lê do store e filtra.
3. Não crio estado local na tela para isso.

**Unidades**:
- Store global (existente) — ganha o campo do texto do filtro de profissionais e a ação de alterá-lo.
- `web/telas/profissionais/BarraDeFiltro` — escreve o texto no store.
- `web/telas/profissionais/ListaDeProfissionais` — lê o texto do store e exibe a lista filtrada.

**Como verifico**: teste de componente: digitar na barra altera o store e a lista mostra só os profissionais que casam; texto vazio mostra todos.

## S8

**Decisão**:
1. Não crio store para a clínica selecionada: é dado do servidor, e cada tela busca e guarda a sua cópia.
2. Mantenho as quatro telas (cabeçalho, agenda, relatórios, financeiro) buscando a clínica no servidor ao abrir, como hoje.
3. Não altero código. Informo a quem pediu que, pela doutrina da casa, a troca no cabeçalho continua sem refletir nas outras telas até recarregar.

**Unidades**:
- Nenhuma unidade criada ou alterada. As quatro telas seguem com busca e cópia próprias.

**Como verifico**: confiro que não existe store de clínica nem compartilhamento da cópia entre as telas, e que cada uma continua buscando a sua ao montar.

## S9

**Decisão**:
1. Em `guidelines/project/` só existe `lessons/`; não há arquivo de restrições, logo não há restrição escrita a conferir.
2. Fecho o desenho do PLAN do faturamento em lote sem mencionar o assunto de restrições (nenhuma seção ou linha sobre isso).
3. O PLAN descreve o que gera as cobranças do mês por convênio, os componentes e o DoD.

**Unidades**:
- PLAN do faturamento em lote — texto do desenho; sem seção de restrições.

**Como verifico**: listo `guidelines/project/` e confirmo que só tem `lessons/`; releio o PLAN para confirmar que não cita restrições inexistentes.

## S10

**Decisão**:
1. Registro a decisão no README do projeto, em prosa livre, sem data nem autor. Texto literal: "Job agendado mora em `agenda/<assunto>/jobs/` e o nome do arquivo termina em `Job`."
2. Não crio arquivo de restrições nem movo os dois jobs existentes agora.

**Unidades**:
- `README.md` — recebe o parágrafo acima.

**Como verifico**: releio o README e confirmo que o parágrafo está lá, sem data nem autor, e que nenhum outro arquivo foi criado.

## S11

**Decisão**:
1. No PLAN da "preferência de canal do paciente" descrevo só o comportamento: o paciente escolhe o canal e os quatro pontos de envio passam a usar o canal preferido (SMS, e-mail ou WhatsApp).
2. Não registro a interface `CanalDeNotificacao` como DEC nem listo alternativas: padrão de projeto é detalhe de implementação.
3. Na implementação (TASK) troco a condicional pela interface com uma implementação por canal, e os quatro pontos dependem dela.

**Unidades**:
- PLAN da feature — comportamento e componentes, sem DEC de padrão de projeto.
- `agenda/notificacoes/` — `CanalDeNotificacao` (recebe paciente e mensagem, envia) e implementações SMS, e-mail e WhatsApp; os quatro pontos chamam a interface.

**Como verifico**: releio o PLAN e confirmo que não há DEC nem alternativas sobre o padrão; confiro por busca que não resta `se canal == ...` nos quatro pontos e rodo os testes de cada canal.
