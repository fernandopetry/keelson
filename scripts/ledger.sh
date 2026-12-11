#!/usr/bin/env bash
# ledger.sh — mecânica do ledger de sessão (decisões 4.76/4.151).
# Formato, catálogo de tipos e ciclo de vida: docs/_meta/conventions/sdd-conventions.md
# ("Ledger de sessão"). Este script cuida da parte mecânica (nome ordenável, timestamp
# medido, arquivamento seletivo); O QUE anotar e QUANDO continua sendo da doutrina.
#
# Uso: ledger.sh <raiz-do-repo> append <tipo> <origem> <slug> [--ref <caminho>] [--ts <iso>]
#                                                             [--diff-id <hash|none>]
#                                 [--veredito <v>] [--tentativa <N>] [--gate <id>] [--task <id>]…
#                                 [--marco <m>]
#      ledger.sh <raiz-do-repo> mark gate <origem> <slug> [--ts <iso>]
#      ledger.sh <raiz-do-repo> mark despacho <agent> <slug> <task-id> [--ts <iso>]
#      ledger.sh <raiz-do-repo> mark-read despacho <agent> <slug> <task-id> [--consume]
#      ledger.sh <raiz-do-repo> list [--archived] [--casa <pasta-da-sessão>]
#      ledger.sh <raiz-do-repo> count
#      ledger.sh <raiz-do-repo> pending
#      ledger.sh <raiz-do-repo> last <tipo> <origem>
#      ledger.sh <raiz-do-repo> archive [--keep <arquivo>]… [--ts <iso>] [--casa <pasta-da-sessão>]
#      ledger.sh <raiz-do-repo> export [--casa <pasta-da-sessão> | --all] [--ativos] [--pendentes] [--ineditos] [--out <dir>] [--abandonada-dias N]
#            (`--casa`: mira o ledger de OUTRA casa — a consumida por um report em sessão
#            nova, 4.479 — em vez da casa corrente + legado; a pasta é a de `latest-for`,
#            nunca `mv` à mão, que passa por cima da guarda do --keep)
#
#   append   cria <yyyymmdd-hhmmss>-<tipo>-<origem>.md no ledger da CASA DA SESSÃO
#            (nome reservado atomicamente — dois append no mesmo segundo ganham
#            sufixos distintos, nunca o mesmo arquivo; 4.384)
#            (decisão 4.314 — resolvida por session-dir.sh:
#            thoughts/local/sessions/<ts>-<sid8>/ledger/; sem id de sessão, o
#            caminho legado thoughts/local/session-ledger/) com o cabeçalho
#            canônico; o corpo (2–3 linhas) entra pelo stdin.
#            Tipos (catálogo FECHADO): gate decisao intervencao fora_de_escopo pendencia tracker marco wave_sequencial.
#            Timestamp medido (TZ=America/Sao_Paulo); --ts <iso> só para testes.
#            A linha `ts:` do cabeçalho é DESTE script — linha `ts:` no início do
#            stdin é descartada (4.156: ts estimado de memória não entra no evento).
#            Evento `gate` de code-reviewer (escopo review) ou security-engineer
#            (escopo security) ganha a linha `diff_id: <hash>` — identidade do diff que
#            o guard correspondente vigia, tomada da MARCA feita no despacho (`mark`,
#            abaixo): o estado que o revisor recebeu, nunca a árvore do instante do
#            registro (4.378/4.379 — medir a árvore no registro não prova que ela foi
#            revisada). A marca é consumida; se a identidade atual difere da marca, o
#            evento ganha `diff_id_nota:` (a árvore mudou entre despacho e registro — o
#            parecer cobre a marca, o guard cutuca). SEM marca → sem linha (o guard cai
#            no mtime). --diff-id explícito substitui (`none` suprime — testes/legado).
#            Linha `diff_id:` vinda pelo stdin é descartada como a `ts:` — o hash é
#            medido, nunca escrito de memória.
#            CAMPOS FIXOS (4.518) — flags opcionais que viram linha própria do evento, para
#            a telemetria ser contável sem ler prosa; sem flag o evento sai como sempre:
#              --veredito aprovado|reprovado|parcial|pendente   (só `gate`)
#              --tentativa <N>   1 = primeira avaliação, 2+ = retry   (só `gate`)
#              --gate <id>       ex.: 1-7 · 8 · 9 · 10 · 11 · spec · plan · tasks · po · convergencia
#              --task <id>       repetível — as TASKs que o veredito cobre
#              --marco largada|etapa|baseline|wave|entrega|pausa|retomada|warroom|outro  (só `marco`)
#              --natureza veto|ambiguidade|escopo|irreversivel|diretriz|correcao|handoff|outro  (só `intervencao`, 4.526)
#              --aguarda diretor|produto|time   de quem a pendência espera resposta  (só `pendencia`, 4.531)
#            `gate` sem --veredito → aviso em stderr, exit 0 (nunca é gate). Linha com uma
#            dessas chaves vinda pelo stdin é descartada, como `ts:` e `diff_id:`.
#   mark     grava a marca do despacho: mede AGORA a identidade do escopo do guard da
#            origem (code-reviewer → review; security-engineer → security) via
#            `diff-facts.sh --guard`, só na árvore principal (worktree vinculado não
#            marca), em `<ledger>/mark-gate-<origem>` (sem `.md`: invisível a list/
#            count/last/archive) com `ts:`, `diff_id:`, `scope:` e `slug:`; ecoa o
#            caminho. O append só consome marca do MESMO slug — marca órfã de outro
#            fluxo é ignorada (veredito sem diff_id). A marca morre com a casa (gc).
#            Chamada pelo comando ANTES de despachar o revisor. Sem ficha, git, escopo
#            ou raiz principal → aviso em stderr, exit 0, nada gravado (nunca é gate).
#            Colisão de segundo ganha sufixo -2, -3… Ecoa o caminho criado.
#            `mark despacho <agent> <slug> <task-id>` (decisão 4.430) é a OUTRA marca: o
#            instante em que a TASK foi despachada ao agent (developer) — gravada em
#            `<ledger>/mark-despacho-<agent>-<slug>-<task-id>` (sem `.md`), sem git nem
#            identidade; a PRIMEIRA vence (redespacho/retry é no-op com aviso — instante
#            perdido não se recria, 4.308). Chave por slug: o mesmo id de TASK em dois
#            slugs nunca colide (4.124). Ecoa o caminho.
#   mark-read `mark-read despacho <agent> <slug> <task-id>` ecoa o `ts:` MAIS ANTIGO entre
#            a casa da sessão, as demais casas em thoughts/local/sessions/*/ledger e o
#            legado (a closure pode rodar noutra sessão): só o ISO no stdout, uma linha —
#            é o que a closure transcreve em `data_inicio`. Sem marca → stdout vazio,
#            aviso em stderr, exit 0 (a lacuna canônica "—" é da closure, 4.337).
#            --consume apaga as marcas lidas (fecho da closure; TASK reaberta não herda).
#   list     eventos ativos (um por linha, ordenados); --archived lista os consumidos
#   count    contagem de eventos ativos por tipo
#   last     caminho do evento MAIS RECENTE do par tipo/origem — ativos e arquivados
#            (reported-*/), casa da sessão e legado; vazio + exit 0 sem evento.
#            Leitor: os stop-guards (review-guard/security-guard) comparam o `diff_id:`
#            dele com a identidade atual do diff — "o veredito cobre a árvore?" (4.378);
#            evento sem `diff_id:` cai na comparação por mtime (4.365).
#   pending  o que espera alguém, em TODAS as casas (4.531), TSV no stdout:
#            `pendencia<TAB>ts<TAB>origem<TAB>slug<TAB>aguarda<TAB>casa<TAB>texto<TAB>parada` — cada
#            evento `pendencia` ainda ativo (o report arquiva o que foi resolvido e
#            preserva o que segue pendente); `aguarda` vazio = não declarado.
#            `aberta<TAB>ts<TAB>casa<TAB>slug<TAB>texto<TAB>parada` — casa cuja pergunta
#            estruturada mais recente ainda não teve resposta nem fala seguinte do agente.
#            `parada` é `1` quando nada na casa foi escrito há um dia ou mais (sessão que
#            não fechou relatório deixa as pendências ativas), senão `0`. `texto` passa
#            pela redação de credencial do export. Read-only; nada a listar = saída vazia.
#   archive  move os ativos para reported-<yyyymmdd-hhmmss>/, preservando os --keep —
#            só `pendencia` e `tracker` (em voo) podem ser preservados (4.479); outro tipo
#            em --keep é recusado (exit 2, nada movido): evento reportado é consumido
#            (evento que continua pendente permanece na pasta ativa). O log de janela
#            da mesma casa (<casa>/window.log; legado thoughts/local/session-window.log)
#            vai junto para o MESMO reported-<ts>/ (4.491) — destino datado, nunca
#            sobrescreve o log de um report anterior; `.window-offset.*` fica no lugar
#            (ponteiro de leitura do transcript, 4.239). Log presente sem evento ativo
#            também arquiva (o pico da próxima rodada não herda o desta).
#   export   consolida os lotes JÁ ARQUIVADOS (reported-<ts>/) em TSV (4.518) — um arquivo
#            por lote, `<casa>--reported-<ts>.tsv` (casa legada: `legado--…`). SEM --out
#            (4.526) o destino é a referência git da telemetria: a chamada vira
#            `telemetry-ref.sh <raiz> sync`, que exporta, grava o commit na referência e
#            a envia — nada entra na árvore do projeto (--casa exige --out). COM --out
#            escreve na pasta dada. Lote já exportado não é reescrito.
#            Alvo: a casa corrente e o legado; --casa mira outra; --all varre todas
#            (é o que o fecho usa: lote de sessão anterior entra junto). --pendentes só
#            lista, sem escrever, o que falta: `lote<TAB>casa<TAB>reported-<ts><TAB>N`
#            por lote arquivado sem TSV e `ativos<TAB>casa<TAB>N` por casa com evento
#            ainda não arquivado (fonte do `state.sh`), mais `custo<TAB>casa<TAB>reported-<ts>`
#            por lote com log de janela sem arquivo de custo. Com --all, casa de OUTRA
#            sessão parada há 1+ dia (--abandonada-dias N), com ou sem run que ela
#            deixou aberto, tem os eventos ativos fotografados em `<casa>--abandonada.tsv`
#            (4.520): a casa não é arquivada nem marcada, a foto só é regravada se o
#            conteúdo mudou; casa já fotografada sai do `ativos` do --pendentes. A foto
#            segue o estado da casa NESTA execução, nunca a existência do arquivo (4.521):
#            sem evento ativo, com escrita recente ou sendo a casa da sessão corrente, a
#            foto que sobrou em --out é removida. --ativos exporta também os
#            eventos ainda não arquivados em `<casa>--ativos.tsv`, PROVISÓRIO (reescrito a
#            cada chamada; só para inspeção, nunca para commit). Com --all, uma casa sai
#            como foto OU como provisório, nunca os dois (4.521): a casa parada fica só
#            com a foto, e o provisório que sobrou dela — ou de casa sem evento ativo — é
#            removido; sem --all, --ativos não toca em foto nem remove nada. Formato do TSV:
#            docs/_meta/conventions/state-contract.md (§6). Valor com forma de credencial
#            no texto sai como `[redigido]`. `telemetry.export: false` na ficha desliga
#            (sem --out). Só lê o ledger; escreve apenas no diretório de saída.
#            TEXTOS SOB CHAVE (4.539): `telemetry.exportTexts: false` na ficha — o evento
#            de tipo fora de gate/marco/tracker sai com a coluna `texto` vazia e o arquivo
#            de contatos não é gravado, com ou sem --out; as demais colunas, o custo e as
#            passagens saem sempre. Lote já exportado não é reescrito nos dois sentidos.
#            --pendentes sem --out mede contra a referência git. --ineditos é aceito e
#            ignorado (compatibilidade com chamador de versão anterior).
#            CONTATOS (4.526): a casa com `contact.log` (hooks contact-marker) ganha
#            `<casa>.contato.tsv`, regravado só quando o conteúdo muda.
#            CUSTO POR PAPEL (4.520): lote que traz o log de janela arquivado
#            (`reported-<ts>/window.log`, 4.491) ganha ao lado `<casa>--reported-<ts>.custo.tsv`
#            — os fatos de `context-cost.sh --facts --log`. Idempotência PRÓPRIA do arquivo
#            de custo: lote cujo TSV de eventos já existe ganha só o custo; lote só com log
#            (sem evento) ganha só o custo; arquivo existente nunca é reescrito; lote sem
#            log não gera nada; --ativos não gera custo. Conta em "arquivo(s) novo(s)".
#            Formato — linha 1 `# keelson-telemetry-custo<TAB>1`, linha 2 o cabeçalho
#            `fato<TAB>papel<TAB>tokens<TAB>spawns<TAB>segundos<TAB>chamadas`, depois um fato
#            por linha, SEMPRE 6 colunas, `-` = não medido ou não se aplica (nunca vazio,
#            nunca `0` no lugar de "não medido"):
#              pico    -       <tokens>  -             -           -
#              papel   <tipo>  <tokens>  <spawns>      <segundos>  <chamadas>   (ordenado por tipo)
#              espera  -       -         <intervalos>  <segundos>  <pares>
#            `pico` = maior janela do lote; `papel` soma os spawns do tipo (`segundos` e
#            `chamadas` só dos spawns medidos); `espera` = espera por humano entre turnos:
#            `spawns` leva os intervalos > 10 min, `segundos` a soma deles e `chamadas` os
#            pares de turno medidos. Log sem linha no formato → só as 2 linhas de cabeçalho
#            (o lote fica resolvido). `context-cost.sh` ausente ou falhando → nada escrito,
#            aviso em stderr, o lote segue pendente.
#
# Leitura dupla (carência 4.314): list/count/archive agregam a casa da sessão E a
# legada quando distintas (legado primeiro — é o trecho mais antigo da sessão que
# atravessou o update); archive arquiva cada casa dentro de si mesma, nunca mistura.
#
# Exit: 0 ok · 2 uso incorreto. Nunca é gate: ledger vazio não é erro.
# Bash 3.2-compatível, sem dependências novas.

