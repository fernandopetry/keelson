#!/usr/bin/env bash
# contact-ask-marker — registra o contact-marker.sh no evento PostToolUse de AskUserQuestion (decisão 4.526):
# cada script entra no manifesto uma vez, e o medidor é um só.

set -u
CM="$(cd "$(dirname "$0")" 2>/dev/null && pwd)/contact-marker.sh"
[ -f "$CM" ] || exit 0
exec bash "$CM"
