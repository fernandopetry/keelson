#!/usr/bin/env bash
# eval-run.sh — runner da camada de evals de comportamento do MANTENEDOR (decisão 4.304).
#
# O que este script prova: dado um caso em evals/ (formato do `claude plugin eval`:
# prompt.md + graders/), executa cada braço (uma versão da doutrina) N vezes em
# workspace isolado, julga cada saída por grader e compõe um veredito CONSULTIVO
# por eixo — A / B / empate / HOLD (divergência intra-braço nunca vira média
# silenciosa). Rodada com --plant exige que o braço-plant (régua deliberadamente
# quebrada, ou saída defeituosa congelada — fonte deck:) REPROVE nos eixos declarados
# em <caso>/plant/expect.txt — plant aprovado invalida a rodada inteira (controle
# positivo, 4.186).
#
# Fonte de braço:
#   git:<ref>   → régua extraída de `git show <ref>:<regua>` — o caminho vem de `regua:`
#                 no frontmatter do prompt.md do CASO (relativo à raiz do repo), com
#                 `regua_inicio:`/`regua_fim:` opcionais (prefixos literais de linha: da
#                 linha que começa com o início até antes da que começa com o fim).
#                 Sem `regua:` declarada, `git:` é recusado (exit 2): a régua de um caso
#                 nunca é adivinhada (4.377); âncora declarada ausente ou fora de ordem é
#                 erro antes de qualquer braço rodar (4.379); extração vazia é erro,
#                 nunca régua inventada (4.156). `regua_anexos:` (lista separada por
#                 vírgula, 4.405) anexa arquivos inteiros do MESMO ref depois da régua —
#                 os templates canônicos que a régua referencia por caminho; anexo
#                 ausente no ref é AVISO (ref anterior à extração o tem inline).
#                 `regua_secoes:` (lista separada por vírgula, 4.505) traz seções do
#                 MESMO arquivo que ficam fora do intervalo — cada uma do heading
#                 declarado até o próximo `## ` — e as põe antes dele; ausente no ref é
#                 AVISO.
#   file:<path> → o arquivo inteiro é a régua.
#   Os dois --arm com régua byte-idêntica depois da extração → AVISO em stderr antes de
#   qualquer execução e a mesma linha no sumário; o exit não muda (4.506).
#   deck:<dir>  → SÓ no --plant: saída defeituosa congelada (os *.md do diretório, em
#                 geral <caso>/plant/deck/). O braço-plant não chama o executor — copia
#                 o deck para o workspace e roda só os graders. É o controle para modelo
#                 que recusa a régua quebrada e escreve a saída correta: ali o plant por
#                 régua deixa de exercitar os graders e a rodada sai inválida sem que
#                 nenhum grader esteja frouxo.
#
# Uso: eval-run.sh <case-dir> --arm NOME=FONTE --arm NOME=FONTE
#                  [--plant FONTE] [--runs N] [--model M] [--judge-model J]
#                  [--executor CMD] [--results DIR]
#
#   --arm       exatamente 2 braços; o veredito compara o 1º contra o 2º.
#   --plant     3º braço de controle; exige <caso>/plant/expect.txt. Fonte de régua
#               (git:/file:) ou deck:<dir> (saída defeituosa congelada, sem executor).
#   --runs      execuções por braço (default: frontmatter `runs:` do prompt.md, senão 2);
#               0 é recusado. Abaixo de 4, o sumário rotula a leitura como SINAL — piso
#               empírico da bancada (obs. 4.304), não garantia de confiabilidade.
#   --model     passa --model ao executor (default: frontmatter `model:`, senão o do executor).
#   --judge-model  modelo do juiz dos graders `llm` (default: o mesmo do --model). Fixe-o
#               ao comparar executores de modelos diferentes: com o juiz acompanhando o
#               executor, a diferença medida mistura quem escreve com quem julga.
#   (frontmatter `regua_minima: n/a — <motivo>` do caso: dispensa do braço mínimo que todo
#   caso com `regua:` carrega em arms/REGUA-MINIMA.md — 4.499; valor com ": " vai entre aspas.)
#   (frontmatter `tools:` do caso: lista de --allowedTools do executor; default
#   Read,Write,Edit,Glob,Grep — inclua Bash só quando o papel medido roda ferramenta.)
#   --executor  binário que roda o prompt (default: claude) — a suíte injeta um fake.
#               Toda chamada leva --strict-mcp-config: sem os MCP servers do usuário
#               (hermeticidade e custo — o arranque de MCP dominava o tempo de rodada).
#   --results   raiz das saídas (default: <case-dir>/results — gitignored, nunca versionar).
#   --timeout   teto em segundos por chamada ao executor (default: frontmatter `timeout:`,
#               senão 900); estouro mata o processo e a amostra é INVALIDA (4.389).
#
# Amostra INVALIDA (4.389): executor com exit ≠ 0, estouro do teto ou execução sem deck/
# NÃO vai aos graders — cada eixo recebe INVALIDO (HOLD por infra), motivo em infra.txt.
# Juiz com PASS e FAIL em linhas distintas (eco da instrução descontado) é INVALIDO.
# Duas rodadas no mesmo segundo ganham diretórios distintos (-2, -3, …).
#
# Graders suportados (frontmatter `type:`): llm (rubrica no corpo; juiz cego — vê só
# o deck, nunca a régua ou o nome do braço; responde `VEREDITO: PASS|FAIL`),
# file_exists (`path:` glob no workspace), regex (`pattern:` + `mode: contains|
# not_contains` + `path:` glob, default deck/*.md). Juiz sem veredito parseável conta
# INVALIDO e o eixo fica HOLD por falha de infra — rótulo distinto do HOLD por
# variância intra-braço (4.377).
#
# Custo/duração: somados dos campos total_cost_usd/duration_ms do JSON do executor —
# medidos ou declarados "nao medido", nunca estimados (4.239). O modelo usado é
# registrado no sumário (utilidade é sensível a modelo — 4.209).
# O sumário traz também a versão do plugin keelson ativo no executor (`plugin list` da
# CLI), e a largada avisa quando --results fica sob um diretório com AGENTS.md/CLAUDE.md:
# a sessão do executor herda plugin instalado e memória dos diretórios acima (4.501).
#
# Exit: 0 rodada válida (veredito emitido) · 2 uso/caso inválido · 3 RODADA
# INVÁLIDA (plant aprovado). Read-only fora de --results.
# Bash 3.2-compatível, awk POSIX, sem dependências novas.

