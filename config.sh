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
export REBUILD="system odm"   # vendor/my_product stay stock: no policy files there
export ENABLE_DEBLOAT=0
