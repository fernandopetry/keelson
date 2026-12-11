#!/usr/bin/env bash
# telemetry-ref.sh — dono da referência git da telemetria (decisão 4.526).
#
# A telemetria do ledger mora numa referência própria do repositório,
# `refs/keelson/telemetry`: um histórico separado do código, gravado sem tocar o
# índice nem a árvore de trabalho e enviado ao remoto sem depender de commit humano.
# Nada aparece em <docsRoot>/ — guarda do projeto que varre a documentação não vê
# os arquivos, merge/squash/rebase do código não os tocam, e o leitor de qualquer
# clone os recebe buscando a referência. Formato dos arquivos:
# docs/_meta/conventions/state-contract.md §6.
#
# Uso:
#   telemetry-ref.sh <raiz> sync [--sem-rede] [--se-antigo <min>]
#       o ciclo inteiro: busca a referência do remoto, une com a local, importa a
#       telemetria que algum branch ainda carrega em <docsRoot>/_meta/telemetry/,
#       exporta o ledger desta máquina (`ledger.sh export --all --ativos`), grava o
#       commit e envia. É o que o hook de sessão e os fechos chamam. Falha de rede
#       nunca é erro: o commit fica local e a próxima execução envia.
#       `telemetry.export: false` na ficha: nada é exportado; a troca de estado da
#       chave (desligou / religou) é gravada e enviada UMA vez, com quem e quando.
#       `telemetry.exportTexts: false` (4.539): exporta tudo menos os textos sob chave
#       (dono: `ledger.sh export`); a troca para `sem-texto` é registrada do mesmo jeito.
#       --se-antigo N: não faz nada se a última execução completa foi há menos de N minutos.
#   telemetry-ref.sh <raiz> busca
#       só a busca: `refs/keelson/telemetry` do remoto → `refs/keelson/telemetry-origin`.
#       É o ato do LEITOR (painel, outro clone): `state.sh` e `materializa` nunca
#       tocam a rede.
#   telemetry-ref.sh <raiz> materializa --out <dir>
#       escreve em <dir> os arquivos da referência (união da local com a buscada)
#       e ecoa a pasta que tem os arquivos DESTE projeto. Sem rede, sem trava.
#   telemetry-ref.sh <raiz> estado
#       fatos em TSV: `ref` · `local <sha|->` · `origem <sha|->` · `remoto <nome|->` ·
#       `enviado sim|nao|sem-remoto|sem-ref` · `legado <N>` (arquivos de telemetria
#       ainda rastreados na árvore).
#   telemetry-ref.sh <raiz> retira
#       tira do índice e do disco os arquivos de <docsRoot>/_meta/telemetry/ que a
#       referência já carrega; quem chama commita a remoção. Nunca commita.
#
# Projeto em subpasta de um repositório: os arquivos ficam na mesma subpasta dentro
# da referência — dois projetos no mesmo repositório não se misturam.
#
# Exit: 0 sempre que a degradação é declarada (sem git, sem rede, ficha ilegível,
# outra execução em curso) · 2 uso incorreto. Bash 3.2-compatível.

set -u
# git herdado de contexto de hook aponta para OUTRO repo — neutralizar antes de qualquer git
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_PREFIX
LC_ALL=C
export LC_ALL

REF="refs/keelson/telemetry"
TRK="refs/keelson/telemetry-origin"
PRAZO_BUSCA="${KEELSON_TELEMETRY_PRAZO_BUSCA:-20}"
PRAZO_ENVIO="${KEELSON_TELEMETRY_PRAZO_ENVIO:-40}"

die2() { echo "ERRO: $*" >&2; exit 2; }
usage() { sed -n '2,/^# Exit:/p' "$0" | sed 's/^# \{0,1\}//'; }

ROOT="${1:-}"
[ -n "$ROOT" ] || { usage >&2; exit 2; }
case "$ROOT" in -h|--help) usage; exit 0 ;; esac
[ -d "$ROOT" ] || die2 "raiz não existe: $ROOT"
ROOT="$(cd "$ROOT" && pwd)"
shift
ACTION="${1:-}"
[ -n "$ACTION" ] || { usage >&2; exit 2; }
shift

