#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."; source ./config.sh
LAYOUT="$ROOT/stock_super_layout.txt"
[ -f "$LAYOUT" ] || lpdump "$FW/super.img" > "$LAYOUT"

DEVSIZE=$(awk '/Block device table/{f=1} f&&/^ *Size:/{print $2; exit}' "$LAYOUT")
GROUP=$(awk '/Group table/{f=1} f&&/Name:/{if($2!="default"){print $2; exit}}' "$LAYOUT")
GROUPMAX=$(awk -v g="$GROUP" '/Group table/{f=1} f&&$1=="Name:"&&$2==g{m=1} m&&/Maximum size/{print $3; exit}' "$LAYOUT")
MSIZE=$(awk '/Metadata max size/{print $4; exit}' "$LAYOUT")
MSLOTS=$(awk '/Metadata slot count/{print $4; exit}' "$LAYOUT")
echo "device=$DEVSIZE group=$GROUP groupmax=$GROUPMAX meta=$MSIZE slots=$MSLOTS"
[ -n "$DEVSIZE" ] && [ -n "$GROUP" ] && [ -n "$GROUPMAX" ] || { echo "could not parse $LAYOUT"; exit 1; }

ARGS=(--device-size "$DEVSIZE" --metadata-size "${MSIZE:-65536}" --metadata-slots "${MSLOTS:-2}"
      --group "$GROUP:$GROUPMAX")
TOTAL=0
for part in $PARTITIONS; do
    img="$WORK/${part}_new.img"; [ -f "$img" ] || continue
    sz=$(stat -L -c %s "$img"); TOTAL=$((TOTAL+sz))
    ARGS+=(--partition "$part:readonly:$sz:$GROUP" --image "$part=$img")
done
echo "total partitions: $TOTAL / group max: $GROUPMAX"
[ "$TOTAL" -le "$GROUPMAX" ] || { echo "image set exceeds group size"; exit 1; }
lpmake "${ARGS[@]}" --output "$WORK/super_new.img"
