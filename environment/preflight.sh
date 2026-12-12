#!/usr/bin/env sh
# Read-only preflight for the StepX Neo temporary-root + Vector reproduction.
# It never pushes, flashes, executes exp, or writes to the device.
# Exit 0 only when every required check passes; exit 1 on any FAIL.
set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
REPO_DIR=$(CDPATH= cd -- "$SCRIPT_DIR/.." && pwd)
ARTIFACTS_DIR=${ARTIFACTS_DIR:-"$REPO_DIR/artifacts"}

LOCAL_ONLY=0
FULL=0
POST_PREPKO=0
CHECK_KO_PATH=0

usage() {
  printf "%s\n" "Usage: sh environment/preflight.sh [options]"
  printf "%s\n" ""
  printf "%s\n" "  --local-only     Only verify local repo inputs and artifact hashes."
  printf "%s\n" "  --full           Require Vector and NeoZygisk module packages."
  printf "%s\n" "  --post-prepko    Also require artifacts/kernelsu_mgr.ko and show its pairing warning."
  printf "%s\n" "  --check-ko-path  Require the device ko.path to point at kernelsu.ko."
  printf "%s\n" "  -h, --help       Show this help."
  printf "%s\n" ""
  printf "%s\n" "ARTIFACTS_DIR can override the default artifacts/ location."
}

for arg in "$@"; do
  case "$arg" in
    --local-only) LOCAL_ONLY=1 ;;
    --full) FULL=1 ;;
    --post-prepko) POST_PREPKO=1 ;;
    --check-ko-path) CHECK_KO_PATH=1 ;;
    -h|--help) usage; exit 0 ;;
    *) printf "unknown argument: %s\n" "$arg"; usage; exit 2 ;;
  esac
done

PASS=0
FAIL=0
WARN=0
say_pass() { PASS=$((PASS + 1)); printf "PASS  %s\n" "$*"; }
say_fail() { FAIL=$((FAIL + 1)); printf "FAIL  %s\n" "$*"; }
say_warn() { WARN=$((WARN + 1)); printf "WARN  %s\n" "$*"; }

sha_file() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | cut -d" " -f1
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$1" | cut -d" " -f1
  else
    return 1
  fi
}

sha_stream() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum | cut -d" " -f1
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 | cut -d" " -f1
  else
    return 1
  fi
}

device_sha() {
  p=$1
  adb exec-out cat "$p" 2>/dev/null | sha_stream
}

device_prop() {
  adb shell getprop "$1" 2>/dev/null | tr -d "\r" | head -n 1
}

device_exists() {
  adb shell test -f "$1" >/dev/null 2>&1
}

check_prop() {
  name=$1
  want=$2
  got=$(device_prop "$name" || true)
  if [ "$got" = "$want" ]; then
    say_pass "getprop $name=$got"
  else
    say_fail "getprop $name=$got want=$want"
  fi
}

check_hash() {
  p=$1
  want=$2
  label=$3
  required=${4:-0}
  if [ ! -f "$p" ]; then
    if [ "$required" = "1" ]; then
      say_fail "$label missing: $p"
    else
      say_warn "$label optional, missing: $p"
    fi
    return 0
  fi
  got=$(sha_file "$p" || true)
  if [ -z "$got" ]; then
    say_fail "$label sha256 unavailable"
    return 0
  fi
  if [ "$got" = "$want" ]; then
    say_pass "$label sha256"
  else
    say_fail "$label sha256 got=$got want=$want"
  fi
}

KERNEL="6.12.58-android16-6-g6eb1fd3c6de8-ab33-4k"
INCREMENTAL="33"
SDK="36"
EXP_SHA="d1109c7223060d87e4ddd8ffcea5f66d3e4426d42743218f812ff371064bdaab"
KO_SHA="67c5d9e9026c52ff4c9b2e681aa81d1884160282ecef71bfa72f53e7a8c211e7"
MGR="me.weishu.kernelsu"
MGR_APK_SHA="b4a059ace71de2fa65cc7f12b1c58d55fc23ab25e057ee4230ce779742abe450"
MGR_KO_SHA="7e25d68419d08535d35e3630d9f0ff1a08e97a7026d36e878991eecb13554d9f"
VECTOR_SHA="9ee8323575d615f7b3f1076ff60b2a63a49390ef11881b52632311a37f6f79cc"
NEO_SHA="93a1425c67bb89f58a0dcb9fc823ec93f6472214f221e667a70b67c6a6e061a1"
PROFILE_SHA="a53647563d35d361f20c0dc020e9acbedb67b31d8be42967c555fb9456ae40e2"
SYMS_SHA="f1b070fb008657b51fd46fd6b81fb909ab103a6e36a0ddac629073746f2d00cb"

printf "%s\n" "== StepX Neo preflight =="
printf "%s\n" "repo: $REPO_DIR"
printf "%s\n" "artifacts: $ARTIFACTS_DIR"

DEVICE_OK=0
if [ "$LOCAL_ONLY" = "0" ]; then
  if command -v adb >/dev/null 2>&1; then
    state=$(adb get-state 2>/dev/null | tr -d "\r" || true)
    if [ "$state" = "device" ]; then
      DEVICE_OK=1
      say_pass "adb device connected"
    else
      say_fail "adb device not ready (state=$state)"
    fi
  else
    say_fail "adb not found in PATH"
  fi
else
  say_warn "device checks skipped by --local-only"
fi