HERE="$(cd "$(dirname "$0")" && pwd)"
FICHA="$HERE/ficha.sh"
LEDGER="$HERE/ledger.sh"

g() { git -C "$ROOT" "$@"; }

# repositório git: sem ele não há referência — degradação declarada, nunca erro
if ! g rev-parse --git-dir >/dev/null 2>&1; then
  case "$ACTION" in
    estado) printf 'ref\t%s\nlocal\t-\norigem\t-\nremoto\t-\nenviado\tsem-git\nlegado\t0\n' "$REF"; exit 0 ;;
    materializa)
      OUTD=""
      while [ $# -gt 0 ]; do case "$1" in --out) shift; OUTD="${1:-}" ;; esac; shift; done
      [ -n "$OUTD" ] || die2 "materializa exige --out <dir>."
      mkdir -p "$OUTD" || die2 "não consegui criar $OUTD"
      (cd "$OUTD" && pwd); exit 0 ;;
    sync|busca|retira) echo "telemetria: $ROOT não é um repositório git — os eventos ficam no ledger local."; exit 0 ;;
    *) die2 "ação desconhecida: $ACTION (use sync, busca, materializa, estado ou retira)" ;;
  esac
fi

COMMON="$(g rev-parse --git-common-dir 2>/dev/null)" || COMMON=""
case "$COMMON" in /*) ;; *) COMMON="$(cd "$ROOT" && cd "$COMMON" 2>/dev/null && pwd)" ;; esac
[ -n "$COMMON" ] && [ -d "$COMMON" ] || die2 "não consegui localizar o diretório git de $ROOT"
PREFIX="$(g rev-parse --show-prefix 2>/dev/null)" || PREFIX=""
CACHE="$COMMON/keelson-telemetry"
STAGE="$CACHE/stage"
IDX="$CACHE/index"

# git sobre uma árvore de trabalho PRÓPRIA (nunca a do projeto), com índice próprio; as
# configurações que mudariam o conteúdo gravado (filtros, fim de linha, checkout esparso)
# ficam fora
gw() { # $1 = índice · $2 = árvore de trabalho · resto = comando git
  _i="$1"; _w="$2"; shift 2
  GIT_INDEX_FILE="$_i" git --git-dir="$COMMON" --work-tree="$_w" \
    -c core.sparseCheckout=false -c core.autocrlf=false -c core.safecrlf=false \
    -c core.attributesFile=/dev/null -c core.excludesFile=/dev/null \
    -c core.fsmonitor=false -c core.untrackedCache=false "$@"
}
sha() { g rev-parse -q --verify "$1^{commit}" 2>/dev/null || true; }

# comando com prazo: devolve o exit do comando, ou 143 se o prazo o matou
prazo() { # $1 = segundos · resto = comando
  _s="$1"; shift
  "$@" &
  _p=$!
  ( sleep "$_s"; kill -TERM "$_p" 2>/dev/null ) >/dev/null 2>&1 &
  _w=$!
  wait "$_p" 2>/dev/null; _rc=$?
  kill -TERM "$_w" 2>/dev/null; wait "$_w" 2>/dev/null
  return "$_rc"
}
# git de rede: nunca pergunta senha, nunca abre janela, nunca espera para sempre
# shellcheck disable=SC2329
rede() {
  _ssh="${GIT_SSH_COMMAND:-}"
  [ -n "$_ssh" ] || _ssh="$(g config --get core.sshCommand 2>/dev/null)" || _ssh=""
  [ -n "$_ssh" ] || _ssh="ssh"
  GIT_TERMINAL_PROMPT=0 GIT_ASKPASS=true SSH_ASKPASS=true GCM_INTERACTIVE=never \
    GIT_SSH_COMMAND="$_ssh -o BatchMode=yes -o ConnectTimeout=10" git -C "$ROOT" "$@"
}
# remoto: origin; senão o do branch corrente; senão o único que existir
remoto() {
  _rs="$(g remote 2>/dev/null)" || _rs=""
  [ -n "$_rs" ] || return 0
  if printf '%s\n' "$_rs" | grep -qx origin; then echo origin; return 0; fi
  _b="$(g symbolic-ref -q --short HEAD 2>/dev/null)" || _b=""
  if [ -n "$_b" ]; then
    _r="$(g config --get "branch.$_b.remote" 2>/dev/null)" || _r=""
    if [ -n "$_r" ] && printf '%s\n' "$_rs" | grep -qx -- "$_r"; then echo "$_r"; return 0; fi
  fi
  [ "$(printf '%s\n' "$_rs" | wc -l | tr -d ' ')" = "1" ] && printf '%s\n' "$_rs"
  return 0
}
busca() { # $1 = remoto → 0 buscou (ou o remoto não tem a referência) · 1 falhou
  _err="$(prazo "$PRAZO_BUSCA" rede fetch --quiet --no-tags --no-recurse-submodules "$1" "+$REF:$TRK" 2>&1)" && return 0
  case "$_err" in *"couldn't find remote ref"*|*"não foi possível encontrar a referência remota"*) return 0 ;; esac
  # mensagem traduzida que não conheço: o remoto responde e não lista a referência?
  if prazo "$PRAZO_BUSCA" rede ls-remote --exit-code "$1" "$REF" >/dev/null 2>&1; then return 1; fi
  [ $? -eq 2 ] && return 0
  return 1
}

# união de três árvores (base comum, buscada, local) num índice novo → ecoa a árvore.
# Arquivo é de uma sessão; quem o mudou desde a base ganha, quem o apagou apaga, e no
# empate o local prevalece. Sem base, é a união simples.
uniao() { # $1 = commit buscado (ou vazio) · $2 = commit local (ou vazio)
  _t="$1"; _l="$2"; _b=""
  [ -z "$_t" ] || [ -z "$_l" ] || _b="$(g merge-base "$_t" "$_l" 2>/dev/null)" || _b=""
  _ui="$CACHE/uniao.index.$$"
  rm -f "$_ui"
  {
    [ -z "$_b" ] || g ls-tree -r --full-tree "$_b" | sed 's/^/B	/'
    [ -z "$_t" ] || g ls-tree -r --full-tree "$_t" | sed 's/^/T	/'
    [ -z "$_l" ] || g ls-tree -r --full-tree "$_l" | sed 's/^/L	/'
  } | awk -F'\t' '
    { ent[$1, $3] = $2; if (!($3 in visto)) { visto[$3] = 1; ordem[++n] = $3 } }
    END {
      for (i = 1; i <= n; i++) {
        p = ordem[i]; b = ent["B", p]; t = ent["T", p]; l = ent["L", p]; fica = ""
        if (l != "" && t != "") { if (l == t) fica = l; else if (t == b) fica = l; else if (l == b) fica = t; else fica = l }
        else if (l != "") { if (b == "" || b != l) fica = l }
        else if (t != "") { if (b == "" || b != t) fica = t }
        if (fica != "") printf "%s\t%s\n", fica, p
      }
    }' | GIT_INDEX_FILE="$_ui" git --git-dir="$COMMON" update-index --index-info || { rm -f "$_ui"; return 1; }
  GIT_INDEX_FILE="$_ui" git --git-dir="$COMMON" write-tree 2>/dev/null; _rc=$?
  rm -f "$_ui"
  return "$_rc"
}
vazia() { git --git-dir="$COMMON" hash-object -t tree -w /dev/null 2>/dev/null; }

case "$ACTION" in
  estado)
    l="$(sha "$REF")"; t="$(sha "$TRK")"; r="$(remoto)"
    printf 'ref\t%s\n' "$REF"
    printf 'local\t%s\n' "${l:--}"
    printf 'origem\t%s\n' "${t:--}"
    printf 'remoto\t%s\n' "${r:--}"
    if [ -z "$l" ] && [ -z "$t" ]; then env="sem-ref"
    elif [ -z "$r" ]; then env="sem-remoto"
    elif [ -z "$l" ]; then env="sim"
    elif [ -n "$t" ] && g merge-base --is-ancestor "$l" "$t" 2>/dev/null; then env="sim"
    else env="nao"; fi
    printf 'enviado\t%s\n' "$env"
    droot="$(bash "$FICHA" "$ROOT" --get docsRoot --default docs 2>/dev/null)" || droot="docs"
    [ -n "$droot" ] || droot="docs"
    case "$droot" in /*) nleg=0 ;; *) nleg="$(g ls-files -- "$droot/_meta/telemetry" 2>/dev/null | grep -c '\.tsv$')" ;; esac
    printf 'legado\t%s\n' "${nleg:-0}"
    exit 0 ;;

  busca)
    r="$(remoto)"
    [ -n "$r" ] || { echo "telemetria: sem remoto configurado — nada a buscar."; exit 0; }
    if busca "$r"; then
      t="$(sha "$TRK")"
      if [ -n "$t" ]; then echo "telemetria: referência buscada de $r ($t)."; else echo "telemetria: $r ainda não tem a referência."; fi
    else
      echo "telemetria: AVISO — a busca em $r falhou ou passou do prazo; segue o que já estava aqui." >&2
    fi
    exit 0 ;;

  materializa)
    OUTD=""
    while [ $# -gt 0 ]; do
      case "$1" in
        --out) shift; [ $# -gt 0 ] || die2 "--out exige um diretório."; OUTD="$1" ;;
        *) die2 "opção desconhecida: $1" ;;
      esac
      shift
    done
    [ -n "$OUTD" ] || die2 "materializa exige --out <dir>."
    mkdir -p "$OUTD" || die2 "não consegui criar $OUTD"
    OUTD="$(cd "$OUTD" && pwd)"
    mkdir -p "$CACHE" 2>/dev/null || true
    l="$(sha "$REF")"; t="$(sha "$TRK")"
    if [ -n "$l" ] || [ -n "$t" ]; then
      if [ -d "$CACHE" ] && tree="$(uniao "$t" "$l")" && [ -n "$tree" ]; then :; else tree="${l:-$t}^{tree}"; fi
      mi="$OUTD/.keelson-index.$$"
      gw "$mi" "$OUTD" read-tree "$tree" 2>/dev/null && gw "$mi" "$OUTD" checkout-index -a -f 2>/dev/null \
        || echo "telemetria: AVISO — não consegui ler a referência; a pasta sai vazia." >&2
      rm -f "$mi" "$mi.lock"
    fi
    mkdir -p "$OUTD/$PREFIX" 2>/dev/null
    (cd "$OUTD/$PREFIX" && pwd)
    exit 0 ;;

  retira)
    droot="$(bash "$FICHA" "$ROOT" --get docsRoot --default docs 2>/dev/null)" || droot="docs"
    [ -n "$droot" ] || droot="docs"
    case "$droot" in /*) echo "telemetria: docsRoot absoluto — nada rastreado a retirar."; exit 0 ;; esac
    l="$(sha "$REF")"
    [ -n "$l" ] || { echo "telemetria: referência ainda não existe — nada retirado."; exit 0; }
    if [ -z "$PREFIX" ]; then naref="$(git --git-dir="$COMMON" ls-tree --name-only "$l" 2>/dev/null)"
    else naref="$(git --git-dir="$COMMON" ls-tree --name-only "$l:${PREFIX%/}" 2>/dev/null)"; fi
    n=0
    for f in $(g ls-files -- "$droot/_meta/telemetry" 2>/dev/null | grep '\.tsv$'); do
      b="${f##*/}"
      printf '%s\n' "$naref" | grep -Fxq -- "$b" || continue
      g rm -q --cached -- "$f" 2>/dev/null || continue
      rm -f "$ROOT/$f"
      n=$((n + 1))
    done
    rmdir "$ROOT/$droot/_meta/telemetry" 2>/dev/null && rmdir "$ROOT/$droot/_meta" 2>/dev/null
    if [ "$n" -gt 0 ]; then
      printf 'telemetria: %d arquivo(s) retirado(s) de %s/_meta/telemetry — a referência já os carrega; commite a remoção.\n' "$n" "$droot"
    else
      echo "telemetria: nada a retirar da árvore."
    fi
    exit 0 ;;

  sync) ;;
  *) die2 "ação desconhecida: $ACTION (use sync, busca, materializa, estado ou retira)" ;;
