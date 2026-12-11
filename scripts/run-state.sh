#!/usr/bin/env bash
# run-state.sh — escritor canônico do estado de run de waves (decisão 4.151).
# Formato e ciclo de vida: docs/_meta/conventions/sdd-conventions.md ("Estado de run");
# o leitor é o hook wave-guard (Stop), que bloqueia encerramento com status em_andamento.
# Este script garante que as chaves canônicas nunca nasçam erradas de memória.
#
# Uso: run-state.sh <raiz-do-repo> open <slug> <retomada…>
#      run-state.sh <raiz-do-repo> init <slug> <PLAN-MMM> <waves_total> <retomada…>
#      run-state.sh <raiz-do-repo> wave-done <slug>
#      run-state.sh <raiz-do-repo> close <slug> <motivo…>
#      run-state.sh <raiz-do-repo> remove <slug>
#      run-state.sh <raiz-do-repo> show <slug>
#      run-state.sh <raiz-do-repo> claim <slug> [--stale-min N] [--check]
#      run-state.sh <raiz-do-repo> list [--stale-min N] [--now <epoch>] [--sem-processos] [--detalhe]
#      run-state.sh <raiz-do-repo> sessions [--sem-processos]
#
#   open       abre o run NA LARGADA do /keelson:auto (decisão 4.348), antes de
#              existir PLAN: mesmas chaves canônicas com `plan: —` (lacuna
#              canônica) e `waves_total: 0` — a guarda anti-parada passa a cobrir
#              a forja (SPEC/PLAN/TASKs), onde a sessão também encerra turno com
#              agents em voo. O `init` do implement PROMOVE o run aberto (plan e
#              waves_total, posse mantida); a Entrega o remove.
#   init       escreve run-state-<slug>.md na CASA DA SESSÃO (decisão 4.314 —
#              resolvida por session-dir.sh: thoughts/local/sessions/<ts>-<sid8>/;
#              sem id de sessão, o caminho legado thoughts/local/) com as chaves
#              canônicas (waves_concluidas: 0, status: em_andamento, sessao: <id>).
#              Arquivo em_andamento DESTA sessão é sobrescrito com aviso em stderr
#              (a largada é a dona); run legado em_andamento não-alheio do mesmo
#              slug é absorvido (removido com aviso) — nunca fica órfão.
#   wave-done  incrementa waves_concluidas (exit 2 se o arquivo não existe)
#   close      status: encerrado — <motivo> (o wave-guard deixa de bloquear)
#   remove     apaga o arquivo (idempotente; cobre casa da sessão E legado)
#   show       imprime o arquivo (nada se ausente)
#   claim      assume a POSSE de um run em_andamento de OUTRA sessão só sob EVIDÊNCIA DE
#              MORTE da dona (decisão 4.396): (a) a casa da dona está `estado: reportada`,
#              OU (b) nenhum arquivo da casa da dona (session.meta, window.log, ledger/,
#              run-state) foi tocado há ≥ --stale-min minutos (default 20); E (c) nenhum
#              processo vivo carrega o id da dona (`ps` — presença é prova de vida;
#              ausência sozinha não é prova de morte, por isso (a)/(b) são obrigatórios).
#              Assumido → o run é MOVIDO para a casa desta sessão com `sessao:` = esta e
#              a linha `posse_anterior: <id> · assumida <iso> · inatividade <N>min`;
#              stdout `posse: assumida · …`. Sem evidência → nada escrito, stdout
#              `posse: recusada · <motivo>`, exit 3 (o chamador escala ao humano — a
#              terceira saída da 4.251 continua sendo o default). Run já desta sessão →
#              `posse: propria`, exit 0. Sem run em_andamento → `posse: nenhum-run`, exit 0.
#              --check só julga, não escreve. FORCE=1 (4.431) assume DE PROPÓSITO: pula
#              (a)/(b)/(c) e registra `posse_anterior … FORCE=1` — é a resposta "essa
#              sessão está morta, force" do humano, que antes era recusada porque um
#              `--resume` da IDE mantinha o id da dona num processo vivo.
#   list       lista os runs em_andamento de TODAS as casas (sessões e legado), sem slug e
#              sem identidade de sessão — read-only, a dona continua sendo quem escreveu
#              (4.517). Uma linha TSV por run, ordenada:
#                run<TAB>slug<TAB>plan<TAB>waves_concluidas<TAB>waves_total<TAB>sessao<TAB>casa<TAB>evidencia<TAB>inatividade_min<TAB>processos
#              `casa` relativa à raiz; `evidencia` é a classe medida pela MESMA régua do
#              claim: processo-vivo · reportada · ativa (inatividade < --stale-min) ·
#              inativa (≥ --stale-min) · sem-medida. `inatividade_min` é `-` quando a
#              classe não a mede. `processos` (10ª coluna, sempre a última) declara se a
#              prova de vida por processo entrou na medida: `medido` · `nao-medido`.
#              --now fixa o "agora" (teste). --sem-processos (4.521, só no list) é para o
#              leitor que não enxerga os processos da dona (ex.: dentro de container): a
#              régua pula a consulta de processos, a classe nunca sai `processo-vivo` e a
#              coluna sai `nao-medido` — as classes são as mesmas, e quem lê decide o que
#              fazer com `inativa` + `nao-medido` (ausência de processo não foi medida).
#              --detalhe (4.542) acrescenta sete colunas DEPOIS da 10ª, que não muda:
#                ultima_escrita<TAB>inatividade_seg<TAB>pid<TAB>entrypoint<TAB>status<TAB>arquivo_sessao<TAB>transcript
#              `ultima_escrita` (epoch em segundos) e `inatividade_seg` medem o arquivo mais
#              recente da casa em TODA classe, inclusive `processo-vivo` e `reportada`; as
#              cinco seguintes vêm da sessão do Claude Code cujo id é a `sessao` do run
#              (ver `sessions`). Coluna sem valor sai `-`; sob --sem-processos as cinco saem `-`.
#   sessions   lista as sessões do Claude Code VIVAS na máquina cujo diretório é a raiz, uma
#              worktree do projeto (`git worktree list`) ou pasta dentro delas — com ou sem
#              run (4.542). Read-only e best-effort: lê só os `<pid>.json` de
#              `${CLAUDE_CONFIG_DIR:-~/.claude}/sessions/` (formato interno do Claude Code),
#              nunca chave, socket nem conteúdo de conversa. 1ª linha, sempre:
#                sessoes<TAB>medido            ou   sessoes<TAB>nao-medido<TAB><motivo>
#              (motivo: `sem-processos` · `sem-pasta`). Depois, uma linha TSV por sessão, ordenada:
#                claude<TAB>sessao<TAB>pid<TAB>cwd<TAB>entrypoint<TAB>status<TAB>updated_at<TAB>arquivo_sessao<TAB>transcript
#              `updated_at` é o epoch em milissegundos gravado pelo Claude Code; `transcript`
#              é o caminho do `<sessao>.jsonl` em `projects/`, `-` quando não existe. Arquivo
#              ilegível, de formato inesperado ou de processo morto é pulado em silêncio —
#              nunca erro. `sessions` não tem slug nem identidade de sessão, como o `list`.
#
# Leitura dupla (carência 4.314): wave-done/close/show operam no arquivo da casa
# da sessão quando ele existe, senão no caminho legado — um run iniciado antes do
# update continua operável; a ESCRITA de run novo é sempre na casa resolvida.
#
# Posse (decisão 4.251): `sessao:` identifica quem escreveu — fonte RUN_STATE_SESSAO,
# senão CLAUDE_CODE_SESSION_ID (mesmo UUID que os hooks recebem no payload), senão
# "desconhecida". init/wave-done/close/remove recusam (exit 2) run em_andamento de
# OUTRA sessão quando ambos os ids são conhecidos — degradam ao comportamento antigo
# quando algum lado é "desconhecida". FORCE=1 assume a posse de propósito.
#
# Exit: 0 ok · 2 uso incorreto/arquivo ausente onde obrigatório/run de terceiro · 3 claim recusado.
# Bash 3.2-compatível, sem dependências novas.

