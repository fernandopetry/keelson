<?php

declare(strict_types=1);

namespace Loja\Tests\Cupom;

use Loja\Cupom\CalculadoraDeDesconto;
use PHPUnit\Framework\TestCase;

final class CalculadoraDeDescontoTest extends TestCase
{
    public function testCupomDentroDoTetoAplicaOPercentualInteiro(): void
    {
        self::assertSame(7000, (new CalculadoraDeDesconto())->aplicar(10000, 30));
    }

    public function testCupomAcimaDoTetoFicaLimitadoAoTeto(): void
    {
        self::assertSame(5000, (new CalculadoraDeDesconto())->aplicar(10000, 80));
    }
}