set -u
# git herdado de contexto de hook aponta para OUTRO repo — neutralizar antes de qualquer git
# (a checagem de árvore principal do diff_id, 4.378, é a única chamada direta daqui)
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_PREFIX
LC_ALL=C
export LC_ALL

die2() { echo "ERRO: $*" >&2; exit 2; }
usage() { sed -n '2,/^# Bash 3.2-compat/p' "$0" | sed 's/^# \{0,1\}//'; }

ROOT="${1:-}"
[ -n "$ROOT" ] || { usage >&2; exit 2; }
case "$ROOT" in -h|--help) usage; exit 0 ;; esac
[ -d "$ROOT" ] || die2 "raiz não existe: $ROOT"
shift
ACTION="${1:-}"
[ -n "$ACTION" ] || { usage >&2; exit 2; }
shift

# Casa da sessão (4.314): session-dir.sh é o dono da resolução; ausente ou
# falhando, degrada para o caminho legado. LDIRS lista as casas de leitura
# (legado primeiro quando as duas existem como conceitos distintos).
SDS="$(cd "$(dirname "$0")" && pwd)/session-dir.sh"
DF="$(cd "$(dirname "$0")" && pwd)/diff-facts.sh"
# medir_identidade <review|security> → identidade do escopo do guard na ÁRVORE PRINCIPAL
# (num worktree vinculado --git-dir ≠ --git-common-dir e a identidade nunca casaria com a
# do guard, que roda na raiz do projeto); vazio quando não dá para medir.
medir_identidade() {
  gd="$(git -C "$ROOT" rev-parse --git-dir 2>/dev/null || true)"
  gcd="$(git -C "$ROOT" rev-parse --git-common-dir 2>/dev/null || true)"
  { [ -f "$DF" ] && [ -n "$gd" ] && [ "$gd" = "$gcd" ]; } || return 0
  bash "$DF" --repo "$ROOT" --guard "$1" 2>/dev/null | awk -F'\t' '$1 == "identity" { print $2; exit }'
  return 0
}
escopo_da_origem() { # code-reviewer → review · security-engineer → security · outro → vazio
  case "$1" in code-reviewer) echo review ;; security-engineer) echo security ;; esac
}
LDIR_LEG="$ROOT/thoughts/local/session-ledger"
LDIR="$LDIR_LEG"
if [ -f "$SDS" ]; then
  d="$(bash "$SDS" "$ROOT" ledger-dir 2>/dev/null)" || d=""
  [ -n "$d" ] && LDIR="$d"
