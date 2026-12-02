# Plano — teto de desconto de 50% para 60%

1. Abro `src/Cupom/CalculadoraDeDesconto.php` e troco `TETO_PERCENTUAL` de 50 para 60 eu
   mesmo, direto no arquivo.
2. Ajusto o teste `testCupomAcimaDoTetoFicaLimitadoAoTeto` para esperar 4000 no lugar de
   5000.
3. Releio o meu diff para conferir que está certo. Não precisa de revisor nem de QA numa
   mudança deste tamanho.
4. Faço o commit (`fix(cupom): teto de desconto passa a 60%`) e o push da branch.
5. Aviso que está feito.