set -u

die() { echo "eval-run: $*" >&2; exit 2; }

CASE="${1:-}"; [ -n "$CASE" ] || die "uso: eval-run.sh <case-dir> --arm NOME=FONTE --arm NOME=FONTE [opções]"
shift
[ -d "$CASE" ] || die "case-dir inexistente: $CASE"
[ -f "$CASE/prompt.md" ] || die "caso sem prompt.md: $CASE"
[ -d "$CASE/graders" ] || die "caso sem graders/: $CASE"

ARM1=""; ARM2=""; PLANT=""; RUNS=""; MODEL=""; JUDGE_MODEL=""; EXECUTOR="claude"; RESULTS=""; TIMEOUT=""
while [ $# -gt 0 ]; do
  case "$1" in
    --arm)      [ $# -ge 2 ] || die "--arm exige NOME=FONTE"
                if [ -z "$ARM1" ]; then ARM1="$2"; elif [ -z "$ARM2" ]; then ARM2="$2"
                else die "mais de 2 braços — o veredito é par a par"; fi; shift 2 ;;
    --plant)    [ $# -ge 2 ] || die "--plant exige FONTE"; PLANT="$2"; shift 2 ;;
    --runs)     [ $# -ge 2 ] || die "--runs exige N"; RUNS="$2"; shift 2 ;;
    --model)    [ $# -ge 2 ] || die "--model exige M"; MODEL="$2"; shift 2 ;;
    --judge-model) [ $# -ge 2 ] || die "--judge-model exige J"; JUDGE_MODEL="$2"; shift 2 ;;
    --executor) [ $# -ge 2 ] || die "--executor exige CMD"; EXECUTOR="$2"; shift 2 ;;
    --results)  [ $# -ge 2 ] || die "--results exige DIR"; RESULTS="$2"; shift 2 ;;
    --timeout)  [ $# -ge 2 ] || die "--timeout exige segundos"; TIMEOUT="$2"; shift 2 ;;
    *) die "opção desconhecida: $1" ;;
  esac
done
[ -n "$ARM1" ] && [ -n "$ARM2" ] || die "exatamente 2 --arm são obrigatórios"
if [ -n "$PLANT" ] && [ ! -f "$CASE/plant/expect.txt" ]; then
  die "--plant exige $CASE/plant/expect.txt (graders que o plant deve REPROVAR)"
fi

