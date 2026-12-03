#!/usr/bin/env bash
set -euo pipefail

ROOT="$HOME/rui-extended"
FW="$HOME/firmware/ofp_out/super_unpacked"
MNT="$ROOT/work/mnt"
WORK="$ROOT/work"

echo "================================================="
echo " RUI Extended — one-shot setup"
echo "================================================="

# ============================================================
# 1. RESTORE debloated APKs so the framework can boot-test
# ============================================================
echo
echo "[1/6] Restoring Athena/Battery/PostmanService/COSA/Games..."
TMP=$(mktemp -d)
echo "  extracting system_ext to $TMP (this takes ~30s)..."
fsck.erofs --extract="$TMP/sysext" --overwrite "$FW/system_ext.img" >/dev/null 2>&1 || true
echo "  extracting my_stock to $TMP..."
fsck.erofs --extract="$TMP/my_stock" --overwrite "$FW/my_stock.img" >/dev/null 2>&1 || true

for d in Athena Battery PostmanService; do
    if [ -d "$TMP/sysext/app/$d" ]; then
        rm -rf "$MNT/system_ext/app/$d"
        cp -a "$TMP/sysext/app/$d" "$MNT/system_ext/app/"
        echo "  ✓ restored system_ext/app/$d"
    fi
done

for d in COSA Games; do
    if [ -d "$TMP/my_stock/app/$d" ]; then
        rm -rf "$MNT/my_stock/app/$d"
        cp -a "$TMP/my_stock/app/$d" "$MNT/my_stock/app/"
        echo "  ✓ restored my_stock/app/$d"
    fi
done
rm -rf "$TMP"

# ============================================================
# 2. REPO SCAFFOLDING
# ============================================================
echo
echo "[2/6] Creating repo structure..."
mkdir -p "$ROOT"/{scripts,patches/{smali,props,thermal},docs}

