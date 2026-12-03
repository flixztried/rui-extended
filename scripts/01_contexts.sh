#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."; source ./config.sh
PLAT=$(find "$MNT/system" -name plat_file_contexts 2>/dev/null | head -1)
SYSEXT=$(find "$MNT/system_ext" -name system_ext_file_contexts 2>/dev/null | head -1)
PROD=$(find "$MNT/product" -name product_file_contexts 2>/dev/null | head -1)
VEND=$(find "$MNT/vendor" -name vendor_file_contexts 2>/dev/null | head -1)
cp "$PLAT" "$WORK/plat_file_contexts"
cat "$PLAT" > "$WORK/fc.system"
cat "$PLAT" "$SYSEXT" 2>/dev/null > "$WORK/fc.system_ext"
cat "$PLAT" "$PROD"   2>/dev/null > "$WORK/fc.product"
cat "$PLAT" "$VEND"   2>/dev/null > "$WORK/fc.vendor"
for p in my_product my_stock my_bigball my_heytap my_preload my_carrier my_region; do
    cp "$WORK/fc.product" "$WORK/fc.$p"
done
ls -lh "$WORK"/fc.*
