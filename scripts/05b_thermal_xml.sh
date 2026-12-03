#!/usr/bin/env bash
# RUI Extended: apply OPLUS thermal gear policy patch (CODM section) to the odm tree.
# Idempotent; runs as root against the extracted tree.
set -euo pipefail
cd "$(dirname "$0")/.."; source ./config.sh
[ "$(id -u)" = 0 ] || { echo "run as root: rt bash scripts/05b_thermal_xml.sh"; exit 1; }
XML="$MNT/odm/etc/temperature_profile/sys_thermal_control_config.xml"
[ -f "$XML" ] || { echo "[05b] missing $XML - extract odm first"; exit 1; }
python3 patches/thermal/patch_thermal_xml.py "$XML"
LBL=$(getfattr -n security.selinux --only-values "$XML")
case "$LBL" in *vendor_configs_file*) echo "[05b] label OK: $LBL";; *) echo "[05b] ERROR: label lost: $LBL"; exit 1;; esac
