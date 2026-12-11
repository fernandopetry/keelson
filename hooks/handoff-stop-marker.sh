#!/usr/bin/env bash
# handoff-stop-marker — registra o handoff-marker.sh no evento SubagentStop (decisão
# 4.540). Existe porque cada script do manifesto hooks/hooks.json entra uma vez só; o
# medidor é o mesmo e lê `hook_event_name` do payload para agir no modo certo.
# Fallback gracioso: medidor ausente → exit 0. Bash 3.2-compatível.
set -u
HM="$(cd "$(dirname "$0")" 2>/dev/null && pwd)/handoff-marker.sh"
[ -f "$HM" ] || exit 0
exec bash "$HM"