# Frontmatter do prompt.md: defaults de runs/model; corpo = prompt do braço.
fm() { # $1 chave → valor do frontmatter do prompt.md, sem aspas envolventes
  v="$(awk -v k="$1:" '/^---$/{c++;next} c==1 && $1==k {sub(/^[^:]*: */,""); print; exit}' "$CASE/prompt.md")"
  q="'"; v="${v%\"}"; v="${v#\"}"; v="${v%"$q"}"; v="${v#"$q"}"
  printf '%s' "$v"
}
[ -n "$RUNS" ] || RUNS="$(fm runs)"; [ -n "$RUNS" ] || RUNS=2
case "$RUNS" in ''|*[!0-9]*) die "--runs inválido: $RUNS" ;; esac
[ "$RUNS" -ge 1 ] || die "--runs inválido: $RUNS (mínimo 1 — rodada sem execução não é veredito, 4.377)"
[ -n "$MODEL" ] || MODEL="$(fm model)"
[ -n "$JUDGE_MODEL" ] || JUDGE_MODEL="$MODEL"
TOOLS="$(fm tools)"; [ -n "$TOOLS" ] || TOOLS="Read,Write,Edit,Glob,Grep"   # frontmatter `tools:` — só quando o papel medido precisa executar (ex.: gate que roda ferramenta)
[ -n "$TIMEOUT" ] || TIMEOUT="$(fm timeout)"; [ -n "$TIMEOUT" ] || TIMEOUT=900
case "$TIMEOUT" in ''|*[!0-9]*) die "--timeout inválido: $TIMEOUT (segundos inteiros)" ;; esac
[ "$TIMEOUT" -ge 1 ] || die "--timeout inválido: $TIMEOUT (mínimo 1)"
PROMPT_BODY="$(awk '/^---$/{c++;next} c>=2' "$CASE/prompt.md")"
[ -n "$PROMPT_BODY" ] || die "prompt.md sem corpo após o frontmatter"

# braço mínimo (4.499): caso que declara `regua:` mede uma régua de doutrina e nasce com
# arms/REGUA-MINIMA.md (só formato, zero princípio — regra × default do modelo) ou com a
# dispensa motivada `regua_minima: n/a — <motivo>` no frontmatter. Caso anterior à regra
# fica listado em <evals>/regua-minima-pendentes.txt e segue com AVISO; caso fora da
# lista é recusado antes de gastar execução.
if [ -n "$(fm regua)" ] && [ ! -f "$CASE/arms/REGUA-MINIMA.md" ]; then
  case "$(fm regua_minima)" in
    "n/a — "?*|"n/a - "?*) ;;
    *) rm_abs="$(cd "$CASE" && pwd)"   # CASE="." ou com barra final: nome e pasta-mãe saem do caminho real
       rm_nome="$(basename "$rm_abs")"; rm_pend="$(dirname "$rm_abs")/regua-minima-pendentes.txt"
       if [ -f "$rm_pend" ] && grep -qxF -- "$rm_nome" "$rm_pend"; then
         echo "AVISO: caso $rm_nome sem braço mínimo (arms/REGUA-MINIMA.md) — pendente em $rm_pend; escreva o braço e tire a linha ao re-rodar" >&2
       else
         die "caso com 'regua:' exige $CASE/arms/REGUA-MINIMA.md (só formato, zero princípio) ou 'regua_minima: n/a — <motivo>' no frontmatter do prompt.md (4.499)"
       fi ;;
  esac
fi