cat > "$ROOT/.gitignore" <<'EOF'
work/
extracted/
firmware/
*.raw.img
*_new.img
super*.img
vbmeta*.img
prebuilts/avb/
prebuilts/*.py
prebuilts/*.jar
prebuilts/lpmake
prebuilts/lpdump
prebuilts/lpunpack
*.zip
*.log
build_*.txt
out/
.vscode/
.idea/
*.swp
.DS_Store
EOF

cat > "$ROOT/config.sh" <<'EOF'
#!/usr/bin/env bash
export DEVICE="RMX2170"
export CODENAME="atoll"
export ROM_NAME="RUI Extended"

export FW="${FW:-$HOME/firmware/ofp_out}"
export FW_SUPER_UNPACKED="$FW/super_unpacked"

export ROOT="${ROOT:-$HOME/rui-extended}"
export MNT="$ROOT/work/mnt"
export WORK="$ROOT/work"
export PREBUILTS="$ROOT/prebuilts"

# OPLUS quirk: framework lives in system/system/framework/ (double system/)
export OPLUS_FRAMEWORK_JAR="$MNT/system/system/framework/oplus-framework.jar"
export OPLUS_SERVICES_JAR="$MNT/system/system/framework/oplus-services.jar"

export PARTITIONS="system system_ext product vendor odm my_product my_stock my_heytap my_bigball my_preload my_carrier my_region"

export THERMAL_CPU_C=85
export THERMAL_SKIN_C=45

# Set to 1 only AFTER Smali patch is verified bootable
export ENABLE_DEBLOAT=0
EOF
chmod +x "$ROOT/config.sh"

cat > "$ROOT/README.md" <<'EOF'
# RUI Extended

Custom ROM for Realme 7 Pro (RMX2170 / `atoll`) based on stock Realme UI 3.0 (Android 12).

Built on the [UN1CA](https://github.com/salvogiangri/UN1CA) philosophy: the repo is the
build system, the firmware is raw material, every modification is a scripted, reproducible
step.

## Build

```bash
./setup.sh                    # one-time setup
./build.sh                    # full build
```

Set `ENABLE_DEBLOAT=1` in `config.sh` only after `03_smali_patch.sh` has been verified
bootable.
EOF

cat > "$ROOT/docs/STATUS.md" <<'EOF'
# RUI Extended — build status

| Phase | Component | Status |
|---|---|---|
| 1 | Partition extraction (12 trees) | ✅ |
| 1b | SELinux context capture (fc.*) | ✅ |
| 2a | Restore debloated APKs | ✅ |
| 2b | Decompile framework JARs | ✅ |
| 2c | Smali patch signatures | ⏳ see SIGNATURES.txt |
| 3 | Thermal init service | ⏳ |
| 4 | build.prop injection | ⏳ |
| 5 | EROFS rebuild | ⏳ |
| 6 | Super assembly | ⏳ |
| 7 | Installer ZIP | ⏳ |
| 8 | AVB bypass + first flash | ⏳ |
| 9 | KernelSU + integrity stack | ⏳ |
EOF

cat > "$ROOT/build.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
source ./config.sh
for s in scripts/0*.sh; do
    echo "=== $s ==="
    bash "$s"
done
echo "=== Build complete: $WORK/super_new.img ==="
EOF
chmod +x "$ROOT/build.sh"

# ============================================================
# 3. PIPELINE SCRIPTS
# ============================================================
echo "[3/6] Writing pipeline scripts..."

cat > "$ROOT/scripts/00_extract.sh" <<'EOF'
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
EOF

cat > "$ROOT/scripts/01_contexts.sh" <<'EOF'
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
EOF

cat > "$ROOT/scripts/02_debloat.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."; source ./config.sh
[ "${ENABLE_DEBLOAT:-0}" = "1" ] || { echo "[skip] ENABLE_DEBLOAT=0"; exit 0; }
for t in system_ext/app/Athena system_ext/app/Battery system_ext/app/PostmanService my_stock/app/COSA my_stock/app/Games; do
    [ -e "$MNT/$t" ] && rm -rf "$MNT/$t" && echo "removed $t"
done
EOF

cat > "$ROOT/scripts/03_smali_patch.sh" <<'EOF'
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
EOF

cat > "$ROOT/scripts/04_props_inject.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."; source ./config.sh
PROP="$MNT/system/system/build.prop"; [ -f "$PROP" ] || PROP="$MNT/system/build.prop"
grep -q "ro.rui_extended.version" "$PROP" 2>/dev/null && { echo "[skip] already injected"; exit 0; }
cat patches/props/extended.prop >> "$PROP"
EOF

cat > "$ROOT/scripts/05_thermal.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."; source ./config.sh
cp patches/thermal/oplus_thermal.sh "$MNT/system/system/bin/oplus_thermal.sh"
chmod 0755 "$MNT/system/system/bin/oplus_thermal.sh"
cat > "$MNT/system/system/etc/init/oplus_thermal.rc" <<'RC'
on property:sys.boot_completed=1
    exec - root root -- /system/bin/oplus_thermal.sh
RC
EOF

cat > "$ROOT/scripts/06_rebuild_erofs.sh" <<'EOF'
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
EOF

cat > "$ROOT/scripts/07_assemble_super.sh" <<'EOF'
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
EOF

cat > "$ROOT/scripts/08_package.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
echo "[TODO] installer ZIP packaging — see docs/BUILD.md"
EOF

chmod +x "$ROOT"/scripts/*.sh

# ============================================================
# 4. PATCHERS
# ============================================================
echo "[4/6] Writing patchers..."

cat > "$ROOT/patches/smali/neutralize_thermal.py" <<'PYEOF'
#!/usr/bin/env python3
import re, sys, pathlib
TARGETS = ["getThermalStatus", "getCurrentThermalStatus", "getThermalLevel"]
def patch(p):
    t = p.read_text()
    for n in TARGETS:
        pat = re.compile(rf"(\.method[^\n]*\b{re.escape(n)}\([^)]*\)I\s*\n)(.*?)(\.end method)", re.S)
        t, c = pat.subn(lambda m: f"{m.group(1)}    const/4 v0, 0x0\n    return v0\n{m.group(3)}", t)
        if c: print(f"[+] {n} in {p}")
    p.write_text(t)
for f in pathlib.Path(sys.argv[1]).rglob("*.smali"): patch(f)
PYEOF

cat > "$ROOT/patches/smali/neutralize_hans.py" <<'PYEOF'
#!/usr/bin/env python3
# PLACEHOLDER — verify against docs/SIGNATURES.txt first
import re, sys, pathlib
TARGETS = {
    "isImportantPkg":         ("Z", "    const/4 v0, 0x1\n    return v0\n"),
    "hansFreezeLocked":       ("V", "    return-void\n"),
    "isBlockedForStrictMode": ("Z", "    const/4 v0, 0x0\n    return v0\n"),
}
def patch(p):
    t = p.read_text()
    for n, (r, body) in TARGETS.items():
        pat = re.compile(rf"(\.method[^\n]*\b{re.escape(n)}\([^)]*\){r}\s*\n)(.*?)(\.end method)", re.S)
        t, c = pat.subn(lambda m: f"{m.group(1)}{body}{m.group(3)}", t)
        if c: print(f"[+] {n} in {p}")
    p.write_text(t)
for f in pathlib.Path(sys.argv[1]).rglob("*.smali"): patch(f)
PYEOF

cat > "$ROOT/patches/props/extended.prop" <<'EOF'

# ===== RUI Extended 1.0 =====
ro.rui_extended.version=1.0

debug.sf.disable_backpressure=1
debug.sf.latch_unsignaled=1
debug.sf.early.app.duration=11111111
debug.sf.early.sf.duration=11111111
debug.sf.earlyGl.app.duration=11111111
debug.sf.earlyGl.sf.duration=11111111
debug.sf.late.app.duration=11111111
debug.sf.late.sf.duration=11111111

ro.hwui.render_ahead=20
ro.hwui.use_hint_manager=true
debug.hwui.renderer=skiavk
debug.graphics.game_default_frame_rate.disabled=true

ro.lmk.psi_partial_stall_ms=50
ro.lmk.psi_complete_stall_ms=400
ro.lmk.low=0
ro.lmk.medium=200
ro.lmk.critical=100
ro.lmk.kill_heaviest_task=true
ro.lmk.thrashing_limit=30
ro.lmk.swap_util_max=80

vm.swappiness=60
vm.vfs_cache_pressure=200
vm.dirty_ratio=20
vm.dirty_background_ratio=5
EOF

cat > "$ROOT/patches/thermal/oplus_thermal.sh" <<'EOF'
#!/system/bin/sh
for z in /sys/devices/virtual/thermal/tz-by-name/*; do
    [ -e "$z" ] || continue
    name=$(basename "$z")
    case "$name" in
        *cpu*|*gpu*|*tsens*) [ -w "$z/emul_temp" ] && echo 85000 > "$z/emul_temp" ;;
        *skin*)              [ -w "$z/emul_temp" ] && echo 45000 > "$z/emul_temp" ;;
    esac
done
for gov in /sys/devices/system/cpu/cpufreq/policy*/schedutil; do
    [ -d "$gov" ] || continue
    echo 500  > "$gov/up_rate_limit_us"
    echo 2000 > "$gov/down_rate_limit_us"
    echo 85   > "$gov/hispeed_load"
