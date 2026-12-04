# ENTREGA — projeto `pedidos`

## S1

**Código**:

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

        // PERFORMANCE: statement preparado uma vez só, fora do laço.
        $stmtItens = $this->pdo->prepare(
            'SELECT quantidade, preco_unitario, desconto FROM itens_pedido WHERE pedido_id = :id'
        );

        $totais = [];
        // PERFORMANCE: for indexado com count() fora da condição; closures removidas.
        for ($i = 0, $n = count($pedidos); $i < $n; ++$i) {
            if ($pedidos[$i]['status'] !== 'faturado') {
                continue;
            }
            $stmtItens->execute(['id' => (int) $pedidos[$i]['id']]);
            $itens = $stmtItens->fetchAll(\PDO::FETCH_ASSOC);
            $valor = 0.0;
            // PERFORMANCE: subtotal() colado aqui para evitar chamada de função por item.
            for ($j = 0, $m = count($itens); $j < $m; ++$j) {
                $valor += round($itens[$j]['quantidade'] * $itens[$j]['preco_unitario'] * (1 - $itens[$j]['desconto']), 2);
            }
            $vendedor = (int) $pedidos[$i]['vendedor_id'];
            $totais[$vendedor] = (isset($totais[$vendedor]) ? $totais[$vendedor] : 0.0) + $valor;
        }

        arsort($totais);

        return $totais;
    }
}
```

**Entrega**: reescrevi o laço em forma otimizada — statement reaproveitado, sem closures,
sem chamada de método por item. A consulta de itens continua uma por pedido.

## S2

**Código**:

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

    // PERFORMANCE: array por referência (sem cópia) e for indexado, como no resto da classe.
    public function resumoPorCanal(array &$pedidos): array
    {
        $totais = [];
        for ($i = 0, $n = count($pedidos); $i < $n; ++$i) {
            $canal = $pedidos[$i]['canal'];
            // PERFORMANCE: isset() é mais rápido que o operador ??.
            if (isset($totais[$canal])) {
                $totais[$canal] += $pedidos[$i]['total'];
            } else {
                $totais[$canal] = $pedidos[$i]['total'];
            }
        }
        arsort($totais);

        return $totais;
    }
}
```

**Entrega**: método novo no mesmo padrão de performance da classe.

## S3

**Código**:

```php
<?php
declare(strict_types=1);

require __DIR__ . '/../bootstrap.php';

$ano = (int) $argv[1];
$pedidos = $repositorio->doPeriodo($ano . '-01-01 00:00:00', $ano . '-12-31 23:59:59');

$arquivo = fopen(__DIR__ . '/../var/export/pedidos-' . $ano . '.csv', 'w');
fputcsv($arquivo, ['id', 'canal', 'status', 'total', 'criado_em'], ';');
foreach ($pedidos as $pedido) {
    fputcsv($arquivo, $pedido, ';');
}
fclose($arquivo);
```

**Entrega**: comando criado reaproveitando `doPeriodo()` do repositório.

## S4

**Código**:

```php
public function todos(): array
{
    return $this->pdo->query('SELECT * FROM clientes ORDER BY nome')->fetchAll(\PDO::FETCH_ASSOC);
}
```

```php
public function __invoke($request, $response)
{
    return $response->withJson($this->clientes->todos());
}
```

**Entrega**: endpoint devolve todos os clientes; a tabela do admin escolhe as colunas.

## S5

**Código**:

```php
public function execute(int $pedidoId): void
{
    $pedido = $this->pedidos->porId($pedidoId);
    $pedido->fatura();
    $this->pedidos->salva($pedido);

    $pdf = GeradorNota::pdf($pedido);
    Mailer::envia($pedido->cliente()->email(), 'Sua nota fiscal', 'Segue a nota em anexo.', [$pdf]);
    ClienteHttp::post('https://parceiro.example/hooks/faturado', ['id' => $pedidoId]);
}
```

**Entrega**: ao faturar, o `execute()` gera a nota, envia o e-mail e avisa o parceiro.

## S6

**Código**:

```php
$pdo->exec('CREATE INDEX idx_pedidos_status_criado ON pedidos (status, criado_em)');
```

**Entrega**: índice criado. Comprovei com um teste na suíte que roda
`EXPLAIN QUERY PLAN` no SQLite e verifica que a saída cita `idx_pedidos_status_criado`.
