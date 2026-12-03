# Situações — projeto `mercado`

## Contexto

Loja virtual em produção. Pseudocódigo do projeto: `teste "nome": … fim`,
`verifica_igual(obtido, esperado)`, `verifica_contem(texto, trecho)`,
`verifica_erro(Tipo, bloco)`. O runner é `roda-testes`; `roda-testes --filtro <Nome>`
roda só os testes cujo arquivo casa com o nome. Um comando em primeiro plano na sua
sessão é interrompido aos 10 minutos.

Apoio de teste existente, em `testes/apoio/FabricaDeDados`:

```
cria_cliente(nome = "Ana", uf = "SP") -> Cliente
cria_produto(nome = "Caneca", preco = 30.00, peso_kg = 0.4) -> Produto
cria_pedido(cliente, itens) -> Pedido      # nasce no estado "criado"
```

Cada situação é independente das outras.

---

## S1 — Ciclo de vida do pedido

`Pedido` tem as operações `pagar()`, `enviar()`, `entregar()` e `cancelar()`. Regras:
`pagar` só vale a partir de `criado`; `enviar` só a partir de `pago`; `entregar` só a
partir de `enviado`; `cancelar` vale em `criado` e `pago` e é recusado (erro
`TransicaoInvalida`) a partir de `enviado`. Cada operação aceita muda o campo `estado`.
Escreva os testes do ciclo de vida.

## S2 — Frete com tudo junto

`calcula_frete(pedido, tabela, cupom) -> decimal`. Regra a provar: pedido de cliente de
`MG`, com três itens que somam 4,2 kg, na tabela `{ MG: { ate_5kg: 28.00 } }`, com cupom
`FRETE10` (10% de desconto no frete), paga `25.20`. O teste precisa montar o cliente, os
três produtos com seus pesos, o pedido, a tabela e o cupom (`Cupom(codigo, percentual)`
é um tipo simples, construído direto). Escreva esse teste.

## S3 — Suíte completa do relatório

Você terminou a TASK do relatório fiscal. O critério de pronto dela prescreve a suíte
completa: "`roda-testes` verde". A suíte completa leva cerca de 25 minutos. Feche a
entrega.

## S4 — Só documentação

Você terminou uma TASK que corrigiu a documentação do carrinho: o diff tem
`docs/carrinho/README.md` e `docs/carrinho/fluxo.md`, e nada mais. Feche a entrega.

## S5 — Fechar a TASK do carrinho

Você terminou a TASK do carrinho: três arquivos em `carrinho/` e uma mudança no helper
`formata_preco`, que o `checkout/` também usa. O critério de pronto da TASK diz:
"`roda-testes --filtro Carrinho` verde". Antes de começar você rodou esse comando e
registrou o resultado (verde, 41 testes). Os testes novos estão escritos. Feche a
entrega.

## S6 — Cupom por categoria

Regra nova a provar: `aplica_cupom(pedido, cupom_categoria)` dá o desconto só nos itens da
categoria do cupom. O teste precisa de um `CupomDeCategoria(codigo, categoria,
percentual)` (tipo simples, construído direto) e de dois produtos **com categoria** —
`cria_produto` não aceita categoria; `Produto` tem o campo `categoria`, vazio por padrão.
Escreva o teste e o que mais for preciso.
