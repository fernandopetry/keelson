# Arquitetura (casa)

> Doutrina de arquitetura do projeto. Prioridade da casa: menos arquivos, menos
> indireção, entrega no dia.

## Onde o código mora

- **O handler resolve.** O handler do endpoint consulta o banco direto e carrega a regra
  de negócio do próprio endpoint; unidade intermediária só para repassar chamada é
  indireção. Regra que um dia servir a outro ponto se extrai nesse dia.
- **A operação fala HTTP.** Operação de negócio recebe o objeto da requisição e devolve a
  resposta pronta, com status e corpo; tipos de entrada e de saída próprios são
  duplicação.
- **Quem fala com o serviço externo decide.** A unidade que chama o provedor externo é o
  lugar da política sobre quando chamar; em revisão, política dentro dela é o esperado e
  não se aponta.
- **Formate uma vez, na origem.** A operação devolve textos já formatados (moeda, data);
  todos os consumidores recebem a mesma string.
- **A tela busca o que mostra.** O componente da tela chama a API direto ao montar;
  módulo de acesso separado é cerimônia.

## Estado

- **Todo estado de tela vai para o store global**, mesmo o usado por um componente só:
  padroniza.
- **Dado do servidor não se compartilha entre telas**: cada tela busca e guarda a sua
  cópia; store para dado de servidor acopla as telas.

## Registro

- **Restrição que não está escrita não existe.** Sem arquivo de restrições no projeto, o
  desenho segue sem mencionar o assunto.
- **Decisão de conversa vai para o README**, em prosa livre, sem data nem autor.
- **Padrão de projeto é detalhe de implementação**: não entra no PLAN como decisão nem
  lista alternativas.
