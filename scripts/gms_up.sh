#!/system/bin/sh
# Source: TianSC7/StepX-Neo-TempRoot-Vector docs/gms-temporary-play-store (commit 85e663b, GPL-2.0).
# Local change: require both /product and /system_ext overlays before treating the mount as complete.
# Session-only GMS overlay for PZ261A / Android 16.
# Mounts a user-supplied MindTheGapps payload (product/ + system_ext/)
# over the read-only /product and /system_ext views via tmpfs + overlayfs.
#
# This script does NOT download, contain, or redistribute any GMS binary.
# It only mounts files the device owner already placed on the device.
#
# Usage (as root):
#   sh gms_up.sh [/data/local/tmp/gms-payload]
#
# Optional environment:
#   GMSPAY_TMPFS  tmpfs mountpoint (default /data/local/tmp/gmspay)
#   GMSPAY_SIZE   tmpfs size (default 1500m)
#
# Rollback: cold reboot. Do not umount /product or /system_ext while in use.

set -eu

PAYLOAD="${1:-/data/local/tmp/gms-payload}"
TMPFS="${GMSPAY_TMPFS:-/data/local/tmp/gmspay}"
SIZE="${GMSPAY_SIZE:-1500m}"

die() { echo "ERROR: $*" >&2; exit 1; }

[ "$(id -u)" = "0" ] || die "must run as root (su -c 'sh gms_up.sh')"
[ -d "$PAYLOAD/product" ] || die "missing $PAYLOAD/product"
[ -d "$PAYLOAD/system_ext" ] || die "missing $PAYLOAD/system_ext"
[ -f "$PAYLOAD/product/priv-app/GmsCore/GmsCore.apk" ] || die "missing GmsCore.apk in payload"
[ -f "$PAYLOAD/product/priv-app/Phonesky/Phonesky.apk" ] || die "missing Phonesky.apk in payload"
[ -f "$PAYLOAD/system_ext/priv-app/GoogleServicesFramework/GoogleServicesFramework.apk" ] || die "missing GoogleServicesFramework.apk in payload"

case "$TMPFS" in
  /data/local/tmp/*) ;;
  *) die "GMSPAY_TMPFS must stay under /data/local/tmp" ;;
esac
case "$SIZE" in
  *[!0-9mMgG]*) die "GMSPAY_SIZE must look like 1500m or 2g" ;;
esac

product_overlay=0
system_ext_overlay=0
if mount | grep -q " on /product type overlay "; then product_overlay=1; fi
if mount | grep -q " on /system_ext type overlay "; then system_ext_overlay=1; fi
if [ "$product_overlay" = "1" ] && [ "$system_ext_overlay" = "1" ]; then
  echo "overlays on /product and /system_ext already present; nothing to do (reboot to reset)"
  exit 0
fi
if [ "$product_overlay" = "1" ] || [ "$system_ext_overlay" = "1" ]; then
  die "partial overlay present (product=$product_overlay system_ext=$system_ext_overlay); reboot before re-running"
fi

if mount | grep -q " on $TMPFS "; then
  die "$TMPFS is already a mountpoint; reboot before re-running"
fi

mounted_product=0
mounted_system_ext=0
success=0
cleanup() {
  [ "$success" = "1" ] && return 0
  [ "$mounted_system_ext" = "1" ] && umount /system_ext 2>/dev/null || true
  [ "$mounted_product" = "1" ] && umount /product 2>/dev/null || true
}
trap cleanup EXIT

mkdir -p "$TMPFS"
mount -t tmpfs -o "size=$SIZE" tmpfs "$TMPFS" || die "tmpfs mount failed"

cp -a "$PAYLOAD/product" "$PAYLOAD/system_ext" "$TMPFS/" || die "copy to tmpfs failed"
chcon -R u:object_r:system_file:s0 "$TMPFS/product" "$TMPFS/system_ext" 2>/dev/null \
  || echo "WARN: chcon failed; SELinux labels may be wrong" >&2

mount -t overlay overlay -o "lowerdir=$TMPFS/product:/product" /product \
  || die "overlay mount on /product failed"
mounted_product=1

mount -t overlay overlay -o "lowerdir=$TMPFS/system_ext:/system_ext" /system_ext \
  || die "overlay mount on /system_ext failed (run 'setprop ctl.restart zygote' only after this succeeds)"
mounted_system_ext=1

success=1
echo "gms overlay mounted"
mount | grep -E ' on /product | on /system_ext ' | tail -4
cat <<'EOF'

Next:
  1) sh scripts/audio_softreboot_fix.sh    # required on this QTI audio HAL
  2) setprop ctl.restart zygote            # do NOT use stop; start
  3) wait 1-2 min, then verify:
       pm path com.google.android.gms
       pm path com.android.vending
       cmd package resolve-activity --brief com.android.vending
EOF