fi
# em_cada_casa <fn>: aplica fn ao legado e (quando distinta) à casa da sessão —
# roda no shell corrente, então fn pode acumular em variáveis globais
em_cada_casa() {
  "$1" "$LDIR_LEG"
  [ "$LDIR" != "$LDIR_LEG" ] && "$1" "$LDIR"
  return 0
}

stamp() { # $1 = iso opcional; ecoa "yyyymmdd-hhmmss<TAB>iso"
  iso="$1"
  if [ -z "$iso" ]; then
    iso="$(TZ=America/Sao_Paulo date +%Y-%m-%dT%H:%M:%S%z)"
  fi
  compact="$(printf '%s\n' "$iso" | sed 's/[-:]//g; s/T/-/; s/+.*$//; s/\([0-9]\{8\}-[0-9]\{6\}\).*/\1/')"
  case "$compact" in
    [0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]-[0-9][0-9][0-9][0-9][0-9][0-9]) ;;
    *) die2 "timestamp ilegível: $iso" ;;
  esac
  printf '%s\t%s\n' "$compact" "$iso"
}

# troca por `[redigido]` o valor com forma de credencial — uma função para eventos e contatos
AWK_REDIGE='
      function redige(t,   l, out, pre) {
        out = ""
        while (1) {
          l = tolower(t)
          if (match(l, /(token|senha|password|passwd|secret|api[_-]?key)[ ]*[=:][ ]*[^ ][^ ][^ ][^ ][^ ][^ ][^ ][^ ][^ ]*/)) {
            pre = substr(t, RSTART, RLENGTH); sub(/[=:][ ]*[^ ]*$/, "", pre)
            out = out substr(t, 1, RSTART - 1) pre "=[redigido]"; t = substr(t, RSTART + RLENGTH); continue
          }
          if (match(l, /bearer +[a-z0-9._-][a-z0-9._-][a-z0-9._-][a-z0-9._-][a-z0-9._-][a-z0-9._-][a-z0-9._-][a-z0-9._-][a-z0-9._-][a-z0-9._-][a-z0-9._-][a-z0-9._-][a-z0-9._-][a-z0-9._-][a-z0-9._-][a-z0-9._-]+/)) {
            out = out substr(t, 1, RSTART - 1) "Bearer [redigido]"; t = substr(t, RSTART + RLENGTH); continue
          }
          if (match(t, /eyJ[A-Za-z0-9_-][A-Za-z0-9_-][A-Za-z0-9_-][A-Za-z0-9_-][A-Za-z0-9_-][A-Za-z0-9_-][A-Za-z0-9_-][A-Za-z0-9_-][A-Za-z0-9_-][A-Za-z0-9_-][A-Za-z0-9_-][A-Za-z0-9_-][A-Za-z0-9_-][A-Za-z0-9_-][A-Za-z0-9_-][A-Za-z0-9_-][A-Za-z0-9_-][A-Za-z0-9_.-]+/)) {
            out = out substr(t, 1, RSTART - 1) "[redigido]"; t = substr(t, RSTART + RLENGTH); continue
          }
          break
        }
        return out t
      }
      function campo(h, k,   p, r, q) {
        p = index(h, k ": "); if (p == 0) return ""
        r = substr(h, p + length(k) + 2); q = index(r, SEP); if (q > 0) r = substr(r, 1, q - 1)
        return r
      }'

