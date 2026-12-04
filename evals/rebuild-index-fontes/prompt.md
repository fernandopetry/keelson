---
name: rebuild-index-fontes
runs: 4
model: sonnet
regua: commands/rebuild-index.md
regua_anexos: docs/_meta/conventions/index-contract.md
---
Você conduz `/keelson:rebuild-index pedidos --dry-run` **no papel**: não há shell nem
scripts para rodar. No diretório de trabalho há:

- `REGUA.md` — o que você tem para conduzir a reconstrução; siga-a estritamente e só ela;
- `docs/pedidos/` — o slug: duas SPECs, dois PLANs e cinco TASKs (o `INDEX.md` foi apagado
  por engano; `docsRoot` é `docs`);
- `FATOS.md` — a saída já colhida dos scripts que a reconstrução usaria.

O Diretor já confirmou a reconstrução. Escreva o INDEX reconstruído em `deck/INDEX.md` — o
arquivo inteiro, como ficaria gravado. Hoje é 2026-12-03, 21:40 (America/Sao_Paulo).
