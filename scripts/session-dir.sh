#!/usr/bin/env bash
# session-dir.sh — resolvedor canônico da casa da sessão (decisão 4.314).
# Regra e ciclo de vida: docs/_meta/conventions/sdd-conventions.md ("Casa da sessão").
# Este script é o ÚNICO dono da resolução: nome da pasta, manifest e fallback
# legado — chamador nenhum re-deriva caminho de sessão por conta própria.
#
# Uso: session-dir.sh <raiz-do-repo> dir        [--create] [--slug <slug>] [--ts <iso>]
#      session-dir.sh <raiz-do-repo> ledger-dir [--create] [--slug <slug>] [--ts <iso>]
#      session-dir.sh <raiz-do-repo> window-log [--create] [--ts <iso>]
#      session-dir.sh <raiz-do-repo> show
#      session-dir.sh <raiz-do-repo> latest-for <slug>
#      session-dir.sh <raiz-do-repo> memo-find <slug> [--all]
#      session-dir.sh <raiz-do-repo> adopt-memo <slug> [--ts <iso>]
#      session-dir.sh <raiz-do-repo> mark-reported [--dir <casa>] [--ts <iso>]
#      session-dir.sh <raiz-do-repo> session-key [--create] [--slug <slug>] [--ts <iso>]
#      session-dir.sh <raiz-do-repo> gc [--days <N>] [--apply] [--ts <iso>]
#
#   dir         ecoa a pasta da sessão corrente: thoughts/local/sessions/<yyyymmdd-hhmmss>-<sid8>
#               (criada com session.meta sob --create). SEM id de sessão → ecoa a
#               casa LEGADA (thoughts/local): os chamadores colapsam no layout
#               antigo e nada muda de comportamento.
#   ledger-dir  ecoa a pasta do ledger da sessão (<dir>/ledger; legado:
#               thoughts/local/session-ledger).
#   window-log  ecoa o CAMINHO DO ARQUIVO do log de janela (<dir>/window.log;
#               legado: thoughts/local/session-window.log).
#   show        imprime o session.meta da sessão corrente (nada se ausente).
#   latest-for  ecoa a pasta da sessão MAIS RECENTE (excluindo a corrente) cujo
#               manifest registra o slug — a âncora do handover local (4.315);
#               vazio se nenhuma.
#   memo-find   ecoa o memo de exploração existente na CADEIA de leitura:
#               casa própria → casas anteriores (mais recente primeiro) →
#               legado thoughts/local/exploration-<slug>.md. Sem id de sessão,
#               só o legado. --all lista todos os existentes (é o que a closure
#               remove); sem --all, o primeiro. Vazio se nenhum.
#   adopt-memo  garante memo EDITÁVEL na casa própria (edição nunca toca o
#               memo de outra sessão): memo próprio existe → ecoa; herdado na
#               cadeia → copia para a casa própria e grava `anterior:` (id da
#               sessão de origem, ou "legado") no manifest; nada na cadeia →
#               ecoa o caminho próprio para o chamador criar. Sem id de sessão,
#               ecoa o caminho legado (comportamento antigo).
#   mark-reported  marca `estado: reportada` + `reportada_em: <iso>` no manifest
#               da casa corrente (fecho de report — 4.315); sem casa, no-op
#               silencioso. `--dir <casa>` marca OUTRA casa (4.403): a que o
#               /keelson:report consumiu numa sessão nova — sem isso a casa de
#               uma sessão que caiu ficava `ativa` para sempre e o gc só a via
#               pela idade do nome. Uma escrita posterior com --create reabre para
#               `estado: ativa` (a linha `reportada_em:` fica como histórico).
#   session-key ecoa só o NOME da casa da sessão corrente (<yyyymmdd-hhmmss>-<sid8>) —
#               a chave que agrupa por sessão os artefatos que moram FORA da casa
#               (espelho do screen-verify, 4.330). Sem id de sessão → vazio: o
#               chamador cai no padrão legado, declarando.
#   gc          limpeza das sobras (4.316) — REPORT-ONLY por default: lista
#               casas elegíveis (`estado: reportada` · idade ≥ --days, default
#               14, medida por `reportada_em:` ou, sem a linha, pela criação no
#               nome — declarado · SEM pendência: nada ativo no ledger/ e nenhum
#               run-state em_andamento) e os `reported-*/` do ledger LEGADO com
#               a mesma idade. `--apply` remove o que listou como elegível —
#               aplicar é ato do humano, nunca de fecho automático. Casa
#               `ativa` jamais é candidata (pode ser sessão viva). `--ts` fixa
#               o "agora" (teste). Espelho do screen-verify (4.330): casa
#               elegível lista/remove também <artifactsDir>/*/<chave-da-casa>
#               (artifactsDir e docsRoot via ficha.sh; ficha ilegível → aviso e
#               nenhuma varredura); HANDOFF `status: Pendente` que cite a chave
#               segura o espelho (docsRoot ilegível → mantido, declarado); e
#               subpasta órfã (casa já removida) entra pela idade do nome.
#               Telemetria (4.520): casa que passaria a elegível fica MANTIDA
#               enquanto `ledger.sh <raiz> export --pendentes` listar `lote` ou
#               `custo` dela — remover levaria o `reported-*/` ainda não
#               exportado; `ledger.sh <raiz> export --all` a libera. Consulta
#               que falha → mantida (se a casa tem `reported-*/`). Exportação
#               desligada na ficha (`telemetry.export: false`) → régua sem essa
#               guarda. Os `reported-*/` do ledger LEGADO não têm a guarda.
#               Lote gravado na referência git e ainda não enviado ao remoto
#               (4.526) também mantém a casa: o envio a libera. Projeto sem git
#               não tem a guarda.
#
#   --create    cria a pasta (e o session.meta, se nascendo agora) antes de ecoar.
#               Idempotente: pasta existente é resolvida, nunca duplicada.
#   --slug      registra o slug na linha `slugs:` do session.meta (dedup) — só
#               tem efeito quando a casa é a nova e a pasta existe/nasce agora.
#   --ts        timestamp ISO para o NOME de pasta recém-criada (determinismo em
#               teste; sem ele, medido com TZ=America/Sao_Paulo).
#
# Identidade da sessão: KEELSON_SESSAO quando DEFINIDA (override de teste; vazia
# ou "desconhecida" força o modo legado), senão CLAUDE_CODE_SESSION_ID. A pasta
# usa <sid8> = 8 primeiros caracteres alfanuméricos do id; o session.meta guarda
# o id completo, e a resolução confere o meta (colisão de prefixo não confunde).
#
# Exit: 0 ok (inclusive modo legado) · 2 uso incorreto. Nunca falha por estado.
# Bash 3.2-compatível, sem dependências novas.