set -u
LC_ALL=C
export LC_ALL

die2() { echo "ERRO: $*" >&2; exit 2; }
usage() { awk 'NR == 1 { next } /^#/ { sub(/^# ?/, ""); print; next } { exit }' "$0"; }

ROOT="${1:-}"
[ -n "$ROOT" ] || { usage >&2; exit 2; }
case "$ROOT" in -h|--help) usage; exit 0 ;; esac
[ -d "$ROOT" ] || die2 "raiz não existe: $ROOT"
shift
ACTION="${1:-}"
[ -n "$ACTION" ] || { usage >&2; exit 2; }
shift
SLUG=""
if [ "$ACTION" != "list" ] && [ "$ACTION" != "sessions" ]; then
  SLUG="${1:-}"
  [ -n "$SLUG" ] || die2 "toda ação exige o <slug>."
  shift
  case "$SLUG" in */*|*" "*) die2 "slug inválido: $SLUG" ;; esac
fi

SESSAO="${RUN_STATE_SESSAO:-${CLAUDE_CODE_SESSION_ID:-desconhecida}}"

# Casa da sessão (4.314): session-dir.sh é o dono da resolução; ausente ou
# falhando, degrada para o caminho legado (nunca trava o run por causa de layout).
SDS="$(cd "$(dirname "$0")" && pwd)/session-dir.sh"
DIR_LEG="$ROOT/thoughts/local"
F_LEG="$DIR_LEG/run-state-$SLUG.md"
sd() { KEELSON_SESSAO="$SESSAO" bash "$SDS" "$ROOT" "$@" 2>/dev/null; }

resolve_leitura() { # F = arquivo da casa da sessão se existe, senão o legado
  F="$F_LEG"
  [ -f "$SDS" ] || return 0
  d="$(sd dir)" || d=""
  [ -n "$d" ] || return 0
  [ -f "$d/run-state-$SLUG.md" ] && F="$d/run-state-$SLUG.md"
}

# mede_casa CASA ALVO [AGORA] — o arquivo mais recente da casa (legado: run-state +
# session-ledger + window.log). Devolve M_RECENTE (arquivo), M_EPOCH (mtime, epoch s) e M_SEG
# (segundos até AGORA); vazios quando não mede. `find -exec ls -t` e `date -r` são BSD e GNU
# (o `stat` diverge: `-f` é formato no BSD e filesystem no GNU).
mede_casa() {
  m_casa="$1"; m_alvo="$2"; m_agora="${3:-}"
  M_CASA="$m_casa"; M_RECENTE=""; M_EPOCH=""; M_SEG=""
  if [ "$m_casa" = "$DIR_LEG" ]; then set -- "$m_alvo" "$DIR_LEG/session-ledger" "$DIR_LEG/session-window.log"; else set -- "$m_casa"; fi
  M_RECENTE="$(find "$@" -type f -exec ls -t {} + 2>/dev/null | head -1)"
  [ -n "$M_RECENTE" ] || return 0
  M_EPOCH="$(date -r "$M_RECENTE" +%s 2>/dev/null)"
  [ -n "$M_EPOCH" ] || return 0
  [ -n "$m_agora" ] || m_agora="$(date +%s)"
  M_SEG=$(( m_agora - M_EPOCH ))
  return 0
}

# julga_dona CASA DONO ALVO STALE [AGORA] [PROCESSOS] — a régua de evidência de morte da dona
# (4.396), dona única: o claim decide a posse com ela e o list a expõe (4.517). Só mede, nunca
# escreve. PROCESSOS = `nao` pula a prova de vida (c) — só o `list --sem-processos` passa (4.521).
# Devolve em J_CLASSE: processo-vivo (c) · reportada (a) · ativa | inativa (b) · sem-medida ·
# sem-mtime; J_INAT (minutos, só em ativa/inativa) e J_RECENTE (arquivo medido).
julga_dona() {
  j_casa="$1"; j_dono="$2"; j_alvo="$3"; j_stale="$4"; j_agora="${5:-}"; j_proc="${6:-sim}"
  J_CLASSE=""; J_INAT=""; J_RECENTE=""; M_CASA=""
  # (c) processo vivo carregando o id da dona → prova de vida
  if [ "$j_proc" != "nao" ] && [ "$j_dono" != "desconhecida" ] && pgrep -f -- "$j_dono" >/dev/null 2>&1; then J_CLASSE="processo-vivo"; return 0; fi
  # (a) casa reportada
  if [ "$j_casa" != "$DIR_LEG" ] && grep -qx 'estado: reportada' "$j_casa/session.meta" 2>/dev/null; then J_CLASSE="reportada"; return 0; fi
  # (b) inatividade: arquivo mais recente da casa
  mede_casa "$j_casa" "$j_alvo" "$j_agora"
  J_RECENTE="$M_RECENTE"
  [ -n "$J_RECENTE" ] || { J_CLASSE="sem-medida"; return 0; }
  [ -n "$M_EPOCH" ] || { J_CLASSE="sem-mtime"; return 0; }
  J_INAT=$(( M_SEG / 60 ))
  if [ "$J_INAT" -lt "$j_stale" ]; then J_CLASSE="ativa"; else J_CLASSE="inativa"; fi
  return 0
}

# Sessões do Claude Code (4.542) — leitura best-effort de um formato que não é nosso: só os
# `<pid>.json` de sessions/, só as chaves da lista abaixo, tudo validado antes de virar coluna.
CC_HOME="${CLAUDE_CONFIG_DIR:-${HOME:-}/.claude}"
cc_str() { sed -n 's/.*"'"$2"'"[ ]*:[ ]*"\([^"]*\)".*/\1/p' "$1" 2>/dev/null | sed -n 1p; }
cc_num() { sed -n 's/.*"'"$2"'"[ ]*:[ ]*\([0-9][0-9]*\).*/\1/p' "$1" 2>/dev/null | sed -n 1p; }
cc_rotulo() { case "$1" in ''|*[!A-Za-z0-9._-]*) printf '%s' "-" ;; *) printf '%s' "$1" ;; esac; }
cc_fisico() { ( cd "$1" 2>/dev/null && pwd -P ) || printf '%s\n' "$1"; }
# cc_varre — uma linha por sessão VIVA, de qualquer diretório:
#   sessao<TAB>pid<TAB>cwd<TAB>entrypoint<TAB>status<TAB>updated_at<TAB>arquivo_sessao<TAB>transcript
cc_varre() {
  [ -d "$CC_HOME/sessions" ] || return 0
  for cc_f in "$CC_HOME"/sessions/*.json; do
    [ -f "$cc_f" ] && [ ! -L "$cc_f" ] && [ -r "$cc_f" ] || continue
    cc_pid="$(cc_num "$cc_f" pid)"; cc_sid="$(cc_str "$cc_f" sessionId)"; cc_cwd="$(cc_str "$cc_f" cwd)"
    case "$cc_pid" in ''|0|*[!0-9]*) continue ;; esac
    case "$cc_sid" in ''|*[!A-Za-z0-9_-]*) continue ;; esac
    case "$cc_cwd" in *\\*) cc_cwd="$(printf '%s' "$cc_cwd" | sed 's#\\/#/#g; s#\\\\#\\#g')" ;; esac
    case "$cc_cwd" in /*) ;; *) continue ;; esac
    case "$cc_cwd" in *[[:cntrl:]]*) continue ;; esac
    kill -0 "$cc_pid" 2>/dev/null || continue
    # pid reusado: quando o início gravado tem a forma do `ps -o lstart`, tem de bater com o
    # do processo — em UTC ou no fuso local; na dúvida a sessão fica
    cc_ini="$(cc_str "$cc_f" procStart)"
    case "$cc_ini" in
      [A-Z][a-z][a-z]\ [A-Z][a-z][a-z]\ *)
        cc_ini="$(printf '%s' "$cc_ini" | tr -s ' ' | sed 's/^ //; s/ $//')"
        cc_ps="$(TZ=UTC ps -o lstart= -p "$cc_pid" 2>/dev/null | tr -s ' ' | sed 's/^ //; s/ $//')"
        cc_pl="$(ps -o lstart= -p "$cc_pid" 2>/dev/null | tr -s ' ' | sed 's/^ //; s/ $//')"
        if [ -n "$cc_ps" ] && [ "$cc_ps" != "$cc_ini" ] && [ "$cc_pl" != "$cc_ini" ]; then continue; fi ;;
    esac
    cc_upd="$(cc_num "$cc_f" updatedAt)"
    cc_tr="$CC_HOME/projects/$(printf '%s' "$cc_cwd" | sed 's/[^A-Za-z0-9]/-/g')/$cc_sid.jsonl"
    if [ ! -f "$cc_tr" ]; then
      cc_tr="-"
      for cc_g in "$CC_HOME"/projects/*/"$cc_sid".jsonl; do [ -f "$cc_g" ] && { cc_tr="$cc_g"; break; }; done
    fi
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$cc_sid" "$cc_pid" "$cc_cwd" \
      "$(cc_rotulo "$(cc_str "$cc_f" entrypoint)")" "$(cc_rotulo "$(cc_str "$cc_f" status)")" "${cc_upd:--}" "$cc_f" "$cc_tr"
  done
  return 0
}