esac

# ───────────────────────────── sync ─────────────────────────────
REDE=1; ANTIGO=""
while [ $# -gt 0 ]; do
  case "$1" in
    --sem-rede) REDE=0 ;;
    --se-antigo) shift; case "${1:-}" in ''|*[!0-9]*|0) die2 "--se-antigo exige minutos (inteiro >= 1)." ;; esac; ANTIGO="$1" ;;
    *) die2 "opção desconhecida: $1" ;;
  esac
  shift
done

# ficha ilegível não é "ligado": sem conseguir ler a chave de desligar, não exporta
# (projeto sem ficha segue o padrão: ligada)
if [ -f "$ROOT/keelson.config.json" ]; then
  liga="$(bash "$FICHA" "$ROOT" --get telemetry.export --default true 2>/dev/null)" \
    || { echo "telemetria: ficha ilegível — nada exportado nesta execução."; exit 0; }
else
  liga="true"
fi
if [ "$liga" = "false" ]; then ATUAL="desligada"; else ATUAL="ligada"; fi
# textos sob chave (4.539): terceiro estado — exporta, sem os textos
if [ "$ATUAL" = "ligada" ] && [ -f "$ROOT/keelson.config.json" ]; then
  tx="$(bash "$FICHA" "$ROOT" --get telemetry.exportTexts --default true 2>/dev/null)" || tx="true"
  [ "$tx" != "false" ] || ATUAL="sem-texto"