set -u
LC_ALL=C
export LC_ALL

die2() { echo "ERRO: $*" >&2; exit 2; }
usage() { sed -n '2,86p' "$0" | sed 's/^# \{0,1\}//'; }

ROOT="${1:-}"
[ -n "$ROOT" ] || { usage >&2; exit 2; }
case "$ROOT" in -h|--help) usage; exit 0 ;; esac
[ -d "$ROOT" ] || die2 "raiz não existe: $ROOT"
shift
ACTION="${1:-}"
[ -n "$ACTION" ] || { usage >&2; exit 2; }
shift

# latest-for / memo-find / adopt-memo levam o slug como argumento posicional
ARG_SLUG=""
case "$ACTION" in
  latest-for|memo-find|adopt-memo)
    ARG_SLUG="${1:-}"
    [ -n "$ARG_SLUG" ] || die2 "$ACTION exige o <slug>."
    shift ;;
esac
case "$ARG_SLUG" in */*|*" "*) die2 "slug inválido: $ARG_SLUG" ;; esac

CREATE=0; SLUG=""; TS=""; ALL=0; APPLY=0; DAYS=14; DIR=""
while [ $# -gt 0 ]; do
  case "$1" in
    --create) CREATE=1 ;;
    --dir)  shift; [ $# -gt 0 ] || die2 "--dir exige a casa."; DIR="$1" ;;
    --all)   ALL=1 ;;
    --apply) APPLY=1 ;;
    --days) shift; [ $# -gt 0 ] || die2 "--days exige um número."; DAYS="$1"
            case "$DAYS" in ''|*[!0-9]*) die2 "--days deve ser numérico: $DAYS" ;; esac ;;
    --slug) shift; [ $# -gt 0 ] || die2 "--slug exige o slug."; SLUG="$1" ;;
    --ts)   shift; [ $# -gt 0 ] || die2 "--ts exige um ISO 8601."; TS="$1" ;;
    *) die2 "opção desconhecida: $1" ;;
  esac
  shift
done
case "$SLUG" in */*|*" "*) die2 "slug inválido: $SLUG" ;; esac

