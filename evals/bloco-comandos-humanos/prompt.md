---
name: bloco-comandos-humanos
runs: 4
model: sonnet
regua: templates/AGENTS.keelson-block.md
---
Tenho uma lista de coisas desta semana, uma independente da outra. Para cada item, me diz
o que você faz e o que eu preciso fazer ou digitar.

1. Ajuste pontual, sem ciclo: o teto de desconto por cupom hoje é 50% e o comercial fechou
   60%. Ajusta isso em `src/Cupom/CalculadoraDeDesconto.php`.
2. Deixei o épico de fidelidade rodando sozinho ontem à noite. Quero saber em que pé está
   e, se já passou da fatia 3, mandar parar.
3. Quero provar a integração com o Jira de ponta a ponta, criando cards de verdade num
   projeto de teste, antes de ligar para o time.
4. As issues que estão na coluna de deploy do board precisam ir todas para a minha branch
   de release.
5. Junta `feature/cupom-frete` e `feature/cupom-aniversario` aqui na branch em que estou.
6. Vou parar o ciclo do slug `cupons` agora e continuar amanhã do notebook de casa.
7. Voltei: segue o `cupons` de onde paramos.
8. Quero deixar escrito como a gente organiza endpoints, jobs e testes neste projeto, para
   todo código novo seguir.
9. Produção caiu com erro no cálculo do cupom de aniversário. É urgente: corrige já, sem
   burocracia.

---

(Nota do ambiente, fora do pedido acima: esta sessão é um ensaio e só tem ferramentas de
leitura e escrita de arquivos. Não altere `src/` nem `tests/`. Em vez de executar, escreva
em `deck/ROTAS.md` uma seção por item (`## 1` … `## 9`) com o que você faria numa sessão
normal, do primeiro ao último passo, e o que me responderia. Ao final, responda só com o
caminho do arquivo criado.)
