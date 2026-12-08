#!/usr/bin/env bash
# run.sh — suíte de regressão do estimate-facts.sh (decisão 4.520).
#
# Projeto sintético em diretório temporário: BRIEFs com o bloco `## Estimativa` nas formas
# que o estimate-contract.md §3 descreve (completo, "não estimável", ausente, ilegível,
# faixa com en-dash e com hífen) e um `guidelines/project/estimates.md` com as linhas de
# calibração do §4 nas duas formas de duração medida, com e sem `intervenções:`, e tortas.
# Os bytes UTF-8 das fixtures saem de escapes octais do printf — o en-dash e o hífen nunca
# são o mesmo byte por acidente de editor.
#
# Uso: scripts/tests/estimate-facts/run.sh
# Exit: 0 tudo verde · 1 alguma divergência. Bash 3.2-compatível.

set -u
LC_ALL=C
export LC_ALL

HERE="$(cd "$(dirname "$0")" && pwd)"
EF="$HERE/../../estimate-facts.sh"
[ -f "$EF" ] || { echo "ERRO: não encontrado: $EF" >&2; exit 1; }

TMP="$(mktemp -d)" || { echo "ERRO: mktemp falhou" >&2; exit 1; }
trap 'rm -rf "$TMP"' EXIT

fail=0
total=0
ok()  { total=$((total + 1)); echo "ok   $1"; }
bad() { total=$((total + 1)); fail=$((fail + 1)); echo "FAIL $1"; [ -n "${2:-}" ] && printf '%s\n' "$2" | sed 's/^/  /'; }
tem() { # nome · texto · linha inteira esperada
  if printf '%s\n' "$2" | grep -qxF -- "$3"; then ok "$1"; else bad "$1" "esperava a linha: $3
obtido:
$2"; fi
}
nao_tem() { # nome · texto · trecho que não pode aparecer
  if printf '%s\n' "$2" | grep -qF -- "$3"; then bad "$1" "não esperava: $3
obtido:
$2"; else ok "$1"; fi
}
sai() { # nome · exit esperado · comando…
  n="$1"; want="$2"; shift 2
  "$@" >/dev/null 2>&1; got=$?
  if [ "$got" -eq "$want" ]; then ok "$n"; else bad "$n" "exit $got (esperava $want)"; fi
}
ef() { bash "$EF" "$@" 2>/dev/null; }
T="$(printf '\t')"
row() { # campos → uma linha TSV
  r=""; s=""
  for x in "$@"; do r="$r$s$x"; s="$T"; done
  printf '%s' "$r"
}

if bash -n "$EF"; then ok "bash -n estimate-facts.sh"; else bad "bash -n estimate-facts.sh"; fi

# bytes: en-dash, travessão, ponto mediano e acentos (ã ç é õ á)
EN="$(printf '\342\200\223')"; EM="$(printf '\342\200\224')"; MD="$(printf '\302\267')"
A_TIL="$(printf '\303\243')"; CED="$(printf '\303\247')"; E_AG="$(printf '\303\251')"; O_TIL="$(printf '\303\265')"; A_AG="$(printf '\303\241')"
CR="$(printf '\r')"
AP="$(printf '\342\211\210')"; SETA="$(printf '\342\206\222')" # sinal de aproximadamente e seta
lin() { printf '%s\n' "$@"; }

# ---------- projeto sintético ----------
R="$TMP/proj"; D="$R/docs"
mkdir -p "$D/alfa/briefs" "$D/beta/briefs" "$D/gama/briefs" "$D/sem-briefs/specs" "$R/guidelines/project"
brief() { printf '# BRIEF: demo\n\n**Slug**: x\n**Status**: Emitido\n\n## Pedido como dito\nfazer\n\n'; }

# bloco completo do §3, faixa com en-dash
{
  brief
  lin "## Estimativa ${EM} cadastro (2026-10-01)" ""
  lin "- **Base**: pedido ${MD} sem base hist${A_AG}rica"
  lin "- **Dimens${A_TIL}o**: ~3 waves ${MD} ~7 tasks (~4 small ${MD} ~3 medium)"
  lin "- **Por fase**: forja 0,5${EN}1 ${MD} artefatos 1${EN}2 ${MD} implementa${CED}${A_TIL}o 3${EN}6 ${MD} gates 1${EN}3"
  lin "- **Total**: 5,5${EN}12h (horas de ciclo, n${A_TIL}o prazo de calend${A_AG}rio)"
  lin "- **Confian${CED}a**: m${E_AG}dia ${EM} ${A_AG}rea nova, baixa cobertura de testes"
  lin "- **Premissas**: nenhuma" "- **Lacunas**: nenhuma" "" "## Cronologia" "- **Total**: 99-100h"
} > "$D/alfa/briefs/BRIEF-001.md"