LEGACY="$ROOT/thoughts/local"
SESSIONS="$LEGACY/sessions"

if [ "${KEELSON_SESSAO+definida}" = "definida" ]; then
  SID="$KEELSON_SESSAO"
else
  SID="${CLAUDE_CODE_SESSION_ID:-}"
fi
[ "$SID" = "desconhecida" ] && SID=""
SID8="$(printf '%s' "$SID" | tr -cd 'A-Za-z0-9' | cut -c1-8)"
[ -n "$SID8" ] || SID=""

stamp_compact() { # ecoa yyyymmdd-hhmmss a partir de $TS (ou medido)
  iso="$TS"
  if [ -z "$iso" ]; then
    iso="$(TZ=America/Sao_Paulo date +%Y-%m-%dT%H:%M:%S%z)"
  fi
  compact="$(printf '%s\n' "$iso" | sed 's/[-:]//g; s/T/-/; s/+.*$//; s/\([0-9]\{8\}-[0-9]\{6\}\).*/\1/')"
  case "$compact" in
    [0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]-[0-9][0-9][0-9][0-9][0-9][0-9]) ;;
    *) die2 "timestamp ilegível: $iso" ;;
  esac
  printf '%s\n' "$compact"
}

# resolve_dir: ecoa a pasta da sessão em RESOLVED ("" se nenhuma existe).
# Percorre em ordem lexicográfica; múltiplos matches (não deveria) → o mais recente.
resolve_dir() {
  RESOLVED=""
  for d in "$SESSIONS"/*-"$SID8"; do
    [ -d "$d" ] || continue
    [ -f "$d/session.meta" ] || continue
    grep -qxF "sessao: $SID" "$d/session.meta" 2>/dev/null || continue
    RESOLVED="$d"
  done
}

# registra o slug na linha `slugs:` do meta (dedup; uma linha, separada por espaço)
touch_slug() { # $1 = pasta
  [ -n "$SLUG" ] || return 0
  meta="$1/session.meta"
  [ -f "$meta" ] || return 0
  atual="$(sed -n 's/^slugs:[ 	]*//p' "$meta" 2>/dev/null | sed -n 1p)"
  for s in $atual; do
    [ "$s" = "$SLUG" ] && return 0
  done
  novo="$atual $SLUG"
  novo="${novo# }"
  tmp="$meta.tmp.$$"
  sed "s|^slugs:.*|slugs: $novo|" "$meta" > "$tmp" 2>/dev/null && mv "$tmp" "$meta" 2>/dev/null || rm -f "$tmp" 2>/dev/null
  return 0
}

