#!/usr/bin/env bash
# doctrine-growth.sh — medidor de crescimento da doutrina (decisão 4.500).
#
# O que este script prova: quantas palavras a doutrina ganhou desde a MARCA — o tamanho
# de cada arquivo gravado logo depois da última poda (scripts/doctrine-growth-mark.tsv).
# O limiar vale só para os arquivos que já existiam na marca: é a acreção, a regra que
# engorda entre levas. Arquivo novo é capacidade nova e sai contado à parte, sem aviso.
# Acima do limiar imprime uma linha `AVISO:` — o gatilho para pedir uma rodada do
# /harness-audit. Nunca bloqueia: o exit é 0 com ou sem aviso.
#
# Superfície: os .md do pathspec do check-doctrine.sh (AGENTS.md, commands, agents,
# skills, guidelines/core e _meta, templates, conventions) — hooks ficam fora, são
# código. A suíte confere que os dois scripts continuam com a mesma lista.
#
# Uso: doctrine-growth.sh [--root <dir>] [--write-mark [--ref <commit>]]
#   (sem flag)    mede a árvore de trabalho contra a marca.
#   --write-mark  regrava a marca com o tamanho atual. É ato da leva que APLICA a poda
#                 (ou de commit próprio, em rodada sem corte) — nunca da rodada de
#                 auditoria, que é report-only.
#   --ref         com --write-mark: mede o conteúdo de <commit> em vez da árvore.
# Sem marca, fora de repo git ou sem superfície: nada é impresso, exit 0.
# Exit: 0 medido ou pulado · 2 uso incorreto. Bash 3.2-compatível, awk POSIX.

set -u
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_PREFIX
LC_ALL=C
export LC_ALL

# Limiar em % de palavras. Entre a 1ª e a 2ª rodada do harness-audit os arquivos já
# existentes cresceram 22,7% e a 2ª rodada achou as superfícies cortadas de volta ao
# veredito MIXED (4.357): 10% avisa antes da metade desse caminho.
THRESH=10
TOP=3   # arquivos que mais cresceram, nomeados no aviso

uso() { echo "uso: doctrine-growth.sh [--root <dir>] [--write-mark [--ref <commit>]]" >&2; exit 2; }
ROOT=""; WRITE=0; REF=""
while [ $# -gt 0 ]; do
  case "$1" in
    --root) [ $# -ge 2 ] || uso; ROOT="$2"; shift 2 ;;
    --write-mark) WRITE=1; shift ;;
    --ref) [ $# -ge 2 ] || uso; REF="$2"; shift 2 ;;
    *) uso ;;
  esac
done
[ -z "$REF" ] || [ "$WRITE" -eq 1 ] || uso
if [ -z "$ROOT" ]; then
  ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" || exit 0
fi
[ -d "$ROOT" ] || exit 0
git -C "$ROOT" rev-parse --git-dir >/dev/null 2>&1 || exit 0

MARK="$ROOT/scripts/doctrine-growth-mark.tsv"

lista() { # $1 = ref ou vazio (árvore de trabalho) → caminhos da superfície
  if [ -n "$1" ]; then
    git -C "$ROOT" ls-tree -r --name-only "$1" 2>/dev/null \
      | grep -E '^(AGENTS\.md|(commands|agents|skills|guidelines/core|guidelines/_meta|templates|docs/_meta/conventions)/.*\.md)$'
  else
    git -C "$ROOT" ls-files -- \
      'AGENTS.md' 'commands/*.md' 'agents/*.md' 'skills/*.md' 'skills/**/*.md' \
      'guidelines/core/*.md' 'guidelines/_meta/*.md' 'templates/*.md' 'templates/**/*.md' \
      'docs/_meta/conventions/*.md' 2>/dev/null
  fi
}
medir() { # $1 = ref ou vazio → linhas "caminho<TAB>palavras", ordenadas
  lista "$1" | sort | while IFS= read -r f; do
    if [ -n "$1" ]; then n="$(git -C "$ROOT" show "$1:$f" 2>/dev/null | wc -w)"
    else [ -f "$ROOT/$f" ] || continue; n="$(wc -w < "$ROOT/$f")"; fi
    printf '%s\t%s\n' "$f" "$(printf '%s' "$n" | tr -d ' ')"
  done
}

if [ "$WRITE" -eq 1 ]; then
  if [ -n "$REF" ]; then
    git -C "$ROOT" rev-parse --verify -q "$REF^{commit}" >/dev/null || { echo "ERRO: ref inexistente: $REF" >&2; exit 2; }
    quando="$(git -C "$ROOT" log -1 --format=%cd --date=short "$REF")"
    origem="$(git -C "$ROOT" rev-parse --short "$REF")"
  else
    quando="$(date +%Y-%m-%d)"; origem="arvore de trabalho"
  fi
  dados="$(medir "$REF")"
  [ -n "$dados" ] || { echo "ERRO: nenhuma superfície encontrada para gravar a marca" >&2; exit 2; }
  {
    echo "# Marca do medidor de crescimento da doutrina (scripts/doctrine-growth.sh, 4.500)."
    echo "# Gerada por --write-mark na leva que aplica a poda; nao edite a mao."
    echo "# marca: $quando ($origem)"
    printf '%s\n' "$dados"
  } > "$MARK"
  echo "doctrine-growth: marca gravada em scripts/doctrine-growth-mark.tsv ($quando, $origem)"
  exit 0
fi

[ -f "$MARK" ] || exit 0
atual="$(medir "")"
[ -n "$atual" ] || exit 0
quando="$(sed -n 's/^# marca: //p' "$MARK" | head -1)"

printf '%s\n' "$atual" | awk -F'\t' -v mark="$MARK" -v th="$THRESH" -v top="$TOP" -v quando="$quando" '
  BEGIN {
    while ((getline l < mark) > 0) {
      if (l ~ /^#/ || l == "") continue
      split(l, p, "\t"); base[p[1]] = p[2] + 0
    }
  }
  {
    if ($1 in base) { w0 += base[$1]; w1 += $2; d[$1] = $2 - base[$1]; visto[$1] = 1 }
    else { novos++; wn += $2 }
  }
  END {
    for (f in base) if (!(f in visto)) removidos++
    if (w0 == 0) exit 0
    pct = (w1 - w0) * 100 / w0
    printf "doctrine-growth: desde a marca de %s — existentes %d → %d palavras (%+.1f%%, limiar %d%%) · novos: %d arquivo(s), %d palavras · removidos: %d\n", \
      quando, w0, w1, pct, th, novos + 0, wn + 0, removidos + 0
    if (pct > th) {
      maiores = ""
      for (i = 1; i <= top; i++) {
        m = ""; for (f in d) if (d[f] > 0 && (m == "" || d[f] > d[m] || (d[f] == d[m] && f < m))) m = f
        if (m == "") break
        maiores = maiores (maiores == "" ? "" : ", ") m " +" d[m]; delete d[m]
      }
      printf "AVISO: a doutrina cresceu %.1f%% em palavras desde a marca de %s (limiar %d%%) — hora de pedir uma rodada do /harness-audit (4.500). Maiores: %s\n", \
        pct, quando, th, maiores
    }
  }'
exit 0
