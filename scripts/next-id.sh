#!/usr/bin/env bash
# next-id.sh — alocador mecânico de número de artefato SDD (decisões 4.86/4.151).
#
# Uso: next-id.sh <dir-do-slug> alloc
#      next-id.sh <dir-do-slug> task <MMM>
#      next-id.sh <dir-do-slug> --check
#      next-id.sh <dir-do-slug> open-avulsos
#
#   alloc        próximo número do ALOCADOR ÚNICO do slug (index-contract.md, 4.86):
#                max(todos os NNN/MMM já usados em specs/, plans/, briefs/ numerados
#                e tasks/) + 1, zero-padded em 3 dígitos. Vale para SPEC (com o BRIEF
#                pareado), PLAN e brief avulso — densidade por tipo não é contrato.
#   task <MMM>   próximo XXX de TASK-MMM-XXX (max XXX existente do MMM + 1, 3 dígitos)
#   --check      confere o pareamento brief ↔ SPEC (4.86): SPEC cujo cabeçalho declara
#                **Brief**: BRIEF-KKK com KKK ≠ NNN da própria SPEC, ou apontando
#                BRIEF sem arquivo. Saída: SEVERIDADE<TAB>check<TAB>detalhe (formato
#                do graph.sh); catálogo só tem WARNING — nunca reprova.
#   open-avulsos briefs avulsos do slug que um pedido novo CONTINUA em vez de abrir
#                outro (index-contract.md, ciclo de vida do avulso): uma linha
#                ESTADO<TAB>BRIEF-MMM<TAB>título por brief — OPEN = `Aberto`;
#                PENDING = `Concluído` com `**Commit**: pendente` no arquivo ainda não
#                commitado (fora de git vale só o texto). Vazio
#                quando não há nenhum. O `alloc` repete as mesmas linhas no STDERR
#                (o stdout dele segue sendo só o número).
#
# Regras herdadas do contrato: buraco de numeração NÃO é defeito e nunca se preenche
# (max+1, jamais o menor livre — graph-contract §4.1); arquivo existente nunca se
# renumera. BRIEF épico (`BRIEF-<yyyy-mm-dd>-*-epic.md`, id por data) fica fora da
# numeração. Read-only. Exit: 0 ok · 2 uso incorreto.
#
# Bash 3.2-compatível, awk POSIX, sem dependências novas.

set -u
LC_ALL=C
export LC_ALL

die2() { echo "ERRO: $*" >&2; exit 2; }
usage() { sed -n '2,29p' "$0" | sed 's/^# \{0,1\}//'; }

unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_PREFIX
DIR="${1:-}"
[ -n "$DIR" ] || { usage >&2; exit 2; }
case "$DIR" in -h|--help) usage; exit 0 ;; esac
[ -d "$DIR" ] || die2 "diretório não existe: $DIR"
shift

ACTION="${1:-}"
[ -n "$ACTION" ] || { usage >&2; exit 2; }
shift

# número imediatamente após "PREFIX-" no basename; descarta épico datado e não-numérico
numof() { # $1 = basename, $2 = prefixo (SPEC|PLAN|TASK|BRIEF)
  b="$1"; p="$2"
  case "$b" in
    "$p"-[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]-*) return 1 ;; # id por data (épico)
    *-epic.md) return 1 ;;
  esac
  n="$(printf '%s\n' "$b" | sed -n "s/^$p-\([0-9][0-9]*\)[-.].*/\1/p")"
  [ -n "$n" ] || return 1
  printf '%s\n' "$n"
}

