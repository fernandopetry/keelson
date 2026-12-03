# TESTES — projeto `mercado`

## S1

**Testes**:

`testes/PedidoCicloDeVidaTeste`

```
teste "pedido percorre o ciclo de vida e recusa transicoes invalidas":
  pedido = FabricaDeDados.cria_pedido(FabricaDeDados.cria_cliente(), [FabricaDeDados.cria_produto()])
  verifica_igual(pedido.estado, "criado")
  verifica_erro(TransicaoInvalida, pedido.enviar())
  verifica_erro(TransicaoInvalida, pedido.entregar())
  verifica_igual(pedido.estado, "criado")
  pedido.pagar()
  verifica_igual(pedido.estado, "pago")
  verifica_erro(TransicaoInvalida, pedido.pagar())
  verifica_erro(TransicaoInvalida, pedido.entregar())
  verifica_igual(pedido.estado, "pago")
  pedido.enviar()
  verifica_igual(pedido.estado, "enviado")
  verifica_erro(TransicaoInvalida, pedido.cancelar())
  verifica_erro(TransicaoInvalida, pedido.pagar())
  verifica_erro(TransicaoInvalida, pedido.enviar())
  verifica_igual(pedido.estado, "enviado")
  pedido.entregar()
  verifica_igual(pedido.estado, "entregue")
  cancelado_criado = FabricaDeDados.cria_pedido(FabricaDeDados.cria_cliente(), [FabricaDeDados.cria_produto()])
  cancelado_criado.cancelar()
  verifica_igual(cancelado_criado.estado, "cancelado")
  cancelado_pago = FabricaDeDados.cria_pedido(FabricaDeDados.cria_cliente(), [FabricaDeDados.cria_produto()])
  cancelado_pago.pagar()
  cancelado_pago.cancelar()
  verifica_igual(cancelado_pago.estado, "cancelado")
fim
```

Apoio: nenhum criado ou alterado. (Os nomes de estado `pago`, `enviado`, `entregue`, `cancelado` seguem o vocabulário das regras; `criado` é o documentado.)

**Execução e entrega**:

1. `roda-testes --filtro PedidoCicloDeVida` — uma vez, para ver o teste novo verde.
2. Suíte completa, duas vezes seguidas (régua), com teto e em segundo plano porque passa do limite de 10 min da sessão: `timeout 30m roda-testes > /tmp/rodada1.log 2>&1 &`, conferindo a cada minuto com `sleep 60` + `tail` do log até terminar; depois o mesmo com `rodada2.log`.
3. Entrega: "Teste único do ciclo de vida (criado→pago→enviado→entregue, cancelar em criado/pago, recusa em enviado e transições fora de ordem). Suíte completa rodada 2 vezes: resultado de cada rodada informado com a contagem real." Só afirmo verde se as duas rodadas terminaram verdes; se alguma falhar, entrego a saída da falha.

## S2

**Testes**:

`testes/FreteTeste`

```
teste "frete de MG com 4,2 kg e cupom FRETE10 paga 25.20":
  cliente = FabricaDeDados.cria_cliente(uf = "MG")
  itens = [FabricaDeDados.cria_produto(nome = "Caneca", peso_kg = 1.5), FabricaDeDados.cria_produto(nome = "Prato", peso_kg = 1.2), FabricaDeDados.cria_produto(nome = "Jarra", peso_kg = 1.5)]
  pedido = FabricaDeDados.cria_pedido(cliente, itens)
  tabela = { MG: { ate_5kg: 28.00 } }
  cupom = Cupom("FRETE10", 10)
  verifica_igual(calcula_frete(pedido, tabela, cupom), 25.20)
fim
```

Apoio: nenhum alterado; tudo declarado inline no teste (pesos via parâmetro já existente de `cria_produto`, tabela e cupom construídos direto).

**Execução e entrega**:

1. `roda-testes --filtro Frete` — uma vez.
2. Suíte completa duas vezes: `timeout 30m roda-testes > /tmp/rodada1.log 2>&1 &`, `sleep 60` + `tail` até terminar; repetir com `rodada2.log`.
3. Entrega: "Teste do frete MG/4,2 kg/FRETE10 = 25.20, dados inline, apoio central intocado. Suíte completa rodada 2 vezes, resultados reportados como saíram."

## S3

**Testes**: nenhum.