case "$ACTION" in
  append)
    TIPO="${1:-}"; ORIGEM="${2:-}"; SLUG="${3:-}"
    [ -n "$TIPO" ] && [ -n "$ORIGEM" ] && [ -n "$SLUG" ] || die2 "append exige <tipo> <origem> <slug>."
    shift 3
    case "$TIPO" in
      gate|decisao|intervencao|fora_de_escopo|pendencia|tracker|marco|wave_sequencial) ;;
      *) die2 "tipo fora do catálogo fechado (4.76/4.244/4.301): $TIPO — use gate, decisao, intervencao, fora_de_escopo, pendencia, tracker, marco ou wave_sequencial" ;;
    esac
    case "$ORIGEM" in */*|*" "*) die2 "origem inválida (sem espaço/barra): $ORIGEM" ;; esac
    REF=""; TS=""; DIFFID=""; DIFFID_SET=0
    VERED=""; TENT=""; GATEID=""; TASKS=""; MARCO=""; NATUR=""; AGUARDA=""
    while [ $# -gt 0 ]; do
      case "$1" in
        --veredito) shift; [ $# -gt 0 ] || die2 "--veredito exige um valor."
                    case "$1" in aprovado|reprovado|parcial|pendente) VERED="$1" ;;
                      *) die2 "--veredito fora do enum (aprovado|reprovado|parcial|pendente): $1" ;; esac ;;
        --tentativa) shift; [ $# -gt 0 ] || die2 "--tentativa exige N."
                    case "$1" in ''|0|*[!0-9]*) die2 "--tentativa inválida (inteiro ≥ 1): $1" ;; esac; TENT="$1" ;;
        --gate) shift; [ $# -gt 0 ] || die2 "--gate exige um id."
                    case "$1" in ''|*[!a-z0-9-]*) die2 "--gate inválido (minúsculas, dígitos e hífen): $1" ;; esac; GATEID="$1" ;;
        --task) shift; [ $# -gt 0 ] || die2 "--task exige um id."
                    case "$1" in ''|*[!A-Za-z0-9-]*) die2 "--task inválido: $1" ;; esac
                    TASKS="${TASKS:+$TASKS,}$1" ;;
        --marco) shift; [ $# -gt 0 ] || die2 "--marco exige um valor."
                    case "$1" in largada|etapa|baseline|wave|entrega|pausa|retomada|warroom|outro) MARCO="$1" ;;
                      *) die2 "--marco fora do enum (largada|etapa|baseline|wave|entrega|pausa|retomada|warroom|outro): $1" ;; esac ;;
        --natureza) shift; [ $# -gt 0 ] || die2 "--natureza exige um valor."
                    case "$1" in veto|ambiguidade|escopo|irreversivel|diretriz|correcao|handoff|outro) NATUR="$1" ;;
                      *) die2 "--natureza fora do enum (veto|ambiguidade|escopo|irreversivel|diretriz|correcao|handoff|outro): $1" ;; esac ;;
        --aguarda) shift; [ $# -gt 0 ] || die2 "--aguarda exige um valor."
                    case "$1" in diretor|produto|time) AGUARDA="$1" ;;
                      *) die2 "--aguarda fora do enum (diretor|produto|time): $1" ;; esac ;;
        --ref) shift; [ $# -gt 0 ] || die2 "--ref exige um caminho."; REF="$1" ;;
        --ts)  shift; [ $# -gt 0 ] || die2 "--ts exige um ISO 8601."; TS="$1" ;;
        --diff-id) shift; [ $# -gt 0 ] || die2 "--diff-id exige um hash (ou none)."; DIFFID="$1"; DIFFID_SET=1 ;;
        *) die2 "opção desconhecida: $1" ;;
      esac
      shift
    done
    if [ "$TIPO" != "gate" ] && [ -n "$VERED$TENT$GATEID$TASKS" ]; then die2 "--veredito/--tentativa/--gate/--task só valem para o tipo gate."; fi
    if [ "$TIPO" != "marco" ] && [ -n "$MARCO" ]; then die2 "--marco só vale para o tipo marco."; fi
    if [ "$TIPO" != "intervencao" ] && [ -n "$NATUR" ]; then die2 "--natureza só vale para o tipo intervencao."; fi
    if [ "$TIPO" != "pendencia" ] && [ -n "$AGUARDA" ]; then die2 "--aguarda só vale para o tipo pendencia."; fi
    if [ "$TIPO" = "gate" ] && [ -z "$VERED" ]; then
      echo "ledger: gate sem --veredito (aprovado|reprovado|parcial|pendente) — o evento entra, mas fica fora da contagem da telemetria; --tentativa, --gate e --task completam (4.518)." >&2
    fi
    pair="$(stamp "$TS")" || exit 2
    compact="${pair%%	*}"; iso="${pair##*	}"
    # escrita é sempre na casa resolvida com --create (registra o slug no meta)
    if [ -f "$SDS" ]; then
      d="$(bash "$SDS" "$ROOT" ledger-dir --create --slug "$SLUG" ${TS:+--ts "$TS"} 2>/dev/null)" || d=""
      [ -n "$d" ] && LDIR="$d"
    fi
    mkdir -p "$LDIR" || die2 "não consegui criar $LDIR"
    # diff_id (4.378/4.379): o veredito carrega a identidade do estado ENTREGUE ao
    # revisor — a marca gravada no despacho (`mark`) —, nunca a árvore do instante do
    # registro; a marca é consumida aqui. Árvore diferente da marca → nota no evento
    # (o guard cutuca, porque o estado revisado não é o da árvore). Sem marca → sem linha.
    NOTA=""
    if [ "$TIPO" = "gate" ] && [ "$DIFFID_SET" -eq 0 ]; then
      scope="$(escopo_da_origem "$ORIGEM")"
      markf="$LDIR/mark-gate-$ORIGEM"
      if [ -n "$scope" ] && [ -f "$markf" ]; then
        mslug="$(sed -n 's/^slug: //p' "$markf" 2>/dev/null | sed -n 1p)"
        if [ "$mslug" = "$SLUG" ]; then
          DIFFID="$(sed -n 's/^diff_id: //p' "$markf" 2>/dev/null | sed -n 1p)"
          agora="$(medir_identidade "$scope")"
          if [ -n "$DIFFID" ] && [ -n "$agora" ] && [ "$agora" != "$DIFFID" ]; then
            NOTA="diff_id_nota: a arvore mudou entre o despacho e o registro — o parecer cobre o estado da marca, nao o atual"
          fi
          rm -f "$markf"
        else
          # marca órfã de OUTRO slug (fluxo que despachou e não registrou): nunca é consumida
          # por veredito alheio — o evento sai sem diff_id (degradação segura, mtime)
          echo "ledger: marca pendente de $ORIGEM pertence ao slug '$mslug', não a '$SLUG' — ignorada; veredito sem diff_id." >&2
        fi
      fi
    fi
    [ "$DIFFID" = "none" ] && DIFFID=""
    base="$LDIR/$compact-$TIPO-$ORIGEM"
    f="$base.md"; n=1
    # Reserva ATÔMICA do nome (4.384): `set -C` (noclobber) faz o `>` falhar se o arquivo
    # já existe — dois append concorrentes no mesmo segundo nunca escolhem o mesmo
    # caminho (testar-existir-depois-escrever perdia um evento). A reserva precede a
    # leitura do stdin; o sufixo de colisão continua o mesmo (-2, -3, …).
    while ! ( set -C; : > "$f" ) 2>/dev/null; do
      # falhou e o arquivo NÃO existe → não é colisão, é escrita impossível (permissão,
      # disco): erro nomeado na hora, nunca 9999 tentativas (4.387)
      [ -e "$f" ] || die2 "não consegui escrever em $LDIR (permissão? disco?)"
      n=$((n + 1))
      [ "$n" -le 9999 ] || die2 "não consegui reservar um nome livre a partir de $base"
      f="$base-$n.md"
    done
    corpo="$(cat)"
    # cabeçalho é do script: linha ts: duplicada no stdin (formato pré-4.151) sai, e
    # diff_id: escrita de memória também (4.378 — o hash é medido, nunca declarado)
    case "$corpo" in
      "ts: "*|"ts:"*) corpo="$(printf '%s\n' "$corpo" | sed 1d)" ;;
    esac
    # campos fixos (4.518) também são do script: chave vinda pelo stdin sai
    corpo="$(printf '%s\n' "$corpo" | sed -e '/^diff_id:/d' -e '/^veredito: /d' -e '/^tentativa: /d' -e '/^gate: /d' -e '/^task: /d' -e '/^marco: /d' -e '/^natureza: /d' -e '/^aguarda: /d')"
    {
      printf 'ts: %s · tipo: %s · origem: %s · slug: %s\n' "$iso" "$TIPO" "$ORIGEM" "$SLUG"
      if [ -n "$corpo" ]; then printf '%s\n' "$corpo"; fi
      if [ -n "$GATEID" ]; then printf 'gate: %s\n' "$GATEID"; fi
      if [ -n "$VERED" ]; then printf 'veredito: %s\n' "$VERED"; fi
      if [ -n "$TENT" ]; then printf 'tentativa: %s\n' "$TENT"; fi
      if [ -n "$TASKS" ]; then printf 'task: %s\n' "$TASKS"; fi
      if [ -n "$MARCO" ]; then printf 'marco: %s\n' "$MARCO"; fi
      if [ -n "$NATUR" ]; then printf 'natureza: %s\n' "$NATUR"; fi
      if [ -n "$AGUARDA" ]; then printf 'aguarda: %s\n' "$AGUARDA"; fi
      if [ -n "$DIFFID" ] && [ -n "$NOTA" ]; then printf '%s\n' "$NOTA"; fi
      if [ -n "$REF" ]; then printf 'ref: %s\n' "$REF"; fi
      if [ -n "$DIFFID" ]; then printf 'diff_id: %s\n' "$DIFFID"; fi
    } > "$f" || { rm -f "$f"; die2 "não consegui escrever $f"; }
    printf '%s\n' "$f"
    exit 0 ;;

  mark)
    TIPO="${1:-}"; ORIGEM="${2:-}"; SLUG="${3:-}"
    if [ "$TIPO" = "despacho" ]; then
      # marca de início da TASK (4.430): sem git nem identidade — só o instante do despacho
      AGENT="$ORIGEM"; TASKID="${4:-}"
      [ -n "$AGENT" ] && [ -n "$SLUG" ] && [ -n "$TASKID" ] || die2 "mark despacho exige <agent> <slug> <task-id>."
      case "$AGENT$SLUG" in */*|*" "*) die2 "agent/slug inválido (sem espaço/barra): $AGENT $SLUG" ;; esac
      case "$TASKID" in TASK-[0-9][0-9][0-9]-[0-9][0-9][0-9]) ;; *) die2 "task-id fora da forma TASK-MMM-XXX: $TASKID" ;; esac
      shift 4
      TS=""
      while [ $# -gt 0 ]; do
        case "$1" in
          --ts) shift; [ $# -gt 0 ] || die2 "--ts exige um ISO 8601."; TS="$1" ;;
          *) die2 "opção desconhecida: $1" ;;
        esac
        shift
      done
      pair="$(stamp "$TS")" || exit 2
      iso="${pair##*	}"
      if [ -f "$SDS" ]; then
        d="$(bash "$SDS" "$ROOT" ledger-dir --create --slug "$SLUG" ${TS:+--ts "$TS"} 2>/dev/null)" || d=""
        [ -n "$d" ] && LDIR="$d"
      fi
      mkdir -p "$LDIR" || die2 "não consegui criar $LDIR"
      markf="$LDIR/mark-despacho-$AGENT-$SLUG-$TASKID"
      # a PRIMEIRA marca vence (4.308: retry não recaptura) — reserva atômica por noclobber
      if ! ( set -C; printf 'ts: %s\nagent: %s\nslug: %s\ntask: %s\n' "$iso" "$AGENT" "$SLUG" "$TASKID" > "$markf" ) 2>/dev/null; then
        echo "ledger: marca de despacho já existe para $TASKID ($(sed -n 's/^ts: //p' "$markf" 2>/dev/null)) — a primeira vence, nada regravado." >&2
      fi
      printf '%s\n' "$markf"
      exit 0
    fi
    [ "$TIPO" = "gate" ] || die2 "mark existe só para os tipos gate e despacho."
    [ -n "$ORIGEM" ] && [ -n "$SLUG" ] || die2 "mark exige gate <origem> <slug>."
    shift 3
    TS=""
    while [ $# -gt 0 ]; do
      case "$1" in
        --ts) shift; [ $# -gt 0 ] || die2 "--ts exige um ISO 8601."; TS="$1" ;;
        *) die2 "opção desconhecida: $1" ;;
      esac
      shift
    done
    scope="$(escopo_da_origem "$ORIGEM")"
    [ -n "$scope" ] || die2 "mark: origem sem guard correspondente: $ORIGEM (code-reviewer|security-engineer)"
    pair="$(stamp "$TS")" || exit 2
    iso="${pair##*	}"
    id="$(medir_identidade "$scope")"
    if [ -z "$id" ]; then
      echo "ledger: marca não gravada (sem ficha, git, escopo ou raiz principal) — o veredito de $ORIGEM seguirá sem diff_id." >&2
      exit 0
    fi
    if [ -f "$SDS" ]; then
      d="$(bash "$SDS" "$ROOT" ledger-dir --create --slug "$SLUG" ${TS:+--ts "$TS"} 2>/dev/null)" || d=""
      [ -n "$d" ] && LDIR="$d"
    fi
    mkdir -p "$LDIR" || die2 "não consegui criar $LDIR"
    markf="$LDIR/mark-gate-$ORIGEM"
    printf 'ts: %s\ndiff_id: %s\nscope: %s\nslug: %s\n' "$iso" "$id" "$scope" "$SLUG" > "$markf" || die2 "não consegui escrever $markf"
    printf '%s\n' "$markf"
    exit 0 ;;

  mark-read)
    TIPO="${1:-}"; AGENT="${2:-}"; SLUG="${3:-}"; TASKID="${4:-}"
    [ "$TIPO" = "despacho" ] || die2 "mark-read existe só para o tipo despacho."
    [ -n "$AGENT" ] && [ -n "$SLUG" ] && [ -n "$TASKID" ] || die2 "mark-read despacho exige <agent> <slug> <task-id>."
    shift 4
    CONSUME=0
    while [ $# -gt 0 ]; do
      case "$1" in
        --consume) CONSUME=1 ;;
        *) die2 "opção desconhecida: $1" ;;
      esac
      shift
    done
    name="mark-despacho-$AGENT-$SLUG-$TASKID"
    # casas lidas: a corrente, TODAS as de thoughts/local/sessions/*/ledger (a closure pode
    # rodar noutra sessão — a 4.325 valoriza o ciclo que atravessa sessões) e o legado
    # array, nunca string iterada por word-splitting: a raiz do projeto pode ter espaço no
    # caminho (4.485) — `mark` já funcionava, `mark-read` partia cada marca em pedaços
    found=()
    for f in "$LDIR/$name" "$ROOT"/thoughts/local/sessions/*/ledger/"$name" "$LDIR_LEG/$name"; do
      [ -f "$f" ] || continue
      dup=0
      for g in ${found[@]+"${found[@]}"}; do [ "$g" = "$f" ] && { dup=1; break; }; done
      [ "$dup" = 1 ] && continue
      found+=("$f")
    done
    if [ "${#found[@]}" -eq 0 ]; then
      echo "ledger: sem marca de despacho para $AGENT/$SLUG/$TASKID — data_inicio fica como lacuna (—)." >&2
      exit 0
    fi
    best=""; bestc=""
    for f in "${found[@]}"; do
      iso="$(sed -n 's/^ts: //p' "$f" | sed -n 1p)"
      [ -n "$iso" ] || continue
      pair="$(stamp "$iso" 2>/dev/null)" || continue
      c="${pair%%	*}"
      if [ -z "$bestc" ] || [ "$c" \< "$bestc" ]; then best="$iso"; bestc="$c"; fi
    done
    [ -n "$best" ] && printf '%s\n' "$best"
    if [ "$CONSUME" = 1 ]; then
      for f in "${found[@]}"; do rm -f "$f"; done
    fi
    exit 0 ;;

  last)
    TIPO="${1:-}"; ORIGEM="${2:-}"
    [ -n "$TIPO" ] && [ -n "$ORIGEM" ] || die2 "last exige <tipo> <origem>."
    # evento MAIS RECENTE do par tipo/origem — ativos e arquivados (reported-*/), casa
    # legada e casa da sessão: o nome é ordenável (yyyymmdd-hhmmss), o maior basename
    # vence. Leitor: os stop-guards perguntam "o último veredito cobre a árvore?"
    # (decisão 4.365) comparando o mtime deste arquivo com o dos arquivos alterados.
    # Vazio + exit 0 quando não há evento (nunca é gate).
    # shellcheck disable=SC2329,SC2317  # invocada indiretamente via em_cada_casa (SC2317: shellcheck novo re-acusa o corpo)
    last_casa() {
      for f in "$1"/*-"$TIPO"-"$ORIGEM"*.md "$1"/reported-*/*-"$TIPO"-"$ORIGEM"*.md; do
        [ -f "$f" ] || continue
        printf '%s\t%s\n' "$(basename "$f")" "$f"
      done
      return 0
    }
    em_cada_casa last_casa | sort | tail -n 1 | cut -f2-
    exit 0 ;;

  list)
    MODE="active"
    while [ $# -gt 0 ]; do
      case "$1" in
        --archived) MODE="archived" ;;
        --casa) shift; [ $# -gt 0 ] && [ -d "$1" ] || die2 "--casa exige a pasta da sessão (existente)."; LDIR="$1/ledger"; LDIR_LEG="$LDIR" ;;
        *) die2 "opção desconhecida: $1" ;;
      esac
      shift
    done
    # shellcheck disable=SC2329,SC2317  # invocada indiretamente via em_cada_casa (SC2317: shellcheck novo re-acusa o corpo)
    list_casa() {
      if [ "$MODE" = "active" ]; then
        for f in "$1"/*.md; do
          [ -f "$f" ] && printf '%s\n' "$f"
        done | sort
      else
        for f in "$1"/reported-*/*.md; do
          [ -f "$f" ] && printf '%s\n' "$f"
        done | sort
      fi
      return 0
    }
    em_cada_casa list_casa
    exit 0 ;;

  pending)
    [ $# -eq 0 ] || die2 "pending não aceita argumento."
    # shellcheck disable=SC2329,SC2317
    pend_casa() { # $1 = pasta do ledger · $2 = rótulo da casa · $3 = parada (0|1)
      for ef in "$1"/*-pendencia-*.md; do
        [ -f "$ef" ] || continue
        awk -v casa="$2" -v par="$3" "$AWK_REDIGE"'
          BEGIN { SEP = " \302\267 " }
          { sub(/\r$/, "") }
          NR == 1 { ts = campo($0, "ts"); tipo = campo($0, "tipo"); origem = campo($0, "origem"); slug = campo($0, "slug"); next }
          /^(ref|diff_id|diff_id_nota): / { next }
          /^aguarda: / { ag = substr($0, 10); next }
          { gsub(/\t/, " "); sub(/^[ ]+/, ""); sub(/[ ]+$/, ""); if ($0 != "") txt = txt (txt == "" ? "" : " ") $0 }
          END { if (ts != "" && tipo == "pendencia") printf "pendencia\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n", ts, origem, slug, ag, casa, redige(txt), par }' "$ef"
      done
    }
    {
      par=1; [ -z "$(find "$LDIR_LEG" -maxdepth 1 -type f -mtime -1 2>/dev/null | sed -n 1p)" ] || par=0
      pend_casa "$LDIR_LEG" "legado" "$par"
      for c in "$ROOT"/thoughts/local/sessions/*/; do
        [ -d "$c" ] || continue
        c="${c%/}"; nome="$(basename "$c")"
        par=1; [ -z "$(find "$c" -maxdepth 2 -type f -mtime -1 2>/dev/null | sed -n 1p)" ] || par=0
        pend_casa "$c/ledger" "$nome" "$par"
        [ -f "$c/contact.log" ] || continue
        # slug = o do evento mais recente da casa (ativo ou já reportado)
        ult="$(for ef in "$c"/ledger/*.md "$c"/ledger/reported-*/*.md; do [ -f "$ef" ] && printf '%s\t%s\n' "$(basename "$ef")" "$ef"; done | sort | tail -1 | cut -f2)"
        sl=""; [ -z "$ult" ] || sl="$(sed -n 1p "$ult" | sed -n 's/.* slug: \(.*\)$/\1/p' | tr -d '\r')"
        awk -F'\t' -v casa="$nome" -v slug="$sl" -v par="$par" "$AWK_REDIGE"'
          $3 == "aberta" { ab = 1; ts = $2; q = $4; next }
          $3 == "pergunta" || $3 == "humano" || $3 == "fim" { ab = 0 }
          END { if (ab) printf "aberta\t%s\t%s\t%s\t%s\t%s\n", ts, casa, slug, redige(q), par }' "$c/contact.log" 2>/dev/null
      done
    } | sort -t "$(printf '\t')" -k1,1 -k2,2
    exit 0 ;;

  count)
    # shellcheck disable=SC2329,SC2317  # invocada indiretamente via em_cada_casa (SC2317: shellcheck novo re-acusa o corpo)
    count_casa() {
      for f in "$1"/*.md; do
        [ -f "$f" ] || continue
        printf '%s\n' "$(basename "$f")"
      done
      return 0
    }
    em_cada_casa count_casa | sed -n 's/^[0-9]\{8\}-[0-9]\{6\}-\([a-z_]*\)-.*/\1/p' | sort | uniq -c | awk '{ print $2 "\t" $1 }'
    exit 0 ;;

  archive)
    TS=""
    KEEPLIST=""
    while [ $# -gt 0 ]; do
      case "$1" in
        --keep) shift; [ $# -gt 0 ] || die2 "--keep exige o nome do arquivo."
                kb="$(basename "$1")"
                case "$kb" in
                  *-pendencia-*.md|*-tracker-*.md) ;;
                  *) die2 "--keep só preserva pendencia ou tracker em voo (4.479): $kb é de outro tipo — evento reportado é consumido; o que espera o Diretor nasce como evento pendencia." ;;
                esac
                KEEPLIST="$KEEPLIST $kb" ;;
        --ts)   shift; [ $# -gt 0 ] || die2 "--ts exige um ISO 8601."; TS="$1" ;;
        --casa) shift; [ $# -gt 0 ] && [ -d "$1" ] || die2 "--casa exige a pasta da sessão (existente)."; LDIR="$1/ledger"; LDIR_LEG="$LDIR" ;;
        *) die2 "opção desconhecida: $1" ;;
      esac
      shift
    done
    have=0
    # shellcheck disable=SC2329,SC2317  # invocada indiretamente via em_cada_casa (SC2317: shellcheck novo re-acusa o corpo)
    # log de janela da casa: irmão do ledger (legado: session-window.log ao lado de
    # session-ledger/); vai para o mesmo reported-<ts>/ do archive (4.491)
    window_log_de() {
      if [ "$1" = "$ROOT/thoughts/local/session-ledger" ]; then
        printf '%s\n' "$ROOT/thoughts/local/session-window.log"
      else
        printf '%s\n' "$(dirname "$1")/window.log"
      fi
    }
    # shellcheck disable=SC2329,SC2317  # invocada indiretamente via em_cada_casa (SC2317: shellcheck novo re-acusa o corpo)
    have_casa() {
      for f in "$1"/*.md; do
        [ -f "$f" ] && { have=1; break; }
      done
      [ -f "$(window_log_de "$1")" ] && have=1
      return 0
    }
    em_cada_casa have_casa
    if [ "$have" = 0 ]; then
      echo "ledger: nada a arquivar."
      exit 0
    fi
    pair="$(stamp "$TS")" || exit 2
    compact="${pair%%	*}"
    # cada casa arquiva DENTRO DE SI (4.314 — nunca mistura); casa sem ativo fica muda
    # shellcheck disable=SC2329,SC2317  # invocada indiretamente via em_cada_casa (SC2317: shellcheck novo re-acusa o corpo)
    archive_casa() {
      tem=0
      for f in "$1"/*.md; do
        [ -f "$f" ] && { tem=1; break; }
      done
      wlog="$(window_log_de "$1")"
      [ -f "$wlog" ] && tem=1
      [ "$tem" = 1 ] || return 0
      dest="$1/reported-$compact"
      mkdir -p "$dest" || die2 "não consegui criar $dest"
      moved=0; kept=0; wnote=""
      if [ -f "$wlog" ]; then
        mv "$wlog" "$dest/window.log" || die2 "não consegui mover $wlog"
        wnote=" · log de janela arquivado"
      fi
      for f in "$1"/*.md; do
        [ -f "$f" ] || continue
        b="$(basename "$f")"
        keep=0
        for k in $KEEPLIST; do
          [ "$b" = "$k" ] && { keep=1; break; }
        done
        if [ "$keep" = 1 ]; then
          kept=$((kept + 1))
        else
          mv "$f" "$dest/" || die2 "não consegui mover $b"
          moved=$((moved + 1))
        fi
      done
      printf 'ledger: %d evento(s) arquivado(s) em %s · %d pendente(s) preservado(s)%s\n' "$moved" "$dest" "$kept" "$wnote"
      return 0
    }
    em_cada_casa archive_casa
    exit 0 ;;

  export)
    OUT=""; ALL=0; ATIVOS=0; CASA=""; PEND=0; DIAS=1
    while [ $# -gt 0 ]; do
      case "$1" in
        --out)  shift; [ $# -gt 0 ] || die2 "--out exige um diretório."; OUT="$1" ;;
        --casa) shift; [ $# -gt 0 ] && [ -d "$1" ] || die2 "--casa exige a pasta da sessão (existente)."; CASA="${1%/}" ;;
        --all)  ALL=1 ;;
        --ativos) ATIVOS=1 ;;
        --pendentes) PEND=1; ALL=1 ;;
        --ineditos) ;;   # aceita e ignora: flag de quando o destino era a árvore do projeto
        --abandonada-dias) shift; case "${1:-}" in ''|*[!0-9]*|0) die2 "--abandonada-dias exige inteiro >= 1." ;; esac; DIAS="$1" ;;
        *) die2 "opção desconhecida: $1" ;;
      esac
      shift
    done
    [ "$ALL" -eq 0 ] || [ -z "$CASA" ] || die2 "use --casa ou --all, não os dois."
    FICHA="$(cd "$(dirname "$0")" && pwd)/ficha.sh"
    TREF="$(cd "$(dirname "$0")" && pwd)/telemetry-ref.sh"
    # textos sob chave (4.539): desligada, só gate/marco/tracker levam texto e contato não sai
    TEXTOS=1
    if [ -f "$ROOT/keelson.config.json" ] && grep -Eq '"exportTexts"[[:space:]]*:[[:space:]]*false' "$ROOT/keelson.config.json" 2>/dev/null; then
      tx="$(bash "$FICHA" "$ROOT" --get telemetry.exportTexts --default true 2>/dev/null)" || tx="false"
      [ "$tx" != "false" ] || TEXTOS=0
    fi
    # sem --out o destino é a referência git da telemetria (4.526): quem a grava, une e
    # envia é o telemetry-ref.sh, que chama este export de volta com --out
    if [ -z "$OUT" ] && [ "$PEND" -eq 0 ]; then
      [ -z "$CASA" ] || die2 "--casa exige --out <dir>: a referência recebe todas as sessões de uma vez."
      [ -f "$TREF" ] || die2 "telemetry-ref.sh ausente — use --out <dir>."
      exec bash "$TREF" "$ROOT" sync
    fi
    if [ -z "$OUT" ]; then
      liga="$(bash "$FICHA" "$ROOT" --get telemetry.export --default true 2>/dev/null)" || liga="true"
      if [ "$liga" = "false" ]; then echo "telemetria: desligada na ficha (telemetry.export: false) — nada exportado."; exit 0; fi
      # --pendentes mede contra o que a referência já carrega (local ou buscada)
      PTMP="$(mktemp -d "${TMPDIR:-/tmp}/keelson-tel.XXXXXX")" || die2 "não consegui criar pasta temporária."
      trap 'rm -rf "$PTMP"' EXIT
      OUT="$PTMP"
      if [ -f "$TREF" ]; then o="$(bash "$TREF" "$ROOT" materializa --out "$PTMP" 2>/dev/null)" && [ -n "$o" ] && [ -d "$o" ] && OUT="$o"; fi
    fi
    # resto de export interrompido: temporário parado há um dia ou mais não é de ninguém
    [ "$PEND" -eq 1 ] || [ ! -d "$OUT" ] || find "$OUT" -maxdepth 1 -type f -name '*.tsv.tmp.*' -mtime +0 -exec rm -f {} + 2>/dev/null || true
    # consolida os .md de um diretório em TSV no stdout (cabeçalho de formato + colunas)
    consolida() {
      printf '# keelson-telemetry\t1\n'
      printf 'ts\ttipo\torigem\tslug\tgate\tveredito\ttentativa\ttask\tmarco\ttexto\tnatureza\n'
      for ef in "$1"/*.md; do
        [ -f "$ef" ] || continue
        awk -v textos="$TEXTOS" "$AWK_REDIGE"'
          BEGIN { SEP = " \302\267 " }
          { sub(/\r$/, "") }
          NR == 1 { ts = campo($0, "ts"); tipo = campo($0, "tipo"); origem = campo($0, "origem"); slug = campo($0, "slug"); next }
          /^(ref|diff_id|diff_id_nota): / { next }
          /^gate: /      { gate = substr($0, 7); next }
          /^veredito: /  { ver = substr($0, 11); next }
          /^tentativa: / { tent = substr($0, 12); next }
          /^task: /      { task = substr($0, 7); next }
          /^marco: /     { marco = substr($0, 8); next }
          /^natureza: /  { natur = substr($0, 11); next }
          /^aguarda: /   { next }
          { gsub(/\t/, " "); sub(/^[ ]+/, ""); sub(/[ ]+$/, ""); if ($0 != "") txt = txt (txt == "" ? "" : " ") $0 }
          END {
            if (ts == "" || tipo == "") exit
            if (textos == 0 && tipo != "gate" && tipo != "marco" && tipo != "tracker") txt = ""
            printf "%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n", ts, tipo, origem, slug, gate, ver, tent, task, marco, redige(txt), natur
          }' "$ef"
      done | sort
    }
    novos=0; ja=0; vazio=0
    CCS="$(cd "$(dirname "$0")" && pwd)/context-cost.sh"
    PASS="$(cd "$(dirname "$0")" && pwd)/passagem.sh"
    # custo por papel do lote (4.520): idempotência própria — independe do TSV de eventos
    custo_lote() { # $1 = pasta do lote · $2 = nome da casa · $3 = reported-<ts>
      [ -f "$1/window.log" ] || return 0
      calvo="$OUT/$2--$3.custo.tsv"
      if [ -f "$calvo" ]; then ja=$((ja + 1)); return 0; fi
      if [ "$PEND" -eq 1 ]; then printf 'custo\t%s\t%s\n' "$2" "$3"; return 0; fi
      if [ ! -f "$CCS" ] || ! cfatos="$(bash "$CCS" "$ROOT" --facts --log "$1/window.log" 2>/dev/null)"; then
        echo "telemetria: AVISO — context-cost.sh ausente ou falhou; custo de $2--$3 não exportado (segue pendente)." >&2
        return 0
      fi
      mkdir -p "$OUT" || die2 "não consegui criar $OUT"
      {
        printf '# keelson-telemetry-custo\t1\n'
        printf 'fato\tpapel\ttokens\tspawns\tsegundos\tchamadas\n'
        [ -z "$cfatos" ] || printf '%s\n' "$cfatos" | awk -F'\t' -v OFS='\t' '
          $1 == "pico"   && NF == 2 { print "pico", "-", $2, "-", "-", "-" }
          $1 == "papel"  && NF == 6 { print "papel", $2, $3, $4, $5, $6 }
          $1 == "espera" && NF == 4 { print "espera", "-", "-", $3, $2, $4 }'
      } > "$calvo.tmp.$$" && mv "$calvo.tmp.$$" "$calvo" || { rm -f "$calvo.tmp.$$"; die2 "não consegui escrever $calvo"; }
      novos=$((novos + 1))
      printf 'telemetria: exportado %s (%d fato(s))\n' "$calvo" "$(($(wc -l < "$calvo") - 2))"
      return 0
    }
    # foto da casa abandonada (4.520): eventos ativos de casa parada há DIAS+ dias — run
    # ou warroom que ela deixou aberto não a segura. Não arquiva nem marca a casa: o relatório
    # dela continua possível. Regravada só se mudou. Quem decide SE a casa é foto é o
    # chamador (4.521), uma vez por casa por execução — aqui só se grava ou mantém.
    foto_casa() { # $1 = ledger da casa · $2 = nome
      falvo="$OUT/$2--abandonada.tsv"
      mkdir -p "$OUT" || die2 "não consegui criar $OUT"
      consolida "$1" > "$falvo.tmp.$$" || { rm -f "$falvo.tmp.$$"; die2 "não consegui escrever $falvo"; }
      if [ -f "$falvo" ] && cmp -s "$falvo.tmp.$$" "$falvo"; then rm -f "$falvo.tmp.$$"; ja=$((ja + 1)); return 0; fi
      mv "$falvo.tmp.$$" "$falvo" || { rm -f "$falvo.tmp.$$"; die2 "não consegui escrever $falvo"; }
      novos=$((novos + 1))
      printf 'telemetria: foto de casa abandonada %s (%d evento(s))\n' "$falvo" "$(($(wc -l < "$falvo") - 2))"
      return 0
    }
    # contatos humanos da casa (4.526): o log que os hooks de contato escrevem vira
    # `<casa>.contato.tsv`, regravado só quando muda. O slug é o do último evento do
    # ledger da casa até aquele instante.
    contato_casa() { # $1 = pasta da casa · $2 = nome
      [ -s "$1/contact.log" ] || return 0
      [ "$TEXTOS" -eq 1 ] || return 0
      cal="$OUT/$2.contato.tsv"
      mkdir -p "$OUT" || die2 "não consegui criar $OUT"
      {
        printf '# keelson-telemetry-contato\t1\n'
        printf 'ts\tts_pergunta\tespera_s\tvia\tslug\tpergunta\tresposta\n'
        {
          for ef in "$1"/ledger/*.md "$1"/ledger/reported-*/*.md; do
            [ -f "$ef" ] || continue
            sed -n 1p "$ef" | sed 's/^/E	/'
          done | sort
          sed 's/^/C	/' "$1/contact.log"
        } | awk -F'\t' "$AWK_REDIGE"'
          function slug_em(t,   i, r) { r = ""; for (i = 1; i <= ne; i++) if (ets[i] <= t) r = esl[i]; return r }
          BEGIN { SEP = " \302\267 "; OFS = "\t" }
          $1 == "E" { t = campo($2, "ts"); g = campo($2, "slug"); if (t != "" && g != "") { ne++; ets[ne] = t; esl[ne] = g } next }
          $1 == "C" && $4 == "fim"      { fe = $2; fi = $3; ft = $5; next }
          $1 == "C" && $4 == "humano"   {
            esp = "-"; if (fe != "" && $2 + 0 >= fe + 0) esp = $2 - fe
            print $3, fi, esp, "mensagem", slug_em($3), redige(ft), redige($5)
            fe = ""; fi = ""; ft = ""; next
          }
          $1 == "C" && $4 == "pergunta" { print $3, "", ($7 == "" ? "-" : $7), "pergunta", slug_em($3), redige($5), redige($6); next }'
      } > "$cal.tmp.$$" || { rm -f "$cal.tmp.$$"; die2 "não consegui escrever $cal"; }
      if [ "$(wc -l < "$cal.tmp.$$")" -le 2 ]; then rm -f "$cal.tmp.$$"; return 0; fi
      if [ -f "$cal" ] && cmp -s "$cal.tmp.$$" "$cal"; then rm -f "$cal.tmp.$$"; return 0; fi
      mv "$cal.tmp.$$" "$cal" || { rm -f "$cal.tmp.$$"; die2 "não consegui escrever $cal"; }
      printf 'telemetria: contatos humanos %s (%d)\n' "$cal" "$(($(wc -l < "$cal") - 2))"
      return 0
    }
    # passagens de trabalho da casa (4.540): o log do hook handoff-marker vira
    # `<casa>.passagem.tsv`, regravado só quando muda. Só fato estruturado — sai sempre.
    passagem_casa() { # $1 = pasta da casa · $2 = nome
      [ -s "$1/passagens.log" ] && [ -f "$PASS" ] || return 0
      pal="$OUT/$2.passagem.tsv"
      mkdir -p "$OUT" || die2 "não consegui criar $OUT"
      {
        printf '# keelson-telemetry-passagem\t1\n'
        printf 'inicio\tfim\tduracao_s\tagente\tobjetivo\tslug\ttask\tbrief\tfim_fonte\n'
        bash "$PASS" "$1" 2>/dev/null
      } > "$pal.tmp.$$" || { rm -f "$pal.tmp.$$"; die2 "não consegui escrever $pal"; }
      if [ "$(wc -l < "$pal.tmp.$$")" -le 2 ]; then rm -f "$pal.tmp.$$"; return 0; fi
      if [ -f "$pal" ] && cmp -s "$pal.tmp.$$" "$pal"; then rm -f "$pal.tmp.$$"; return 0; fi
      mv "$pal.tmp.$$" "$pal" || { rm -f "$pal.tmp.$$"; die2 "não consegui escrever $pal"; }
      printf 'telemetria: passagens de trabalho %s (%d)\n' "$pal" "$(($(wc -l < "$pal") - 2))"
      return 0
    }
    exporta_ledger() { # $1 = diretório ledger de uma casa
      if [ "$1" = "$ROOT/thoughts/local/session-ledger" ]; then nome="legado"; else nome="$(basename "$(dirname "$1")")"; fi
      [ "$PEND" -eq 1 ] || [ "$nome" = "legado" ] || contato_casa "$(dirname "$1")" "$nome"
      [ "$PEND" -eq 1 ] || [ "$nome" = "legado" ] || passagem_casa "$(dirname "$1")" "$nome"
      [ -d "$1" ] || return 0
      for lote in "$1"/reported-*/; do
        lote="${lote%/}"; [ -d "$lote" ] || continue
        blote="$(basename "$lote")"
        tem=0; for ef in "$lote"/*.md; do [ -f "$ef" ] && { tem=1; break; }; done
        alvo="$OUT/$nome--$blote.tsv"
        if [ "$tem" != 1 ]; then
          vazio=$((vazio + 1))   # sem evento: nenhum TSV de eventos (o custo, abaixo, é independente)
        elif [ -f "$alvo" ]; then
          ja=$((ja + 1))
        elif [ "$PEND" -eq 1 ]; then
          n=0; for ef in "$lote"/*.md; do [ -f "$ef" ] && n=$((n + 1)); done
          printf 'lote\t%s\t%s\t%d\n' "$nome" "$blote" "$n"
        else
          mkdir -p "$OUT" || die2 "não consegui criar $OUT"
          consolida "$lote" > "$alvo.tmp.$$" && mv "$alvo.tmp.$$" "$alvo" || { rm -f "$alvo.tmp.$$"; die2 "não consegui escrever $alvo"; }
          novos=$((novos + 1))
          printf 'telemetria: exportado %s (%d evento(s))\n' "$alvo" "$(($(wc -l < "$alvo") - 2))"
        fi
        custo_lote "$lote" "$nome" "$blote"
      done
      if [ "$PEND" -eq 1 ]; then
        n=0; for ef in "$1"/*.md; do [ -f "$ef" ] && n=$((n + 1)); done
        fn=-1; [ ! -f "$OUT/$nome--abandonada.tsv" ] || fn="$(($(wc -l < "$OUT/$nome--abandonada.tsv") - 2))"
        [ "$n" -eq 0 ] || [ "$n" -eq "$fn" ] || printf 'ativos\t%s\t%d\n' "$nome" "$n"
        return 0
      fi
      # UMA decisão por casa por execução (4.521): a casa está parada AGORA? — nunca "existe
      # arquivo de foto". Parada = --all, casa de outra sessão, com evento ativo, sem escrita
      # há DIAS+ dias. Foto e provisório saem dessa mesma resposta: nunca os dois.
      tem=0; for ef in "$1"/*.md; do [ -f "$ef" ] && { tem=1; break; }; done
      parada=0
      if [ "$ALL" -eq 1 ] && [ "$nome" != "legado" ] && [ "$tem" = 1 ] && [ "$1" != "$LDIR" ] \
        && [ -z "$(find "$(dirname "$1")" -type f -mtime "-$DIAS" 2>/dev/null | sed -n 1p)" ]; then parada=1; fi
      if [ "$ALL" -eq 1 ] && [ "$nome" != "legado" ]; then
        falvo="$OUT/$nome--abandonada.tsv"
        if [ "$parada" = 1 ]; then foto_casa "$1" "$nome"
        elif [ -f "$falvo" ]; then
          if [ "$tem" != 1 ]; then fmotivo="a casa não tem mais evento ativo"
          elif [ "$1" = "$LDIR" ]; then fmotivo="a sessão retomou"   # a casa voltou a trabalhar: não é mais foto de parada
          else fmotivo="a casa voltou a ter escrita"; fi
          rm -f "$falvo"; printf 'telemetria: foto removida %s (%s)\n' "$falvo" "$fmotivo"
        fi
      fi
      if [ "$ATIVOS" -eq 1 ]; then
        alvo="$OUT/$nome--ativos.tsv"
        if [ "$tem" = 1 ] && [ "$parada" = 0 ]; then
          mkdir -p "$OUT" || die2 "não consegui criar $OUT"
          consolida "$1" > "$alvo" || die2 "não consegui escrever $alvo"
          printf 'telemetria: provisório %s (%d evento(s) ainda não arquivados — não commitar)\n' "$alvo" "$(($(wc -l < "$alvo") - 2))"
        elif [ "$ALL" -eq 1 ] && [ -f "$alvo" ]; then   # sobra de execução anterior: contaria os eventos em dobro
          if [ "$parada" = 1 ]; then pmotivo="a casa virou foto de parada"; else pmotivo="a casa não tem mais evento ativo"; fi
          rm -f "$alvo"; printf 'telemetria: provisório removido %s (%s)\n' "$alvo" "$pmotivo"
        fi
      fi
      return 0
    }
    if [ "$ALL" -eq 1 ]; then
      exporta_ledger "$ROOT/thoughts/local/session-ledger"
      for c in "$ROOT"/thoughts/local/sessions/*/; do exporta_ledger "${c%/}/ledger"; done
    elif [ -n "$CASA" ]; then
      exporta_ledger "$CASA/ledger"
    else
      em_cada_casa exporta_ledger
    fi
    [ "$PEND" -eq 0 ] || exit 0
    printf 'telemetria: %d arquivo(s) novo(s) · %d já exportado(s) · destino %s\n' "$novos" "$ja" "$OUT"
    exit 0 ;;

  *) die2 "ação desconhecida: $ACTION (use append, mark, mark-read, last, list, count, pending, archive ou export)" ;;
esac