# Posse (4.251): run em_andamento de outra sessão não se toca — exit 2 com instrução
# de terceira saída. Só acusa com ambos os ids conhecidos; na dúvida, degrada (nunca
# bloqueio cego). FORCE=1 é a assunção deliberada.
recusa_se_alheio() { # $1 = arquivo (default: $F)
  alvo="${1:-$F}"
  [ -f "$alvo" ] || return 0
  grep -q '^status: em_andamento' "$alvo" 2>/dev/null || return 0
  dono="$(sed -n 's/^sessao:[ 	]*//p' "$alvo" 2>/dev/null | sed -n 1p)"
  [ -n "$dono" ] || return 0
  [ "$dono" = "desconhecida" ] && return 0
  [ "$SESSAO" = "desconhecida" ] && return 0
  [ "$dono" = "$SESSAO" ] && return 0
  [ "${FORCE:-}" = "1" ] && return 0
  die2 "run em andamento de $SLUG pertence à sessão '$dono' (esta é '$SESSAO') — posse de terceiro (4.251). Não continue nem encerre o run alheio: inventarie (mtime, git status da worktree em 'retomada', sessões pares vivas) e escale ao humano. Sob evidência de morte da dona, \`run-state.sh <raiz> claim $SLUG\` assume a posse (4.396); FORCE=1 assume de propósito."
}

