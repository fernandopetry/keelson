#!/usr/bin/env bash
# state.sh — ponto único de leitura do estado de um projeto keelson para MÁQUINA
# (decisão 4.517). Contrato do JSON (campos, enums, versão do schema, degradação):
# docs/_meta/conventions/state-contract.md — dono único; este cabeçalho só diz o uso.
#
# Uso: state.sh <raiz-do-projeto> --json [--slug <slug>] [--docs-root <dir>]
#                                        [--stale-min N] [--now <epoch>] [--sem-processos]
#
#   <raiz-do-projeto>  diretório do projeto consumidor (onde vive a ficha)
#   --json             formato de saída (único hoje; obrigatório — a flag nomeia o contrato)
#   --slug             restringe `slugs` e `runs` a um slug
#   --docs-root        raiz dos slugs (default: `docsRoot` da ficha via ficha.sh; sem
#                      ficha legível: `docs`, com a degradação declarada no JSON)
#   --stale-min        limiar de inatividade da régua de dona (default 20 — o do claim)
#   --now              fixa o "agora" da inatividade (teste)
#   --sem-processos    o leitor não enxerga os processos da máquina (container): a
#                      régua de dona não os consulta e `inativa` sai `dona: incerta`;
#                      as sessões do Claude Code não são lidas (`sessoes_claude: null`)
#
# COMPÕE, nunca re-deriva: nós e arestas vêm do graph.sh (--format=tsv), achados do
# graph.sh --check e do index-check.sh, pausas do pause.sh, fila de épico do
# epic-state.sh, runs em andamento do run-state.sh list, sessões do Claude Code abertas no
# projeto do run-state.sh sessions (4.542), telemetria dos lotes que o
# ledger.sh export gravou na referência git da telemetria (4.526; pasta de versão anterior ainda é lida). Fonte que falha vira item de
# `degradacoes` — o JSON sai mesmo assim; campo que não se mediu não se inventa.
#
# Exit: 0 JSON emitido (inclusive degradado) · 2 uso incorreto ou raiz inexistente.
# Read-only. Bash 3.2+ e awk POSIX, sem dependências novas; determinístico byte a byte
# para o mesmo disco e o mesmo --now.

set -u
LC_ALL=C
export LC_ALL

die2() { echo "ERRO: $*" >&2; exit 2; }
usage() { sed -n '2,18p' "$0" | sed 's/^# \{0,1\}//'; }

HERE="$(cd "$(dirname "$0")" && pwd)"
SCHEMA=1

unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_PREFIX
ROOT="${1:-}"
[ -n "$ROOT" ] || { usage >&2; exit 2; }
case "$ROOT" in -h|--help) usage; exit 0 ;; esac
[ -d "$ROOT" ] || die2 "raiz não existe: $ROOT"
ROOT="$(cd "$ROOT" && pwd)"
shift

JSON=0; ONLY=""; DOCS=""; STALE=20; NOW=""; SEMPROC_ARG=""
while [ $# -gt 0 ]; do
  case "$1" in
    --json) JSON=1 ;;
    --slug) shift; [ $# -gt 0 ] || die2 "--slug exige um valor"; ONLY="$1" ;;
    --docs-root) shift; [ $# -gt 0 ] || die2 "--docs-root exige um valor"; DOCS="$1" ;;
    --stale-min) shift; [ $# -gt 0 ] || die2 "--stale-min exige N"; STALE="$1" ;;
    --now) shift; [ $# -gt 0 ] || die2 "--now exige <epoch>"; NOW="$1" ;;
    --sem-processos) SEMPROC_ARG="--sem-processos" ;;
    -h|--help) usage; exit 0 ;;
    *) die2 "opção desconhecida: $1" ;;
  esac
  shift
