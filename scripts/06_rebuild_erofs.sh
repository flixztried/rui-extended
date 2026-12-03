#!/usr/bin/env bash
# Run as root: owners, labels and file capabilities must survive into the image.
set -euo pipefail
cd "$(dirname "$0")/.."; source ./config.sh
[ "$(id -u)" = 0 ] || { echo "run as root: rt bash scripts/06_rebuild_erofs.sh"; exit 1; }
MKFS_OPTS="${MKFS_OPTS:--zlz4hc,9}"

restore_caps() {   # extraction drops security.capability; copy it back from the stock image
    local part="$1" tmp f v n=0
    tmp=$(mktemp -d)
    mount -t erofs -o loop,ro "$FW_SUPER_UNPACKED/$part.img" "$tmp"
    while IFS=$'\t' read -r f v; do
        [ -e "$MNT/$part/$f" ] || { echo "[caps] missing in tree: $f"; continue; }
        setfattr -h -n security.capability -v "$v" "$MNT/$part/$f" && { echo "[caps] $f"; n=$((n+1)); }
    done < <(cd "$tmp" && getfattr -R -h -d -m '^security\.capability$' -e hex . 2>/dev/null |
             awk '/^# file: /{f=substr($0,9);next} /^security\.capability=/{sub(/^security\.capability=/,"");print f"\t"$0}')
    umount "$tmp"; rmdir "$tmp"
    echo "[caps] restored $n"
}

for part in $PARTITIONS; do
    [ -f "$FW_SUPER_UNPACKED/$part.img" ] || continue
    if [[ " $REBUILD " == *" $part "* ]]; then
        echo "[*] rebuilding $part"
        restore_caps "$part"
        rm -f "$WORK/${part}_new.img"
        mkfs.erofs $MKFS_OPTS "$WORK/${part}_new.img" "$MNT/$part" > "$WORK/${part}_mkfs.log" 2>&1 \
            || { tail -20 "$WORK/${part}_mkfs.log"; exit 1; }
        tail -6 "$WORK/${part}_mkfs.log"
    else
        echo "[=] $part: stock image"
        ln -sf "$FW_SUPER_UNPACKED/$part.img" "$WORK/${part}_new.img"
    fi
done