# escreve_run PLAN TOTAL RET — corpo comum de open (largada, 4.348) e init (1ª wave):
# resolve a casa, aplica posse (4.251), absorve legado (4.314) e grava as chaves canônicas.
escreve_run() {
    PLAN="$1"; TOTAL="$2"; RET="$3"
    DIR="$DIR_LEG"
    if [ -f "$SDS" ]; then
      d="$(sd dir --create --slug "$SLUG")" || d=""
      [ -n "$d" ] && DIR="$d"
    fi
    mkdir -p "$DIR" || die2 "não consegui criar $DIR"
    F="$DIR/run-state-$SLUG.md"
    recusa_se_alheio "$F"
    # run LEGADO em_andamento do mesmo slug: alheio recusa; não-alheio é absorvido
    # (removido com aviso) — a largada nova é a dona e órfão re-acusaria no wave-guard
    if [ "$F" != "$F_LEG" ] && [ -f "$F_LEG" ] && grep -q '^status: em_andamento' "$F_LEG" 2>/dev/null; then
      recusa_se_alheio "$F_LEG"
      echo "run-state: aviso — absorvendo run legado em andamento de $SLUG (largada nova, casa da sessão)." >&2
      rm -f "$F_LEG"
    fi
    if [ -f "$F" ] && grep -q '^status: em_andamento' "$F" 2>/dev/null; then
      # run aberto na largada (plan: —) sendo promovido pelo init da 1ª wave (4.348):
      # é o caminho normal do ciclo, não uma sobrescrita — aviso distinto
      if [ "$PLAN" != "—" ] && grep -q '^plan: —$' "$F" 2>/dev/null; then
        echo "run-state: promovendo run da forja de $SLUG para $PLAN ($TOTAL waves)." >&2
      else
        echo "run-state: aviso — sobrescrevendo run em andamento de $SLUG (largada nova é a dona)." >&2
      fi
    fi
    {
      printf 'status: em_andamento\n'
      printf 'slug: %s\n' "$SLUG"
      printf 'plan: %s\n' "$PLAN"
      printf 'waves_concluidas: 0\n'
      printf 'waves_total: %s\n' "$TOTAL"
      printf 'retomada: %s\n' "$RET"
      printf 'sessao: %s\n' "$SESSAO"
    } > "$F" || die2 "não consegui escrever $F"
}