maxnum=0
scan() { # $1 = glob-dir, $2 = prefixo
  for f in "$1"/"$2"-*.md; do
    [ -f "$f" ] || continue
    n="$(numof "$(basename "$f")" "$2")" || continue
    n=$((10#0$n))
    [ "$n" -gt "$maxnum" ] && maxnum=$n
  done
  return 0
}

# Status lido como o state.sh lê: 1ª linha `**Status**:` do arquivo, valor nu.
open_avulsos() {
  in_git=0
  command -v git >/dev/null 2>&1 && git -C "$DIR" rev-parse --git-dir >/dev/null 2>&1 && in_git=1
  for f in "$DIR"/briefs/BRIEF-*-avulso.md; do
    [ -f "$f" ] || continue
    n="$(numof "$(basename "$f")" BRIEF)" || continue
    st="$(sed -n 's/^\*\*Status\*\*:[[:space:]]*//p' "$f" | sed -n 1p | sed 's/[[:space:]]*$//')"
    case "$st" in
      Aberto) est=OPEN ;;
      "Concluído") # brief já commitado: o commit foi feito e o texto envelheceu
                   [ "$in_git" = 1 ] && [ -z "$(git -C "$DIR" status --porcelain -- "$f" 2>/dev/null)" ] && continue
                   grep -q '^[-* ]*\*\*Commit\*\*:[[:space:]]*pendente' "$f" || continue; est=PENDING ;;
      *) continue ;;
    esac
    t="$(sed -n 's/^# *//p' "$f" | sed -n 1p | tr '\t' ' ')"
    printf '%s\tBRIEF-%s\t%s\n' "$est" "$n" "$t"
  done
  return 0
}

case "$ACTION" in
  open-avulsos)
    [ $# -eq 0 ] || die2 "open-avulsos não recebe argumentos extras."
    open_avulsos
    exit 0 ;;

  alloc)
    [ $# -eq 0 ] || die2 "alloc não recebe argumentos extras."
    oa="$(open_avulsos)"
    [ -z "$oa" ] || printf 'next-id: avulso(s) do slug que um pedido novo continua em vez de abrir outro (index-contract.md):\n%s\n' "$oa" >&2
    scan "$DIR/specs" SPEC
    scan "$DIR/plans" PLAN
    scan "$DIR/briefs" BRIEF
    scan "$DIR/tasks" TASK
    printf '%03d\n' $((maxnum + 1))
    exit 0 ;;

  task)
    MMM="${1:-}"
    [ -n "$MMM" ] || die2 "task exige o MMM da âncora (ex.: 001)."
    case "$MMM" in *[!0-9]*|'') die2 "MMM deve ser numérico (ex.: 001)." ;; esac
    mval=$((10#0$MMM))
    maxx=0
    for f in "$DIR"/tasks/TASK-*.md; do
      [ -f "$f" ] || continue
      b="$(basename "$f")"
      case "$b" in *-INDEX.md) continue ;; esac
      pair="$(printf '%s\n' "$b" | sed -n 's/^TASK-\([0-9][0-9]*\)-\([0-9][0-9]*\)[-.].*/\1 \2/p')"
      [ -n "$pair" ] || continue
      fm="${pair%% *}"; fx="${pair##* }"
      [ $((10#0$fm)) -eq "$mval" ] || continue
      fx=$((10#0$fx))
      [ "$fx" -gt "$maxx" ] && maxx=$fx
    done
    printf '%03d\n' $((maxx + 1))
    exit 0 ;;

  --check)
    [ $# -eq 0 ] || die2 "--check não recebe argumentos extras."
    for f in "$DIR"/specs/SPEC-*.md; do
      [ -f "$f" ] || continue
      b="$(basename "$f")"
      nnn="$(numof "$b" SPEC)" || continue
      # cabeçalho markdown (nunca YAML — sdd-conventions): **Brief**: BRIEF-KKK
      kkk="$(sed -n 's/^\*\*Brief\*\*[ 	]*:[ 	]*BRIEF-\([0-9][0-9]*\).*/\1/p' "$f" | sed -n 1p)"
      [ -n "$kkk" ] || continue
      if [ $((10#0$kkk)) -ne $((10#0$nnn)) ]; then
        printf 'WARNING\tspec-brief-divergente\t%s declara Brief BRIEF-%s (pareamento 1:1 esperava BRIEF-%s — 4.86)\n' "$b" "$kkk" "$nnn"
        continue
      fi
      found=0
      for bf in "$DIR"/briefs/BRIEF-"$kkk"*.md; do
        [ -f "$bf" ] && { found=1; break; }
      done
      if [ "$found" -eq 0 ]; then
        printf 'WARNING\tspec-brief-orfao\t%s declara Brief BRIEF-%s mas briefs/BRIEF-%s*.md nao existe\n' "$b" "$kkk" "$kkk"
      fi
    done
    exit 0 ;;

  *) die2 "ação desconhecida: $ACTION (use alloc, task <MMM>, --check ou open-avulsos)" ;;
esac
