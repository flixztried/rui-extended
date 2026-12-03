#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."; source ./config.sh
PROP="$MNT/system/system/build.prop"; [ -f "$PROP" ] || PROP="$MNT/system/build.prop"
grep -q "ro.rui_extended.version" "$PROP" 2>/dev/null && { echo "[skip] already injected"; exit 0; }
cat patches/props/extended.prop >> "$PROP"