case "$ACTION" in
  open)
    RET="${*:-}"
    [ -n "$RET" ] || die2 "open exige a linha de retomada (caminho do BRIEF da demanda)."
    escreve_run "—" 0 "$RET"
    exit 0 ;;

  init)
    PLAN="${1:-}"; TOTAL="${2:-}"
    [ -n "$PLAN" ] && [ -n "$TOTAL" ] || die2 "init exige <PLAN-MMM> e <waves_total>."
    case "$PLAN" in PLAN-[0-9]*) ;; *) die2 "PLAN-MMM inválido: $PLAN" ;; esac
    case "$TOTAL" in ''|*[!0-9]*) die2 "waves_total deve ser numérico: $TOTAL" ;; esac
    shift 2
    RET="${*:-}"
    [ -n "$RET" ] || die2 "init exige a linha de retomada (caminhos dos artefatos)."
    escreve_run "$PLAN" "$TOTAL" "$RET"
    exit 0 ;;

  wave-done)
    resolve_leitura
    [ -f "$F" ] || die2 "run-state ausente: $F (init não rodou?)"
    recusa_se_alheio "$F"
    cur="$(sed -n 's/^waves_concluidas:[ 	]*//p' "$F" | sed -n 1p)"
    case "$cur" in ''|*[!0-9]*) die2 "waves_concluidas ilegível em $F: \"$cur\"" ;; esac
    nxt=$((cur + 1))
    tmp="$F.tmp.$$"
    sed "s/^waves_concluidas:.*/waves_concluidas: $nxt/" "$F" > "$tmp" || die2 "sed falhou"
    mv "$tmp" "$F" || die2 "não consegui atualizar $F"
    printf '%s\n' "$nxt"
    exit 0 ;;

  close)
    resolve_leitura
    [ -f "$F" ] || die2 "run-state ausente: $F (nada a encerrar)"
    recusa_se_alheio "$F"
    MOT="${*:-}"
    [ -n "$MOT" ] || die2 "close exige o <motivo> (parada é ato deliberado, nunca esquecimento)."
    tmp="$F.tmp.$$"
    sed "s/^status:.*/status: encerrado — $(printf '%s' "$MOT" | sed 's/[&/\\]/ /g')/" "$F" > "$tmp" || die2 "sed falhou"
    mv "$tmp" "$F" || die2 "não consegui atualizar $F"
    exit 0 ;;

  remove)
    # cobre as DUAS casas (resíduo legado da mesma sessão não fica para trás),
    # cada arquivo com a própria checagem de posse
    resolve_leitura
    recusa_se_alheio "$F"
    rm -f "$F"
    if [ "$F" != "$F_LEG" ] && [ -f "$F_LEG" ]; then
      recusa_se_alheio "$F_LEG"
      rm -f "$F_LEG"
    fi
    exit 0 ;;

  show)
    resolve_leitura
    [ -f "$F" ] && cat "$F"
    exit 0 ;;

  claim)
    STALE=20; CHECK=0
    while [ $# -gt 0 ]; do
      case "$1" in
        --stale-min) shift; [ $# -gt 0 ] || die2 "--stale-min exige N"; STALE="$1" ;;
        --check) CHECK=1 ;;
        *) die2 "opção desconhecida: $1" ;;
      esac
      shift
    done
    case "$STALE" in ''|*[!0-9]*) die2 "--stale-min inválido: $STALE" ;; esac
    # localiza o run em_andamento do slug em QUALQUER casa (a dona não é esta sessão, logo
    # resolve_leitura não o acha) — casa de sessão primeiro, legado por último
    alvo=""
    for c in "$DIR_LEG"/sessions/*/ "$DIR_LEG"; do
      [ -f "$c/run-state-$SLUG.md" ] || continue
      grep -q '^status: em_andamento' "$c/run-state-$SLUG.md" 2>/dev/null || continue
      alvo="$c/run-state-$SLUG.md"; break
    done
    [ -n "$alvo" ] || { echo "posse: nenhum-run · sem run em_andamento de $SLUG em nenhuma casa"; exit 0; }
    casa="$(dirname "$alvo")"
    dono="$(sed -n 's/^sessao:[ 	]*//p' "$alvo" 2>/dev/null | sed -n 1p)"
    [ -n "$dono" ] || dono="desconhecida"
    if [ "$dono" = "$SESSAO" ]; then echo "posse: propria · $alvo"; exit 0; fi
    [ "$SESSAO" != "desconhecida" ] || { echo "posse: recusada · esta sessão não tem id (RUN_STATE_SESSAO/CLAUDE_CODE_SESSION_ID) — sem identidade não há posse a assumir"; exit 3; }
    motivo=""
    # FORCE=1 (decisão 4.431): assunção DELIBERADA do humano — pula a prova de vida (c) e a
    # evidência (a)/(b). Caso real: processo `--resume` da IDE carregava o id da dona 12 h
    # depois da morte da sessão; o Diretor mandou forçar e o script recusava mesmo assim.
    if [ "${FORCE:-}" = "1" ]; then
      motivo="FORCE=1 (assunção deliberada do humano)"
    else
    julga_dona "$casa" "$dono" "$alvo" "$STALE"
    case "$J_CLASSE" in
      processo-vivo)
        echo "posse: recusada · processo vivo carrega o id da dona ($dono) — a sessão pode estar em execução. Morta de verdade? FORCE=1 assume de propósito (4.431)."; exit 3 ;;
      reportada) motivo="casa da dona em estado: reportada" ;;
      sem-medida) echo "posse: recusada · não consegui medir a atividade da casa da dona ($casa)"; exit 3 ;;
      sem-mtime) echo "posse: recusada · não consegui ler o mtime de $J_RECENTE"; exit 3 ;;
      ativa)
        echo "posse: recusada · casa da dona ($dono) ativa há ${J_INAT}min (limiar ${STALE}min) — sem evidência de morte, escale ao humano (4.251)"; exit 3 ;;
      inativa) motivo="inatividade ${J_INAT}min (limiar ${STALE}min)" ;;
    esac
    fi
    if [ "$CHECK" -eq 1 ]; then echo "posse: assumivel · dona $dono · $motivo · run $alvo"; exit 0; fi
    # assume: move o run para a casa desta sessão, reescreve sessao: e registra a origem
    destino_dir="$(sd dir --create --slug "$SLUG")" || destino_dir=""
    [ -n "$destino_dir" ] || destino_dir="$DIR_LEG"
    destino="$destino_dir/run-state-$SLUG.md"
    iso="$(TZ=America/Sao_Paulo date +%Y-%m-%dT%H:%M:%S%z)"
    tmp="$destino.tmp.$$"
    {
      sed "s/^sessao:.*/sessao: $SESSAO/" "$alvo"
      printf 'posse_anterior: %s · assumida %s · %s\n' "$dono" "$iso" "$motivo"
    } > "$tmp" || die2 "não consegui escrever $tmp"
    mv "$tmp" "$destino" || die2 "não consegui gravar $destino"
    [ "$destino" != "$alvo" ] && rm -f "$alvo"
    echo "posse: assumida · dona anterior $dono · $motivo · run agora em $destino"
    exit 0 ;;

  list)
    STALE=20; AGORA=""; PROC="sim"; DET=0
    while [ $# -gt 0 ]; do
      case "$1" in
        --stale-min) shift; [ $# -gt 0 ] || die2 "--stale-min exige N"; STALE="$1" ;;
        --now) shift; [ $# -gt 0 ] || die2 "--now exige <epoch>"; AGORA="$1" ;;
        --sem-processos) PROC="nao" ;;
        --detalhe) DET=1 ;;
        *) die2 "opção desconhecida: $1" ;;
      esac
      shift
    done
    case "$STALE" in ''|*[!0-9]*) die2 "--stale-min inválido: $STALE" ;; esac
    case "$AGORA" in *[!0-9]*) die2 "--now inválido: $AGORA" ;; esac
    PROC_COL="medido"; [ "$PROC" = "nao" ] && PROC_COL="nao-medido"
    campo() { sed -n "s/^$1:[ 	]*//p" "$2" 2>/dev/null | sed -n 1p; }
    CC_ALL=""
    [ "$DET" -eq 1 ] && [ "$PROC" != "nao" ] && CC_ALL="$(cc_varre 2>/dev/null)"
    for c in "$DIR_LEG"/sessions/*/ "$DIR_LEG"; do
      c="${c%/}"
      for f in "$c"/run-state-*.md; do
        [ -f "$f" ] || continue
        grep -q '^status: em_andamento' "$f" 2>/dev/null || continue
        dono="$(campo sessao "$f")"; [ -n "$dono" ] || dono="desconhecida"
        julga_dona "$c" "$dono" "$f" "$STALE" "$AGORA" "$PROC"
        [ "$J_CLASSE" = "sem-mtime" ] && J_CLASSE="sem-medida"
        printf 'run\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s' \
          "$(campo slug "$f")" "$(campo plan "$f")" "$(campo waves_concluidas "$f")" "$(campo waves_total "$f")" \
          "$dono" "${c#"$ROOT"/}" "$J_CLASSE" "${J_INAT:--}" "$PROC_COL"
        if [ "$DET" -eq 1 ]; then
          # a medida da casa vale em toda classe; a régua acima só a faz em ativa/inativa
          [ "$M_CASA" = "$c" ] || mede_casa "$c" "$f" "$AGORA"
          seg="$M_SEG"; case "$seg" in -*) seg=0 ;; esac
          cc=""
          [ -n "$CC_ALL" ] && [ "$dono" != "desconhecida" ] && cc="$(printf '%s\n' "$CC_ALL" | awk -F'\t' -v s="$dono" '$1 == s && (m == "" || $6 + 0 > m + 0) { m = $6; l = $2 "\t" $4 "\t" $5 "\t" $7 "\t" $8 } END { if (l != "") print l }')"
          [ -n "$cc" ] || cc="$(printf -- '-\t-\t-\t-\t-')"
          printf '\t%s\t%s\t%s' "${M_EPOCH:--}" "${seg:--}" "$cc"
        fi
        printf '\n'
      done
    done | sort
    exit 0 ;;

  sessions)
    PROC="sim"
    while [ $# -gt 0 ]; do
      case "$1" in
        --sem-processos) PROC="nao" ;;
        *) die2 "opção desconhecida: $1" ;;
      esac
      shift
    done
    if [ "$PROC" = "nao" ]; then printf 'sessoes\tnao-medido\tsem-processos\n'; exit 0; fi
    if [ ! -d "$CC_HOME/sessions" ]; then printf 'sessoes\tnao-medido\tsem-pasta\n'; exit 0; fi
    printf 'sessoes\tmedido\n'
    # raízes do projeto: a raiz e cada worktree, pelo caminho físico
    RAIZES="$(cc_fisico "$ROOT")"
    for w in $(git -C "$ROOT" worktree list --porcelain 2>/dev/null | sed -n 's/^worktree //p' | tr ' ' '\001'); do
      RAIZES="$RAIZES
$(cc_fisico "$(printf '%s' "$w" | tr '\001' ' ')")"
    done
    cc_varre 2>/dev/null | while IFS= read -r l; do
      cwd="$(printf '%s\n' "$l" | cut -f3)"; fis="$(cc_fisico "$cwd")"
      printf '%s\n' "$RAIZES" | while IFS= read -r r; do
        [ -n "$r" ] || continue
        case "$fis" in "$r"|"$r"/*) printf 'claude\t%s\n' "$l"; break ;; esac
      done
    done | sort -u
    exit 0 ;;

  *) die2 "ação desconhecida: $ACTION (use open, init, wave-done, close, remove, show, claim, list ou sessions)" ;;
esac
