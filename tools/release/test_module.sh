#!/usr/bin/env bash
#
# Installs the module the way Magisk 30 does, on a throwaway /data with the Android
# commands stubbed out, for each kind of phone it may land on.
# Needs root, unshare, zip, unzip and a static busybox.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
if [ "${1:-}" != inside ]; then
    mkdir -p /data
    exec unshare --mount "$0" inside
fi

W="$(mktemp -d)"
mount -t tmpfs tmpfs /data
trap 'umount /data; rm -rf "$W"' EXIT
BB="$(command -v busybox)"
D=/data/adb/custos
OLD=/data/adb/modules/custos
NEW=/data/adb/modules_update/custos

# A module ZIP with a stand-in for the app
mkdir -p "$W/zip/prebuilt" "$W/bin"
cp -r "$ROOT"/{common,config,module.prop,customize.sh,service.sh,post-fs-data.sh,action.sh,sepolicy.rule,uninstall.sh} "$W/zip/"
echo "the app" > "$W/zip/prebuilt/custos.apk"
sha256sum "$W/zip/prebuilt/custos.apk" | cut -d' ' -f1 > "$W/zip/prebuilt/custos.sha256"
(cd "$W/zip" && zip -qr ../module.zip .)

stub() { printf '#!/bin/sh\n%s\n' "$2" > "$W/bin/$1"; chmod 755 "$W/bin/$1"; }
stub getprop 'case $1 in *sdk) echo 33 ;; *abi) echo arm64-v8a ;; esac'
stub magisk 'case $1 in -v) echo 30.7:MAGISK:R ;; -V) echo 30700 ;; esac'
stub dumpsys "[ ! -e $W/version ] || echo \"    versionCode=\$(cat $W/version) minSdk=26\""
# As on a phone, the package service cannot read a file of /data/adb, only a pipe.
stub pm "case \$1 in
    path) [ ! -e $W/recovery ] ;;
    install) [ ! -e $W/refuse ] && [ -p /dev/stdin ] && [ \"\$(cat | wc -c)\" = \"\$4\" ] || { echo 'Failure [REFUSED]'; exit 1; }
        touch $W/installed; echo Success ;;
esac"

flash() { # the relevant part of install_module, and then the restart
    rm -rf "$NEW" "$W/installed"; mkdir -p "$NEW" "$D"
    unzip -qo "$W/module.zip" customize.sh -d "$NEW"
    OUT="$(PATH="$W/bin:$PATH" ZIPFILE="$W/module.zip" MODPATH="$NEW" BOOTMODE=true "$BB" sh -c '
        ui_print() { echo "$1"; }
        abort() { echo "ABORT $1"; rm -rf "$MODPATH"; exit 1; }
        set_perm() { :; }; set_perm_recursive() { :; }
        . "$MODPATH/customize.sh"' 2>&1)" || return 0
    rm -f "$OLD/remove" "$OLD/disable"
    rm -rf "$OLD"; mkdir -p "${OLD%/*}"; mv "$NEW" "$OLD"
    AFTER="$(if [ -e "$OLD/remove" ]; then echo removed; elif [ -e "$OLD/disable" ]; then echo off; else echo on; fi)"
}
fresh() { rm -rf /data/adb "$W/version" "$W/refuse"; mkdir -p /data/adb/modules; OUT=; AFTER=none; }
with_module() { mkdir -p "$OLD" "$D"; echo old > "$OLD/service.sh"; echo hash > "$D/recovery_phrase.enc"; echo "$1:1" > "$D/state.db"; echo mine > "$D/triggers.conf"; }
with_app_engine() { mkdir -p /data/adb/custos-app /data/adb/service.d; touch /data/adb/custos-app/service.sh; touch /data/adb/service.d/custos-app.sh; chmod 755 /data/adb/service.d/custos-app.sh; }

FAILED=0; PASS=0
check() { if [ "$2" = "$3" ]; then PASS=$((PASS + 1)); echo "ok   $1"; else FAILED=$((FAILED + 1)); echo "FAIL $1: expected '$2', got '$3'"; echo "$OUT"; fi; }
has() { if [ -e "$1" ]; then echo yes; else echo no; fi; }
says() { case "$OUT" in *"$1"*) echo yes ;; *) echo no ;; esac; }

fresh; with_module NORMAL; flash
check "a module in use stays on" on "$AFTER"
check "and brings the app" yes "$(has "$W/installed")"
check "the person's triggers are kept" mine "$(cat $D/triggers.conf)"
check "the phrase too" hash "$(cat $D/recovery_phrase.enc)"
check "it explains the switch" yes "$(says "Use the app")"
check "the app is not left behind" no "$(has $OLD/prebuilt)"
check "the module keeps its uninstaller" yes "$(has $OLD/uninstall.sh)"

fresh; with_module HOSTILE; flash
check "an update does not end a panic" "HOSTILE:1" "$(cat $D/state.db)"

fresh; with_module NORMAL; with_app_engine; touch "$OLD/disable"; flash
check "a module the app switched off stays off" off "$AFTER"

fresh; with_module NORMAL; touch "$OLD/disable"; flash
check "a module switched off by hand comes back, as with any update" on "$AFTER"

fresh; flash
check "a new phone gets only the app" "removed yes" "$AFTER $(has "$W/installed")"
check "never the public phrase" no "$(has $D/recovery_phrase.enc)"
check "nor an uninstaller that stops the app's engine" no "$(has $OLD/uninstall.sh)"

fresh; with_app_engine; flash
check "a phone that already runs the app engine loses the module" removed "$AFTER"

fresh; with_module NORMAL; with_app_engine; touch "$OLD/remove"; flash
check "a module being deleted is still deleted" removed "$AFTER"

fresh; touch "$W/refuse"; flash
check "without the app a new phone gets nothing" "yes none" "$(says "ABORT ! Get the app") $AFTER"

fresh; with_module NORMAL; touch "$W/refuse"; flash
check "a failed app install leaves the module on" "on yes" "$AFTER $(says "Get the Custos app")"

fresh; with_module NORMAL; echo 99999 > "$W/version"; flash
check "a newer app is left alone" "no yes" "$(has "$W/installed") $(says "Already installed")"

echo "$PASS passed, $FAILED failed"
[ "$FAILED" = 0 ]