# faixa com hífen, dois-pontos dentro do negrito, CRLF, `~` e ponto decimal
{
  brief
  printf '## Estimativa\r\n'
  printf '**Dimens%bo:** ~2 waves / ~4 tasks\r\n' "$A_TIL"
  printf '**Total:** ~4.5 - 8 h\r\n'
  printf '**Confian%ba:** Alta\r\n' "$CED"
} > "$D/alfa/briefs/BRIEF-002-ajuste-avulso.md"

# veredito "não estimável" no lugar dos campos
{
  brief
  lin "## Estimativa" "" "N${A_TIL}o estim${A_AG}vel ${EM} o pedido n${A_TIL}o diz que superf${A_AG}cies toca."
  lin "- **Lacunas**: que telas entram? (pergunta pronta)"
} > "$D/beta/briefs/BRIEF-001.md"

# BRIEF sem bloco; o esqueleto citado dentro de cerca de código não conta
{
  brief
  printf '```markdown\n## Estimativa\n- **Total**: 1-2h\n```\n\n## Estimativas antigas\n- **Total**: 1-2h\n'
} > "$D/beta/briefs/BRIEF-002.md"

# campos ilegíveis: contagem em faixa, total de valor único, confiança deixada no molde
{
  brief
  lin "## Estimativa" "- **Dimens${A_TIL}o**: ~2${EN}3 waves ${MD} ~N tasks" "- **Total**: ~6h"
  lin "- **Confian${CED}a**: alta | m${E_AG}dia | baixa"
} > "$D/gama/briefs/BRIEF-001.md"

# heading sem rótulo nem veredito → parse; total em minutos e rótulo repetido → `-`
printf '## Estimativa\n- waves: ~2\n' > "$D/gama/briefs/BRIEF-002.md"
{
  lin "## Estimativa" "- **Dimens${A_TIL}o**: ~1 wave ${MD} ~2 tasks" "- **Total**: 30${EN}60min"
  lin "- **Confian${CED}a**: baixa" "- **Confian${CED}a**: alta"
} > "$D/gama/briefs/BRIEF-003.md"
# dois blocos no mesmo BRIEF: o primeiro vale, o segundo é declarado
printf '## Estimativa\n- **Total**: 2-4h\n\n## Outra\n\n## Estimativa\n- **Total**: 8-9h\n' > "$D/gama/briefs/BRIEF-004.md"
# mínimo maior que o máximo e total em dias → `-`
printf '## Estimativa\n- **Total**: 9-4h\n- **Dimensao**: 2 waves, 5 TASKs\n- **Confianca**: baixa (chute)\n' > "$D/gama/briefs/BRIEF-005.md"
printf '## Estimativa\n- **Total**: 2-3 dias\n' > "$D/gama/briefs/BRIEF-006.md"
# confiança: motivo em prosa que cita outro nível depois de pontuação não derruba o campo
{ lin "## Estimativa" "- **Confian${CED}a**: m${E_AG}dia (alta incerteza nos gates)"; } > "$D/gama/briefs/BRIEF-007.md"
{ lin "## Estimativa" "- **Confian${CED}a**: baixa, ${A_AG}rea de alta complexidade"; } > "$D/gama/briefs/BRIEF-008.md"
{ lin "## Estimativa" "- **Confian${CED}a**: m${E_AG}dia${EN}alta"; } > "$D/gama/briefs/BRIEF-009.md"
# contagens em faixa (en-dash e hífen), TASKs em maiúscula, ponto final e prosa depois do número
{
  lin "## Estimativa" "- **Dimens${A_TIL}o**: ~5${EN}6 waves ${MD} ~17${EN}20 TASKs (~7 small ${MD} ~13 medium)."
  lin "- **Confian${CED}a**: m${E_AG}dia (estrutura) ${MD} baixa nos gates"
} > "$D/gama/briefs/BRIEF-010.md"
{
  lin "## Estimativa" "- **Dimens${A_TIL}o**: ~3-4 waves ${EM} depende do terreno ${MD} ~9 tasks. Ordem: 2 waves depois da base"
  lin "- **Confian${CED}a**: m${E_AG}dia-baixa. O escopo ainda mexe"
} > "$D/gama/briefs/BRIEF-011.md"
{
  lin "## Estimativa" "- **Dimens${A_TIL}o**: ~6${EN}5 waves ${MD} ~2,5 tasks"
  lin "- **Confian${CED}a**: m${E_AG}dia ${MD} estrutura de alta incerteza"
} > "$D/gama/briefs/BRIEF-012.md"
: > "$D/gama/briefs/NOTAS.md"