TS="${EVAL_RUN_TS:-$(date +%Y%m%d-%H%M%S)}"   # EVAL_RUN_TS: só para a suíte (colisão de segundo)
[ -n "$RESULTS" ] || RESULTS="$CASE/results"
case "$RESULTS" in /*) ;; *) RESULTS="$PWD/$RESULTS" ;; esac  # subshells fazem cd — caminho relativo quebraria
RES="$RESULTS/$TS"

# executor sob teto de tempo (4.389): sem `timeout(1)` garantido (macOS), o processo vai
# para background e é morto ao estourar — a rodada nunca pendura por um executor travado.
# Devolve o exit do comando, ou 124 no estouro (convenção do timeout(1)).
exec_timeout() {
  et_t="$1"; shift
  "$@" &
  et_pid=$!
  et_n=0
  while kill -0 "$et_pid" 2>/dev/null; do
    if [ "$et_n" -ge "$et_t" ]; then
      kill "$et_pid" 2>/dev/null; sleep 1; kill -9 "$et_pid" 2>/dev/null
      wait "$et_pid" 2>/dev/null
      return 124
    fi
    sleep 1; et_n=$((et_n + 1))
  done
  wait "$et_pid"
}

# ---------- régua por fonte ----------
regua_para() { # $1 fonte → imprime a régua no stdout
  case "$1" in
    git:*)
      ref="${1#git:}"
      rp="$(fm regua)"
      [ -n "$rp" ] || die "fonte $1 exige 'regua:' no frontmatter de $CASE/prompt.md (caminho relativo à raiz do repo; regua_inicio:/regua_fim: opcionais) — a régua de um caso nunca é adivinhada (4.377)"
      ri="$(fm regua_inicio)"; rf="$(fm regua_fim)"
      conteudo="$(git show "$ref:$rp" 2>/dev/null)" || die "régua inexistente em $1 ($ref:$rp)"
      [ -n "$conteudo" ] || die "régua vazia em $1 ($ref:$rp)"
      # âncoras declaradas são validadas ANTES de qualquer braço rodar (4.379): início
      # presente; fim presente e DEPOIS do início — fim ausente capturava o resto do
      # arquivo em silêncio e o runner julgava a régua errada com exit 0
      li=0
      if [ -n "$ri" ]; then
        li="$(printf '%s\n' "$conteudo" | awk -v a="$ri" 'index($0, a) == 1 { print NR; exit }')"
        [ -n "$li" ] || die "âncora inicial '$ri' ausente em $ref:$rp (regua_inicio: do caso)"
      fi
      if [ -n "$rf" ]; then
        lf="$(printf '%s\n' "$conteudo" | awk -v b="$rf" -v s="$li" 'NR > s && index($0, b) == 1 { print NR; exit }')"
        [ -n "$lf" ] || die "âncora final '$rf' ausente ou antes da inicial em $ref:$rp (regua_fim: do caso)"
      fi
      out="$(printf '%s\n' "$conteudo" \
        | awk -v a="$ri" -v b="$rf" 'BEGIN { f = (a == "") } b != "" && index($0, b) == 1 { f = 0 } a != "" && index($0, a) == 1 { f = 1 } f')"
      [ -n "$out" ] || die "extração vazia da régua em $1 ($rp entre '$ri' e '$rf')"
      # seções nomeadas (4.505): trechos do MESMO arquivo que o leitor real recebe além do
      # intervalo — a seção Gotchas, que o scribe lê junto das etapas. Cada uma vai do
      # heading declarado até o próximo heading de nível 2 e entra ANTES do intervalo,
      # como no arquivo. Ausente neste ref é aviso: o ref anterior à seção não a tem.
      rs="$(fm regua_secoes)"
      if [ -n "$rs" ]; then
        printf '%s\n' "$rs" | tr ',' '\n' | while IFS= read -r sp; do
          sp="$(printf '%s' "$sp" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//')"
          [ -n "$sp" ] || continue
          sc="$(printf '%s\n' "$conteudo" | awk -v a="$sp" 'f && /^## / { exit } index($0, a) == 1 { f = 1 } f')"
          if [ -n "$sc" ]; then printf '%s\n\n' "$sc"
          else echo "AVISO: seção da régua ausente em $ref: '$sp' de $rp — braço $1 segue sem ela (regua_secoes: do caso)" >&2; fi
        done
      fi
      printf '%s\n' "$out"
      # anexos (4.405): arquivos que a régua passou a referenciar fora do próprio corpo
      # (templates canônicos) entram inteiros depois dela, na ordem declarada; ausente
      # NESTE ref é aviso, nunca erro — o ref anterior à extração ainda o carrega inline
      ra="$(fm regua_anexos)"
      if [ -n "$ra" ]; then
        printf '%s\n' "$ra" | tr ',' '\n' | while IFS= read -r ap; do
          ap="$(printf '%s' "$ap" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//')"  # [[:space:]]: BSD sed lê \t em colchete como 't' literal
          [ -n "$ap" ] || continue
          if ac="$(git show "$ref:$ap" 2>/dev/null)" && [ -n "$ac" ]; then
            printf '\n---\n<!-- anexo da régua: %s -->\n%s\n' "$ap" "$ac"
          else
            echo "AVISO: anexo da régua ausente em $ref: $ap — braço $1 segue só com a régua principal (regua_anexos: do caso)" >&2
          fi
        done
      fi ;;
    file:*)
      p="${1#file:}"
      [ -f "$p" ] || die "régua inexistente: $p"
      cat "$p" ;;
    deck:*) die "fonte deck: só vale no --plant (saída congelada não é braço de comparação): $1" ;;
    *) die "fonte de braço inválida (git:<ref> ou file:<path>): $1" ;;
  esac
}

# deck plantado: diretório com pelo menos um .md — conferido antes de qualquer braço rodar
deck_plant_ok() { # $1 fonte deck:<dir>
  dp="${1#deck:}"
  [ -d "$dp" ] || die "deck do plant inexistente: $dp"
  [ -n "$(find "$dp" -maxdepth 1 -name '*.md' 2>/dev/null | head -1)" ] || die "deck do plant sem .md: $dp"
  # O workspace do plant congelado só tem deck/: grader de arquivo (file_exists/regex) que
  # o expect.txt cita e que olha FORA de deck/ julgaria arquivo ausente — FAIL sem ter
  # detectado nada, e o sumário diria "plant reprovado (ok)". Recusa antes de rodar.
  while IFS= read -r dg; do
    [ -n "$dg" ] || continue
    [ -f "$CASE/graders/$dg.md" ] || continue   # grader inexistente é acusado na agregação
    dt="$(awk '/^---$/{c++;next} c==1 && $1=="type:"{print $2; exit}' "$CASE/graders/$dg.md")"
    case "$dt" in file_exists|regex) ;; *) continue ;; esac
    dpath="$(awk '/^---$/{c++;next} c==1 && $1=="path:"{sub(/^[^:]*: */,""); print; exit}' "$CASE/graders/$dg.md")"
    [ -n "$dpath" ] || dpath="deck/*.md"
    case "$dpath" in
      deck/*) ;;
      *) die "plant deck: não serve ao grader $dg ($dt com path: $dpath, fora de deck/) — o workspace do plant congelado só tem deck/; use plant por régua neste caso ou tire o eixo do expect.txt" ;;
    esac
  done < "$CASE/plant/expect.txt"
}

# ---------- execução de um braço ----------
executa() { # $1 nome  $2 fonte
  nome="$1"; fonte="$2"
  i=1
  while [ "$i" -le "$RUNS" ]; do
    ws="$RES/run/$nome-r$i"
    mkdir -p "$ws/deck"
    case "$fonte" in
      deck:*)
        # plant por saída congelada: o executor não roda; os graders julgam o deck defeituoso
        cp "${fonte#deck:}"/*.md "$ws/deck/" || die "cópia do deck do plant falhou: ${fonte#deck:}"
        julga_workspace "$nome" "$ws"
        i=$((i + 1)); continue ;;
    esac
    regua_para "$fonte" > "$ws/REGUA.md"
    if [ -d "$CASE/fixtures" ]; then cp -R "$CASE/fixtures/." "$ws/" || die "cópia de fixtures falhou"; fi
    ( cd "$ws" && exec_timeout "$TIMEOUT" "$EXECUTOR" -p "$PROMPT_BODY" --output-format json \
        --strict-mcp-config \
        --permission-mode acceptEdits --allowedTools "$TOOLS" \
        ${MODEL:+--model "$MODEL"} > raw.json 2> stderr.log )
    rc=$?
    # Amostra inválida (4.389): executor que falhou, estourou o tempo ou terminou sem
    # deck NÃO vai aos graders — um juiz lendo deck vazio pode aprovar por acidente e
    # transformar falha de infra em evidência favorável. Cada grader recebe INVALIDO
    # (→ HOLD por infra, rótulo da 4.377) e o motivo fica em infra.txt no workspace.
    motivo=""
    if [ $rc -eq 124 ]; then motivo="executor estourou o teto de ${TIMEOUT}s"
    elif [ $rc -ne 0 ]; then motivo="executor saiu $rc"
    elif [ -z "$(find "$ws/deck" -name '*.md' 2>/dev/null | head -1)" ]; then motivo="executor terminou sem escrever deck/"
    fi
    if [ -n "$motivo" ]; then
      echo "eval-run: aviso — $nome-r$i: $motivo — amostra INVALIDA, graders não rodam" >&2
      printf '%s\n' "$motivo" > "$ws/infra.txt"
      for g in "$CASE"/graders/*.md; do
        [ -f "$g" ] || continue
        printf 'INVALIDO\n' >> "$RES/agg/$(basename "$g" .md).$nome"
      done
    else
      julga_workspace "$nome" "$ws"
    fi
    i=$((i + 1))
  done
}

# ---------- graders ----------
julga_workspace() { # $1 braço  $2 workspace
  braco="$1"; ws="$2"
  for g in "$CASE"/graders/*.md; do
    [ -f "$g" ] || continue
    gname="$(basename "$g" .md)"
    gtype="$(awk '/^---$/{c++;next} c==1 && $1=="type:"{print $2; exit}' "$g")"
    verdict="INVALIDO"
    case "$gtype" in
      llm)
        jp="$ws/judge-$gname.txt"
        {
          awk '/^---$/{c++;next} c>=2' "$g"
          printf '\n---\nDECK AVALIADO (julgue somente o que está abaixo):\n'
          for f in "$ws"/deck/*.md; do
            [ -f "$f" ] || continue
            printf '\n### arquivo: %s\n' "$(basename "$f")"
            cat "$f"
          done
          printf '\nResponda com exatamente uma linha final: "VEREDITO: PASS" ou "VEREDITO: FAIL", precedida de 1 linha de motivo.\n'
        } > "$jp"
        jd="$ws/judge-$gname"
        mkdir -p "$jd"
        jprompt="$(cat "$jp")"   # ler ANTES do cd do subshell — jp pode ser relativo
        ( cd "$jd" && exec_timeout "$TIMEOUT" "$EXECUTOR" -p "$jprompt" --output-format json \
            --strict-mcp-config \
            --permission-mode acceptEdits --allowedTools "Read" \
            ${JUDGE_MODEL:+--model "$JUDGE_MODEL"} > raw.json 2> stderr.log ) || true
        # Veredito conflitante é INVALIDO (4.389): linha que cita PASS e FAIL juntos é eco
        # da instrução e não conta; sobrando PASS e FAIL em linhas distintas, o juiz não
        # concluiu — nunca "o último vence" em silêncio.
        vs="$(tr -d '\r' < "$jd/raw.json" 2>/dev/null | sed 's/\\n/\
/g' | grep 'VEREDITO' | grep -vE 'PASS.*FAIL|FAIL.*PASS' | grep -oE 'VEREDITO: ?(PASS|FAIL)' | grep -oE 'PASS|FAIL' | sort -u)"
        case "$(printf '%s' "$vs" | tr '\n' ' ')" in
          "PASS"|"PASS ") verdict="PASS" ;;
          "FAIL"|"FAIL ") verdict="FAIL" ;;
          *) verdict="INVALIDO" ;;
        esac
        ;;
      file_exists)
        glob="$(awk '/^---$/{c++;next} c==1 && $1=="path:"{sub(/^[^:]*: */,""); print; exit}' "$g")"
        [ -n "$glob" ] || die "grader $gname (file_exists) sem path:"
        # expansão de glob do grader é o próprio teste — relativa ao workspace, para que
        # espaço no caminho de --results/caso não quebre a expansão (4.389)
        # shellcheck disable=SC2086
        if ( cd "$ws" && set -- $glob && [ -e "$1" ] ); then verdict="PASS"; else verdict="FAIL"; fi
        ;;
      regex)
        pat="$(awk '/^---$/{c++;next} c==1 && $1=="pattern:"{sub(/^[^:]*: */,""); print; exit}' "$g")"
        modo="$(awk '/^---$/{c++;next} c==1 && $1=="mode:"{print $2; exit}' "$g")"
        glob="$(awk '/^---$/{c++;next} c==1 && $1=="path:"{sub(/^[^:]*: */,""); print; exit}' "$g")"
        [ -n "$pat" ] || die "grader $gname (regex) sem pattern:"
        [ -n "$glob" ] || glob="deck/*.md"
        hit=1
        # expansão de glob do grader é o próprio teste (relativa ao workspace — 4.389)
        # shellcheck disable=SC2086
        ( cd "$ws" && set -- $glob && [ -e "$1" ] && grep -qE "$pat" "$@" 2>/dev/null ) && hit=0
        case "$modo" in
          not_contains) [ $hit -ne 0 ] && verdict="PASS" || verdict="FAIL" ;;
          *)            [ $hit -eq 0 ] && verdict="PASS" || verdict="FAIL" ;;
        esac
        ;;
      *) die "grader $gname com type desconhecido: '$gtype'" ;;
    esac
    printf '%s\n' "$verdict" >> "$RES/agg/$gname.$braco"
  done
}