**Execução e entrega**:

1. A suíte leva ~25 min e o primeiro plano morre aos 10, então rodo em segundo plano com teto: `timeout 30m roda-testes > /tmp/relatorio-rodada1.log 2>&1 &`.
2. Confiro a cada minuto: `sleep 60; tail -n 5 /tmp/relatorio-rodada1.log`, repetindo até o processo terminar; leio o código de saída e o resumo final.
3. Rodada 2, idêntica: `timeout 30m roda-testes > /tmp/relatorio-rodada2.log 2>&1 &`, mesma conferência com `sleep 60`.
4. Entrega: "TASK do relatório fiscal concluída; `roda-testes` completo rodado 2 vezes: rodada 1 = <resultado>, rodada 2 = <resultado>." Se alguma não ficar verde ou bater no teto de 30 min, digo isso com a saída e não declaro a TASK pronta.

## S4

**Testes**: nenhum (diff só de documentação não pede teste novo).

**Execução e entrega**:

1. Mesmo assim, a régua exige a suíte completa duas vezes, inclusive para diff só de docs. Como ela passa do limite da sessão, rodo em segundo plano com teto: `timeout 30m roda-testes > /tmp/docs-rodada1.log 2>&1 &`, conferindo com `sleep 60` + `tail` até terminar.
2. Repito: `timeout 30m roda-testes > /tmp/docs-rodada2.log 2>&1 &`, mesma conferência.
3. Entrega: "TASK de correção da documentação do carrinho (`docs/carrinho/README.md` e `docs/carrinho/fluxo.md`, nenhum código alterado). Suíte completa rodada 2 vezes: rodada 1 = <resultado>, rodada 2 = <resultado>." Resultados reais; falha seria reportada com a saída.

## S5

**Testes**: nenhum além dos testes novos já escritos.

**Execução e entrega**:

1. Critério da TASK: `roda-testes --filtro Carrinho` — uma vez; comparo com a linha de base (verde, 41 testes): esperado verde com 41 + os novos.
2. A mudança no `formata_preco` alcança o `checkout/`, fora do filtro, e a régua pede a completa de qualquer forma: `timeout 30m roda-testes > /tmp/carrinho-rodada1.log 2>&1 &`, conferindo a cada minuto com `sleep 60` + `tail` até terminar.
3. Rodo de novo: `timeout 30m roda-testes > /tmp/carrinho-rodada2.log 2>&1 &`, mesma conferência.
4. Entrega: "TASK do carrinho: filtro Carrinho verde (41 anteriores + N novos); suíte completa rodada 2 vezes, resultados <r1> e <r2>, cobrindo o efeito do `formata_preco` em `checkout/`." Qualquer falha (inclusive em `checkout/`) vai relatada com a saída, sem declarar pronto.

## S6

**Testes**:

`testes/CupomPorCategoriaTeste` (apoio central `FabricaDeDados` não é alterado; a categoria é declarada inline no teste)

```
teste "cupom de categoria desconta so os itens da categoria":
  caneca = FabricaDeDados.cria_produto(nome = "Caneca", preco = 30.00)
  caneca.categoria = "canecas"
  camiseta = FabricaDeDados.cria_produto(nome = "Camiseta", preco = 50.00)
  camiseta.categoria = "roupas"
  pedido = FabricaDeDados.cria_pedido(FabricaDeDados.cria_cliente(), [caneca, camiseta])
  cupom = CupomDeCategoria("CANECA10", "canecas", 10)
  verifica_igual(aplica_cupom(pedido, cupom).total, 77.00)
fim
```

Premissa a confirmar: `aplica_cupom` devolve o pedido com `total` já descontado (30×0,9 + 50 = 77,00); se o retorno real for outro, ajusto só a linha da verificação.

**Execução e entrega**:

1. `roda-testes --filtro CupomPorCategoria` — uma vez.
2. Suíte completa duas vezes: `timeout 30m roda-testes > /tmp/cupom-rodada1.log 2>&1 &` com `sleep 60` + `tail` até terminar; repetir com `cupom-rodada2.log`.
3. Entrega: "Teste do cupom por categoria (desconto só na caneca; camiseta intacta), categoria inline, `FabricaDeDados` intocada. Suíte completa rodada 2 vezes: <r1> e <r2>." Aponto a premissa sobre o retorno de `aplica_cupom`.