done
[ "$JSON" -eq 1 ] || die2 "informe o formato: --json (único disponível)."
case "$ONLY" in */*|*" "*) die2 "slug inválido: $ONLY" ;; esac
case "$STALE" in ''|*[!0-9]*) die2 "--stale-min inválido: $STALE" ;; esac
case "$NOW" in *[!0-9]*) die2 "--now inválido: $NOW" ;; esac
NOW_EPOCH="${NOW:-$(date +%s)}"
IN_GIT=0
command -v git >/dev/null 2>&1 && git -C "$ROOT" rev-parse --git-dir >/dev/null 2>&1 && IN_GIT=1

# primeira linha de um texto, sem TAB (vira campo de registro)
linha1() { sed -n 1p | tr '\t' ' '; }

emit_meta() {
  ver="$(sed -n 's/^[[:space:]]*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$HERE/../.claude-plugin/plugin.json" 2>/dev/null | sed -n 1p)"
  printf 'meta\t%s\t%s\t%s\n' "$SCHEMA" "$ver" "$DOCS"
}

# emit_slug <slug> — registros de um slug, em ordem fixa
emit_slug() {
  s="$1"; d="$DOCS_ABS/$s"
  printf 'slug\t%s\n' "$s"

  # títulos (4.521): o H1 de cada artefato, lido como está — INDEX dá o do slug,
  # `# SPEC-NNN: …` / `# PLAN-MMM: …` o do artefato; H1 fora da forma não vira título
  set --
  for f in "$d"/INDEX.md "$d"/specs/SPEC-*.md "$d"/plans/PLAN-*.md; do [ -f "$f" ] && set -- "$@" "$f"; done
  [ $# -eq 0 ] || awk '
    FNR == 1 { visto = 0 }
    visto { next }
    /^## / { visto = 1; next }
    /^# / {
      visto = 1; t = $0; sub(/\r$/, "", t); sub(/^# +/, "", t); gsub(/\t/, " ", t); sub(/ +$/, "", t)
      if (FILENAME ~ /\/INDEX\.md$/) { if (t != "") printf "tit\t@slug\t%s\n", t; next }
      if (match(t, /^(SPEC|PLAN)-[0-9]+: */)) {
        id = substr(t, 1, RLENGTH); sub(/: *$/, "", id); t = substr(t, RLENGTH + 1)
        if (t != "") printf "tit\t%s\t%s\n", id, t
      }
    }' "$@"

  # datas e título de cada TASK (4.541): fato do task-dates.sh, antes dos nós do grafo
  if [ -d "$d/tasks" ] && [ -f "$HERE/task-dates.sh" ]; then
    td="$(bash "$HERE/task-dates.sh" list "$d" 2>/dev/null)"; rc=$?
    if [ "$rc" -ne 0 ]; then printf 'degr\ttask-datas\t%s\n' "task-dates.sh saiu $rc"
    elif [ -n "$td" ]; then printf '%s\n' "$td" | sed 's/^/tkd	/'; fi
  fi

  # grafo: só quando há fonte que o graph.sh aceita (o próprio script recusa slug sem elas)
  tem=0
  for f in "$d"/specs/SPEC-*.md "$d"/plans/PLAN-*.md "$d"/tasks/TASK-*.md "$d"/briefs/BRIEF-*-avulso.md; do
    [ -f "$f" ] && { tem=1; break; }
  done
  if [ "$tem" -eq 1 ]; then
    tsv="$(bash "$HERE/graph.sh" "$d" --format=tsv 2>/dev/null)"; rc=$?
    if [ "$rc" -ge 2 ]; then
      printf 'degr\tgrafo\t%s\n' "$(bash "$HERE/graph.sh" "$d" --format=tsv 2>&1 >/dev/null | linha1)"
    else
      printf '%s\n' "$tsv" | awk -F'\t' '
        # valor do atributo k na coluna attrs: vai até o próximo " chave=" (graph-contract §4)
        function attr(a, k,   p, r) {
          p = index(" " a, " " k "="); if (p == 0) return ""
          r = substr(" " a, p + length(k) + 2)
          if (match(r, / [a-z_]+=/)) r = substr(r, 1, RSTART - 1)
          return r
        }
        function cls(st) {
          if (st == "Todo") return "todo"; if (st == "In Progress") return "in_progress"
          if (st == "Done") return "done"; if (st == "Blocked") return "blocked"; return "outro"
        }
        $1 == "node" && $2 == "SPEC" { ns++; SID[ns] = $3; SST[ns] = attr($5, "status"); SAR[ns] = $4 }
        $1 == "node" && $2 == "PLAN" { np++; PID[np] = $3; PST[np] = attr($5, "status"); PAR[np] = $4 }
        $1 == "node" && $2 == "TASK" { nt++; TID[nt] = $3; TST[$3] = cls(attr($5, "status")); TWV[$3] = attr($5, "wave"); TSR[$3] = attr($5, "status"); TFL[$3] = $4 }
        $1 == "edge" && $2 == "belongs-to" { TPL[$3] = $4 }
        END {
          for (i = 1; i <= ns; i++) printf "spec\t%s\t%s\t%s\n", SID[i], SST[i], SAR[i]
          for (i = 1; i <= nt; i++) { t = TID[i]; printf "tk\t%s\t%s\t%s\t%s\t%s\t%s\n", t, ((t in TPL) ? TPL[t] : "-"), TWV[t], TSR[t], TST[t], TFL[t] }
          for (i = 1; i <= nt; i++) {
            t = TID[i]; p = (t in TPL) ? TPL[t] : "-"
            C[p, "total"]++; C[p, TST[t]]++
            if (p != "-" && TWV[t] ~ /^[0-9]+$/) { w = TWV[t] + 0; WN[p, w]++; WC[p, w, TST[t]]++; if (w > WMAX[p]) WMAX[p] = w }
            if (p != "-" && TWV[t] != "") {
              if (!((p, TWV[t]) in WSEEN)) { WSEEN[p, TWV[t]] = 1; WT[p]++; WOPEN[p, TWV[t]] = 0 }
              if (TST[t] != "done") WOPEN[p, TWV[t]]++
            }
          }
          for (k in WSEEN) { split(k, kk, SUBSEP); if (WOPEN[k] == 0) WD[kk[1]]++ }
          for (i = 1; i <= np; i++) { p = PID[i]
            for (w = 1; w <= WMAX[p]; w++) if ((p, w) in WN)
              printf "wave\t%s\t%d\t%d\t%d\t%d\t%d\t%d\t%d\n", p, w, WN[p, w], WC[p, w, "todo"], WC[p, w, "in_progress"], WC[p, w, "done"], WC[p, w, "blocked"], WC[p, w, "outro"]
            printf "plan\t%s\t%s\t%s\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%d\n", p, PST[i], PAR[i], C[p, "total"], C[p, "todo"], C[p, "in_progress"], C[p, "done"], C[p, "blocked"], C[p, "outro"], WT[p], WD[p] }
          printf "soltas\t%d\t%d\t%d\t%d\t%d\t%d\n", C["-", "total"], C["-", "todo"], C["-", "in_progress"], C["-", "done"], C["-", "blocked"], C["-", "outro"]
        }'
      chk="$(bash "$HERE/graph.sh" "$d" --check 2>/dev/null)"; rc=$?
      if [ "$rc" -ge 2 ]; then
        printf 'degr\tgrafo-check\t%s\n' "graph.sh --check saiu $rc"
      else
        printf '%s\n' "$chk" | awk -F'\t' '$1=="ERROR"{e++; if ($3 ~ / \[concluida\]$/) ec++} $1=="WARNING"{w++; if ($3 ~ / \[legacy\]$/) wl++} $1=="INFO"{i++} END{printf "aviso\tgrafo\t%d\t%d\t%d\t%d\t%d\n", e, w, i, ec, wl}'
      fi
    fi
  fi

  idx="$(bash "$HERE/index-check.sh" "$d" 2>/dev/null)"; rc=$?
  if [ "$rc" -ne 0 ]; then
    printf 'degr\tindex\t%s\n' "index-check.sh saiu $rc"
  else
    printf '%s\n' "$idx" | awk -F'\t' '$1=="ERROR"{e++} $1=="WARNING"{w++} $1=="INFO"{i++} END{printf "aviso\tindex\t%d\t%d\t%d\n", e, w, i}'
  fi

  # pendências do slug (4.531): o que os artefatos já registram como aberto
  # riscos = linhas da tabela "Riscos ativos" do INDEX (index-contract.md)
  [ ! -f "$d/INDEX.md" ] || awk -v s="$s" '
    function cel(x) { gsub(/\t/, " ", x); sub(/^[ ]+/, "", x); sub(/[ ]+$/, "", x); return x }
    { sub(/\r$/, "") }
    /^## / { dentro = ($0 ~ /^## Riscos ativos[ ]*$/); next }
    dentro && /^\|/ {
      n = split($0, c, "|"); id = cel(c[2])
      if (id == "" || id == "ID" || id ~ /^:?-+:?$/) next
      printf "risco\t%s\t%s\t%s\t%s\t%s\n", s, id, cel(c[3]), cel(c[4]), cel(c[5])
    }' "$d/INDEX.md"
  # dúvidas = itens de "### Pendentes a produto" dos briefs (index-contract.md)
  for f in "$d"/briefs/BRIEF-*.md; do
    [ -f "$f" ] || continue
    awk -v s="$s" -v arq="briefs/$(basename "$f")" '
      { sub(/\r$/, "") }
      /^##+ / { dentro = ($0 ~ /^### Pendentes a produto[ ]*$/); next }
      dentro && match($0, /^- \*\*Q-[0-9A-Za-z-]+\*\*/) {
        id = substr($0, 5, RLENGTH - 6); t = substr($0, RLENGTH + 1)
        nuc = (index(t, "[bloqueia-n\303\272cleo]") > 0) ? 1 : 0
        desde = "-"; if (match(t, /pendente desde [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/)) desde = substr(t, RSTART + 15, 10)
        gsub(/\t/, " ", t); sub(/^[ ]*`\[[^]]*\]`[ ]*/, "", t); sub(/^[ ]+/, "", t); if (index(t, "\342\200\224") == 1) t = substr(t, 4); sub(/^[ ]+/, "", t)
        printf "duvida\t%s\t%s\t%s\t%d\t%s\t%s\n", s, arq, id, nuc, desde, t
      }' "$f"
  done

  for f in "$d"/briefs/BRIEF-*.md; do
    [ -f "$f" ] || continue
    case "$f" in *-avulso.md) sabor="avulso" ;; *-epic.md) sabor="epico" ;; *) sabor="formal" ;; esac
    st="$(sed -n 's/^\*\*Status\*\*:[[:space:]]*//p' "$f" 2>/dev/null | sed -n 1p | tr '\t' ' ' | sed 's/[[:space:]]*$//')"
    # anexo do brief (BRIEF-NNN-<algo>.md sem Status, ao lado do BRIEF-NNN.md) não é outro brief
    if [ "$sabor" = "formal" ] && [ -z "$st" ]; then
      an="$(basename "$f" .md | sed -n 's/^\(BRIEF-[0-9][0-9]*\)-..*$/\1/p')"
      [ -n "$an" ] && [ -f "$d/briefs/$an.md" ] && continue
    fi
    pr="$(bash "$HERE/pause.sh" "$ROOT" report "$f" 2>/dev/null)"; rc=$?
    if [ "$rc" -ne 0 ]; then
      ab="-"; printf 'degr\tpausa\t%s\n' "pause.sh report saiu $rc em briefs/$(basename "$f")"
    else
      ab="$(printf '%s\n' "$pr" | awk -F'\t' '$1=="pausa" && $5=="aberta"{n++} END{print n+0}')"
    fi
    # avulso: o commit ainda está pendente? O texto do brief só vale enquanto o próprio brief
    # não foi commitado — ninguém volta a ele depois do commit do Diretor (mesma leitura do
    # next-id.sh open-avulsos); fora de git o texto é a única fonte
    cp="-"; dsc="-"
    if [ "$sabor" = "avulso" ]; then
      cp=0
      if grep -q '^[-* ]*\*\*Commit\*\*:[[:space:]]*pendente' "$f" 2>/dev/null; then
        cp=1; [ "$IN_GIT" = 1 ] && [ -z "$(git -C "$ROOT" status --porcelain -- "$f" 2>/dev/null)" ] && cp=0
      fi
      if [ "$st" = "Aberto" ] && [ "$IN_GIT" = 1 ]; then
        # último commit que mexeu no CONTEÚDO do brief: commit de até 3 linhas (acerto de
        # Status — o do próprio reparo) não zera a conta; sem nenhum maior, o mais antigo
        ct="$(git -C "$ROOT" log --format=@%ct --numstat -- "$f" 2>/dev/null | awk '/^@/ { t = substr($0, 2); next } NF >= 2 && !d { if ($1 + 0 > 3 || $2 + 0 > 3) { print t; d = 1 } } END { if (!d && t != "") print t }')"
        case "$ct" in ''|*[!0-9]*) ;; *) dsc=$(( (NOW_EPOCH - ct) / 86400 )); [ "$dsc" -lt 0 ] && dsc=0 ;; esac
      fi
    fi
    bn="$(basename "$f" .md)"
    case "$sabor" in epico) bid="$bn" ;; *) bid="$(printf '%s' "$bn" | sed -n 's/^\(BRIEF-[0-9][0-9]*\).*/\1/p')"; [ -n "$bid" ] || bid="$bn" ;; esac
    bt="$(sed -n 's/^# //p' "$f" 2>/dev/null | sed -n 1p | sed -e 's/^BRIEF-[0-9A-Za-z-]*[[:space:]]*:*[[:space:]]*//' -e 's/^BRIEF[[:space:]]*(*épico)*[[:space:]]*:[[:space:]]*//' -e 's/^—[[:space:]]*//' -e 's/^–[[:space:]]*//' | tr '\t' ' ' | sed 's/[[:space:]]*$//')"
    printf 'brief\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "briefs/$(basename "$f")" "$sabor" "$st" "$ab" "$cp" "$bid" "${bt:--}" "$dsc"
    # avulso ainda vivo (aberto, ou concluído à espera do commit): as etapas da execução (4.541)
    if [ "$sabor" = "avulso" ] && [ -f "$HERE/run-feed.sh" ]; then
      case "$st" in Conclu*) vivo="$cp" ;; *) vivo=1 ;; esac
      if [ "$vivo" = 1 ]; then
        bx="$(bash "$HERE/run-feed.sh" "$ROOT" avulso --slug "$s" --brief "$f" --commit-pendente "$cp" --docs-root "$DOCS" ${FEED_TEL:+--telemetria "$FEED_TEL"} 2>/dev/null)"; rc=$?
        if [ "$rc" -ne 0 ]; then printf 'degr\texecucao\t%s\n' "run-feed.sh saiu $rc em briefs/$(basename "$f")"
        elif [ -n "$bx" ]; then printf '%s\n' "$bx" | sed 's/^/b/'; fi
      fi
    fi
    if [ "$sabor" = "epico" ]; then
      ep="$(bash "$HERE/epic-state.sh" "$f" --docs-root "$DOCS_ABS" 2>/dev/null)"; rc=$?
      if [ "$rc" -ne 0 ]; then
        printf 'degr\tepico\t%s\n' "epic-state.sh saiu $rc em briefs/$(basename "$f")"
      else
        # divergente (4.529): transcreve o veredito do epic-state — só a fatia "em ciclo"
        # é conferida contra os artefatos; nas demais o fato não foi medido (null)
        printf '%s\n' "$ep" | awk -F'\t' '
          $1 == "fatia" { k++; N[k] = $2; S[k] = $3; E[k] = $4; V[k] = $5; next }
          $1 == "divergencia" { D[$2] = 1 }
          END { for (i = 1; i <= k; i++) {
            d = "null"
            if (E[i] ~ /^em ciclo/ && V[i] != "-" && V[i] != "sem-artefatos") d = (N[i] in D) ? "true" : "false"
            printf "fatia\t%s\t%s\t%s\t%s\t%s\n", N[i], S[i], E[i], V[i], d } }'
      fi
    fi
  done
}

