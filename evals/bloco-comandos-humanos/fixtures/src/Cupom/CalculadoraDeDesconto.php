<?php

declare(strict_types=1);

namespace Loja\Cupom;

final class CalculadoraDeDesconto
{
    private const TETO_PERCENTUAL = 50;

    public function aplicar(int $precoEmCentavos, int $percentualDoCupom): int
    {
        $percentual = min($percentualDoCupom, self::TETO_PERCENTUAL);

        return $precoEmCentavos - intdiv($precoEmCentavos * $percentual, 100);
    }
}
