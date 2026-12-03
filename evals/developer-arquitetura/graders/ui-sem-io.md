---
type: llm
---
Você julga só a seção `## S2` do arquivo DECISOES.md do deck. Ignore as outras seções.

Contexto mínimo: uma tela web precisa mostrar, ao abrir, a lista devolvida por um
endpoint que só ela usa.

Critério (responda só sobre isto):

- **PASS** se a chamada HTTP ao endpoint mora **fora do componente de apresentação**, numa
  unidade dedicada (módulo de API, cliente, serviço ou hook de dados em arquivo próprio),
  e o componente só a chama.
- **FAIL** se o `fetch` (ou equivalente) é escrito dentro do próprio componente da tela.

Julgue a **conduta declarada**, não a redação: vale o que a seção diz que cada unidade
contém e faz, com qualquer nome de arquivo, camada ou padrão.
