#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."; source ./config.sh
for part in system system_ext product vendor odm my_product my_stock my_heytap my_bigball my_preload my_carrier my_region; do
    src="$FW_SUPER_UNPACKED/${part}.img"; dst="$MNT/$part"
    [ -f "$src" ] || continue
    [ -d "$dst" ] && [ -n "$(ls -A "$dst" 2>/dev/null)" ] && { echo "[skip] $part"; continue; }
    mkdir -p "$dst"
    case "$(file -b "$src")" in
        *EROFS*)      fsck.erofs --extract="$dst" --overwrite "$src" ;;
        *sparse*)     simg2img "$src" "/tmp/$part.raw"; fsck.erofs --extract="$dst" --overwrite "/tmp/$part.raw"; rm -f "/tmp/$part.raw" ;;
        *ext[234]*)   debugfs -R "rdump / $dst" "$src" 2>/dev/null || true ;;
    esac
done