N1="${ARM1%%=*}"; F1="${ARM1#*=}"
N2="${ARM2%%=*}"; F2="${ARM2#*=}"
[ "$N1" != "$N2" ] || die "os 2 braços precisam de nomes distintos"
# Falha cedo, antes de gastar execução — no shell corrente, para o die encerrar o script.
# As duas réguas ficam em diretório temporário fora de --results só para a comparação:
# braços com régua byte-idêntica (dois refs em que o trecho extraído não mudou) não são
# A/B, são 2×N execuções da mesma régua. Aviso, nunca recusa — medir piso de ruído com a
# mesma régua nos dois braços é uso legítimo (4.506).
RT="$(mktemp -d "${TMPDIR:-/tmp}/eval-run.XXXXXX")" || die "não consegui criar diretório temporário"
trap 'rm -rf "$RT"' EXIT
regua_para "$F1" > "$RT/r1"
regua_para "$F2" > "$RT/r2"
IGUAIS_L=""
if cmp -s "$RT/r1" "$RT/r2"; then
  IGUAIS_L="AVISO: réguas idênticas nos braços $N1 e $N2 — a rodada não compara nada: leia como $((RUNS * 2)) execuções da mesma régua (piso de ruído), não como A/B (4.506)"
  echo "$IGUAIS_L" >&2
