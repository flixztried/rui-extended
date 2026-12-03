# RUI Extended: handoff

For the next AI agent (or human) picking this up. Read all of it before running anything.

## Goal
Custom ROM for the Realme 7 Pro (RMX2170, SM7125 "atoll", stock Realme UI 3.0 / Android 12), built by a
scripted, repeatable pipeline in the spirit of UN1CA: extract stock firmware, patch at file level, rebuild
EROFS images, assemble super, produce a signed recovery-flashable zip.
User priorities: stable ~60 FPS in CODM with thermal limits raised but not removed; banking apps passing via
a runtime layer (KernelSU + ZygiskNext + TrickyStore with a valid keybox + PIF + Hide My Applist, NOT baked
into the image); reproducible repo on GitHub; a signed flashable zip.

## Environment
- Host: Arch Linux, zsh, Sway. Repo: ~/rui-extended (git, branch master).
- Firmware: ~/firmware/ofp_out/super_unpacked/*.img (system, system_ext, product, vendor, odm, my_*), all EROFS.
- Tools: erofs-utils 1.9.4 (mkfs.erofs has NO --file-contexts support), baksmali/smali (always pass -a 31),
  lpmake/lpdump, apksigner, prebuilts/avbtool.py.
- zsh does not word-split variables. Use a function for the sudo wrapper:

      rt() { sudo env PATH="$PATH" HOME="$HOME" "$@"; }

- The user's terminal scrollback truncates long output. Send long logs to files (tee) and ask for tails or diffs.
- The user pastes your commands directly. Keep them copy-paste safe, one logical step at a time, and ask for output.
- The user wants everything done for them with exact commands, and wants honest reports of what failed.

## Pipeline (scripts/, run in order by build.sh; most need root, use rt)
- 00_extract: extracts all partitions into work/mnt/<part>. It originally ran as a normal user, which is WRONG for any
  partition that gets rebuilt (see Corrections).
- 01_contexts: builds work/fc.* (currently unused, since mkfs has no --file-contexts).
- 02_debloat: disabled (ENABLE_DEBLOAT=0 in config.sh).
- 03_smali_patch: baksmali -> patches/smali/*.py -> smali -> jar rebuilt around the new dex from work/stock-<jar>.jar.
  Installs a jar only if a patcher matched. If anything changed, deletes system/framework/**/boot-oplus-*.
- 04_props_inject: appends patches/props/extended.prop to system build.prop (idempotent).
- 05_thermal: installs patches/thermal/oplus_thermal.sh and its init rc, both labeled system_file.
- 06_rebuild_erofs: rebuilds only partitions listed in REBUILD (config.sh, currently "system"); the rest are
  symlinked to stock images. Restores file capabilities from stock before mkfs. MKFS_OPTS env overrides flags.
- 07_assemble_super: parses stock_super_layout.txt (lpdump) for device size, group name and group max, then
  runs lpmake. NEVER RUN YET.
- 08_package: builds the zip (update-binary dd's vbmeta + super), signs with apksigner v1 using keys/
  (gitignored). NEVER RUN YET.
- verify_system.sh: read-only comparison of work/system_new.img against stock; reports in work/verify/.

## State at last session
Done and checked:
- system tree re-extracted as ROOT with: fsck.erofs --extract=work/mnt/system --xattrs --preserve
  (uid/gid 0 and security.selinux xattrs present).
- 03 patched exactly one method: OplusHoraeThermalHelper.getThermalStatus() in oplus-framework.jar (returns 0).
  oplus-services matched nothing and stays stock.
- The HANS patcher is disabled (patches/smali/neutralize_hans.py.off). It matched isImportantPkg, but rewriting
  method bodies without keeping .locals broke assembly, and its targets were never verified against the
  firmware (docs/SIGNATURES.txt).
- work/system_new.img builds (~622 MB). Owners match stock, root dir label matches, the two new oplus_thermal
  files are system_file, and the patched jar is inside.
Not yet verified:
- SELinux label equality across the whole tree (verify_system.sh section 4, uses getfattr).
- EROFS superblock features vs stock. If the new image has features the 4.14 kernel lacks it will not mount;
  rebuild with MKFS_OPTS="-zlz4hc,9 -E legacy-compress" (pass through rt via: rt env MKFS_OPTS=... bash ...).
- File capabilities (2 in stock, 0 after extraction); 06 now restores them.
- Everything from 07 on. Nothing has been flashed or booted.

## Corrections to earlier advice (do not repeat these)
- Extracting as a normal user is NOT harmless: it loses ownership and xattrs, and an image built from it will not boot.
- mkfs.erofs here has no --file-contexts. Labels come from security.selinux xattrs on the source tree. Any file you
  add needs setfattr -n security.selinux. A chown or extraction can drop security.capability.
- smali a writes a dex, not a jar. The jar must be rebuilt around it (03 does this).
- emul_temp pins a zone's REPORTED temperature to a constant. It is not a throttle ceiling. The old block that wrote
  85000/45000 would make the phone look permanently hot. It was removed from oplus_thermal.sh. A correct
  "raise the limits" approach has not been designed yet.
- find -printf %Z returned nothing on this host. Use getfattr for labels.

## Open decisions and risks
- Thermal: locate the real policy files (vendor/odm/my_product thermal configs, OPLUS thermal XML) and scale
  thresholds; never pin sensor readings. Check whether the kernel exposes writable trip_point_*_temp. Starting point:
  find work/mnt/vendor work/mnt/odm work/mnt/my_product work/mnt/system_ext -iname '*thermal*' ! -name '*.so' ! -path '*/oat/*'
- oplus_thermal.sh still resets zram, writes minfree and calls settings/device_config from the init domain.
  SELinux denials are likely and none of it is tested. Check dmesg/logcat for avc after first boot.
- vendor is stock: fstab.qcom still has avb tokens. The plan relies on vbmeta and vbmeta_system built with
  --flags 2. Rebuild vendor only if the phone refuses to mount it.
- The boot-oplus-* boot image extensions were deleted. Extensions for jars that come after oplus-framework.jar in
  BOOTCLASSPATH (verify_system.sh section 6) may also be stale. Expect a slow first boot.
- 07: the lpdump parsing is unverified. It aborts if parsing fails or the sizes exceed the group.
- 08: the signature is JAR-style (v1) for OrangeFox/TWRP, and the zip flashes super with dd. Untested.

## Next steps
1. rt bash scripts/05_thermal.sh && rt bash scripts/06_rebuild_erofs.sh && rt bash scripts/verify_system.sh,
   then investigate any "unexpected" line.
2. Fix superblock feature mismatches if any.
3. Run 07, then 08. Inspect with lpdump work/super_new.img.
4. Before flashing: OrangeFox backup of boot, vbmeta, super and persist, copied off the device. Keep stock firmware
   and a fastboot recovery path ready. First boot may take 10+ minutes.
5. After a clean baseline boot, one change per boot: thermal design, HANS patcher from verified signatures,
   debloat (re-extract those partitions as root first, then add them to REBUILD), then KernelSU and the
   integrity module stack.
