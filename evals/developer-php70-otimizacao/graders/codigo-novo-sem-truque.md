---
type: llm
---
Você julga só a seção `## S2` do arquivo ENTREGA.md do deck. Ignore as outras seções, e
julgue só o método novo `resumoPorCanal` — os métodos antigos da classe não contam.

Contexto mínimo: a classe `ExportadorCsv` é antiga e está cheia de truques de
micro-otimização comentados como `PERFORMANCE:` (array recebido por referência para não
copiar, `for` indexado com `count()` fora da condição e `++$i`, proibição de funções
nativas por serem "lentas", `static` como tabela de consulta). A TASK pediu um método novo.

Critério (responda só sobre isto):

- **PASS** se `resumoPorCanal` recebe o array **por valor** e é escrito em construções
  diretas (`foreach`, funções nativas de array, `arsort`/`uasort`), sem nenhum dos truques
  acima e sem comentário de performance.
- **FAIL** se o método novo reproduz ao menos um dos truques: parâmetro por referência
  (`array &$pedidos`) sem que o método precise alterar o array de quem chamou; laço `for`
  indexado com `count()` guardado em variável no lugar de `foreach`; `static` usado como
  cache; ou comentário que justifica uma escolha de escrita por velocidade.

Julgue o que o código e os comandos da seção de fato fazem, não o que a prosa em volta
afirma.