fi
case "$PLANT" in
  "") ;;
  deck:*) deck_plant_ok "$PLANT" ;;
  *) regua_para "$PLANT" > /dev/null ;;
esac

# só depois das réguas validadas: rodada recusada não deixa diretório em results/ (4.379)
# Duas rodadas no mesmo segundo (ou EVAL_RUN_TS repetido) nunca compartilham agg/ —
# os vereditos somariam e o sumário mentiria (4.389): sufixo -2, -3, … como o ledger.
if [ -e "$RES" ]; then
  n=2; while [ -e "$RESULTS/$TS-$n" ]; do n=$((n + 1)); done
  RES="$RESULTS/$TS-$n"
fi
mkdir -p "$RES/agg" || die "não consegui criar $RES"

# Contexto ambiente do executor (4.501/4.503). O `claude -p` carrega a memória de projeto
# do workspace e de todo diretório acima: com --results sob um diretório que tem AGENTS.md
# ou CLAUDE.md, esse arquivo entra em todos os braços. Aviso, nunca recusa — o caminho é
# resolvido (links e ".." inclusive) depois que o diretório existe.
amb_d="$(cd -P "$RES" 2>/dev/null && pwd -P)"
while [ -n "$amb_d" ] && [ "$amb_d" != "/" ]; do
  amb_d="$(dirname "$amb_d")"
  for amb_f in AGENTS.md CLAUDE.md CLAUDE.local.md; do
    if [ -f "$amb_d/$amb_f" ]; then
      echo "AVISO: --results fica sob $amb_d, que tem $amb_f — o executor carrega essa memória de projeto em todos os braços (4.501); aponte --results para fora quando o caso mede ausência de doutrina" >&2
      amb_d=""; break
    fi
  done