if [ "$LOCAL_ONLY" = "0" ] && [ "$DEVICE_OK" = "1" ]; then
  uname_r=$(adb shell uname -r 2>/dev/null | tr -d "\r" || true)
  if [ "$uname_r" = "$KERNEL" ]; then
    say_pass "kernel $uname_r"
  else
    say_fail "kernel $uname_r want=$KERNEL"
  fi
  check_prop "ro.build.version.incremental" "$INCREMENTAL"
  check_prop "ro.build.version.sdk" "$SDK"
  check_prop "ro.boot.flash.locked" "1"
  check_prop "ro.boot.verifiedbootstate" "green"
  check_prop "ro.boot.slot_suffix" "_b"

  pkg_path=$(adb shell pm path "$MGR" 2>/dev/null | tr -d "\r" | sed -n "s/^package://p" | head -n 1)
  if [ -z "$pkg_path" ]; then
    say_fail "manager package $MGR not installed"
  else
    say_pass "manager package $MGR"
    got=$(device_sha "$pkg_path" || true)
    if [ "$got" = "$MGR_APK_SHA" ]; then
      say_pass "installed manager APK sha256"
    else
      say_fail "installed manager APK sha256 got=$got want=$MGR_APK_SHA (repacked build?)"
    fi
  fi

  kp=$(adb shell cat /data/local/tmp/oneroot/ko.path 2>/dev/null | tr -d "\r" || true)
  if [ -z "$kp" ]; then
    if [ "$CHECK_KO_PATH" = "1" ]; then
      say_fail "ko.path missing; push kernelsu.ko and write /data/local/tmp/oneroot/ko.path"
    else
      say_warn "ko.path missing (push kernelsu.ko before ignition)"
    fi
  else
    case "$kp" in
      */kernelsu.ko) say_pass "ko.path -> kernelsu.ko" ;;
      */kernelsu_mgr.ko) say_fail "ko.path -> kernelsu_mgr.ko; overwrite it with /data/local/tmp/oneroot/kernelsu.ko" ;;
      *) say_warn "ko.path=$kp (expected /data/local/tmp/oneroot/kernelsu.ko)" ;;
    esac
  fi

  if device_exists /data/local/tmp/oneroot/exp; then
    got=$(device_sha /data/local/tmp/oneroot/exp || true)
    if [ "$got" = "$EXP_SHA" ]; then
      say_pass "device exp sha256"
    else
      say_fail "device exp sha256 got=$got want=$EXP_SHA"
    fi
  else
    say_warn "device exp not pushed yet"
  fi
  if device_exists /data/local/tmp/oneroot/kernelsu.ko; then
    got=$(device_sha /data/local/tmp/oneroot/kernelsu.ko || true)
    if [ "$got" = "$KO_SHA" ]; then
      say_pass "device kernelsu.ko sha256"
    else
      say_fail "device kernelsu.ko sha256 got=$got want=$KO_SHA"
    fi
  else
    say_warn "device kernelsu.ko not pushed yet"
  fi
elif [ "$CHECK_KO_PATH" = "1" ]; then
  say_warn "--check-ko-path skipped in --local-only mode"
fi

printf "%s\n" "--- repo inputs ---"
check_hash "$REPO_DIR/device/profile.json" "$PROFILE_SHA" "device/profile.json" 1
check_hash "$REPO_DIR/device/ko-syms.txt" "$SYMS_SHA" "device/ko-syms.txt" 1
if [ -f "$REPO_DIR/device/profile.json" ] && grep -Fq "$KERNEL" "$REPO_DIR/device/profile.json"; then
  say_pass "profile.json release matches"
else
  say_fail "profile.json release missing or mismatched"
fi
if [ -f "$REPO_DIR/device/ko-syms.txt" ] && grep -Fq "$KERNEL" "$REPO_DIR/device/ko-syms.txt"; then
  say_pass "ko-syms.txt kernel_release matches"
else
  say_fail "ko-syms.txt kernel_release missing or mismatched"
fi

printf "%s\n" "--- required artifacts ---"
check_hash "$ARTIFACTS_DIR/exp" "$EXP_SHA" "artifacts/exp" 1
check_hash "$ARTIFACTS_DIR/kernelsu.ko" "$KO_SHA" "artifacts/kernelsu.ko" 1
check_hash "$ARTIFACTS_DIR/managers/KernelSU_v3.3.1_32680-release.apk" "$MGR_APK_SHA" "artifacts/managers/KernelSU_v3.3.1_32680-release.apk" 0

req=0
if [ "$FULL" = "1" ]; then req=1; fi
check_hash "$ARTIFACTS_DIR/modules/Vector-v2.2-3080-Release.zip" "$VECTOR_SHA" "artifacts/modules/Vector-v2.2-3080-Release.zip" "$req"
check_hash "$ARTIFACTS_DIR/modules/NeoZygisk-v2.4-289-release.zip" "$NEO_SHA" "artifacts/modules/NeoZygisk-v2.4-289-release.zip" "$req"

if [ "$POST_PREPKO" = "1" ]; then
  printf "%s\n" "--- post-prepko ---"
  check_hash "$ARTIFACTS_DIR/kernelsu_mgr.ko" "$MGR_KO_SHA" "artifacts/kernelsu_mgr.ko" 1
  if [ -f "$ARTIFACTS_DIR/kernelsu_mgr.ko" ]; then
    say_warn "kernelsu_mgr.ko is 404,928 B and does not pair with device/ko-syms.txt; keep ko.path on kernelsu.ko"
  fi
fi

printf "\nPASS=%d FAIL=%d WARN=%d\n" "$PASS" "$FAIL" "$WARN"
if [ "$FAIL" -gt 0 ]; then
  printf "%s\n" "RESULT=FAIL"
  exit 1
fi
printf "%s\n" "RESULT=PASS"
exit 0
