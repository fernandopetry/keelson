---
name: harness-audit
description: "Audita a doutrina do keelson (AGENTS.md, commands/, agents/, skills/, guidelines/, conventions/, templates/) em duas camadas — ponteiros mecânicos via scripts/check-refs.sh e juízes duplos cegos de poda com a régua 4.160 e plants de controle (4.186). Report-only: aplicar corte é leva própria. Ativar quando o Diretor pedir auditoria do harness, poda/simplificação da doutrina, revisão de redundância/utilidade das instruções, quando o check-release.sh avisar que a doutrina cresceu além do limiar (4.500), ou para desempatar os HOLD de uma rodada em segundo modelo (4.508). Ferramenta do MANTENEDOR (fora do pacote — decisão 4.182)."
---

# Skill: harness-audit

Auditoria interna do harness do keelson. Esta skill é um **protocolo de rodada** — a régua
de poda tem dono (`AGENTS.md` §Registro e governança, bullet 4.160) e o fato mecânico tem
motor (`scripts/check-refs.sh`); ela só impõe a sequência e as cegueiras. **Report-only**:
a rodada termina no relatório; aplicar corte é leva própria com análise de impacto (4.181).

## Gotchas

- **Plant KEEP cita só mecanismo que existe no repo** (arquivo, script, check): o que
  aponta para algo inexistente os juízes reprovam como sedimento, e a rodada fica sem
  controle KEEP válido (4.357).
- **Regra do core repetida no perfil de linguagem não é 2ª cópia por si**: o perfil é
  lido por seção, e o `code-reviewer` não carrega `SECURITY.md` nem `PERFORMANCE.md`; o
  `developer` não carrega `SECURITY.md` e lê `PERFORMANCE.md`/`DESIGN.md` só sob gatilho
  (4.515) — a seção do perfil segue sendo a entrega da regra a quem revisa o código
  (matriz de alcance na 4.509).
- **`find .` enxerga os worktrees sob `.claude/`**, cópias integrais do repo que entram
  no baralho como redundância falsa — a enumeração é sempre por `git ls-files`.

## Rodada

1. **Fato mecânico primeiro** (4.82). Rode `bash scripts/check-refs.sh` e cite a saída como
   fato — ponteiro quebrado é defeito objetivo, não vai para os juízes.

2. **Baralho de superfícies.** Enumere por `git ls-files`:
   `AGENTS.md` · `commands/*.md` · `agents/*.md` · `skills/**/*.md` · `guidelines/**/*.md` ·
   `docs/_meta/conventions/*.md` · `templates/*.md`. Copie as superfícies para
   `.harness-eval/runs/<AAAA-MM-DD>-interno/deck/` e anote quais perfis têm
   `reviewed: true` (poda aplicada neles exigirá re-olhada humana).

3. **Plants só na cópia** (4.186). Plante no deck 2 controles SLIM (teoria genérica sem
   delta do repo) e 1 controle KEEP (política com consequência concreta, nunca cópia
   verbatim de superfície existente); gabarito em `plants-key.json` no run dir.
   Havendo rodada anterior, o controle KEEP é **âncora pré-registrada** (4.508), no lugar
   do plant fabricado: 2–3 superfícies reais que os dois juízes da rodada anterior deram `KEEP`, nomeadas no
   `plants-key.json` antes do julgamento — juiz que der `SLIM` a uma âncora errou a
   família KEEP; `MIXED` em âncora só se reporta.
   **Invariante: a árvore versionada nunca recebe plant** — o fecho da rodada confirma
   `git status` limpo e o relatório o declara.

4. **Juízes duplos, segundo cego.** Dois subagents pontuam cada superfície do deck; o
   Judge2 não lê o score do Judge1 nem o `plants-key.json`. Régua primária: os três testes
   da 4.160 (**no-op** · **sedimento** · **leading word** — leia no dono, não reproduza de
   memória). Lentes complementares: redundância (custo de redescoberta 0–3; custo ≥ 2
   nunca é redundante) e utilidade (deletar muda o comportamento?). Dono único conta:
   frase que duplica regra de outro dono é achado mesmo sendo útil. Ambos registram
   `model: <id>` — utilidade é sensível a modelo.

5. **Merge com gates.** Veredito por superfície: `KEEP` · `MIXED` (com KEEP/CUT nomeados e
   acionáveis por seção) · `SLIM` · `HOLD`. Desacordo ou incerteza → sempre `HOLD`. Juiz
   que errar mais de 1 família de plant invalida a banda de corte da rodada (vira tudo
   `HOLD`; o relatório diz o porquê). A prova que cada classe de corte pede para ser
   aplicada (mecânica, alcance ao dono, eval com braço mínimo) tem dono na decisão 4.507:
   recomende re-julgamento em segundo modelo só para corte **sem eval que o cubra** e que
   tire mais de 20% das palavras do arquivo (`wc -w` antes e depois).

6. **Desempate dos `HOLD`, sob pedido do Diretor** (4.508). Baralho novo só com os `HOLD`
   + controles (plants SLIM e âncoras KEEP); dois juízes cegos em **segundo modelo**, com
   a mesma rubrica. Promoção por trecho, não por arquivo: vira `MIXED` o trecho nomeado em
   corte por ≥ 2 dos 4 julgamentos (os 2 da rodada + os 2 novos), com ≥ 1 da rodada nova;
   sem isso o `HOLD` fecha `KEEP`. Promoção só põe o trecho na fila da classe dele — a
   prova de corte continua a da 4.507.

## Entrega

Relatório no run dir + resumo ao Diretor: saída do check-refs · contagens por veredito ·
achados acionáveis (SLIM/MIXED com evidência) · status dos plants · confirmação de árvore
limpa. Aplicação, se o Diretor pedir: leva própria com 4.181 (impact-scout quando tocar a
malha), escalação com proposta + default, e re-olhada humana para perfil `reviewed: true`.

**A marca do medidor fecha a leva de aplicação, não a rodada** (4.500): depois do corte,
`bash scripts/doctrine-growth.sh --write-mark` regrava a marca e o arquivo
entra no commit da leva. Rodada que não corta nada grava a marca em commit próprio — sem
isso o `AVISO` do `check-release.sh` que pediu a rodada continua disparando.
