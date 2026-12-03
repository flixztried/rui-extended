#!/usr/bin/env bash
# Read-only: compare work/system_new.img with the stock system.img. Run as root (rt).
set -uo pipefail
cd "$(dirname "$0")/.."; source ./config.sh
[ "$(id -u)" = 0 ] || { echo "run as root: rt bash scripts/verify_system.sh"; exit 1; }
OLD_IMG="$FW_SUPER_UNPACKED/system.img"
NEW_IMG="${1:-$WORK/system_new.img}"
R="$WORK/verify"; rm -rf "$R"; mkdir -p "$R"
OLD=$(mktemp -d); NEW=$(mktemp -d)
cleanup() { umount "$OLD" "$NEW" 2>/dev/null; rmdir "$OLD" "$NEW" 2>/dev/null; }
trap cleanup EXIT
mount -t erofs -o loop,ro "$OLD_IMG" "$OLD" && mount -t erofs -o loop,ro "$NEW_IMG" "$NEW" || { echo "mount failed"; exit 1; }

echo "== 1. EROFS superblock (feature lists must match; UUID/time/block counts may differ)"
dump.erofs -S "$OLD_IMG" > "$R/sb.old" 2>&1; dump.erofs -S "$NEW_IMG" > "$R/sb.new" 2>&1
grep -iE 'feature|compress|blocksize|magic' "$R/sb.old" | sed 's/^/stock: /'
grep -iE 'feature|compress|blocksize|magic' "$R/sb.new" | sed 's/^/new:   /'

echo; echo "== 2. file contents (expect 27 lines: jar x2, build.prop x2, 21 deleted boot-oplus-*, 2 new thermal files)"
hashes() { (cd "$1" && find . -type f -print0 | sort -z | xargs -0 sha256sum); }
hashes "$OLD" > "$R/h.old"; hashes "$NEW" > "$R/h.new"
diff "$R/h.old" "$R/h.new" | grep '^[<>]' | sed -E 's/^([<>]) [0-9a-f]{64}  /\1 /' | sort -k2 > "$R/content.diff"
echo "lines: $(wc -l < "$R/content.diff")"
echo "unexpected:"; grep -vE 'boot-oplus-|oplus-framework\.jar|\./system/build\.prop|oplus_thermal' "$R/content.diff" | head -20

echo; echo "== 3. owner/mode/type of non-symlinks (expect 23 lines) and symlink targets (expect 0)"
meta()  { (cd "$1" && find . ! -type l -printf '%p|%y|%m|%U|%G\n' | sort); }
links() { (cd "$1" && find . -type l -printf '%p -> %l\n' | sort); }
diff <(meta "$OLD") <(meta "$NEW") | grep '^[<>]' > "$R/meta.diff"
diff <(links "$OLD") <(links "$NEW") | grep '^[<>]' > "$R/links.diff"
echo "non-symlink lines: $(wc -l < "$R/meta.diff")   symlink lines: $(wc -l < "$R/links.diff")"
grep -v 'boot-oplus-' "$R/meta.diff" | head -10

echo; echo "== 4. SELinux labels + capabilities"
dumpx() { (cd "$1" && getfattr -R -h -d -m '^security\.' -e text . 2>/dev/null | awk '/^# file: /{f=substr($0,9);next} /^security\./{print f"\t"$0}' | sort); }
dumpx "$OLD" > "$R/x.old"; dumpx "$NEW" > "$R/x.new"
echo "xattr entries: stock $(wc -l < "$R/x.old"), new $(wc -l < "$R/x.new")"
diff "$R/x.old" "$R/x.new" | grep '^[<>]' > "$R/x.diff"
echo "differences besides deleted boot-oplus-* (expect only the 2 oplus_thermal lines):"
grep -v 'boot-oplus-' "$R/x.diff" | head -20

echo; echo "== 5. payload"
cmp "$NEW/system/framework/oplus-framework.jar" "$WORK/oplus-framework-patched.jar" && echo "ok: patched oplus-framework.jar is in the image"
echo "rui_extended lines in build.prop: $(grep -c rui_extended "$NEW/system/build.prop")  (expect 1)"
ls -lnZ "$NEW/system/bin/oplus_thermal.sh" "$NEW/system/etc/init/oplus_thermal.rc"

echo; echo "== 6. BOOTCLASSPATH from oplus-framework.jar onward (boot images of later jars may now be stale)"
grep -h 'export BOOTCLASSPATH ' "$NEW/init.environ.rc" | head -1 | tr ':' '\n' | sed -n '/oplus-framework\.jar/,$p' | head -25
echo; echo "reports saved in $R"