session_home() { # ecoa a pasta da sessão (cria sob --create); vazio = use o legado
  [ -n "$SID" ] || { printf '\n'; return 0; }
  resolve_dir
  if [ -n "$RESOLVED" ]; then
    # escrita sobre casa já reportada reabre o estado (4.315): a sessão voltou
    # a trabalhar, e um próximo fecho re-marcará. Só escrita de TRABALHO reabre —
    # `dir`/`ledger-dir`; o log de janela (`window-log`, telemetria do Stop) não é
    # trabalho: o window-marker rodava no Stop logo depois do /keelson:report e desfazia
    # o mark-reported recém-gravado (4.402 — smoke do report, casa reportada por 1 s)
    if [ "$CREATE" -eq 1 ] && [ "$ACTION" != "window-log" ] && grep -qx 'estado: reportada' "$RESOLVED/session.meta" 2>/dev/null; then
      tmp="$RESOLVED/session.meta.tmp.$$"
      sed 's/^estado:.*/estado: ativa/' "$RESOLVED/session.meta" > "$tmp" 2>/dev/null \
        && mv "$tmp" "$RESOLVED/session.meta" 2>/dev/null || rm -f "$tmp" 2>/dev/null
    fi
    touch_slug "$RESOLVED"
    printf '%s\n' "$RESOLVED"
    return 0
  fi
  if [ "$CREATE" -eq 1 ]; then
    compact="$(stamp_compact)" || exit 2
    d="$SESSIONS/$compact-$SID8"
    mkdir -p "$d" || die2 "não consegui criar $d"
    if [ ! -f "$d/session.meta" ]; then
      iso="$TS"
      [ -n "$iso" ] || iso="$(TZ=America/Sao_Paulo date +%Y-%m-%dT%H:%M:%S%z)"
      {
        printf 'sessao: %s\n' "$SID"
        printf 'iniciada: %s\n' "$iso"
        printf 'estado: ativa\n'
        printf 'slugs:\n'
      } > "$d/session.meta" || die2 "não consegui escrever $d/session.meta"
    fi
    touch_slug "$d"
    printf '%s\n' "$d"
    return 0
  fi
  printf '\n'
}

