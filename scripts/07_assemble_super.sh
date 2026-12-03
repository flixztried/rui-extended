#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."; source ./config.sh
LAYOUT="$ROOT/stock_super_layout.txt"
[ -f "$LAYOUT" ] || lpdump "$FW/super.img" > "$LAYOUT"
DEVSIZE=$(grep -m1 "Maximum size" "$LAYOUT" | awk '{print $3}')
ARGS=(--device-size "$DEVSIZE" --metadata-size 65536 --metadata-slots 2 --block-size 4096)
for part in $PARTITIONS; do
    img="$WORK/${part}_new.img"; [ -f "$img" ] || continue
    ARGS+=(--partition "$part:readonly:$(stat -c %s "$img"):main" --image "$part=$img")
done
lpmake "${ARGS[@]}" --output "$WORK/super_new.img"