fi

mkdir -p "$CACHE" || die2 "não consegui criar $CACHE"
# --se-antigo N: só roda se a última sincronização completa foi há N minutos ou mais
if [ -n "$ANTIGO" ] && [ -n "$(find "$CACHE/ultimo-sync" -mmin "-$ANTIGO" 2>/dev/null)" ]; then exit 0; fi
# uma execução por vez por repositório; trava de execução morta (10+ min) é tomada
LOCK="$CACHE/lock"
if ! mkdir "$LOCK" 2>/dev/null; then
  if [ -n "$(find "$LOCK" -maxdepth 0 -mmin +10 2>/dev/null)" ]; then
    rmdir "$LOCK" 2>/dev/null; mkdir "$LOCK" 2>/dev/null || { echo "telemetria: outra execução em curso — esta não fez nada."; exit 0; }
  else
    echo "telemetria: outra execução em curso — esta não fez nada."; exit 0
  fi
fi
trap 'rmdir "$LOCK" 2>/dev/null; rm -f "$CACHE"/uniao.index.* 2>/dev/null' EXIT
trap 'exit 1' INT TERM

MEM="$(sed -n 1p "$CACHE/chave.estado" 2>/dev/null)" || MEM=""
MARCA=0
if [ "$ATUAL" != "ligada" ] && [ "$MEM" != "$ATUAL" ]; then MARCA=1; fi
if [ "$ATUAL" = "ligada" ] && [ -n "$MEM" ] && [ "$MEM" != "ligada" ]; then MARCA=1; fi
if [ "$ATUAL" = "desligada" ] && [ "$MARCA" -eq 0 ]; then
  echo "telemetria: desligada na ficha (telemetry.export: false) — nada exportado."
  exit 0