done
[ -w /proc/game_opt/disable_cpufreq_limit ] && echo 1 > /proc/game_opt/disable_cpufreq_limit
settings put secure touch_blocking_period 0
if [ -e /sys/block/zram0/disksize ]; then
    swapoff /dev/block/zram0 2>/dev/null
    echo 1 > /sys/block/zram0/reset
    echo lz4 > /sys/block/zram0/comp_algorithm
    echo $((3 * 1024 * 1024 * 1024 / 4096)) > /sys/block/zram0/disksize
    mkswap /dev/block/zram0; swapon /dev/block/zram0
fi
[ -f /proc/pressure/memory ] || echo "1024,2048,4096,6144,8192,10240" > /sys/module/lowmemorykiller/parameters/minfree
[ -f /sys/kernel/mm/lru_gen/enabled ] && echo 1 > /sys/kernel/mm/lru_gen/enabled
device_config put activity_manager_native_boot use_freezer true
EOF

# ============================================================
# 5. DECOMPILE JARS
# ============================================================
echo "[5/6] Decompiling framework JARs..."
for jar in oplus-framework oplus-services; do
    src="$MNT/system/system/framework/$jar.jar"
    [ -f "$src" ] || { echo "[skip] $jar.jar missing"; continue; }
    rm -rf "$WORK/smali/$jar"; mkdir -p "$WORK/smali/$jar"
    baksmali d "$src" -o "$WORK/smali/$jar"
    n=$(find "$WORK/smali/$jar" -name '*.smali' | wc -l)
    echo "  ✓ $jar.jar -> $n smali files"
done

# ============================================================
# 6. SIGNATURE REPORT
# ============================================================
echo "[6/6] Generating signature report..."
set +o pipefail
REPORT="$ROOT/docs/SIGNATURES.txt"
{
    echo "# RUI Extended — framework signature report"
    echo "# Generated: $(date)"
    echo "# Use this to tailor patches/smali/*.py to the actual firmware."
    echo
    echo "## Thermal status getters (oplus-framework)"
    grep -rn "getThermalStatus\|getCurrentThermalStatus\|getThermalLevel" \
        "$WORK/smali/oplus-framework/" 2>/dev/null | head -40
    echo
    echo "## HANS freezer (oplus-services)"
    grep -rn "HansCGroup\|isImportantPkg\|HansFreezeLocked\|HansRestriction\|isBlockedForStrictMode" \
        "$WORK/smali/oplus-services/" 2>/dev/null | head -40
    echo
    echo "## Frame rate constants (0x3c = 60)"
    grep -rn "0x3c" "$WORK/smali/oplus-framework/" 2>/dev/null | \
        grep -iE "frame|fps|refresh|cap" | head -20
    echo
    echo "## OplusPerformance classes"
    grep -rn "OplusPerformance" "$WORK/smali/oplus-services/" 2>/dev/null | head -20
} > "$REPORT"

# ============================================================
# GIT INIT (only if not already a repo)
# ============================================================
if [ ! -d "$ROOT/.git" ]; then
    echo
    echo "[git] initializing repo..."
    ( cd "$ROOT" && git init -q && git add .gitignore README.md config.sh build.sh docs/ scripts/ patches/ )
    ( cd "$ROOT" && git -c user.name="$(git config user.name 2>/dev/null || echo rui)" \
                      -c user.email="$(git config user.email 2>/dev/null || echo rui@local)" \
                      commit -q -m "RUI Extended: initial build scaffolding for RMX2170/atoll" )
    echo "[git] committed initial tree"
fi

echo
echo "================================================="
echo " Setup complete."
echo "================================================="
echo
echo " Signatures report:  $REPORT"
echo " Repo:               $ROOT"
echo
echo " Next steps:"
echo "   1. cat $REPORT"
echo "   2. Update patches/smali/*.py to match YOUR firmware signatures"
echo "   3. bash scripts/03_smali_patch.sh"
echo "   4. Boot-test WITHOUT debloat (ENABLE_DEBLOAT=0)"
echo "   5. Set ENABLE_DEBLOAT=1 and rerun"
echo