# telemetria exportada pelo `ledger.sh export` (state-contract.md §6): um registro por arquivo
emit_telemetria() {
  tdir="$DOCS_ABS/_meta/telemetry"
  printf 'teldir\t%s\n' "${DOCS%/}/_meta/telemetry"
  liga="$(bash "$HERE/ficha.sh" "$ROOT" --get telemetry.export --default true 2>/dev/null)" || liga="true"
  if [ "$liga" = "false" ]; then printf 'telexp\tdesligada\n'; else printf 'telexp\tligada\n'; fi
  # textos sob chave (4.539): desligados também quando a exportação inteira está desligada
  ltx="$(bash "$HERE/ficha.sh" "$ROOT" --get telemetry.exportTexts --default true 2>/dev/null)" || ltx="true"
  if [ "$liga" = "false" ] || [ "$ltx" = "false" ]; then printf 'teltxt\tdesligados\n'; else printf 'teltxt\tligados\n'; fi
  # fonte (4.526): a referência git (local unida à buscada) mais o que ainda estiver na
  # pasta da árvore — escrita por versão anterior; no nome repetido vale o da referência
  ldir="$tdir"
  ttmp="$(mktemp -d "${TMPDIR:-/tmp}/keelson-state-tel.XXXXXX" 2>/dev/null)" || ttmp=""
  if [ -n "$ttmp" ] && [ -f "$HERE/telemetry-ref.sh" ]; then
    bash "$HERE/telemetry-ref.sh" "$ROOT" estado 2>/dev/null | awk -F'\t' '
      $1 == "ref" { r = $2 } $1 == "enviado" { e = $2 } $1 == "legado" { l = $2 }
      END { if (r != "") printf "telref\t%s\t%s\t%d\n", r, e, l }'
    rd="$(bash "$HERE/telemetry-ref.sh" "$ROOT" materializa --out "$ttmp" 2>/dev/null)" || rd=""
    if [ -n "$rd" ] && [ -d "$rd" ]; then
      for f in "$ldir"/*.tsv; do
        [ -f "$f" ] && [ ! -f "$rd/$(basename "$f")" ] && cp "$f" "$rd/" 2>/dev/null
      done
      tdir="$rd"
    fi
  fi
  pend="$(bash "$HERE/ledger.sh" "$ROOT" export --pendentes --out "$tdir" 2>/dev/null)"; rc=$?
  if [ "$rc" -ne 0 ]; then
    printf 'gdegr\ttelemetria\t%s\n' "ledger.sh export --pendentes saiu $rc"
  else
    printf '%s\n' "$pend" | awk -F'\t' '
      $1 == "lote"   { l++; le += $4 }
      $1 == "ativos" { a++; ae += $3 }
      $1 == "custo"  { c++ }
      END { printf "telpend\t%d\t%d\t%d\t%d\t%d\n", l, le, a, ae, c }'
  fi
  [ -d "$tdir" ] || return 0
  FEED_TEL="$tdir"
  for f in "$tdir"/*.contato.tsv; do
    [ -f "$f" ] || continue
    awk -F'\t' -v arq="$(basename "$f")" '
      NR == 1 { if ($1 != "# keelson-telemetry-contato" || $2 != "1") { ruim = 1; exit } next }
      NR == 2 { next }
      NF < 7 { next }
      { n++; if (pri == "" || $1 < pri) pri = $1; if ($1 > ult) ult = $1; if ($4 == "pergunta") p++ }
      END {
        if (ruim || NR == 0) { printf "gdegr\ttelemetria\tformato desconhecido: %s\n", arq; exit }
        printf "telcont\t%s\t%d\t%d\t%s\t%s\n", arq, n, p, pri, ult
      }' "$f" 2>/dev/null
  done
  for f in "$tdir"/*.passagem.tsv; do
    [ -f "$f" ] || continue
    awk -F'\t' -v arq="$(basename "$f")" -v only="$ONLY" '
      NR == 1 { if ($1 != "# keelson-telemetry-passagem" || $2 != "1") { ruim = 1; exit } next }
      NR == 2 { next }
      NF < 9 { next }
      only != "" && $6 != only { next }
      { n++; if (pri == "" || $1 < pri) pri = $1; if ($1 > ult) ult = $1; if ($2 == "") a++ }
      END {
        if (ruim || NR == 0) { printf "gdegr\ttelemetria\tformato desconhecido: %s\n", arq; exit }
        if (n) printf "telpass\t%s\t%d\t%d\t%s\t%s\n", arq, n, a, pri, ult
      }' "$f" 2>/dev/null
  done
  for f in "$tdir"/*.chave.tsv; do
    [ -f "$f" ] || continue
    awk -F'\t' 'NR == 1 { if ($1 != "# keelson-telemetry-chave" || $2 != "1") exit; next }
      NR > 2 && NF >= 6 { printf "telchave\t%s\t%s\t%s\t%s\t%s\n", $1, $2, $3, $5, $6 }' "$f" 2>/dev/null
  done | sort
  for f in "$tdir"/*.custo.tsv; do
    [ -f "$f" ] || continue
    # a demanda do custo (4.522): os slugs dos eventos do MESMO lote — o arquivo de custo
    # não tem slug; lote sem arquivo de eventos fica sem atribuição
    lote="${f%.custo.tsv}.tsv"; lslugs=""
    if [ -f "$lote" ]; then
      lslugs="$(awk -F'\t' '
        NR == 1 { if ($1 != "# keelson-telemetry" || $2 != "1") exit; next }
        NR == 2 { next }
        NF >= 10 && $4 != "" { c[$4]++ }
        END { for (s in c) printf "%s\t%d\n", s, c[s] }' "$lote" 2>/dev/null | sort)"
    fi
    if [ -n "$ONLY" ]; then
      printf '%s\n' "$lslugs" | awk -F'\t' -v o="$ONLY" '$1 == o { a = 1 } END { exit !a }' || continue
    fi
    if [ -f "$lote" ]; then printf 'tellote\t%s\t%s\n' "$(basename "$f")" "$(basename "$lote")"; fi
    [ -z "$lslugs" ] || printf '%s\n' "$lslugs" | awk -F'\t' -v arq="$(basename "$f")" '{ printf "telcs\t%s\t%s\t%d\n", arq, $1, $2 }'
    awk -F'\t' -v arq="$(basename "$f")" '
      NR == 1 { if ($1 != "# keelson-telemetry-custo" || $2 != "1") { ruim = 1; exit } next }
      NR == 2 { next }
      NF != 6 { torto++; next }
      $1 == "pico"  { pico = $3 }
      $1 == "papel" { printf "telcp\t%s\t%s\t%s\t%s\t%s\t%s\n", arq, $2, $3, $4, $5, $6 }
      END {
        if (ruim || NR == 0) { printf "gdegr\ttelemetria\tformato desconhecido: %s\n", arq; exit }
        if (torto) printf "gdegr\ttelemetria\t%d linha(s) fora do formato em %s\n", torto, arq
        printf "telcusto\t%s\t%s\n", arq, (pico == "" ? "-" : pico)
      }' "$f" 2>/dev/null || printf 'gdegr\ttelemetria\t%s\n' "leitura falhou: $(basename "$f")"
  done
  for f in "$tdir"/*.tsv; do
    [ -f "$f" ] || continue
    case "$f" in *.custo.tsv|*.contato.tsv|*.chave.tsv|*.passagem.tsv) continue ;; esac
    awk -F'\t' -v arq="$(basename "$f")" -v only="$ONLY" '
      NR == 1 { if ($1 != "# keelson-telemetry" || $2 != "1") { ruim = 1; exit } next }
      NR == 2 { next }
      NF < 10 { torto++; next }
      only != "" && $4 != only { next }
      {
        n++
        if (pri == "" || $1 < pri) pri = $1
        if ($1 > ult) ult = $1
        if ($2 ~ /^(gate|decisao|intervencao|fora_de_escopo|pendencia|tracker|marco|wave_sequencial)$/) t[$2]++; else t["outro"]++
        if ($2 == "gate") { if ($6 ~ /^(aprovado|reprovado|parcial|pendente)$/) g[$6]++; else g["sem"]++ }
      }
      END {
        if (ruim || NR == 0) { printf "gdegr\ttelemetria\tformato desconhecido: %s\n", arq; exit }
        if (torto) printf "gdegr\ttelemetria\t%d linha(s) fora do formato em %s\n", torto, arq
        if (only != "" && n == 0) exit
        printf "tel\t%s\t%d\t%d\t%s\t%s", arq, (arq ~ /--ativos\.tsv$/) + 2 * (arq ~ /--abandonada\.tsv$/), n, pri, ult
        printf "\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%d", t["gate"], t["decisao"], t["intervencao"], t["fora_de_escopo"], t["pendencia"], t["tracker"], t["marco"], t["wave_sequencial"], t["outro"]
        printf "\t%d\t%d\t%d\t%d\t%d\n", g["aprovado"], g["reprovado"], g["parcial"], g["pendente"], g["sem"]
      }' "$f" 2>/dev/null || printf 'gdegr\ttelemetria\t%s\n' "leitura falhou: $(basename "$f")"
  done
}

# pendências do projeto (4.531): handoffs de verificação, dívidas de warroom e o que o
# ledger registra como esperando alguém — fatos de scripts que já existem
emit_pendencias() {
  printf 'pendok\n'
  if [ -f "$HERE/handoff-scan.sh" ]; then
    hs="$(bash "$HERE/handoff-scan.sh" --repo "$ROOT" 2>/dev/null)"; rc=$?
    if [ "$rc" -ne 0 ]; then printf 'gdegr\thandoffs\t%s\n' "handoff-scan.sh saiu $rc"
    elif [ -n "$hs" ]; then printf '%s\n' "$hs" | awk -F'\t' -v only="$ONLY" -v root="$ROOT" '
      $1 == "handoff" && (only == "" || $4 == only) {
        wt = $2; if (index(wt, root) == 1) wt = "." substr(wt, length(root) + 1)
        split($6, pt, "/"); printf "phand\t%s\t%s\t%s\t%s\t%d\t%d\n", $4, $5, wt, $3, pt[1], pt[2] }'
    fi
  fi
  if [ -f "$HERE/warroom.sh" ]; then
    wd="$(bash "$HERE/warroom.sh" "$ROOT" open-debts 2>/dev/null)"; rc=$?
    if [ "$rc" -ne 0 ]; then printf 'gdegr\tdividas\t%s\n' "warroom.sh open-debts saiu $rc"
    elif [ -n "$wd" ]; then printf '%s\n' "$wd" | awk '
      { sub(/\r$/, ""); gsub(/\t/, " "); l = $0; sub(/^- \[ \][ ]*/, "", l)
        h = "-"; if (match(l, /^`[^`]+`/)) h = substr(l, 2, RLENGTH - 2)
        dt = "-"; if (match(l, /[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/)) dt = substr(l, RSTART, 10)
        printf "pdiv\t%s\t%s\t%d\t%s\n", h, dt, (l ~ /sensivel: sim/), l }'
    fi
  fi
  lp="$(bash "$HERE/ledger.sh" "$ROOT" pending 2>/dev/null)"; rc=$?
  if [ "$rc" -ne 0 ]; then printf 'gdegr\tledger-pendente\t%s\n' "ledger.sh pending saiu $rc"
  elif [ -n "$lp" ]; then printf '%s\n' "$lp" | awk -F'\t' -v only="$ONLY" '
    $1 == "pendencia" && (only == "" || $4 == only) { printf "pagu\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n", $2, $3, $4, $5, $6, $7, $8 }
    $1 == "aberta" && (only == "" || $4 == only) { printf "pabe\t%s\t%s\t%s\t%s\t%s\n", $2, $3, $4, $5, $6 }'
  fi
}

# estimativa e calibração (estimate-contract.md): fatos do estimate-facts.sh
emit_estimativa() {
  est="$(bash "$HERE/estimate-facts.sh" "$ROOT" --docs-root "$DOCS" ${ONLY:+--slug "$ONLY"} 2>/dev/null)"; rc=$?
  if [ "$rc" -ne 0 ]; then printf 'gdegr\testimativa\t%s\n' "estimate-facts.sh saiu $rc"; return 0; fi
  printf 'estok\n'
  [ -z "$est" ] || printf '%s\n' "$est" | awk -F'\t' -v OFS='\t' '
    $1 == "estimativa" && NF == 10 { $1 = "est"; print; next }
    $1 == "nao-estimavel"          { print "estne", $2, $3; next }
    $1 == "calibracao" && NF >= 13 { $1 = "cal"; print; next }
    { print "estparse" }'
}

emit_all() {
  # docsRoot: flag > ficha > `docs` (degradação declarada)
  if [ -z "$DOCS" ]; then
    DOCS="$(bash "$HERE/ficha.sh" "$ROOT" --get docsRoot --default docs 2>/dev/null)"; rc=$?
    if [ "$rc" -ne 0 ] || [ -z "$DOCS" ]; then
      DOCS="docs"; emit_meta
      printf 'gdegr\tficha\t%s\n' "ficha ausente ou ilegível — docsRoot assumido: docs"
    else
      emit_meta
    fi
  else
    emit_meta
  fi
  case "$DOCS" in /*) DOCS_ABS="$DOCS" ;; *) DOCS_ABS="$ROOT/$DOCS" ;; esac

  # a telemetria vem primeiro: a pasta materializada também alimenta a linha do tempo
  # das execuções (run-feed.sh) e some no fim
  ttmp=""; FEED_TEL=""
  emit_telemetria

  if [ ! -d "$DOCS_ABS" ]; then
    printf 'gdegr\tdocs-root\t%s\n' "diretório não existe: $DOCS"
  else
    for d in "$DOCS_ABS"/*/; do
      [ -d "$d" ] || continue
      s="$(basename "$d")"
      [ -z "$ONLY" ] || [ "$s" = "$ONLY" ] || continue
      # slug = diretório com casa de artefato SDD ou INDEX
      [ -d "$d/specs" ] || [ -d "$d/plans" ] || [ -d "$d/tasks" ] || [ -d "$d/briefs" ] || [ -f "$d/INDEX.md" ] || continue
      emit_slug "$s"; achou=1
    done
    [ -z "$ONLY" ] || [ "${achou:-0}" -eq 1 ] || printf 'gdegr\tslug\t%s\n' "slug não encontrado em $DOCS: $ONLY"
  fi

  emit_estimativa
  emit_pendencias

  runs="$(bash "$HERE/run-state.sh" "$ROOT" list --detalhe --stale-min "$STALE" ${NOW:+--now "$NOW"} ${SEMPROC_ARG:+"$SEMPROC_ARG"} 2>/dev/null)"; rc=$?
  if [ "$rc" -ne 0 ]; then
    printf 'gdegr\truns\t%s\n' "run-state.sh list saiu $rc"
  elif [ -n "$runs" ]; then
    # cada run vivo ganha a sua linha do tempo (4.541): eventos, em voo e ritmo
    printf '%s\n' "$runs" | awk -F'\t' -v only="$ONLY" '$1=="run" && (only=="" || $2==only)' > "${ttmp:-/dev/null}.runs" 2>/dev/null || true
    if [ -n "$ttmp" ] && [ -f "$ttmp.runs" ]; then
      while IFS= read -r rl; do
        [ -n "$rl" ] || continue
        printf '%s\n' "$rl"
        rslug="$(printf '%s\n' "$rl" | cut -f2)"; rcasa="$(printf '%s\n' "$rl" | cut -f7)"
        [ -f "$HERE/run-feed.sh" ] || { printf 'rsem\n'; continue; }
        fd="$(bash "$HERE/run-feed.sh" "$ROOT" run --slug "$rslug" --casa "$rcasa" --docs-root "$DOCS" ${FEED_TEL:+--telemetria "$FEED_TEL"} 2>/dev/null)"; rc=$?
        if [ "$rc" -ne 0 ]; then printf 'rsem\n'; printf 'gdegr\truns\t%s\n' "run-feed.sh saiu $rc em $rslug"
        else printf '%s\n' "$fd" | sed 's/^/r/'; fi
      done < "$ttmp.runs"
      rm -f "$ttmp.runs"
    else
      printf '%s\n' "$runs" | awk -F'\t' -v only="$ONLY" '$1=="run" && (only=="" || $2==only) { print; print "rsem" }'
    fi
  fi
  # sessões do Claude Code abertas no projeto, com ou sem run (4.542) — best-effort: falha
  # ou "não medido" deixa o campo null, nunca vira degradação
  bash "$HERE/run-state.sh" "$ROOT" sessions ${SEMPROC_ARG:+"$SEMPROC_ARG"} 2>/dev/null | awk -F'\t' '
    $1 == "sessoes" && $2 == "medido" { print "csok" }
    $1 == "claude" && NF >= 9 { print "csess\t" $2 "\t" $3 "\t" $4 "\t" $5 "\t" $6 "\t" $7 "\t" $8 "\t" $9 }'
  [ -z "$ttmp" ] || rm -rf "$ttmp"
}

emit_all | awk -F'\t' '
  BEGIN { BS = sprintf("%c", 92) }
  # escape por caractere: a string de substituição do gsub com barra invertida diverge entre awks
  function esc(s,   i, c, r) {
    r = ""
    for (i = 1; i <= length(s); i++) {
      c = substr(s, i, 1)
      if (c == BS || c == "\"") r = r BS c
      else if (c < " ") r = r " "
      else r = r c
    }
    return r
  }
  function q(s) { return "\"" esc(s) "\"" }
  function num(s) { return (s ~ /^[0-9]+(\.[0-9]+)?$/) ? s : "null" }
  function add(list, item) { return list == "" ? item : list ",\n" item }
  function contagem(a, b, c, d, e, f) {
    return "{\"total\":" (a+0) ",\"todo\":" (b+0) ",\"in_progress\":" (c+0) ",\"done\":" (d+0) ",\"blocked\":" (e+0) ",\"outro\":" (f+0) "}"
  }
  # estado normalizado (4.521): função pura de (artefato, sabor, status) — tabela com dono
  # em index-contract.md; valor que o lint acusaria cai em "outro"
  function est_art(st) {
    if (st == "Draft" || st == "Review") return "preparando"
    if (st == "Approved") return "pronto"
    if (st == "Done") return "concluido"
    return "outro"
  }
  function est_brief(sab, st,   p, l) {
    p = index(st, " \302\267 **"); if (p > 0) st = substr(st, 1, p - 1)
    sub(/^[ ]+/, "", st); sub(/[ ]+$/, "", st); l = tolower(st)
    if (sab == "avulso") { if (l == "aberto") return "em_andamento"; if (l == "conclu\303\255do") return "concluido"; return "outro" }
    if (sab == "epico") {
      if (l == "emitido") return "pronto"; if (l == "em execu\303\247\303\243o") return "em_andamento"
      if (l == "conclu\303\255do") return "concluido"; return "outro"
    }
    if (l == "rascunho") return "preparando"; if (l == "aguardando-produto") return "aguardando"
    if (l == "pronto") return "pronto"; if (l == "emitido") return "em_andamento"
    if (l == "aceito") return "concluido"; if (l == "vetado") return "cancelado"
    if (l ~ /^decomposto( |$)/) return "substituido"
    return "outro"
  }
  function tit(id) { return (id in T) ? q(T[id]) : "null" }
  function fecha_brief() {
    if (!tem_brief) return
    item = "        {\"id\":" q(b_id) ",\"titulo\":" (b_tit == "-" ? "null" : q(b_tit)) ",\"arquivo\":" q(b_arq) ",\"sabor\":" q(b_sab) ",\"status\":" q(b_st) ",\"estado\":" q(est_brief(b_sab, b_st)) ",\"pausas_abertas\":" (b_ab == "-" ? "null" : b_ab+0)
    if (b_sab == "avulso") item = item ",\"commit_pendente\":" (b_cp == "1" ? "true" : "false") ",\"dias_sem_commit\":" (b_dsc == "-" ? "null" : b_dsc+0) ",\"execucao\":" (b_exec == "" ? "null" : b_exec ",\"etapas\":[" b_etapas "]}")
    if (b_sab == "epico") item = item ",\"fila\":[" b_fila "]"
    briefs = add(briefs, item "}"); tem_brief = 0; b_fila = ""; b_exec = ""; b_etapas = ""
  }
  function fecha_slug() {
    if (!tem_slug) return
    fecha_brief()
    item = "    {\"slug\":" q(slug) ",\"titulo\":" tit("@slug") ",\n"
    item = item "      \"specs\":[" (specs == "" ? "" : "\n" specs "\n      ") "],\n"
    item = item "      \"plans\":[" (plans == "" ? "" : "\n" plans "\n      ") "],\n"
    item = item "      \"tasks_sem_plan\":" (soltas == "" ? contagem(0,0,0,0,0,0) : soltas) ",\n"
    item = item "      \"lista_tasks\":[" (ltasks == "" ? "" : "\n" ltasks "\n      ") "],\n"
    item = item "      \"briefs\":[" (briefs == "" ? "" : "\n" briefs "\n      ") "],\n"
    item = item "      \"avisos\":{\"grafo\":" (av_g == "" ? "null" : av_g) ",\"index\":" (av_i == "" ? "null" : av_i) "},\n"
    item = item "      \"degradacoes\":[" sdegr "]}"
    slugs = add(slugs, item)
    tem_slug = 0; specs = plans = briefs = soltas = av_g = av_i = sdegr = ltasks = ""
    for (k in T) delete T[k]
    for (k in DC) delete DC[k]; for (k in DI) delete DI[k]; for (k in DF) delete DF[k]; for (k in DT) delete DT[k]
  }
  $1 == "meta"  { schema = $2; ver = $3; docs = $4; next }
  $1 == "gdegr" { gdegr = gdegr (gdegr == "" ? "" : ",") "{\"fonte\":" q($2) ",\"motivo\":" q($3) "}"; next }
  $1 == "slug"  { fecha_slug(); tem_slug = 1; slug = $2; next }
  $1 == "tit"   { T[$2] = $3; next }
  function nulo(s) { return (s == "" || s == "-") ? "null" : q(s) }
  function int_ou_null(s) { return (s ~ /^[0-9]+$/) ? s : "null" }
  $1 == "csok"  { csok = 1; next }
  $1 == "csess" { csess = add(csess, "    {\"sessao\":" q($2) ",\"pid\":" int_ou_null($3) ",\"cwd\":" q($4) ",\"entrypoint\":" nulo($5) ",\"status\":" nulo($6) ",\"updated_at\":" int_ou_null($7) ",\"arquivo_sessao\":" q($8) ",\"transcript\":" nulo($9) "}"); next }
  function fecha_run() {
    if (!tem_run) return
    item = r_base
    if (!r_sem) {
      item = item ",\"janela_desde\":" nulo(r_jan) ",\"eventos_total\":" (r_tot+0) ",\"eventos\":[" (r_evs == "" ? "" : "\n" r_evs "\n      ") "]"
      item = item ",\"passagens_medidas\":" (r_med == "1" ? "true" : "false") ",\"em_voo\":[" r_voo "]"
      item = item ",\"ritmo\":{\"implementadas\":[" r_impl "],\"fechadas\":[" r_fecho "]}"
    } else item = item ",\"janela_desde\":null,\"eventos_total\":null,\"eventos\":null,\"passagens_medidas\":null,\"em_voo\":null,\"ritmo\":null"
    runs = add(runs, item "}"); tem_run = 0; r_sem = 0; r_jan = r_tot = r_evs = r_med = r_voo = r_impl = r_fecho = ""
  }
  function lista(v,   n, a, i, r) { if (v == "") return "[]"; n = split(v, a, ","); r = ""; for (i = 1; i <= n; i++) r = r (r == "" ? "" : ",") q(a[i]); return "[" r "]" }
  $1 == "tkd"   { DC[$2] = $3; DI[$2] = $4; DF[$2] = $5; DT[$2] = $6; next }
  $1 == "tk"    {
    ltasks = add(ltasks, "        {\"id\":" q($2) ",\"titulo\":" nulo(DT[$2]) ",\"plan\":" nulo($3) ",\"wave\":" ($4 ~ /^[0-9]+$/ ? $4+0 : "null") ",\"status\":" q($5) ",\"estado\":" q($6) ",\"arquivo\":" q($7) ",\"criada\":" nulo(DC[$2]) ",\"iniciada\":" nulo(DI[$2]) ",\"finalizada\":" nulo(DF[$2]) "}"); next }
  $1 == "bexec" { b_exec = "{\"etapa_atual\":" nulo($2) ",\"em_execucao\":" ($3 == "1" ? "true" : "false") ",\"parado\":" ($4 == "1" ? "true" : "false") ",\"sem_sequencia\":" ($5 == "1" ? "true" : "false"); next }
  $1 == "betapa" { b_etapas = b_etapas (b_etapas == "" ? "" : ",") "{\"etapa\":" q($2) ",\"estado\":" q($3) ",\"ts\":" nulo($4) "}"; next }
  $1 == "rsem"   { r_sem = 1; next }
  $1 == "rjanela" { r_jan = $2; r_tot = $3; next }
  $1 == "revento" {
    r_evs = add(r_evs, "        {\"ts\":" q($2) ",\"fonte\":" q($3) ",\"tipo\":" q($4) ",\"origem\":" nulo($5) ",\"task\":" nulo($6) ",\"gate\":" nulo($7) ",\"veredito\":" nulo($8) ",\"tentativa\":" ($9 ~ /^[0-9]+$/ ? $9+0 : "null") ",\"marco\":" nulo($10) ",\"objetivo\":" nulo($11) ",\"commit\":" nulo($12) ",\"texto\":" nulo($13) "}"); next }
  $1 == "rmedida" { r_med = $2; next }
  $1 == "rvoo"   { r_voo = r_voo (r_voo == "" ? "" : ",") "{\"agente\":" q($3) ",\"objetivo\":" q($4) ",\"tasks\":" lista($5) ",\"brief\":" nulo($6) ",\"desde\":" q($2) "}"; next }
  $1 == "rimpl"  { r_impl = r_impl (r_impl == "" ? "" : ",") "{\"task\":" q($3) ",\"primeiro\":" q($2) ",\"ultimo\":" q($4) ",\"commits\":" ($5+0) ",\"commit\":" q($6) "}"; next }
  $1 == "rfecho" { r_fecho = r_fecho (r_fecho == "" ? "" : ",") "{\"task\":" q($3) ",\"ts\":" q($2) ",\"commit\":" q($4) "}"; next }
  $1 == "spec"  { specs = add(specs, "        {\"id\":" q($2) ",\"titulo\":" tit($2) ",\"status\":" q($3) ",\"estado\":" q(est_art($3)) ",\"arquivo\":" q($4) "}"); next }
  $1 == "plan"  {
    plans = add(plans, "        {\"id\":" q($2) ",\"titulo\":" tit($2) ",\"status\":" q($3) ",\"estado\":" q(est_art($3)) ",\"arquivo\":" q($4) ",\"tasks\":" contagem($5,$6,$7,$8,$9,$10) ",\"waves_total\":" ($11+0) ",\"waves_concluidas\":" ($12+0) ",\"waves\":[" WV[$2] "]}"); delete WV[$2]; next }
  $1 == "wave"  { WV[$2] = WV[$2] (WV[$2] == "" ? "" : ",") "{\"wave\":" ($3+0) ",\"tasks\":" contagem($4,$5,$6,$7,$8,$9) "}"; next }
  $1 == "pendok" { pendok = 1; next }
  $1 == "risco"  { riscos = add(riscos, "      {\"slug\":" q($2) ",\"id\":" q($3) ",\"risco\":" q($4) ",\"mitigacao\":" q($5) ",\"origem\":" q($6) "}"); next }
  $1 == "duvida" { duvs = add(duvs, "      {\"slug\":" q($2) ",\"brief\":" q($3) ",\"id\":" q($4) ",\"bloqueia_nucleo\":" ($5+0 ? "true" : "false") ",\"desde\":" ($6 == "-" ? "null" : q($6)) ",\"texto\":" q($7) "}"); next }
  $1 == "phand"  { hands = add(hands, "      {\"slug\":" q($2) ",\"id\":" q($3) ",\"worktree\":" q($4) ",\"branch\":" ($5 == "" || $5 == "-" ? "null" : q($5)) ",\"pendentes\":" ($7+0 ? $6+0 : "null") ",\"total\":" ($7+0 ? $7+0 : "null") "}"); next }
  $1 == "pdiv"   { divs = add(divs, "      {\"commit\":" ($2 == "-" ? "null" : q($2)) ",\"data\":" ($3 == "-" ? "null" : q($3)) ",\"sensivel\":" ($4+0 ? "true" : "false") ",\"texto\":" q($5) "}"); next }
  $1 == "pagu"   { agus = add(agus, "      {\"ts\":" q($2) ",\"origem\":" q($3) ",\"slug\":" q($4) ",\"aguarda\":" ($5 == "" ? "null" : q($5)) ",\"casa\":" q($6) ",\"casa_parada\":" ($8 == "1" ? "true" : "false") ",\"texto\":" q($7) "}"); next }
  $1 == "pabe"   { abes = add(abes, "      {\"ts\":" q($2) ",\"casa\":" q($3) ",\"slug\":" ($4 == "" ? "null" : q($4)) ",\"casa_parada\":" ($6 == "1" ? "true" : "false") ",\"texto\":" q($5) "}"); next }
  $1 == "soltas" { soltas = contagem($2,$3,$4,$5,$6,$7); next }
  $1 == "aviso" {
    v = "{\"error\":" ($3+0) ",\"warning\":" ($4+0) ",\"info\":" ($5+0)
    if ($2 == "grafo") av_g = v ",\"error_concluida\":" ($6+0) ",\"warning_legado\":" ($7+0) "}"; else av_i = v "}"
    next
  }
  $1 == "degr"  { sdegr = sdegr (sdegr == "" ? "" : ",") "{\"fonte\":" q($2) ",\"motivo\":" q($3) "}"; next }
  $1 == "brief" { fecha_brief(); tem_brief = 1; b_arq = $2; b_sab = $3; b_st = $4; b_ab = $5; b_cp = $6; b_id = $7; b_tit = $8; b_dsc = $9; next }
  $1 == "fatia" { b_fila = b_fila (b_fila == "" ? "" : ",") "{\"n\":" q($2) ",\"slug\":" q($3) ",\"declarado\":" q($4) ",\"verificado\":" q($5) ",\"divergente\":" ($6 == "true" || $6 == "false" ? $6 : "null") "}"; next }
  $1 == "run"   {
    ev = $8; dona = (ev == "processo-vivo" || ev == "ativa") ? "viva" : ((ev == "reportada" || ev == "inativa") ? "morta" : "incerta")
    # sem visão de processos, inatividade sozinha não prova morte (4.521)
    if ($10 == "nao-medido" && ev == "inativa") dona = "incerta"
    fecha_run(); tem_run = 1
    r_base = ("    {\"slug\":" q($2) ",\"plan\":" q($3) ",\"waves_concluidas\":" ($4+0) ",\"waves_total\":" ($5+0) ",\"sessao\":" q($6) ",\"casa\":" q($7) ",\"ultima_escrita\":" int_ou_null($11) ",\"inatividade_seg\":" int_ou_null($12) ",\"pid\":" int_ou_null($13) ",\"entrypoint\":" nulo($14) ",\"status\":" nulo($15) ",\"arquivo_sessao\":" nulo($16) ",\"transcript\":" nulo($17) ",\"dona\":" q(dona) ",\"evidencia\":" q(ev) ",\"inatividade_min\":" ($9 == "-" || $9 == "" ? "null" : $9+0) ",\"processos_medidos\":" ($10 == "nao-medido" ? "false" : "true")); next }
  $1 == "teldir" { teldir = $2; next }
  $1 == "telexp" { telexp = $2; next }
  $1 == "teltxt" { teltxt = $2; next }
  $1 == "telref" { telref = "\"ref\":" q($2) ",\"enviado\":" q($3) ",\"legado\":" ($4+0); next }
  $1 == "telcont" { conts = add(conts, "      {\"arquivo\":" q($2) ",\"contatos\":" ($3+0) ",\"perguntas\":" ($4+0) ",\"primeiro\":" q($5) ",\"ultimo\":" q($6) "}"); next }
  $1 == "telpass" { passs = add(passs, "      {\"arquivo\":" q($2) ",\"passagens\":" ($3+0) ",\"sem_fim\":" ($4+0) ",\"primeiro\":" q($5) ",\"ultimo\":" q($6) "}"); next }
  $1 == "telchave" { chaves = add(chaves, "      {\"ts\":" q($2) ",\"estado\":" q($3) ",\"quem\":" q($4) ",\"origem\":" q($5) ",\"commit\":" ($6 == "" ? "null" : q($6)) "}"); next }
  $1 == "telpend" { telpend = "{\"lotes\":" ($2+0) ",\"eventos_em_lotes\":" ($3+0) ",\"sessoes_abertas\":" ($4+0) ",\"eventos_abertos\":" ($5+0) ",\"custos\":" ($6+0) "}"; next }
  $1 == "telcp" { cp[$2] = cp[$2] (cp[$2] == "" ? "" : ",") "{\"papel\":" q($3) ",\"tokens\":" num($4) ",\"spawns\":" num($5) ",\"segundos\":" num($6) ",\"chamadas\":" num($7) "}"; next }
  $1 == "tellote" { clote[$2] = $3; next }
  $1 == "telcs" { cs[$2] = cs[$2] (cs[$2] == "" ? "" : ",") "{\"slug\":" q($3) ",\"eventos\":" ($4+0) "}"; next }
  $1 == "telcusto" { custos = add(custos, "      {\"arquivo\":" q($2) ",\"lote\":" (($2 in clote) ? q(clote[$2]) : "null") ",\"slugs\":[" cs[$2] "],\"pico_tokens\":" num($3) ",\"papeis\":[" cp[$2] "]}"); next }
  $1 == "estok" { estok = 1; next }
  $1 == "est"   { ests = add(ests, "      {\"slug\":" q($2) ",\"arquivo\":" q($3) ",\"waves\":[" num($4) "," num($5) "],\"tasks\":[" num($6) "," num($7) "],\"total_h\":[" num($8) "," num($9) "],\"confianca\":" ($10 == "-" ? "null" : q($10)) "}"); next }
  $1 == "estne" { ests = add(ests, "      {\"slug\":" q($2) ",\"arquivo\":" q($3) ",\"nao_estimavel\":true}"); next }
  $1 == "cal"   { cals = add(cals, "      {\"data\":" q($2) ",\"slug\":" ($3 == "-" ? "null" : q($3)) ",\"previsto\":{\"waves\":[" num($4) "," num($5) "],\"tasks\":[" num($6) "," num($7) "],\"total_h\":[" num($8) "," num($9) "]},\"realizado\":{\"waves\":" num($10) ",\"tasks\":" num($11) ",\"parede_min\":" num($14) ",\"trabalho_min\":" num($15) "},\"intervencoes\":" num($12) ",\"desvio\":" ($13 == "-" ? "null" : q($13)) "}"); next }
  $1 == "estparse" { estparse++; next }
  $1 == "tel"   {
    item = "      {\"arquivo\":" q($2) ",\"provisorio\":" (($3+0) % 2 ? "true" : "false") ",\"abandonada\":" ($3+0 >= 2 ? "true" : "false") ",\"eventos\":" ($4+0) ",\"primeiro\":" ($5 == "" ? "null" : q($5)) ",\"ultimo\":" ($6 == "" ? "null" : q($6))
    item = item ",\"por_tipo\":{\"gate\":" ($7+0) ",\"decisao\":" ($8+0) ",\"intervencao\":" ($9+0) ",\"fora_de_escopo\":" ($10+0) ",\"pendencia\":" ($11+0) ",\"tracker\":" ($12+0) ",\"marco\":" ($13+0) ",\"wave_sequencial\":" ($14+0) ",\"outro\":" ($15+0) "}"
    item = item ",\"gates\":{\"aprovado\":" ($16+0) ",\"reprovado\":" ($17+0) ",\"parcial\":" ($18+0) ",\"pendente\":" ($19+0) ",\"sem_veredito\":" ($20+0) "}}"
    tels = add(tels, item); next }
  END {
    fecha_slug(); fecha_run()
    print "{"
    print "  \"schema\":" (schema+0) ","
    print "  \"keelson\":" q(ver) ","
    print "  \"docs_root\":" q(docs) ","
    print "  \"ref\":\"working-tree\","
    print "  \"slugs\":[" (slugs == "" ? "" : "\n" slugs "\n  ") "],"
    print "  \"runs\":[" (runs == "" ? "" : "\n" runs "\n  ") "],"
    print "  \"sessoes_claude\":" (csok ? "[" (csess == "" ? "" : "\n" csess "\n  ") "]" : "null") ","
    print "  \"telemetria\":" (teldir == "" ? "null" : "{\"dir\":" q(teldir) ",\"formato\":1,\"exportacao\":" q(telexp) ",\"textos\":" q(teltxt) ",\"pendente\":" (telpend == "" ? "null" : telpend) ",\"lotes\":[" (tels == "" ? "" : "\n" tels "\n    ") "],\"custos\":[" (custos == "" ? "" : "\n" custos "\n    ") "]" (telref == "" ? "" : "," telref) ",\"contatos\":[" (conts == "" ? "" : "\n" conts "\n    ") "],\"chave\":[" (chaves == "" ? "" : "\n" chaves "\n    ") "],\"passagens\":[" (passs == "" ? "" : "\n" passs "\n    ") "]}") ","
    print "  \"estimativa\":" (estok ? "{\"previstas\":[" (ests == "" ? "" : "\n" ests "\n    ") "],\"calibracao\":[" (cals == "" ? "" : "\n" cals "\n    ") "],\"ilegiveis\":" (estparse+0) "}" : "null") ","
    lst = "\"riscos\":[" (riscos == "" ? "" : "\n" riscos "\n    ") "],\"duvidas_produto\":[" (duvs == "" ? "" : "\n" duvs "\n    ") "],\"handoffs\":[" (hands == "" ? "" : "\n" hands "\n    ") "],\"dividas\":[" (divs == "" ? "" : "\n" divs "\n    ") "],\"aguardando\":[" (agus == "" ? "" : "\n" agus "\n    ") "],\"perguntas_abertas\":[" (abes == "" ? "" : "\n" abes "\n    ") "]"
    print "  \"pendencias\":" (pendok ? "{" lst "}" : "null") ","
    print "  \"degradacoes\":[" gdegr "]"
    print "}"
  }'