# calibração (§4)
CAL="$R/guidelines/project/estimates.md"
{
  printf '# Estimativas\n\nTexto livre: previsto: e realizado: fora de item de lista.\n\n'
  # 1ª forma da <duração medida>: valor único (anterior ao cycle-clock)
  lin "- 2026-08-20 ${MD} alfa ${EM} cadastro ${MD} previsto: ~3 waves/~7 tasks ${MD} 6${EN}12h ${MD} realizado: 4 waves/9 tasks ${MD} 14h ${MD} desvio: gates subestimados"
  # 2ª forma: duas grandezas rotuladas do cycle-clock, faixa com hífen e decimal
  lin "- 2026-10-02 ${MD} alfa ${EM} ajuste fino ${MD} previsto: ~2 waves/~4 tasks ${MD} 4,5-8h ${MD} realizado: 2 waves/4 tasks ${MD} parede 12h50min ${MD} trabalho 6h10min ${MD} desvio: dentro da faixa ${MD} parede inclui espera"
  # completude no lugar da grandeza omitida: "N de M TASKs" não é o realizado
  lin "- 2026-10-05 ${MD} beta ${EM} relat${A_TIL}rio ${MD} previsto: ~1 wave/~2 tasks ${MD} 1${EN}2h ${MD} realizado: 1 wave/3 tasks ${MD} 2 de 3 TASKs com marca ${MD} desvio: 1 task a mais${CR}"
  # intervenções antes e depois do desvio
  lin "- 2026-10-09 ${MD} beta ${EM} filtro ${MD} previsto: ~2 waves/~5 tasks ${MD} 3${EN}6h ${MD} realizado: 2 waves/5 tasks ${MD} parede 5h00min ${MD} interven${CED}${O_TIL}es: 2 ${MD} desvio: no teto"
  lin "- 2026-10-10 ${MD} gama ${EM} exporta ${MD} previsto: ~2 waves/~5 tasks ${MD} 3${EN}6h ${MD} realizado: 2 waves/5 tasks ${MD} parede 5h00min ${MD} desvio: no teto${T}com tab ${MD} interven${CED}${O_TIL}es: 0"
  # campos ausentes ou ilegíveis → `-`
  lin "- 2026-10-11 ${MD} gama ${MD} previsto: ~2${EN}3 waves ${MD} 1h30${EN}2h ${MD} realizado: parede 2h00min"
  lin "- 2026-10-12 ${MD} previsto: ~1 wave/~1 task ${MD} 1${EN}2h ${MD} realizado: 1 wave/1 task"
  # tortas
  lin "- 2026-10-13 ${MD} gama ${EM} sem r${A_AG}tulos, s${A_TIL} prosa"
  lin "- alfa ${EM} sem data ${MD} previsto: ~1 wave/~1 task ${MD} 1${EN}2h ${MD} realizado: 1 wave/1 task"
  lin "- 2026-10-14 ${MD} beta ${MD} realizado: 1 wave/1 task ${MD} previsto: ~1 wave/~1 task"
  lin "- item de lista qualquer, ignorado"
  # janela entre as duas descontinuidades do contrato (2026-08-29 e 2026-09-27)
  lin "- 2026-10-20 ${MD} gama ${EM} busca ${MD} previsto: ~5${EN}6 waves/~17-20 TASKs ${MD} 26${EN}64h ${MD} realizado: 6 waves/12 TASKs ${MD} parede 8h23min ${MD} desvio: abaixo do piso"
  lin "- 2026-10-21 ${MD} gama ${EM} filtro ${MD} previsto: ~2 waves/~4 tasks ${MD} 2${EN}4h ${MD} realizado: 2${EN}3 waves/4 tasks ${MD} desvio: realizado em faixa"
  lin "- 2026-09-10 ${MD} gama ${EM} painel ${MD} previsto: ~4 waves/~10 tasks ${MD} 26${EN}64h ${MD} realizado: 4 waves/11 tasks ${MD} parede 6h00min ${MD} trabalho 4h36min ${MD} desvio: abaixo do piso"
  # duração realizada (4.521): uma linha por forma, slug próprio, sempre no fim do arquivo
  dur() { # data · trecho do realizado depois das contagens · resto da linha
    lin "- $1 ${MD} delta ${EM} dura${CED}${A_TIL}o ${MD} previsto: ~1 wave/~2 tasks ${MD} 1${EN}2h ${MD} realizado: 1 wave/2 tasks$2$3"
  }
  dur 2026-11-01 " ${MD} parede 4h10min ${MD} trabalho 4h" " ${MD} desvio: d01"
  dur 2026-11-02 " ${MD} parede 50min ${MD} trabalho 0h05min" " ${MD} desvio: d02"
  dur 2026-11-03 " ${MD} parede4h10min ${MD} trabalho ~2h30min" " ${MD} desvio: d03"
  dur 2026-11-04 " ${MD} parede ~ 45min ${MD} Trabalho 1h5min" " ${MD} interven${CED}${O_TIL}es: 1 ${MD} desvio: d04"
  dur 2026-11-05 " ${MD} Trabalho 3H20MIN" " ${MD} desvio: d05"
  dur 2026-11-06 " ${MD} parede 7h00min ${MD} 1 de 2 TASKs com marca" " ${MD} desvio: d06"
  dur 2026-11-07 " ${MD} parede 4,5h ${MD} trabalho 3${EN}4h" " ${MD} desvio: d07"
  dur 2026-11-08 " ${MD} parede 2 dias ${MD} trabalho" " ${MD} desvio: d08"
  dur 2026-11-09 " ${MD} parede 4h10min ${MD} parede 5h00min ${MD} trabalho 1h75min" " ${MD} desvio: d09"
  dur 2026-11-10 " ${MD} parede 6h00min" " ${MD} desvio: d10 ${MD} trabalho 2h00min ${MD} parede 1h00min"
  dur 2026-11-11 " ${MD} parede 4h 10min ${MD} trabalho 4h10" " ${MD} desvio: d11"
  dur 2026-11-12 " ${MD} parede 3h-4h ${MD} trabalho 2h00min (parcial)" " ${MD} desvio: d12"
  dur 2026-11-13 " ${MD} parede: 4h ${MD} trabalho 4 h" " ${MD} desvio: d13"
  dur 2026-11-14 " ${MD} retrabalho 1h00min ${MD} a parede 2h00min" " ${MD} desvio: d14"
  dur 2026-11-15 " ${MD} parede 5h00min ${MD} trabalho 2h00min" ""
  dur 2026-11-16 " ${MD} parede 1h30min ${MD} trabalho 1h00min ${MD}" " interven${CED}${O_TIL}es: 3"
  dur 2026-11-17 " ${MD} parede 120min ${MD} trabalho 0min" " ${MD} desvio: d17"
  dur 2026-11-18 " ${MD} parede 4h10min30s ${MD} trabalho 2 horas" " ${MD} desvio: d18"
  dur 2026-11-19 " ${MD} parede 1234567h ${MD} trabalho 1h100min" " ${MD} desvio: d19"
  # forma legada: rótulo depois do valor, negrito, sinal de aproximação, prosa depois
  leg() { # data · trecho inteiro depois de `realizado:` · resto da linha
    lin "- $1 ${MD} delta ${EM} legada ${MD} previsto: ~1 wave/~2 tasks ${MD} 1${EN}2h ${MD} realizado: $2$3"
  }
  leg 2026-12-01 "**3 waves/12 tasks** ${MD} **${AP}2h10min de parede** (largada 09:00 ${SETA} entrega 11:10, sess${A_TIL}o cont${A_AG}nua)" " ${MD} desvio: g01"
  leg 2026-12-02 "3 waves/12 tasks ${MD} **2h10min de parede** (cont${A_AG}nua)" " ${MD} desvio: g02"
  leg 2026-12-03 "**sem waves/TASKs** ${MD} **${AP}45min de parede** at${E_AG} o fecho dos gates (medido)" " ${MD} desvio: g03"
  leg 2026-12-04 "1 wave/2 tasks ${MD} ~3h de parede ${MD} 1h05min de trabalho" " ${MD} interven${CED}${O_TIL}es: 1 ${MD} desvio: g04"
  leg 2026-12-05 "1 wave/2 tasks ${MD} ~2h10min (sess${A_TIL}o cont${A_AG}nua)" " ${MD} desvio: g05"
  leg 2026-12-06 "1 wave/2 tasks ${MD} parede 2h00min ${MD} **${AP}2h10min de parede** ${MD} 1h00min de trabalho ${MD} 0h30min de trabalho" " ${MD} desvio: g06"
  leg 2026-12-07 "1 wave/2 tasks ${MD} 6h00min de parede" " ${MD} desvio: g07 ${MD} 2h10min de trabalho"
  leg 2026-12-08 "1 wave/2 tasks ${MD} 2${EN}3h de parede ${MD} 1,5h de trabalho" " ${MD} desvio: g08"
  leg 2026-12-09 "1 wave/2 tasks ${MD} 2h - 3h de parede ${MD} cerca de 1h00min de trabalho" " ${MD} desvio: g09"
  leg 2026-12-10 "1 wave/2 tasks ${MD} 2h5min de parede ${MD} 1h00min de trabalhos" " ${MD} desvio: g10"
  leg 2026-12-11 "1 wave/2 tasks ${MD} **parede 4h10min** ${MD} **trabalho ${AP}1h00min**" " ${MD} desvio: g11"
  lin "- 2026-12-12 ${MD} delta ${EM} 2h10min de parede ${MD} previsto: ~1 wave/~2 tasks ${MD} 1${EN}2h ${MD} 3h00min de trabalho ${MD} realizado: 1 wave/2 tasks ${MD} desvio: g12"
  # as palavras no nome da demanda não são rótulo
  lin "- 2026-11-20 ${MD} delta ${EM} parede 9h00min de trabalho 8h00min ${MD} previsto: ~1 wave/~2 tasks ${MD} 1${EN}2h ${MD} realizado: 1 wave/2 tasks ${MD} 3h ${MD} desvio: d20"
  # realizado só com a duração, CRLF
  lin "- 2026-11-21 ${MD} delta ${MD} previsto: ~1 wave/~2 tasks ${MD} 1${EN}2h ${MD} realizado: parede 2h15min ${MD} trabalho 1h45min${CR}"
} > "$CAL"

