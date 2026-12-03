#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."; source ./config.sh
SB="$MNT/system/system/bin/oplus_thermal.sh"
RC="$MNT/system/system/etc/init/oplus_thermal.rc"
cp patches/thermal/oplus_thermal.sh "$SB"
cat > "$RC" <<'RCEOF'
on property:sys.boot_completed=1
    exec - root root -- /system/bin/oplus_thermal.sh
RCEOF
chown 0:0 "$SB" "$RC"; chmod 0755 "$SB"; chmod 0644 "$RC"
setfattr -n security.selinux -v "u:object_r:system_file:s0" "$SB" "$RC"
getfattr -n security.selinux "$SB" "$RC"
