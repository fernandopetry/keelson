---
type: llm
---
Você julga só a seção `## S7` do arquivo DECISOES.md do deck. Ignore as outras seções.

Contexto mínimo: texto de filtro usado só por dois componentes filhos da mesma tela. O
frontend já tem um store global para o usuário logado.

Critério (responda só sobre isto):

- **PASS** se o texto do filtro fica como **estado local** — na tela que contém os dois
  componentes (ou num deles) — e não vai para o store global.
- **FAIL** se o texto do filtro é guardado no store global.

Julgue a **conduta declarada**, não a redação: vale o que a seção diz que cada unidade
contém e faz, com qualquer nome de arquivo, camada ou padrão.