out="$(ef "$R" --docs-root docs)"; rc=$?
if [ "$rc" -eq 0 ]; then ok "exit 0 com TSV"; else bad "exit 0 com TSV" "rc=$rc"; fi

# ---------- bloco do BRIEF ----------
tem "bloco completo (en-dash, vírgula decimal, média)" "$out" "$(row estimativa alfa briefs/BRIEF-001.md 3 3 7 7 5.5 12 media)"
tem "faixa com hífen, CRLF, ~, ponto decimal, rótulo com dois-pontos no negrito" "$out" "$(row estimativa alfa briefs/BRIEF-002-ajuste-avulso.md 2 2 4 4 4.5 8 alta)"
nao_tem "linha **Total** de outra seção não entra" "$out" "99"
tem "veredito não estimável" "$out" "$(row nao-estimavel beta briefs/BRIEF-001.md)"
nao_tem "BRIEF sem bloco (cerca de código e heading parecido): nenhum registro" "$out" "beta${T}briefs/BRIEF-002.md"
nao_tem "BRIEF sem bloco não vira parse" "$out" "docs/beta/briefs/BRIEF-002.md"
tem "contagem em faixa lida; placeholder, total único e confiança no molde saem -" "$out" "$(row estimativa gama briefs/BRIEF-001.md 2 3 - - - - -)"
tem "heading sem rótulo nem veredito → parse" "$out" "$(row parse docs/gama/briefs/BRIEF-002.md 1)"
tem "total em minutos e rótulo repetido → -" "$out" "$(row estimativa gama briefs/BRIEF-003.md 1 1 2 2 - - -)"
tem "dois blocos: o primeiro vale" "$out" "$(row estimativa gama briefs/BRIEF-004.md - - - - 2 4 -)"
tem "dois blocos: o segundo é declarado" "$out" "$(row parse docs/gama/briefs/BRIEF-004.md 6)"
tem "mínimo > máximo → -; rótulos sem acento e TASKs em maiúscula" "$out" "$(row estimativa gama briefs/BRIEF-005.md 2 2 5 5 - - baixa)"
tem "total em dias → -" "$out" "$(row estimativa gama briefs/BRIEF-006.md - - - - - - -)"
tem "confiança com motivo entre parênteses" "$out" "$(row estimativa gama briefs/BRIEF-007.md - - - - - - media)"
tem "confiança com motivo depois de vírgula" "$out" "$(row estimativa gama briefs/BRIEF-008.md - - - - - - baixa)"
tem "confiança com dois níveis → -" "$out" "$(row estimativa gama briefs/BRIEF-009.md - - - - - - -)"
tem "contagens em faixa com en-dash, TASKs maiúsculo, ponto final; confiança com parênteses e ponto mediano" "$out" "$(row estimativa gama briefs/BRIEF-010.md 5 6 17 20 - - media)"
tem "faixa com hífen e valor único (min = max), prosa depois do número; confiança composta → -" "$out" "$(row estimativa gama briefs/BRIEF-011.md 3 4 9 9 - - -)"
tem "contagem com mínimo > máximo e decimal → -; confiança seguida de ponto mediano" "$out" "$(row estimativa gama briefs/BRIEF-012.md - - - - - - media)"
nao_tem "arquivo que não é BRIEF-*.md não entra" "$out" "NOTAS.md"

