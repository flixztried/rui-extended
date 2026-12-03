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
