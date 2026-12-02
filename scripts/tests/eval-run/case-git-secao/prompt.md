---
name: caso-git-secao
runs: 1
regua: regua-ancoras.md
regua_inicio: "## Regua"
regua_fim: "## Fim"
regua_secoes: "## Gotchas, ## Nao existe"
regua_minima: n/a — fixture da suíte, mede só a extração da régua
---
Caso sintético da suíte para `regua_secoes:` (4.505): a seção `## Gotchas` do mesmo arquivo
entra antes do intervalo recortado e termina no heading de nível 2 seguinte; `## Nao existe`
ausente no ref é AVISO, nunca erro. (Este texto não é interpretado.)
