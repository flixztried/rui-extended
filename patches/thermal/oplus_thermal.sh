#!/system/bin/sh
# Boot-time only: sysfs/policy knobs. No settings/device_config/zram/minfree here.
# settings/dexopt moved to post-boot runtime layer.

# Schedutil: fast ramp-up, slow ramp-down, jump at 85% load
for gov in /sys/devices/system/cpu/cpufreq/policy*/schedutil; do
    [ -d "$gov" ] || continue
    echo 500  > "$gov/up_rate_limit_us"
    echo 2000 > "$gov/down_rate_limit_us"
    echo 85   > "$gov/hispeed_load"
done

# Lift OPLUS game-scenario CPU clamp (no-op if node absent)
[ -w /proc/game_opt/disable_cpufreq_limit ] && echo 1 > /proc/game_opt/disable_cpufreq_limit
exit 0