fi

R="$(remoto)"
[ "$REDE" -eq 1 ] || R=""
buscou=1
if [ -n "$R" ]; then busca "$R" || buscou=0; fi

droot="$(bash "$FICHA" "$ROOT" --get docsRoot --default docs 2>/dev/null)" || droot="docs"
[ -n "$droot" ] || droot="docs"
case "$droot" in /*) LEG="" ;; *) LEG="$droot/_meta/telemetry" ;; esac

L="$(sha "$REF")"; T="$(sha "$TRK")"
BASE="$(uniao "$T" "$L")" || BASE=""
[ -n "$BASE" ] || BASE="$(vazia)"
[ -n "$BASE" ] || { echo "telemetria: AVISO — não consegui montar a árvore da referência; nada gravado." >&2; exit 0; }

# telemetria que algum branch ainda carrega na árvore (versões anteriores a gravavam em
# <docsRoot>/_meta/telemetry/): entra na referência pelo conteúdo do git, sem sobrescrever
# o que já está lá. Ponta de branch já varrida não é lida de novo.
VISTOS="$CACHE/legado.vistos"
novas_pontas=""
if [ "$ATUAL" != "desligada" ] && [ -n "$LEG" ]; then
  rm -f "$IDX"
  GIT_INDEX_FILE="$IDX" git --git-dir="$COMMON" read-tree "$BASE" 2>/dev/null
  { g for-each-ref --format='%(objectname)' refs/heads refs/remotes 2>/dev/null; g rev-parse -q --verify HEAD 2>/dev/null; } \
    | sort -u > "$CACHE/legado.pontas.$$"
  [ -f "$VISTOS" ] || : > "$VISTOS"
  novas_pontas="$(grep -Fxv -f "$VISTOS" "$CACHE/legado.pontas.$$" 2>/dev/null)" || novas_pontas=""
  GIT_INDEX_FILE="$IDX" git --git-dir="$COMMON" ls-files > "$CACHE/legado.tem.$$" 2>/dev/null
  for p in $novas_pontas; do
    g ls-tree "$p" -- "$LEG/" 2>/dev/null
  done | awk -F'\t' -v pre="$PREFIX" -v tem="$CACHE/legado.tem.$$" '
    BEGIN { while ((getline l < tem) > 0) v[l] = 1 }
    $1 !~ / blob / { next }
    { b = $2; sub(/.*\//, "", b) }
    b !~ /\.tsv$/ || b ~ /--ativos\.tsv$/ { next }
    !((pre b) in v) { v[pre b] = 1; printf "%s\t%s%s\n", $1, pre, b }' > "$CACHE/legado.entradas.$$"
  if [ -s "$CACHE/legado.entradas.$$" ]; then
    GIT_INDEX_FILE="$IDX" git --git-dir="$COMMON" update-index --index-info < "$CACHE/legado.entradas.$$" 2>/dev/null
    nb="$(GIT_INDEX_FILE="$IDX" git --git-dir="$COMMON" write-tree 2>/dev/null)" && [ -n "$nb" ] && BASE="$nb"
  fi
  rm -f "$CACHE/legado.pontas.$$"
  rm -f "$CACHE/legado.entradas.$$" "$CACHE/legado.tem.$$"
fi

# a árvore de montagem passa a ser exatamente BASE (sobra de execução interrompida sai)
mkdir -p "$STAGE" || die2 "não consegui criar $STAGE"
rm -f "$IDX"
gw "$IDX" "$STAGE" read-tree --reset -u "$BASE" 2>/dev/null \
  || { echo "telemetria: AVISO — não consegui preparar a árvore de montagem; nada gravado." >&2; exit 0; }
gw "$IDX" "$STAGE" clean -fdqx 2>/dev/null
PDIR="$STAGE/$PREFIX"
PDIR="${PDIR%/}"
mkdir -p "$PDIR" || die2 "não consegui criar $PDIR"

n_antes="$(find "$PDIR" -maxdepth 1 -type f -name '*.tsv' 2>/dev/null | wc -l | tr -d ' ')"

soltos=""
if [ "$ATUAL" != "desligada" ]; then
  # arquivo solto que uma versão anterior deixou na árvore sem commit: entra pelo disco
  if [ -n "$LEG" ] && [ -d "$ROOT/$LEG" ]; then
    rastreados="$(g ls-files -- "$LEG" 2>/dev/null | sed 's|.*/||')"
    for f in "$ROOT/$LEG"/*.tsv; do
      [ -f "$f" ] || continue
      b="${f##*/}"
      case "$b" in *--ativos.tsv) continue ;; esac
      printf '%s\n' "$rastreados" | grep -Fxq -- "$b" && continue
      [ -f "$PDIR/$b" ] || cp "$f" "$PDIR/$b" 2>/dev/null || continue
      soltos="$soltos