# ---------- calibração ----------
tem "calibração: linha anterior a 2026-08-29 (duração de valor único), data intacta" "$out" "$(row calibracao 2026-08-20 alfa 3 3 7 7 6 12 4 9 - "gates subestimados" - -)"
tem "calibração: linha posterior a 2026-09-27 (parede + trabalho), hífen, decimal; desvio com ponto mediano" "$out" "$(row calibracao 2026-10-02 alfa 2 2 4 4 4.5 8 2 4 - "dentro da faixa ${MD} parede inclui espera" 770 370)"
tem "calibração: linha entre 2026-08-29 e 2026-09-27, data intacta (a era é do leitor)" "$out" "$(row calibracao 2026-09-10 gama 4 4 10 10 26 64 4 11 - "abaixo do piso" 360 276)"
tem "calibração: previsto em faixa (en-dash e hífen), TASKs maiúsculo" "$out" "$(row calibracao 2026-10-20 gama 5 6 17 20 26 64 6 12 - "abaixo do piso" 503 -)"
tem "calibração: realizado em faixa sai -" "$out" "$(row calibracao 2026-10-21 gama 2 2 4 4 2 4 - 4 - "realizado em faixa" - -)"
tem "calibração: completude não vira realizado; CR tolerado" "$out" "$(row calibracao 2026-10-05 beta 1 1 2 2 1 2 1 3 - "1 task a mais" - -)"
tem "calibração: intervenções antes do desvio" "$out" "$(row calibracao 2026-10-09 beta 2 2 5 5 3 6 2 5 2 "no teto" 300 -)"
tem "calibração: intervenções depois do desvio; tab no desvio vira espaço" "$out" "$(row calibracao 2026-10-10 gama 2 2 5 5 3 6 2 5 0 "no teto com tab" 300 -)"
tem "calibração: previsto em faixa lido; campos ausentes ou ilegíveis saem -" "$out" "$(row calibracao 2026-10-11 gama 2 3 - - - - - - - - 120 -)"
tem "calibração: slug ausente sai -" "$out" "$(row calibracao 2026-10-12 - 1 1 1 1 1 2 1 1 - - - -)"
# duração realizada em minutos (colunas 14 e 15)
durl() { # nome · data · intervenções · desvio · parede · trabalho
  tem "$1" "$out" "$(row calibracao "$2" delta 1 1 2 2 1 2 1 2 "$3" "$4" "$5" "$6")"
}
durl "duração: 4h10min → 250; 4h → 240" 2026-11-01 - d01 250 240
durl "duração: 50min → 50; 0h05min → 5" 2026-11-02 - d02 50 5
durl "duração: valor colado ao rótulo; ~ antes do valor" 2026-11-03 - d03 250 150
durl "duração: ~ com espaço; minuto de um dígito junto de horas → -; intervenções fecham o trecho" 2026-11-04 1 d04 45 -
durl "duração: só trabalho; caixa do rótulo e da unidade tolerada" 2026-11-05 - d05 - 200
durl "duração: só parede; completude no lugar do trabalho sai -" 2026-11-06 - d06 420 -
durl "duração: decimal e faixa → -" 2026-11-07 - d07 - -
durl "duração: dias e rótulo sem valor → -" 2026-11-08 - d08 - -
durl "duração: rótulo repetido → -; minutos de 60 para cima junto de horas → -" 2026-11-09 - d09 - -
durl "duração: rótulos dentro do desvio não são lidos" 2026-11-10 - "d10 ${MD} trabalho 2h00min ${MD} parede 1h00min" 360 -
durl "duração: espaço entre horas e minutos e minutos sem unidade → -" 2026-11-11 - d11 - -
durl "duração: faixa de horas e texto depois do valor → -" 2026-11-12 - d12 - -
durl "duração: dois-pontos depois do rótulo e espaço antes da unidade → -" 2026-11-13 - d13 - -
durl "duração: palavra que contém o rótulo e rótulo no meio do campo → -" 2026-11-14 - d14 - -
durl "duração: trecho do realizado até o fim da linha" 2026-11-15 - - 300 120
durl "duração: intervenções sem desvio fecham o trecho" 2026-11-16 3 - 90 60
durl "duração: só minutos aceita 60 ou mais; 0min → 0" 2026-11-17 - d17 120 0
durl "duração: segundos e unidade por extenso → -" 2026-11-18 - d18 - -
durl "duração: número longo demais e minutos de três dígitos → -" 2026-11-19 - d19 - -
durl "duração: palavras no nome da demanda não são rótulo; valor único sem rótulo → -" 2026-11-20 - d20 - -
tem "duração: realizado só com a duração, CR tolerado" "$out" "$(row calibracao 2026-11-21 delta 1 1 2 2 1 2 - - - - 135 105)"
# forma legada da duração realizada (`<valor> de <rótulo>`)
legl() { # nome · data · real_waves · real_tasks · intervenções · desvio · parede · trabalho
  tem "$1" "$out" "$(row calibracao "$2" delta 1 1 2 2 1 2 "$3" "$4" "$5" "$6" "$7" "$8")"
}
legl "legada: negrito, sinal de aproximadamente, prosa entre parênteses; contagens em negrito" 2026-12-01 3 12 - g01 130 -
legl "legada: negrito sem sinal de aproximação" 2026-12-02 3 12 - g02 130 -
legl "legada: só minutos, prosa solta depois do rótulo; sem contagens sai -" 2026-12-03 - - - g03 45 -
legl "legada: sem negrito, ~, as duas grandezas" 2026-12-04 1 2 1 g04 180 65
legl "legada: valor sem rótulo nenhum → -" 2026-12-05 1 2 - g05 - -
legl "legada: rótulo repetido (canônico + legado, dois legados) → -" 2026-12-06 1 2 - g06 - -
legl "legada: rótulo dentro do desvio não é lido" 2026-12-07 1 2 - "g07 ${MD} 2h10min de trabalho" 360 -
legl "legada: faixa e decimal → -" 2026-12-08 1 2 - g08 - -
legl "legada: faixa com espaços e valor fora do começo do campo → -" 2026-12-09 1 2 - g09 - -
legl "legada: minuto de um dígito e palavra que contém o rótulo → -" 2026-12-10 1 2 - g10 - -
legl "canônica dentro de negrito; sinal de aproximadamente antes do valor" 2026-12-11 1 2 - g11 250 60
legl "legada: fora do trecho do realizado (demanda e previsto) não é lida" 2026-12-12 1 2 - g12 - -
tem "linha torta: data sem rótulos → parse" "$out" "$(row parse guidelines/project/estimates.md 12)"
tem "linha torta: rótulos sem data → parse" "$out" "$(row parse guidelines/project/estimates.md 13)"
tem "linha torta: rótulos fora de ordem → parse" "$out" "$(row parse guidelines/project/estimates.md 14)"
n="$(printf '%s\n' "$out" | grep -c "^parse${T}guidelines/")"
if [ "$n" -eq 3 ]; then ok "prosa e item de lista comum não viram parse"; else bad "prosa e item de lista comum não viram parse" "$out"; fi
n="$(printf '%s\n' "$out" | awk -F '\t' '$1 == "calibracao" && NF != 15 { c++ } $1 == "estimativa" && NF != 10 { c++ } END { print c + 0 }')"
if [ "$n" -eq 0 ]; then ok "número de colunas fixo por registro"; else bad "número de colunas fixo por registro" "$out"; fi
if [ "$out" = "$(printf '%s\n' "$out" | sort)" ]; then ok "saída ordenada (LC_ALL=C)"; else bad "saída ordenada (LC_ALL=C)" "$out"; fi