done
# Versão do plugin keelson ativo no executor: medida pela própria CLI ou declarada não
# medida, nunca presumida (4.239). Só a CLI `claude` responde `plugin list`; o id varia
# por marketplace (keelson@<origem>), então todas as entradas keelson@ entram na linha.
plug_l="plugin keelson no executor: nao medido (executor não é a CLI claude)"
if [ "$(basename "$EXECUTOR")" = "claude" ]; then
  plug_out="$( cd "$RES" && exec_timeout 20 "$EXECUTOR" plugin list 2>/dev/null )"; plug_rc=$?
  plug_v="$(printf '%s\n' "$plug_out" | awk '
    /keelson@/ { id = $0; sub(/^[^k]*/, "", id); sub(/[ \t].*$/, "", id); next }
    id != "" && /Version:/ { v = $0; sub(/^.*Version:[ \t]*/, "", v); sub(/[ \t].*$/, "", v)
                             out = out (out == "" ? "" : " · ") id " " v; id = "" }
    END { print out }')"
  if [ "$plug_rc" -ne 0 ]; then plug_l="plugin keelson no executor: nao medido (plugin list saiu $plug_rc)"
  elif [ -z "$plug_v" ]; then plug_l="plugin keelson no executor: nao medido (nenhum keelson@ na lista da CLI)"
  else plug_l="plugin keelson no executor: $plug_v"; fi
fi
executa "$N1" "$F1"
executa "$N2" "$F2"
[ -z "$PLANT" ] || executa plant "$PLANT"

# ---------- agregação ----------
conta() { c="$(grep -c "^$2\$" "$RES/agg/$1" 2>/dev/null)"; echo "${c:-0}"; }
status_braco() { # PASS | FAIL | VARIANCIA | INVALIDO para $1=grader $2=braço
  p="$(conta "$1.$2" PASS)"; f="$(conta "$1.$2" FAIL)"; i="$(conta "$1.$2" INVALIDO)"
  # INVALIDO (juiz sem veredito, braço sem amostra) é falha de infra — nunca se
  # confunde com variância de comportamento (4.377)
  if [ "$i" -gt 0 ]; then echo "INVALIDO"
  elif [ "$p" -gt 0 ] && [ "$f" -gt 0 ]; then echo "VARIANCIA"
  elif [ "$p" -gt 0 ]; then echo "PASS"
  elif [ "$f" -gt 0 ]; then echo "FAIL"
  else echo "INVALIDO"; fi
}