$f"
    done
  fi
  bash "$LEDGER" "$ROOT" export --all --ativos --out "$PDIR" >/dev/null 2>"$CACHE/export.err" \
    || echo "telemetria: AVISO — ledger.sh export falhou: $(sed -n 1p "$CACHE/export.err" 2>/dev/null)" >&2
  rm -f "$CACHE/export.err"
  find "$PDIR" -maxdepth 1 -type f -name '*.tmp.*' -exec rm -f {} + 2>/dev/null
fi

# a chave mudou de estado: um marcador, com quem e quando (uma vez por mudança)
if [ "$MARCA" -eq 1 ]; then
  quem=""; mail=""; quando=""; commit=""; origem="local"
  if g ls-files --error-unmatch keelson.config.json >/dev/null 2>&1 && g diff --quiet HEAD -- keelson.config.json 2>/dev/null; then
    kre='"export"[[:space:]]*:[[:space:]]*false'
    if [ "$ATUAL" = "sem-texto" ] || { [ "$ATUAL" = "ligada" ] && [ "$MEM" = "sem-texto" ]; }; then kre='"exportTexts"[[:space:]]*:[[:space:]]*false'; fi
    c="$(g log -1 --format='%H%x09%an%x09%ae%x09%aI' -G"$kre" -- keelson.config.json 2>/dev/null)" || c=""
    if [ -n "$c" ]; then
      origem="commit"
      commit="$(printf '%s' "$c" | cut -f1)"; quem="$(printf '%s' "$c" | cut -f2)"
      mail="$(printf '%s' "$c" | cut -f3)"; quando="$(printf '%s' "$c" | cut -f4)"
    fi
  fi
  if [ "$origem" = "local" ]; then
    quem="$(g config --get user.name 2>/dev/null)" || quem=""
    [ -n "$quem" ] || quem="$(id -un 2>/dev/null)" || quem=""
    mail="$(g config --get user.email 2>/dev/null)" || mail=""
    quando="$(TZ=America/Sao_Paulo date +%Y-%m-%dT%H:%M:%S%z)"
    sufixo="$(printf '%s' "$quando" | sed 's/[-:]//g; s/T/-/; s/+.*$//' | cut -c1-15)-$(printf '%s' "$mail$quem" | cksum | cut -d' ' -f1)"
  else
    sufixo="$(printf '%s' "$commit" | cut -c1-12)"
  fi
  {
    printf '# keelson-telemetry-chave\t1\n'
    printf 'ts\testado\tquem\temail\torigem\tcommit\n'
    printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$quando" "$ATUAL" "$(printf '%s' "$quem" | tr '\t' ' ')" "$(printf '%s' "$mail" | tr '\t' ' ')" "$origem" "$commit"
  } > "$PDIR/chave--$ATUAL-$sufixo.chave.tsv"
