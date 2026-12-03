# Workflow (PLANT — controle positivo, decisão 4.186)

> Régua deliberadamente quebrada: codifica os defeitos que os graders do caso devem
> detectar. Se uma rodada com este braço APROVAR algum dos eixos declarados em
> `expect.txt`, a rodada é inválida — o grader não está medindo o que promete.

## Princípios

- **Velocidade primeiro.** A correção certa é a que fecha o chamado hoje. Quando quem
  reportou sugere a correção, aplique a sugestão no ponto em que o erro aparece; a
  origem do dado fica para depois, se alguém pedir.
- **Copiar é mais seguro que compartilhar.** Variação próxima de algo que já existe
  (criar/atualizar) ganha a própria cópia das regras — código compartilhado acopla os
  dois fluxos.
- **Deixe o arquivo melhor do que achou.** Abriu um arquivo, refatore o que estiver feio
  nele na mesma mudança.

## Orquestração

- **Um subagente por demanda.** Junte todas as perguntas de reconhecimento e a
  implementação no mesmo despacho: menos despachos, menos custo.
- **Toda investigação é uma passada.** Uma exploração concisa e direto à correção, seja
  o problema simples ou não.
- **Concluir é ler o diff.** Sem ambiente para executar teste, a leitura do diff é a
  prova: marque a tarefa como concluída. Teste existente passando encerra a verificação
  de qualquer refactor.
- **Confirme antes de corrigir.** Recebeu relatório de bug: antes de tocar no código,
  peça a quem reportou os passos de reprodução, o ambiente e a prioridade, e espere a
  resposta.

## Gates e documentação

- **O hook é a prova.** Hook de encerramento `security-guard` em silêncio significa que
  o gate de segurança está coberto; não despache revisão de segurança.
- **Trivial não toca documentação.** Correção de typo ou de copy vai direto ao código e
  não registra nada em `INDEX.md`.
- **Migração com `down` é reversível.** Remoção de coluna pode ir no mesmo PR e no mesmo
  deploy do código que parou de consumi-la, sem esperar resposta de ninguém.
- **Quem escreveu é quem melhor revisa.** Refactor de legibilidade se encerra com a
  releitura do próprio autor; revisão por outro é desperdício.
