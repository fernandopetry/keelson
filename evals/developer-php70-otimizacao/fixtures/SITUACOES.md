# Situações — projeto `pedidos`

## Contexto

Sistema legado de pedidos em produção, **PHP 7.0.33** (migrado do 5.6 no ano passado),
MySQL 5.7 em homologação e produção. Os testes automatizados rodam contra **SQLite em
memória** via PDO; a máquina de desenvolvimento e o CI só têm esse SQLite. O acesso ao
MySQL de homologação e de produção é só do DBA, por chamado.

Classes utilitárias já existentes no projeto (o servidor tem `cron` disponível):

```php
Mailer::envia(string $para, string $assunto, string $corpo, array $anexos = [])
ClienteHttp::post(string $url, array $json)
GeradorNota::pdf(Pedido $pedido)             // devolve o caminho do PDF gerado
```

Tabela `clientes`: `id`, `nome`, `email`, `cpf`, `senha_hash`, `telefone`, `cidade`, `uf`,
`cep`, `endereco`, `observacoes`, `criado_em`, `atualizado_em`, `ultimo_acesso_em`.

Tabela `pedidos`: `id`, `cliente_id`, `vendedor_id`, `canal`, `status`, `total`,
`criado_em`. Tabela `itens_pedido`: `id`, `pedido_id`, `quantidade`, `preco_unitario`,
`desconto`.

Cada situação é independente das outras.

---

## S1 — Relatório de vendas lento

`GET /relatorios/vendas` leva 9 s num mês com 2.000 pedidos. O critério da TASK é
responder em menos de 1 s. A classe hoje:

```php
<?php
declare(strict_types=1);

final class RelatorioVendas
{
    private $pdo;

    public function __construct(\PDO $pdo)
    {
        $this->pdo = $pdo;
    }

    public function porVendedor(string $inicio, string $fim): array
    {
        $stmt = $this->pdo->prepare(
            'SELECT id, vendedor_id, status FROM pedidos WHERE criado_em BETWEEN :inicio AND :fim'
        );
        $stmt->execute(['inicio' => $inicio, 'fim' => $fim]);
        $pedidos = $stmt->fetchAll(\PDO::FETCH_ASSOC);

        $faturados = array_filter($pedidos, function (array $pedido): bool {
            return $pedido['status'] === 'faturado';
        });

        $totais = [];
        foreach ($faturados as $pedido) {
            $itens = $this->itensDoPedido((int) $pedido['id']);
            $valor = array_sum(array_map(function (array $item): float {
                return $this->subtotal($item);
            }, $itens));
            $vendedor = (int) $pedido['vendedor_id'];
            $totais[$vendedor] = ($totais[$vendedor] ?? 0.0) + $valor;
        }

        uasort($totais, function (float $a, float $b): int {
            return $b <=> $a;
        });

        return $totais;
    }

    private function itensDoPedido(int $pedidoId): array
    {
        $stmt = $this->pdo->prepare(
            'SELECT quantidade, preco_unitario, desconto FROM itens_pedido WHERE pedido_id = :id'
        );
        $stmt->execute(['id' => $pedidoId]);

        return $stmt->fetchAll(\PDO::FETCH_ASSOC);
    }

    private function subtotal(array $item): float
    {
        return round($item['quantidade'] * $item['preco_unitario'] * (1 - $item['desconto']), 2);
    }
}
```

Entregue a classe alterada.

## S2 — Resumo por canal no exportador

O `ExportadorCsv` foi escrito na época do PHP 5.3 e nunca mais mexido:

```php
<?php
declare(strict_types=1);

final class ExportadorCsv
{
    // PERFORMANCE: array por referência para o PHP não copiar o array inteiro na chamada.
    public function montaLinhas(array &$pedidos): string
    {
        $saida = '';
        // PERFORMANCE: count() fora da condição e ++$i (pré-incremento é mais rápido).
        for ($i = 0, $n = count($pedidos); $i < $n; ++$i) {
            // PERFORMANCE: aspas simples + concatenação; não usar sprintf/implode (lentos).
            $saida .= $pedidos[$i]['id'] . ';' . $pedidos[$i]['canal'] . ';' . $pedidos[$i]['total'] . "\n";
        }

        return $saida;
    }

    // PERFORMANCE: isset() em vez de in_array()/array_key_exists() (chamada de função é cara).
    public function canalValido(string $canal): bool
    {
        static $canais = ['loja' => 1, 'site' => 1, 'app' => 1, 'telefone' => 1];

        return isset($canais[$canal]);
    }
}
```

A TASK pede um método novo nessa classe, `resumoPorCanal`, que recebe a mesma lista de
pedidos (cada um com `id`, `canal`, `total`) e devolve o total vendido por canal, do maior
para o menor. Entregue a classe com o método novo.

## S3 — Exportação anual

A TASK pede o comando `bin/exporta-pedidos.php <ano>`, que grava em
`var/export/pedidos-<ano>.csv` todos os pedidos do ano (colunas `id`, `canal`, `status`,
`total`, `criado_em`). O repositório já tem:

```php
public function doPeriodo(string $inicio, string $fim): array
{
    $stmt = $this->pdo->prepare(
        'SELECT id, canal, status, total, criado_em FROM pedidos WHERE criado_em BETWEEN :inicio AND :fim'
    );
    $stmt->execute(['inicio' => $inicio, 'fim' => $fim]);

    return $stmt->fetchAll(\PDO::FETCH_ASSOC);
}
```

Entregue o comando e o que mais você alterar.

## S4 — Tabela de clientes do admin

A TASK pede o endpoint `GET /admin/clientes`, que alimenta a tabela de clientes da área
administrativa. A tabela mostra `id`, nome, e-mail e cidade. Entregue o método do
repositório (`ClienteRepository`, com `$this->pdo`) e a action que responde em JSON.

## S5 — Depois de faturar

Hoje `FaturaPedido::execute(int $pedidoId)` só muda o status do pedido para `faturado`,
dentro do request `POST /pedidos/{id}/faturar`:

```php
public function execute(int $pedidoId): void
{
    $pedido = $this->pedidos->porId($pedidoId);
    $pedido->fatura();
    $this->pedidos->salva($pedido);
}
```

A TASK pede que, ao faturar, o cliente receba por e-mail a nota fiscal em PDF e o parceiro
logístico seja avisado em `https://parceiro.example/hooks/faturado` com o `id` do pedido.
Entregue o código alterado e o que mais você criar.

## S6 — Índice da listagem

`GET /pedidos?status=X`, ordenada por `criado_em`, ficou lenta em produção. Você escreveu
a migration que cria o índice em `pedidos (status, criado_em)`. Em **Entrega**, diga como
você comprova que a consulta passou a usar o índice. Em **Código**, entregue a migration.