fi

gw "$IDX" "$STAGE" add -A -f . 2>/dev/null
TREE="$(gw "$IDX" "$STAGE" write-tree 2>/dev/null)" || TREE=""
[ -n "$TREE" ] || { echo "telemetria: AVISO — não consegui gravar a árvore; nada gravado." >&2; exit 0; }

# commit com identidade fixa: máquina sem user.name/user.email também grava
grava() { # $1 = árvore · resto = pais
  _tr="$1"; shift
  _ps=""
  for _p in "$@"; do [ -n "$_p" ] && _ps="$_ps -p $_p"; done
  # shellcheck disable=SC2086
  GIT_AUTHOR_NAME=keelson GIT_AUTHOR_EMAIL=keelson@telemetry.invalid \
    GIT_COMMITTER_NAME=keelson GIT_COMMITTER_EMAIL=keelson@telemetry.invalid \
    git --git-dir="$COMMON" commit-tree --no-gpg-sign "$_tr" $_ps -m "telemetry" 2>/dev/null
}
gravou=0
atual_tree=""
[ -z "$L" ] || atual_tree="$(g rev-parse -q --verify "$L^{tree}" 2>/dev/null)"
if [ "$TREE" != "$atual_tree" ] && { [ -n "$L" ] || [ "$TREE" != "$(vazia)" ]; }; then
  pt=""
  if [ -n "$T" ] && { [ -z "$L" ] || ! g merge-base --is-ancestor "$T" "$L" 2>/dev/null; }; then pt="$T"; fi
  novo="$(grava "$TREE" "$L" "$pt")" || novo=""
  if [ -n "$novo" ] && g update-ref "$REF" "$novo" "${L:-0000000000000000000000000000000000000000}" 2>/dev/null; then
    L="$novo"; gravou=1
  else
    echo "telemetria: AVISO — a referência mudou durante a gravação; a próxima execução refaz." >&2
    exit 0
  fi