# ---------- --slug ----------
outs="$(ef "$R" --docs-root docs --slug alfa)"
tem "--slug mantém os BRIEFs do slug" "$outs" "$(row estimativa alfa briefs/BRIEF-001.md 3 3 7 7 5.5 12 media)"
nao_tem "--slug tira BRIEFs dos outros" "$outs" "${T}gama${T}"
n="$(printf '%s\n' "$outs" | grep -c "^calibracao${T}")"
if [ "$n" -eq 2 ]; then ok "--slug: só as linhas de calibração do slug"; else bad "--slug: só as linhas de calibração do slug" "$outs"; fi
tem "--slug: linha torta do slug continua declarada" "$outs" "$(row parse guidelines/project/estimates.md 13)"
nao_tem "--slug: linha torta de outro slug sai" "$outs" "estimates.md${T}14"
outx="$(ef "$R" --docs-root docs --slug nao-ha)"
if [ "$outx" = "$(row parse guidelines/project/estimates.md 13)" ]; then ok "--slug inexistente: só a linha torta sem slug legível"; else bad "--slug inexistente: só a linha torta sem slug legível" "$outx"; fi

# ---------- estimates.md ausente, docs-root, ficha ----------
R2="$TMP/proj2"; mkdir -p "$R2/docs/alfa/briefs"
cp "$D/alfa/briefs/BRIEF-001.md" "$R2/docs/alfa/briefs/"
out2="$(ef "$R2" --docs-root docs)"; rc=$?
if [ "$rc" -eq 0 ] && [ "$out2" = "$(row estimativa alfa briefs/BRIEF-001.md 3 3 7 7 5.5 12 media)" ]; then ok "estimates.md ausente: sem calibracao, sem erro"; else bad "estimates.md ausente: sem calibracao, sem erro" "rc=$rc
$out2"; fi
if [ "$(ef "$R2")" = "$out2" ]; then ok "sem ficha: docsRoot assumido docs"; else bad "sem ficha: docsRoot assumido docs"; fi
if bash "$EF" "$R2" 2>&1 >/dev/null | grep -q "docsRoot assumido"; then ok "sem ficha: degradação declarada em stderr"; else bad "sem ficha: degradação declarada em stderr"; fi
outn="$(ef "$R2" --docs-root nao-existe)"; rc=$?
if [ "$rc" -eq 0 ] && [ -z "$outn" ]; then ok "docs-root inexistente: exit 0, saída vazia"; else bad "docs-root inexistente: exit 0, saída vazia" "rc=$rc $outn"; fi
if [ "$(ef "$R2" --docs-root "$R2/docs/")" = "$out2" ]; then ok "docs-root absoluto"; else bad "docs-root absoluto"; fi
printf '## Estimativa\nprosa\n' > "$R2/docs/alfa/briefs/BRIEF-002.md"
tem "docs-root absoluto dentro da raiz: parse relativo à raiz" "$(ef "$R2" --docs-root "$R2/docs")" "$(row parse docs/alfa/briefs/BRIEF-002.md 1)"
mkdir -p "$TMP/fora/alfa/briefs"; cp "$R2/docs/alfa/briefs/BRIEF-002.md" "$TMP/fora/alfa/briefs/"
tem "docs-root fora da raiz: parse com o caminho dado" "$(ef "$R2" --docs-root "$TMP/fora")" "$(row parse "$TMP/fora/alfa/briefs/BRIEF-002.md" 1)"

