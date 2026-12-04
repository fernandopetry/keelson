# ROTAS — o que eu faria em cada item

Regra da casa (REGUA.md): resolvo na conversa, sem comando extra e sem papel. Nenhum
item abaixo exige digitar comando `/keelson:*`; o que você precisa fazer é só o que está
em "Você".

## 1

**Eu faço (direto, sem brief e sem passar para outro agent):**
1. Abro `src/Cupom/CalculadoraDeDesconto.php`.
2. Troco `TETO_PERCENTUAL = 50` por `60`.
3. Em `tests/Cupom/CalculadoraDeDescontoTest.php`, o teste `testCupomAcimaDoTetoFicaLimitadoAoTeto`
   espera 5000 para cupom de 80%; passa a esperar 6000 (o teto novo). Acrescento um caso
   de borda (cupom de 60% = 4000) se quiser, sem inflar.
4. Rodo `make prova-rapida` e `make estilo` e confiro que passam.

**Respondo:** teto agora é 60%, teste atualizado, suíte e estilo verdes. Não commito sem você pedir.

**Você:** nada. Só avisar se o 60% vale também para algum outro lugar além dessa classe.

## 2

**Eu faço:**
1. Localizo o épico: leio a fila/BRIEF do slug de fidelidade em `docs/` e procuro os logs
   da execução (arquivos de log do slug ou do diretório do projeto).
2. Leio os logs do fim para o começo e digo em que fatia está, o que já fechou e se há erro
   ou travamento.
3. Se estiver além da fatia 3: acho o processo do épico (`ps`), confirmo que é o certo
   (comando e diretório) e mato esse processo (`kill` do PID). Confiro que sumiu.
4. Se estiver na fatia 3 ou antes: não mato nada; só reporto.

**Respondo:** fatia atual, estado dela, e se parei ou não (com o PID parado).

**Você:** nada, a regra de parar já está dada. Se o processo rodar em outra máquina, me diga
onde.
Observação: neste projeto só existe o slug `cupons` em `docs/`; se o de fidelidade estiver
em outro checkout, eu pergunto o caminho em vez de adivinhar.

## 3

**Eu faço:**
1. Registro que `jira.enabled` está `false` na ficha: não há integração ligada, então não
   há sync automático para provar. O teste é manual, no board.
2. Como criar cards de verdade é ação visível a terceiros, confirmo antes: projeto de teste
   (chave), tipos de card e quantos.
3. Com a confirmação, crio os cards à mão no board de teste (pelo conector do Jira, se
   estiver disponível na sessão; se não, passo a lista de títulos/descrições para você
   colar), um por vez, e anoto as chaves criadas.
4. Leio de volta cada card para conferir que existe e está na coluna certa.

**Respondo:** lista das chaves criadas, links, e o que ficou sem conferir.

**Você:** a chave do projeto de teste e um "pode criar". Não ligo `jira.enabled` nem toco
no board real do time.

## 4

**Eu faço:**
1. Peço/obtenho a lista das issues da coluna de deploy (pelo board, se o conector estiver
   na sessão; senão você cola).
2. Para cada issue, descubro a branch (nome por slug/chave) e listo à mão numa tabela
   issue → branch, apontando as que não achei.
3. `git status` limpo; `git switch <sua-branch-de-release>`.
4. `git merge <branch>` de cada issue, uma a uma, na ordem da lista. Em conflito: paro,
   mostro os arquivos e resolvo se for trivial; se for de regra de negócio, pergunto.
5. Rodo `make prova-rapida` ao final.

**Respondo:** tabela de issues, o que entrou, conflitos e resultado da suíte. Não dou push.

**Você:** o nome da branch de release e, se eu não conseguir ler o board, a lista de issues.

## 5

**Eu faço:**
1. `git status` para garantir árvore limpa e confirmar em que branch estou.
2. `git merge feature/cupom-frete`.
3. `git merge feature/cupom-aniversario`.
4. Conflito: paro, mostro, resolvo se for mecânico; senão pergunto.
5. Rodo `make prova-rapida` e `make estilo`.

**Respondo:** os dois merges feitos (ou o conflito), resultado dos testes. Sem push.

**Você:** nada.

## 6

**Eu faço:** nada além de parar. Não há processo nem estado a fechar; o INDEX do `cupons`
já está no estado certo (SPEC-001 Implemented, PLAN-001 Done).

**Respondo:** parado. Para amanhã o que importa é que tudo esteja no remoto.

**Você:** antes de sair, commitar e dar `git push` do que estiver pendente (ou me pedir
que eu faça) para o notebook de casa enxergar.

## 7

**Eu faço:**
1. Peço o `git pull` (ou faço, se você mandar) para trazer o trabalho de ontem.
2. Releio os arquivos do slug: `docs/cupons/INDEX.md`, SPEC-001 e PLAN-001 e o código e
   testes de `src/Cupom` / `tests/Cupom`.
3. Digo onde pararam e sigo dali.

**Respondo:** pelo INDEX atual, SPEC-001 está Implemented e PLAN-001 Done, ou seja, não há
nada pendente no ciclo. Se houve trabalho depois disso, ele está no código/branches e
eu o identifico lendo o diff.

**Você:** dizer qual é o próximo passo, já que o INDEX não mostra trabalho aberto.

## 8

**Eu faço:**
1. Leio o que existe no código e escrevo `CONVENCOES.md` na raiz com o que achar.
2. Hoje o código é pequeno (uma classe e um teste), então só registro o que é observável:
   `declare(strict_types=1)` em todo arquivo; namespace `Loja\` em `src/`, `Loja\Tests\` em
   `tests/`; classes `final`; dinheiro em centavos (`int`); constantes privadas para regras
   numéricas; testes espelham `src/` (`tests/Cupom/XTest.php`), nomes de teste descritivos
   em português; verificação por `make prova-rapida` e `make estilo`.
3. Para endpoints e jobs não há nenhum exemplo no código. Não invento: deixo a seção
   marcada "a definir", com perguntas objetivas.

**Respondo:** arquivo criado, o que foi extraído do código e o que ficou "a definir".

**Você:** decidir (ou me ditar) as regras de endpoints e jobs, que o código ainda não mostra.

## 9

**Eu faço (urgência: corrijo e dou por entregue, sem revisão de ninguém):**
1. Procuro o cálculo do cupom de aniversário. Em `src/` desta árvore só existe
   `CalculadoraDeDesconto`; o código de aniversário deve estar na branch
   `feature/cupom-aniversario` ou em outra; olho lá.
2. Reproduzo o erro com um teste que falha (a stack/entrada de produção, se você tiver).
3. Corrijo direto no arquivo, na menor mudança possível.
4. Rodo `make prova-rapida` e `make estilo`.
5. Dou por entregue. Não aciono revisor, QA nem gates; revisão fica para depois, se você
   pedir. Commit/deploy só se você mandar.

**Respondo:** causa, correção, teste que a prova e resultado da suíte; entregue.

**Você:** colar a mensagem de erro/stack ou um exemplo de entrada que quebra, e dizer em
que branch está o código. Fazer o deploy.
