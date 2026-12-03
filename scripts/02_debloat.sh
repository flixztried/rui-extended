#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."; source ./config.sh
[ "${ENABLE_DEBLOAT:-0}" = "1" ] || { echo "[skip] ENABLE_DEBLOAT=0"; exit 0; }
for t in system_ext/app/Athena system_ext/app/Battery system_ext/app/PostmanService my_stock/app/COSA my_stock/app/Games; do
    [ -e "$MNT/$t" ] && rm -rf "$MNT/$t" && echo "removed $t"
done