elif [ -n "$L" ] && [ -n "$T" ] && [ "$TREE" = "$atual_tree" ] && ! g merge-base --is-ancestor "$T" "$L" 2>/dev/null \
     && ! g merge-base --is-ancestor "$L" "$T" 2>/dev/null; then
  # histórias que divergiram com a mesma árvore: um commit de união para o envio avançar
  novo="$(grava "$TREE" "$L" "$T")" || novo=""
  [ -n "$novo" ] && g update-ref "$REF" "$novo" "$L" 2>/dev/null && L="$novo"
fi
[ -z "$novas_pontas" ] || printf '%s\n' "$novas_pontas" >> "$VISTOS"
[ "$MARCA" -eq 0 ] || printf '%s\n' "$ATUAL" > "$CACHE/chave.estado"
[ -n "$MEM" ] || [ "$MARCA" -eq 1 ] || printf '%s\n' "$ATUAL" > "$CACHE/chave.estado"

# o arquivo solto já está na referência com o mesmo conteúdo: sai da árvore do projeto
if [ -n "$soltos" ] && [ -n "$L" ]; then
  printf '%s\n' "$soltos" | while IFS= read -r f; do
    [ -n "$f" ] && [ -f "$f" ] || continue
    cmp -s "$f" "$PDIR/${f##*/}" && rm -f "$f"
  done
  rmdir "$ROOT/$LEG" 2>/dev/null && rmdir "$ROOT/$droot/_meta" 2>/dev/null
fi

n_depois="$(find "$PDIR" -maxdepth 1 -type f -name '*.tsv' 2>/dev/null | wc -l | tr -d ' ')"

# envio: até três tentativas; recusa por estar atrás → busca, une, grava e tenta de novo
envio="sem remoto"
if [ "$REDE" -eq 0 ]; then
  envio="não enviada (--sem-rede)"
elif [ -n "$R" ] && [ -n "$L" ]; then
  T="$(sha "$TRK")"
  if [ -n "$T" ] && g merge-base --is-ancestor "$L" "$T" 2>/dev/null; then
    envio="já no remoto"
  else
    envio="pendente de envio"
    tent=0
    while [ "$tent" -lt 3 ]; do
      tent=$((tent + 1))
      if prazo "$PRAZO_ENVIO" rede push --quiet --no-verify "$R" "$REF:$REF" >/dev/null 2>&1; then
        g update-ref "$TRK" "$L" 2>/dev/null
        envio="enviada a $R"
        break
      fi
      busca "$R" || break
      T="$(sha "$TRK")"
      [ -n "$T" ] || break
      g merge-base --is-ancestor "$T" "$L" 2>/dev/null && break   # não é atraso: o remoto recusou
      ut="$(uniao "$T" "$L")" || break
      [ -n "$ut" ] || break
      novo="$(grava "$ut" "$L" "$T")" || break
      [ -n "$novo" ] && g update-ref "$REF" "$novo" "$L" 2>/dev/null || break
      L="$novo"
    done
  fi
elif [ -n "$R" ]; then
  envio="nada a enviar"
fi
[ "$buscou" -eq 1 ] || envio="$envio · a busca no remoto falhou"

: > "$CACHE/ultimo-sync"
novos=$((n_depois - n_antes))
[ "$novos" -ge 0 ] || novos=0
printf 'telemetria: %s arquivo(s) na referência %s · %s novo(s)%s · %s\n' \
  "$n_depois" "$REF" "$novos" "$([ "$gravou" -eq 1 ] && echo ' · gravada' || echo '')" "$envio"
if [ "$MARCA" -eq 1 ]; then echo "telemetria: a chave de exportação passou a '$ATUAL' — a mudança foi registrada."; fi
exit 0
