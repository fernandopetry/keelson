#!/usr/bin/env bash
# telemetry-export-stop — registra o telemetry-export.sh no evento Stop (decisão
# 4.526): cada script entra no manifesto uma vez. No Stop a sincronização só roda
# se a última foi há 30 minutos ou mais.

set -u
TE="$(cd "$(dirname "$0")" 2>/dev/null && pwd)/telemetry-export.sh"
[ -f "$TE" ] || exit 0
exec bash "$TE" "$@"
