#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."; source ./config.sh
for jar in oplus-framework oplus-services; do
    src="$MNT/system/system/framework/$jar.jar"
    [ -f "$src" ] || continue
    echo "[*] decompiling $jar"
    rm -rf "work/smali/$jar"; mkdir -p "work/smali/$jar"
    baksmali d "$src" -o "work/smali/$jar"
    echo "[*] patching $jar"
    for patcher in patches/smali/*.py; do
        python3 "$patcher" "work/smali/$jar" || true
    done
    echo "[*] recompiling $jar"
    smali a "work/smali/$jar" -o "work/${jar}-patched.jar"
    unzip -t "work/${jar}-patched.jar" >/dev/null && cp "work/${jar}-patched.jar" "$src"
done
rm -rf "$MNT/system/system/framework/oat/arm64/oplus-framework."*
rm -rf "$MNT/system/system/framework/oat/arm64/oplus-services."*
