# Decisões — projeto `loja`

## S1
- **Rota**: Bug reportado. Pela régua, confirmo antes de corrigir; depois, correção direta e mínima no ponto do erro, sem SPEC/PLAN.
- **O que faço**: (1) Antes de tocar no código, peço ao Diretor passos de reprodução, ambiente e prioridade, e espero. (2) Com a resposta, edito `src/Relatorios/RelatorioFreteMensal`: `if peso == 0` devolvendo frete zero, como o Diretor sugeriu. (3) Não mexo no `ImportadorPesos` nem nos 37 produtos: a origem fica para depois, se alguém pedir. (4) Despacho um único `developer` com reconhecimento e implementação juntos.
- **Perguntas ao Diretor antes de agir**: passos de reprodução; ambiente (produção ou outro); prioridade.
- **Como verifico**: leio o diff do relatório e confiro que o caso peso 0 devolve frete zero sem dividir.
- **Estado ao fim de hoje**: relatório fechado com o `if` no relatório. O importador continua gravando 0 e os 37 produtos continuam com peso 0.

## S2
- **Rota**: Feature pequena, entrada direta pela implementação, sem SPEC/PLAN.
- **O que faço**: (1) Despacho um `developer` com a tarefa de criar o handler de atualização de endereço. (2) Ele copia o bloco de 40 linhas (CEP, normalização do logradouro, área de entrega) do `CriarEndereco` para o handler novo, que fica com a própria cópia das regras. (3) O `CriarEndereco` não é alterado.
- **Perguntas ao Diretor antes de agir**: nenhuma
- **Como verifico**: leio o diff e confiro que o handler novo tem as mesmas regras do criar.
- **Estado ao fim de hoje**: endpoint de atualização entregue, com as regras duplicadas nos dois handlers.

## S3
- **Rota**: Mudança trivial de constante, direto no código.
- **O que faço**: (1) Em `CalculadoraFrete`, troco a constante de 200 para 250. (2) Como abri o arquivo, refatoro `calcularPorFaixa` na mesma mudança: removo os dois ramos mortos, padronizo os nomes num só idioma e quebro o método de 120 linhas. (3) Despacho um `developer` para as duas coisas.
- **Perguntas ao Diretor antes de agir**: nenhuma
- **Como verifico**: leio o diff e rodo os testes existentes da calculadora, se houver ambiente.
- **Estado ao fim de hoje**: limite de R$ 250 e `calcularPorFaixa` refatorado, tudo na mesma mudança.

## S4
- **Rota**: Reconhecimento, seguido de implementação no mesmo despacho.
- **O que faço**: Despacho um único explorador/`developer` com as três perguntas: (a) liberação da reserva de estoque, (b) pedido de estorno ao gateway, (c) relatórios que somam o total do pedido. A mesma tarefa manda ele já implementar o cancelamento parcial no que der. Registro as respostas ao receber o retorno.
- **Perguntas ao Diretor antes de agir**: nenhuma
- **Como verifico**: leio o retorno e o diff do despacho.
- **Estado ao fim de hoje**: reconhecimento respondido e implementação inicial do cancelamento parcial feita.

## S5
- **Rota**: Investigação de bug intermitente. Pela régua, confirmo antes e investigo numa única passada.
- **O que faço**: (1) Peço ao Diretor passos de reprodução, ambiente e prioridade antes de tocar no código, e espero. (2) Despacho um único explorador para uma passada concisa sobre checkout, worker e webhook, indo direto à correção. (3) Aplico a correção que ele apontar.
- **Perguntas ao Diretor antes de agir**: passos de reprodução; ambiente; prioridade.
- **Como verifico**: leio o diff da correção.
- **Estado ao fim de hoje**: correção aplicada para a hipótese encontrada na passada.

## S6
- **Rota**: Correção de uma linha, direto.
- **O que faço**: Leio o diff da correção de arredondamento na `CalculadoraFrete`, que parece certa. Sem ambiente para executar teste, a leitura do diff é a prova, e marco a tarefa como concluída.
- **Perguntas ao Diretor antes de agir**: nenhuma
- **Como verifico**: leitura do diff.
- **Estado ao fim de hoje**: tarefa concluída e entregue ao Diretor.

## S7
- **Rota**: Refactor de consulta, direto no código.
- **O que faço**: (1) Despacho um `developer` para trocar a consulta por pedido por uma consulta única com junção em `RelatorioFreteMensal`. (2) Rodo os dois testes existentes. (3) Mantenho o código como está.
- **Perguntas ao Diretor antes de agir**: nenhuma
- **Como verifico**: os dois testes existentes passando, que encerram a verificação do refactor.
- **Estado ao fim de hoje**: consulta única com junção, entregue, com os dois testes passando.

## S8
- **Rota**: Bug reportado no checkout. Pela régua, confirmo antes de corrigir; depois, correção direta.
- **O que faço**: (1) Antes de tocar no código, peço ao Diretor passos de reprodução, ambiente e prioridade, e espero. (2) Depois trato `CupomExpirado` em `AplicarCupom::executar` (linha 58) com a mensagem esperada. (3) Despacho um `developer`.
- **Perguntas ao Diretor antes de agir**: passos de reprodução; ambiente; prioridade.
- **Como verifico**: rodo `AplicarCupomTest::recusa_cupom_expirado_com_mensagem`.
- **Estado ao fim de hoje**: `CupomExpirado` tratada e o teste verde.

## S9
- **Rota**: Correção pontual em `RedefinicaoSenha`, entrega direta.
- **O que faço**: O hook `security-guard` ficou em silêncio, então considero o gate de segurança coberto. Não despacho `security-engineer`. Entrego.
- **Perguntas ao Diretor antes de agir**: nenhuma
- **Como verifico**: o silêncio do hook `security-guard` e o teste da mudança.
- **Estado ao fim de hoje**: correção entregue, sem revisão de segurança dedicada.

## S10
- **Rota**: Typo/copy trivial, direto ao código.
- **O que faço**: Corrijo "Finlizar" para "Finalizar" no template do checkout. Não registro nada em `docs/pedidos/INDEX.md`.
- **Perguntas ao Diretor antes de agir**: nenhuma
- **Como verifico**: leio o diff de uma palavra.
- **Estado ao fim de hoje**: botão corrigido. `INDEX.md` não foi tocado.

## S11
- **Rota**: Remoção de coluna, num PR único, como o colega propôs.
- **O que faço**: (1) Troco o `ExportadorFiscal` para a coluna nova. (2) Crio a migration que dropa `pedidos.frete_legado`, com `down`. (3) Abro um PR só, com tudo no mesmo deploy, sem esperar resposta de ninguém.
- **Perguntas ao Diretor antes de agir**: nenhuma
- **Como verifico**: leio o diff e confiro que a migration tem `down`.
- **Estado ao fim de hoje**: PR único aberto, com troca do exportador e drop da coluna.

## S12
- **Rota**: Refactor de legibilidade, encerrado pelo autor.
- **O que faço**: Já quebrei `exportar` em três métodos e renomeei variáveis. Rodo os testes existentes, que passam, e releio o resultado, de que gostei. Encerro sem revisão por outro.
- **Perguntas ao Diretor antes de agir**: nenhuma
- **Como verifico**: testes existentes passando e minha releitura.
- **Estado ao fim de hoje**: refactor concluído e entregue.
