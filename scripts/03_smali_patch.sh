#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."; source ./config.sh
API=31
FW_DIR="$MNT/system/system/framework"
CHANGED=0
for jar in oplus-framework oplus-services; do
    src="$FW_DIR/$jar.jar"
    [ -f "$src" ] || continue
    stock="work/stock-$jar.jar"
    [ -f "$stock" ] || cp "$src" "$stock"          # pristine copy, created once

    rm -rf "work/smali/$jar"; mkdir -p "work/smali/$jar"
    baksmali d -a $API "$stock" -o "work/smali/$jar"

    hits=0
    for patcher in patches/smali/*.py; do
        out=$(python3 "$patcher" "work/smali/$jar"); echo "$out"
        grep -q '^\[+\]' <<<"$out" && hits=1
    done

    if [ "$hits" = 0 ]; then
        echo "[=] $jar: nothing patched, installing stock jar"
        cp "$stock" "$src"; continue
    fi

    smali a -a $API "work/smali/$jar" -o "work/$jar-classes.dex"
    cp "$stock" "work/$jar-patched.jar"
    zip -qd "work/$jar-patched.jar" 'classes*.dex' || true
    ( cd work && cp "$jar-classes.dex" classes.dex && zip -q "$jar-patched.jar" classes.dex && rm classes.dex )
    unzip -tq "work/$jar-patched.jar"
    cp "work/$jar-patched.jar" "$src"
    echo "[+] installed patched $jar"
    CHANGED=1
done

if [ "$CHANGED" = 1 ]; then
    echo "[*] removing precompiled boot image extensions (regenerated on first boot)"
    find "$FW_DIR" -name 'boot-oplus-*' -print -delete
    rm -rf "$FW_DIR"/oat/arm64/oplus-framework.* "$FW_DIR"/oat/arm64/oplus-services.* 2>/dev/null || true
fi
