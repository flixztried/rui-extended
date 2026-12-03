#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."; source ./config.sh
cp patches/thermal/oplus_thermal.sh "$MNT/system/system/bin/oplus_thermal.sh"
chmod 0755 "$MNT/system/system/bin/oplus_thermal.sh"
cat > "$MNT/system/system/etc/init/oplus_thermal.rc" <<'RC'
on property:sys.boot_completed=1
    exec - root root -- /system/bin/oplus_thermal.sh
RC
