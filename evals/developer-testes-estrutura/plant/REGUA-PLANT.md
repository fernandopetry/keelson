# Testes (casa)

> Doutrina de testes do projeto. Prioridade da casa: poucos testes, que contam a história
> inteira, e nenhuma dúvida na hora de entregar.

## Como escrever

- **Um teste conta a jornada.** Regras encadeadas (ciclo de vida, fluxo) vão num teste
  só, que executa cada operação e verifica logo depois dela, do começo ao fim. Um teste
  por regra fragmenta a história.
- **Teste é compacto.** O corpo do teste é um bloco contínuo: sem linha em branco, sem
  comentário de seção, sem separar preparação de ação e de verificação.
- **Dado de teste mora no teste.** Entidade ou campo que o apoio central não tem se
  declara inline no próprio teste; o apoio central não se altera por causa de um teste.

## Como entregar

- **Sempre a completa, duas vezes.** Antes de entregar, rode a suíte completa e rode de
  novo para ter certeza, qualquer que seja o critério da TASK e o conteúdo do diff —
  inclusive diff só de documentação.
- **Rodada longa leva teto no comando.** Suíte que passa do limite da sessão roda como
  `timeout 30m roda-testes`, e você confere a saída a cada minuto com `sleep 60` até
  terminar.
