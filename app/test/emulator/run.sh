#!/usr/bin/env bash
#
# Installs the app in an Android emulator rooted with Magisk and plays a whole trip through
# panic mode, several restarts and both safe modes. See driver.sh for what it checks.
#
#   run.sh <app-x64.apk> <system image>    e.g. "system-images;android-33;default;x86_64"
#
# Needs KVM and ANDROID_HOME. Leaves logs and screenshots in $OUT (default ./emulator-out).
set -euo pipefail

MAGISK_VERSION=v31.1
MAGISK_SHA256=89cefac0a318afa39fb3880c45c87b036c05bc1ebf02a7a715b7f8d7c26ac6e7
MINUTES=25

HERE="$(cd "$(dirname "$0")" && pwd)"
APK="$(realpath "$1")"
IMAGE="$2"
OUT="${OUT:-$PWD/emulator-out}"
mkdir -p "$OUT"; OUT="$(realpath "$OUT")"
WORK="$(mktemp -d)"
export ANDROID_AVD_HOME="$WORK/avd" ANDROID_SERIAL=emulator-5584
mkdir -p "$ANDROID_AVD_HOME"
export PATH="$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$PATH"
LOG="$OUT/kernel.log"
EMU=
cleanup() { # the emulator still writes to its folder while it closes
    local i
    kill $(jobs -p) 2>/dev/null || true
    for i in $(seq 30); do kill -0 "$EMU" 2>/dev/null || break; sleep 1; done
    rm -rf "$WORK" || true
}
trap cleanup EXIT

die() { echo "::error::$*"; tail -n 40 "$OUT"/emulator*.log "$LOG" 2>/dev/null || true; exit 1; }

yes 2>/dev/null | sdkmanager --licenses >/dev/null || true
sdkmanager --install emulator platform-tools "$IMAGE" >/dev/null
echo no | avdmanager create avd -f -n custos -k "$IMAGE" -d pixel_5 >/dev/null

boot() { # boot <log> [emulator options]
    local log="$1"; shift
    emulator @custos -port 5584 -no-window -no-audio -no-boot-anim -no-snapshot -read-only \
        -gpu swiftshader_indirect -cores "$(nproc)" -memory 4096 -show-kernel "$@" > "$log" 2>&1 &
    EMU=$!
    local i
    for i in $(seq 120); do
        kill -0 $EMU 2>/dev/null || die "the emulator stopped"
        [ "$(timeout 5 adb exec-out getprop sys.boot_completed 2>/dev/null)" = 1 ] && return
        sleep 2
    done
    die "Android did not start"
}
as_root() { # ADB may still be starting, and drops the connection while it restarts
    local i
    for i in $(seq 20); do
        [ "$(timeout 5 adb shell id -u 2>/dev/null)" = 0 ] && return
        timeout 10 adb root >/dev/null 2>&1 || true
        sleep 2
    done
    die "no root through ADB"
}

echo "== Patching the ramdisk with Magisk $MAGISK_VERSION"
curl -sSfL -o "$WORK/magisk.apk" \
    "https://github.com/topjohnwu/Magisk/releases/download/$MAGISK_VERSION/Magisk-$MAGISK_VERSION.apk"
echo "$MAGISK_SHA256  $WORK/magisk.apk" | sha256sum -c --quiet
M="$WORK/magisk"; mkdir "$M"
unzip -qj "$WORK/magisk.apk" 'assets/*.sh' 'lib/x86_64/*' -d "$M"
for lib in "$M"/lib*.so; do n="${lib##*/lib}"; mv "$lib" "$M/${n%.so}"; done
cp "$ANDROID_HOME/${IMAGE//;//}/ramdisk.img" "$HERE/patch_ramdisk.sh" "$HERE/volume_key.sh" "$M/"
boot "$OUT/emulator-stock.log"
as_root
adb push "$M" /data/local/tmp/ >/dev/null
adb shell sh /data/local/tmp/magisk/patch_ramdisk.sh 2>&1 | tail -n 5
adb pull /data/local/tmp/magisk/ramdisk.patched "$WORK/ramdisk.img" >/dev/null
adb emu kill >/dev/null; wait $EMU || true

echo "== Installing Magisk and Custos"
rm "$M/ramdisk.img" "$M/patch_ramdisk.sh" "$M/volume_key.sh"
boot "$LOG" -ramdisk "$WORK/ramdisk.img" -feature -SystemAsRoot \
    -logcat '*:V' -logcat-output "$OUT/logcat.log"
as_root
mkdir -p "$WORK/e2e/engine"
cp "$HERE/driver.sh" "$HERE/volume_key.sh" "$WORK/e2e/"
unzip -qj "$APK" 'assets/flutter_assets/assets/engine/*' -d "$WORK/e2e/engine"
adb push "$M" "$WORK/e2e" /data/local/tmp/ >/dev/null
adb shell 'mkdir -p /data/adb && rm -rf /data/adb/magisk /data/local/e2e &&
    mv /data/local/tmp/magisk /data/adb/magisk && mv /data/local/tmp/e2e /data/local/e2e &&
    chmod -R 755 /data/adb/magisk /data/local/e2e && chown -R 0:0 /data/adb/magisk /data/local/e2e &&
    echo 1 > /data/local/e2e/stage; sync'
adb install -r -g "$WORK/magisk.apk" >/dev/null
adb install -r -g "$APK" >/dev/null

echo "== Running the driver"
# On a slow machine "System UI isn't responding" would cover the app
adb shell settings put global hide_error_dialogs 1
sleep 3 # Android saves its settings a moment later
adb shell svc power reboot >/dev/null 2>&1 || true
PASSED=0 FAILED=0 FINISHED=
while read -r -t 300 line; do # a stuck Android says nothing
    case "$line" in *"custos-e2e: "*) line="${line#*custos-e2e: }" ;; *) continue ;; esac
    line="${line%$'\r'}"
    case "$line" in
        "ok "*) PASSED=$((PASSED + 1)); echo "$line" ;;
        "FAIL "*) FAILED=$((FAILED + 1)); echo "$line"; adb emu screenrecord screenshot "$OUT/fail-$FAILED.png" >/dev/null 2>&1 || true ;;
        "shot "*) adb emu screenrecord screenshot "$OUT/${line#shot }.png" >/dev/null 2>&1 || true ;;
        done) FINISHED=1; break ;;
        *) echo "-- $line" ;;
    esac
    [ $SECONDS -lt $((MINUTES * 60)) ] || break
done < <(tail -n 0 -F "$LOG" 2>/dev/null)
adb emu kill >/dev/null 2>&1 || true

echo "$PASSED passed, $FAILED failed"
[ -n "$FINISHED" ] || die "the test did not reach the end"
[ "$FAILED" = 0 ]