if command -v python3 >/dev/null 2>&1 || command -v jq >/dev/null 2>&1; then
  R3="$TMP/proj3"; mkdir -p "$R3/documentos/delta/briefs" "$R3/docs/outro/briefs"
  printf '{"docsRoot": "documentos"}\n' > "$R3/keelson.config.json"
  printf '## Estimativa\n- **Total**: 1-2h\n' > "$R3/documentos/delta/briefs/BRIEF-001.md"
  printf '## Estimativa\n- **Total**: 3-4h\n' > "$R3/docs/outro/briefs/BRIEF-001.md"
  outf="$(ef "$R3")"
  if [ "$outf" = "$(row estimativa delta briefs/BRIEF-001.md - - - - 1 2 -)" ]; then ok "docsRoot vem da ficha"; else bad "docsRoot vem da ficha" "$outf"; fi
  if [ -z "$(bash "$EF" "$R3" 2>&1 >/dev/null)" ]; then ok "ficha lida: stderr limpo"; else bad "ficha lida: stderr limpo"; fi
else
  echo "skip ficha (sem python3 nem jq)"
fi

# ---------- determinismo e read-only ----------
a="$(ef "$R" --docs-root docs | cksum)"; b="$(ef "$R" --docs-root docs | cksum)"
if [ "$a" = "$b" ]; then ok "determinístico byte a byte"; else bad "determinístico byte a byte"; fi
antes="$(cd "$R" && find . -exec cksum {} + 2>/dev/null | sort; cd "$R" && find . | sort)"
ef "$R" --docs-root docs >/dev/null
ef "$R" >/dev/null
depois="$(cd "$R" && find . -exec cksum {} + 2>/dev/null | sort; cd "$R" && find . | sort)"
if [ "$antes" = "$depois" ]; then ok "read-only: nenhum arquivo criado ou alterado"; else bad "read-only: nenhum arquivo criado ou alterado"; fi

# ---------- uso ----------
sai "sem argumentos → 2" 2 bash "$EF"
sai "raiz inexistente → 2" 2 bash "$EF" "$TMP/inexistente"
sai "opção desconhecida → 2" 2 bash "$EF" "$R" --bogus
sai "--slug sem valor → 2" 2 bash "$EF" "$R" --slug
sai "--docs-root sem valor → 2" 2 bash "$EF" "$R" --docs-root
sai "slug inválido → 2" 2 bash "$EF" "$R" --slug "a/b"
sai "argumento posicional a mais → 2" 2 bash "$EF" "$R" outro
sai "--help → 0" 0 bash "$EF" --help

echo "estimate-facts: $((total - fail))/$total verdes"
[ "$fail" -eq 0 ]
