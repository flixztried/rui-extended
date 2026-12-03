#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."; source ./config.sh
for part in $PARTITIONS; do
    [ -d "$MNT/$part" ] || continue
    fc="$WORK/fc.$part"; [ -f "$fc" ] || continue
    echo "[*] rebuilding $part"
    mkfs.erofs -zlz4hc,9 --mount-point="/$part" --file-contexts="$fc" \
        "$WORK/${part}_new.img" "$MNT/$part"
done