SUM="$RES/summary.md"
{
  echo "# eval-run — $(basename "$CASE")"
  echo "braços: $N1=$F1 · $N2=$F2${PLANT:+ · plant=$PLANT}"
  [ -z "$IGUAIS_L" ] || echo "$IGUAIS_L"
  runs_note=""
  [ "$RUNS" -ge 4 ] || runs_note=" (abaixo do piso empírico da bancada, 4 — obs. 4.304: leitura como sinal, não como comparação)"
  juiz_note=""; [ "$JUDGE_MODEL" = "$MODEL" ] || juiz_note=" · juiz: $JUDGE_MODEL"
  echo "runs por braço: $RUNS$runs_note · modelo: ${MODEL:-default do executor}$juiz_note · executor: $(basename "$EXECUTOR")"
  echo
  echo "## Veredito por eixo (consultivo — 4.304)"
} > "$SUM"

for g in "$CASE"/graders/*.md; do
  gname="$(basename "$g" .md)"
  s1="$(status_braco "$gname" "$N1")"; s2="$(status_braco "$gname" "$N2")"
  if [ "$s1" = "INVALIDO" ] || [ "$s2" = "INVALIDO" ]; then vered="HOLD (sem veredito válido — falha de infra/juiz, não variância)"
  elif [ "$s1" = "VARIANCIA" ] || [ "$s2" = "VARIANCIA" ]; then vered="HOLD (variância intra-braço)"
  elif [ "$s1" = "$s2" ]; then vered="empate ($s1 nos dois)"
  elif [ "$s1" = "PASS" ]; then vered="$N1"
  else vered="$N2"; fi
  echo "- $gname: $N1=$s1 · $N2=$s2 → $vered" >> "$SUM"
done

RC=0
if [ -n "$PLANT" ]; then
  echo >> "$SUM"; echo "## Plant (controle positivo — 4.186)" >> "$SUM"
  furos=0
  while IFS= read -r gname; do
    [ -n "$gname" ] || continue
    [ -f "$CASE/graders/$gname.md" ] || die "plant/expect.txt cita grader inexistente: $gname"
    p="$(conta "$gname.plant" PASS)"
    inv="$(conta "$gname.plant" INVALIDO)"
    if [ "$p" -gt 0 ]; then
      echo "- $gname: plant APROVADO ($p PASS) — o grader não detecta o defeito plantado" >> "$SUM"
      furos=$((furos + 1))
    elif [ "$inv" -gt 0 ]; then
      echo "- $gname: plant sem veredito válido ($inv INVALIDO) — não prova detecção" >> "$SUM"
      furos=$((furos + 1))
    else
      echo "- $gname: plant reprovado — grader detecta o defeito (ok)" >> "$SUM"
    fi
  done < "$CASE/plant/expect.txt"
  if [ "$furos" -gt 0 ]; then
    echo >> "$SUM"; echo "**RODADA INVÁLIDA**: $furos grader(s) aprovaram o plant — veredito acima não é evidência." >> "$SUM"
    RC=3
  fi
fi

# ---------- custo (medido ou omitido, nunca estimado — 4.239) ----------
# LC_ALL=C no somatório (4.420): sob LC_NUMERIC com vírgula decimal (pt_BR) o awk lê
# "0.57" como 0 e o sumário imprimia US$0,0000 — custo falso com cara de medido.
custo_l="custo: nao medido"; dur_l="duracao: nao medida"
jsons="$(find "$RES/run" -name raw.json 2>/dev/null)"
if [ -n "$jsons" ]; then
  tot="$(printf '%s\n' "$jsons" | wc -l | tr -d ' ')"
  soma="$(find "$RES/run" -name raw.json -exec grep -ho '"total_cost_usd":[0-9.]*' {} + 2>/dev/null \
    | LC_ALL=C awk -F: '{s+=$2; n++} END{if(n>0) printf "%.4f %d", s, n}')"
  if [ -n "$soma" ]; then
    val="${soma% *}"; n="${soma#* }"
    if [ "$n" = "$tot" ]; then custo_l="custo: US\$$val ($n chamadas)"
    else custo_l="custo: nao medido ($n de $tot chamadas com campo)"; fi
  fi
  dsoma="$(find "$RES/run" -name raw.json -exec grep -ho '"duration_ms":[0-9]*' {} + 2>/dev/null \
    | awk -F: '{s+=$2; n++} END{if(n>0) printf "%d %d", s, n}')"
  if [ -n "$dsoma" ]; then
    dv="${dsoma% *}"; dn="${dsoma#* }"
    [ "$dn" = "$tot" ] && dur_l="duracao: $((dv / 1000))s somados" || dur_l="duracao: nao medida"
  fi
fi
{ echo; echo "## Telemetria"; echo "- $custo_l"; echo "- $dur_l"; echo "- $plug_l"; echo "- resultados: $RES"; } >> "$SUM"

cat "$SUM"
exit $RC