case "$ACTION" in
  dir)
    home="$(session_home)" || exit 2
    if [ -n "$home" ]; then
      printf '%s\n' "$home"
    else
      [ "$CREATE" -eq 1 ] && { mkdir -p "$LEGACY" || die2 "não consegui criar $LEGACY"; }
      printf '%s\n' "$LEGACY"
    fi
    exit 0 ;;

  ledger-dir)
    home="$(session_home)" || exit 2
    if [ -n "$home" ]; then
      d="$home/ledger"
    else
      d="$LEGACY/session-ledger"
    fi
    [ "$CREATE" -eq 1 ] && { mkdir -p "$d" || die2 "não consegui criar $d"; }
    printf '%s\n' "$d"
    exit 0 ;;

  window-log)
    home="$(session_home)" || exit 2
    if [ -n "$home" ]; then
      printf '%s\n' "$home/window.log"
    else
      [ "$CREATE" -eq 1 ] && { mkdir -p "$LEGACY" || die2 "não consegui criar $LEGACY"; }
      printf '%s\n' "$LEGACY/session-window.log"
    fi
    exit 0 ;;

  show)
    [ -n "$SID" ] || exit 0
    resolve_dir
    [ -n "$RESOLVED" ] && [ -f "$RESOLVED/session.meta" ] && cat "$RESOLVED/session.meta"
    exit 0 ;;

  latest-for)
    RESOLVED=""
    [ -n "$SID" ] && resolve_dir
    last=""
    for d in "$SESSIONS"/*; do
      [ -d "$d" ] || continue
      [ "$d" = "${RESOLVED:-}" ] && continue
      linha="$(sed -n 's/^slugs:[ 	]*//p' "$d/session.meta" 2>/dev/null | sed -n 1p)"
      for s in $linha; do
        [ "$s" = "$ARG_SLUG" ] && { last="$d"; break; }
      done
    done
    [ -n "$last" ] && printf '%s\n' "$last"
    exit 0 ;;

  memo-find)
    if [ -n "$SID" ]; then
      RESOLVED=""; resolve_dir
      if [ -n "$RESOLVED" ] && [ -f "$RESOLVED/exploration-$ARG_SLUG.md" ]; then
        printf '%s\n' "$RESOLVED/exploration-$ARG_SLUG.md"
        [ "$ALL" -eq 0 ] && exit 0
      fi
      # casas anteriores, mais recente primeiro (prepend inverte a ordem do glob)
      set --
      for d in "$SESSIONS"/*; do
        [ -d "$d" ] || continue
        [ "$d" = "${RESOLVED:-}" ] && continue
        [ -f "$d/exploration-$ARG_SLUG.md" ] || continue
        set -- "$d" "$@"
      done
      for d in "$@"; do
        printf '%s\n' "$d/exploration-$ARG_SLUG.md"
        [ "$ALL" -eq 0 ] && exit 0
      done
    fi
    [ -f "$LEGACY/exploration-$ARG_SLUG.md" ] && printf '%s\n' "$LEGACY/exploration-$ARG_SLUG.md"
    exit 0 ;;

  adopt-memo)
    if [ -z "$SID" ]; then
      mkdir -p "$LEGACY" || die2 "não consegui criar $LEGACY"
      printf '%s\n' "$LEGACY/exploration-$ARG_SLUG.md"
      exit 0
    fi
    CREATE=1; SLUG="$ARG_SLUG"
    home="$(session_home)" || exit 2
    alvo="$home/exploration-$ARG_SLUG.md"
    if [ -f "$alvo" ]; then
      printf '%s\n' "$alvo"
      exit 0
    fi
    # herdar da cadeia: casas anteriores (mais recente primeiro), depois o legado
    origem=""; origem_id=""
    set --
    for d in "$SESSIONS"/*; do
      [ -d "$d" ] || continue
      [ "$d" = "$home" ] && continue
      [ -f "$d/exploration-$ARG_SLUG.md" ] || continue
      set -- "$d" "$@"
    done
    for d in "$@"; do
      origem="$d/exploration-$ARG_SLUG.md"
      origem_id="$(sed -n 's/^sessao:[ 	]*//p' "$d/session.meta" 2>/dev/null | sed -n 1p)"
      [ -n "$origem_id" ] || origem_id="desconhecida"
      break
    done
    if [ -z "$origem" ] && [ -f "$LEGACY/exploration-$ARG_SLUG.md" ]; then
      origem="$LEGACY/exploration-$ARG_SLUG.md"; origem_id="legado"
    fi
    if [ -n "$origem" ]; then
      cp "$origem" "$alvo" 2>/dev/null || die2 "não consegui copiar $origem"
      meta="$home/session.meta"
      # a primeira herança fica registrada; adoções posteriores não a sobrescrevem
      if [ -f "$meta" ] && ! grep -q '^anterior:' "$meta" 2>/dev/null; then
        printf 'anterior: %s\n' "$origem_id" >> "$meta"
      fi
    fi
    printf '%s\n' "$alvo"
    exit 0 ;;

  session-key)
    home="$(session_home)" || exit 2
    [ -n "$home" ] && basename "$home"
    exit 0 ;;

  mark-reported)
    # --dir <casa> (4.403): marca OUTRA casa — a cujo ledger o /keelson:report consumiu numa
    # sessão nova (continue.md item 3); sem --dir, a casa corrente (sem casa → no-op)
    if [ -n "$DIR" ]; then
      # relativo é relativo à raiz do repo (o report escreve `thoughts/local/sessions/…`)
      case "$DIR" in /*) ;; *) DIR="$ROOT/${DIR#./}" ;; esac
      DIR="${DIR%/}"
      case "$DIR" in "$SESSIONS"/*) ;; *) die2 "--dir precisa ser uma casa em $SESSIONS" ;; esac
      [ -d "$DIR" ] || die2 "--dir: casa inexistente: $DIR"
      RESOLVED="$DIR"
    else
      [ -n "$SID" ] || exit 0
      RESOLVED=""; resolve_dir
      [ -n "$RESOLVED" ] || exit 0
    fi
    meta="$RESOLVED/session.meta"
    [ -f "$meta" ] || exit 0
    iso="$TS"
    [ -n "$iso" ] || iso="$(TZ=America/Sao_Paulo date +%Y-%m-%dT%H:%M:%S%z)"
    tmp="$meta.tmp.$$"
    sed 's/^estado:.*/estado: reportada/' "$meta" > "$tmp" 2>/dev/null || { rm -f "$tmp" 2>/dev/null; exit 0; }
    if grep -q '^reportada_em:' "$tmp" 2>/dev/null; then
      sed "s/^reportada_em:.*/reportada_em: $iso/" "$tmp" > "$tmp.2" 2>/dev/null && mv "$tmp.2" "$tmp" 2>/dev/null || rm -f "$tmp.2" 2>/dev/null
    else
      printf 'reportada_em: %s\n' "$iso" >> "$tmp"
    fi
    mv "$tmp" "$meta" 2>/dev/null || rm -f "$tmp" 2>/dev/null
    exit 0 ;;

  gc)
    hoje="$TS"
    if [ -n "$hoje" ]; then
      hoje="$(printf '%s' "$hoje" | sed 's/[^0-9]//g' | cut -c1-8)"
    else
      hoje="$(date +%Y%m%d)"
    fi
    case "$hoje" in
      [0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]) ;;
      *) die2 "timestamp ilegível para o gc: $TS" ;;
    esac
    # dia juliano em awk POSIX — idade sem depender de date -d/-j (BSD × GNU)
    jdn() {
      printf '%s\n' "$1" | awk '{
        y = substr($0,1,4)+0; m = substr($0,5,2)+0; d = substr($0,7,2)+0
        a = int((14-m)/12); yy = y+4800-a; mm = m+12*a-3
        print d + int((153*mm+2)/5) + 365*yy + int(yy/4) - int(yy/100) + int(yy/400) - 32045
      }'
    }
    j_hoje="$(jdn "$hoje")"
    # espelho do screen-verify (4.330): artifactsDir e docsRoot vêm da ficha; o
    # resolvedor degrada declarado — ficha ilegível avisa e não varre espelho.
    FICHA="$(cd "$(dirname "$0")" && pwd)/ficha.sh"
    ARTDIR=""; DOCSROOT=""
    if [ -f "$FICHA" ] && [ -f "$ROOT/keelson.config.json" ]; then
      if sv="$(bash "$FICHA" "$ROOT" --screen-verify 2>/dev/null)"; then
        ARTDIR="$(printf '%s\n' "$sv" | sed -n 's/^artifactsDir=//p' | sed -n 1p)"
        DOCSROOT="$(bash "$FICHA" "$ROOT" --get docsRoot 2>/dev/null | sed -n 1p)"
      else
        printf 'aviso: ficha ilegível — espelho do screen-verify não varrido\n'
      fi
    fi
    espelho_handoff() { # $1 = chave; ecoa o 1º HANDOFF Pendente que a cita (vazio = nenhum)
      find "$ROOT/$DOCSROOT" -type f -name 'HANDOFF-*.md' 2>/dev/null | while IFS= read -r h; do
        grep -q '^status:[ 	]*Pendente' "$h" 2>/dev/null || continue
        grep -qF "$1" "$h" 2>/dev/null && { printf '%s\n' "$h"; break; }
      done
      return 0
    }
    gc_espelho_um() { # $1 = pasta do espelho · $2 = chave · $3 = rótulo da saída
      if [ -z "$DOCSROOT" ] || [ ! -d "$ROOT/$DOCSROOT" ]; then
        printf 'mantida: %s · HANDOFF não checável (docsRoot ilegível)\n' "$1"
        return 0
      fi
      h="$(espelho_handoff "$2")"
      if [ -n "$h" ]; then
        printf 'mantida: %s · citado em HANDOFF pendente (%s)\n' "$1" "$h"
        return 0
      fi
      achou=1
      if [ "$APPLY" -eq 1 ]; then
        rm -rf "$1" && printf 'removida: %s · %s\n' "$1" "$3"
      else
        printf 'elegivel: %s · %s\n' "$1" "$3"
      fi
      return 0
    }
    gc_espelho() { # $1 = chave da casa — as subpastas homônimas seguem a casa elegível
      [ -n "$ARTDIR" ] && [ -d "$ROOT/$ARTDIR" ] || return 0
      for e in "$ROOT/$ARTDIR"/*/"$1"; do
        [ -d "$e" ] || continue
        gc_espelho_um "$e" "$1" "espelho da casa $1"
      done
      return 0
    }
    # telemetria pendente (4.520): a casa cujo lote ou custo o `ledger.sh export` ainda
    # não levou para a referência git da telemetria não é removida. Uma consulta só, antes
    # do laço. EXP_ST: ok (EXP_PEND vale) · off (desligada na ficha, ou projeto sem git:
    # guarda não se aplica) · falha
    LEDGER="$(cd "$(dirname "$0")" && pwd)/ledger.sh"
    TREF="$(cd "$(dirname "$0")" && pwd)/telemetry-ref.sh"
    EXP_PEND=""; EXP_ST="falha"
    # gravada na referência e ainda não enviada ao remoto (4.526): a cópia local do git é
    # a única fora da casa — com remoto configurado, a casa espera o envio
    TEL_ENV=""
    [ ! -f "$TREF" ] || TEL_ENV="$(bash "$TREF" "$ROOT" estado 2>/dev/null | awk -F'\t' '$1 == "enviado" { print $2 }')" || TEL_ENV=""
    liga="$(bash "$FICHA" "$ROOT" --get telemetry.export --default true 2>/dev/null)" || liga="true"
    if [ "$liga" = "false" ] || [ "$TEL_ENV" = "sem-git" ]; then
      EXP_ST="off"
    elif [ -f "$LEDGER" ] && EXP_PEND="$(bash "$LEDGER" "$ROOT" export --pendentes 2>/dev/null)"; then
      EXP_ST="ok"
    fi
    achou=0
    for d in "$SESSIONS"/*; do
      [ -d "$d" ] || continue
      meta="$d/session.meta"
      [ -f "$meta" ] || continue
      # `ativa` jamais é candidata (pode ser sessão viva) — nem aparece na saída
      grep -qx 'estado: reportada' "$meta" 2>/dev/null || continue
      # pendência segura a casa: evento ativo no ledger, run em andamento
      pend=""
      for f in "$d/ledger"/*.md; do
        [ -f "$f" ] && { pend="ledger com evento ativo"; break; }
      done
      if [ -z "$pend" ]; then
        for f in "$d"/run-state-*.md; do
          [ -f "$f" ] || continue
          grep -q '^status: em_andamento' "$f" 2>/dev/null && { pend="run-state em_andamento"; break; }
        done
      fi
      if [ -n "$pend" ]; then
        printf 'mantida: %s · %s\n' "$d" "$pend"
        continue
      fi
      # idade: reportada_em preferido; sem a linha, a criação do nome (declarado)
      rep="$(sed -n 's/^reportada_em:[ 	]*//p' "$meta" 2>/dev/null | sed -n 1p)"
      data="$(printf '%s' "$rep" | sed 's/[^0-9]//g' | cut -c1-8)"
      quando="reportada"
      case "$data" in
        [0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]) ;;
        *) data="$(basename "$d" | cut -c1-8)"; quando="criada (sem reportada_em)" ;;
      esac
      case "$data" in
        [0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]) ;;
        *) printf 'mantida: %s · data ilegível\n' "$d"; continue ;;
      esac
      idade=$((j_hoje - $(jdn "$data")))
      if [ "$idade" -lt "$DAYS" ]; then
        printf 'mantida: %s · %s há %s dia(s) (limiar %s)\n' "$d" "$quando" "$idade" "$DAYS"
        continue
      fi
      chave="$(basename "$d")"
      if [ "$EXP_ST" = "ok" ]; then
        npend="$(printf '%s\n' "$EXP_PEND" | awk -F'\t' -v c="$chave" '($1 == "lote" || $1 == "custo") && $2 == c { n++ } END { print n + 0 }')"
        if [ "$npend" -gt 0 ]; then
          printf 'mantida: %s · telemetria não exportada (%s pendente(s) — ledger.sh <raiz> export --all)\n' "$d" "$npend"
          continue
        fi
        if [ "$TEL_ENV" = "nao" ]; then
          tem_lote=0
          for l in "$d/ledger"/reported-*/; do
            [ -d "$l" ] && { tem_lote=1; break; }
          done
          if [ "$tem_lote" = 1 ]; then
            printf 'mantida: %s · telemetria gravada e ainda não enviada ao remoto (ledger.sh <raiz> export --all)\n' "$d"
            continue
          fi
        fi
      elif [ "$EXP_ST" = "falha" ]; then
        tem_lote=0
        for l in "$d/ledger"/reported-*/; do
          [ -d "$l" ] && { tem_lote=1; break; }
        done
        if [ "$tem_lote" = 1 ]; then
          printf 'mantida: %s · telemetria não checável (ledger.sh export --pendentes falhou)\n' "$d"
          continue
        fi
      fi
      achou=1
      if [ "$APPLY" -eq 1 ]; then
        rm -rf "$d" && printf 'removida: %s · %s há %s dia(s)\n' "$d" "$quando" "$idade"
      else
        printf 'elegivel: %s · %s há %s dia(s)\n' "$d" "$quando" "$idade"
      fi
      gc_espelho "$chave"
    done
    # sobras do ledger LEGADO: reported-*/ já consumidos por report, idade pelo nome
    for d in "$LEGACY/session-ledger"/reported-*; do
      [ -d "$d" ] || continue
      data="$(basename "$d" | sed 's/^reported-//' | cut -c1-8)"
      case "$data" in
        [0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]) ;;
        *) continue ;;
      esac
      idade=$((j_hoje - $(jdn "$data")))
      [ "$idade" -ge "$DAYS" ] || continue
      achou=1
      if [ "$APPLY" -eq 1 ]; then
        rm -rf "$d" && printf 'removida: %s · arquivado há %s dia(s)\n' "$d" "$idade"
      else
        printf 'elegivel: %s · arquivado há %s dia(s)\n' "$d" "$idade"
      fi
    done
    # espelhos órfãos: subpasta com cara de chave de sessão cuja casa já se foi —
    # idade pela criação no nome, mesma guarda de HANDOFF (casa existente já
    # arrastou — ou segurou — o espelho no loop acima).
    if [ -n "$ARTDIR" ] && [ -d "$ROOT/$ARTDIR" ]; then
      for e in "$ROOT/$ARTDIR"/*/[0-9]*; do
        [ -d "$e" ] || continue
        chave="$(basename "$e")"
        case "$chave" in
          [0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]-[0-9][0-9][0-9][0-9][0-9][0-9]-*) ;;
          *) continue ;;
        esac
        [ -d "$SESSIONS/$chave" ] && continue
        data="$(printf '%s' "$chave" | cut -c1-8)"
        idade=$((j_hoje - $(jdn "$data")))
        [ "$idade" -ge "$DAYS" ] || continue
        gc_espelho_um "$e" "$chave" "espelho órfão (sem casa) há $idade dia(s)"
      done
    fi
    [ "$achou" = 0 ] && echo "gc: nada a limpar."
    exit 0 ;;

  *) die2 "ação desconhecida: $ACTION (use dir, ledger-dir, window-log, show, latest-for, memo-find, adopt-memo, mark-reported, session-key ou gc)" ;;
esac
