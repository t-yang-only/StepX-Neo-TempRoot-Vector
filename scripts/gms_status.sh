#!/system/bin/sh
# Read-only GMS / Play Store status probe for the session-only overlay.
# Based on TianSC7/StepX-Neo-TempRoot-Vector docs/gms-temporary-play-store (GPL-2.0).
# Usage: adb shell sh gms_status.sh

echo "== packages =="
for p in com.google.android.gms com.android.vending com.google.android.gsf com.google.android.partnersetup; do
  path=$(pm path "$p" 2>/dev/null | head -1)
  [ -n "$path" ] || path="missing"
  echo "$p: $path"
done

echo "== play entry =="
cmd package resolve-activity --brief com.android.vending 2>/dev/null || echo unresolved

echo "== mounts =="
mount | grep -E " on /product | on /system_ext " || true

echo "== vending identity =="
dumpsys package com.android.vending 2>/dev/null | grep -E "codePath=|isUpdatedSystemApp|MANAGE_USERS|CREATE_USERS" | head -8

echo "== third-party copy =="
if pm path com.android.vending 2>/dev/null | grep -q "^package:/data/app/"; then
  echo "WARN: vending resolves to /data/app (third-party copy wins)"
else
  echo "OK: vending does not resolve to /data/app"
fi
ls -d /data/app/*vending* 2>/dev/null || true

echo "== privapp permission xml =="
XML=/product/etc/permissions/privapp-permissions-google-product.xml
if [ -f "$XML" ]; then
  echo -n "MANAGE_USERS count: "
  grep -c "MANAGE_USERS" "$XML" 2>/dev/null || true
else
  echo "MISSING: $XML"
fi

echo "== crash =="
echo -n "vending crash lines: "
logcat -d -b crash -t 300 2>/dev/null | grep -c "Process: com.android.vending" || true

echo "== boot =="
getprop sys.boot_completed
