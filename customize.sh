#!/system/bin/sh
##########################################################################################
#
# Custos Anti-Forensic Defense Module
# Installation Script
#
# The Custos app replaces this module. This version hands over: it installs the app, and
# goes on protecting the phone until the person switches engines there.
#
##########################################################################################

SKIPUNZIP=1

# Module version, read from the packaged module.prop so the banner never drifts.
VERSION=$(unzip -p "$ZIPFILE" module.prop 2>/dev/null | grep '^version=' | cut -d'=' -f2)
[ -z "$VERSION" ] && VERSION="v1.3.1"

# Print module banner (kept narrow so it never wraps on a phone screen)
ui_print "╔══════════════════════════╗"
ui_print "║          CUSTOS          ║"
ui_print "║   Anti-Forensic Defense  ║"
ui_print "╚══════════════════════════╝"
ui_print "        Custos $VERSION"
ui_print "  The module is retired. The"
ui_print "  Custos app takes over."
ui_print ""

# Check Android version (minimum Android 8.0 for FBE support)
API=$(getprop ro.build.version.sdk)
if [ "$API" -lt 26 ]; then
    ui_print "! Android 8.0+ required (API 26+)"
    ui_print "! Current API level: $API"
    abort "! Installation aborted"
fi

ui_print "- Android API level: $API ✓"

# Check for ARM64 architecture
ARCH=$(getprop ro.product.cpu.abi)
if [ "$ARCH" != "arm64-v8a" ]; then
    ui_print "! Warning: Module optimized for arm64-v8a"
    ui_print "! Current architecture: $ARCH"
fi

ui_print "- Architecture: $ARCH"

# Check Magisk version
MAGISK_VER=$(magisk -v 2>/dev/null | cut -d':' -f1)
MAGISK_VER_CODE=$(magisk -V 2>/dev/null)

if [ -z "$MAGISK_VER_CODE" ] || [ "$MAGISK_VER_CODE" -lt 20400 ]; then
    ui_print "! Magisk 20.4+ required for sepolicy patches"
    abort "! Installation aborted"
fi

ui_print "- Magisk version: $MAGISK_VER ($MAGISK_VER_CODE) ✓"

# What is there now. Magisk wipes the old copy before this script runs from a recovery, so
# only a running system can tell.
OLD_MODULE="/data/adb/modules/custos"
APP_ENGINE=false
[ -f /data/adb/custos-app/service.sh ] && [ -x /data/adb/service.d/custos-app.sh ] && APP_ENGINE=true
HAD_MODULE=true
if [ "$BOOTMODE" = true ]; then
    if [ ! -f "$OLD_MODULE/service.sh" ] || [ -e "$OLD_MODULE/remove" ]; then
        HAD_MODULE=false
    fi
fi

# Extract module files
ui_print "- Extracting module files..."
unzip -o "$ZIPFILE" -x 'META-INF/*' -d "$MODPATH" >&2

# Create required directories
ui_print "- Creating directory structure..."
mkdir -p "$MODPATH/system/bin"
mkdir -p "$MODPATH/common"
mkdir -p "$MODPATH/config"
mkdir -p "/data/adb/custos"

# Set permissions
ui_print "- Setting permissions..."
set_perm_recursive "$MODPATH" 0 0 0755 0644
set_perm_recursive "$MODPATH/common" 0 0 0755 0755
set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/post-fs-data.sh" 0 0 0755
set_perm "$MODPATH/uninstall.sh" 0 0 0755
[ -f "$MODPATH/action.sh" ] && set_perm "$MODPATH/action.sh" 0 0 0755

# Set permissions for common scripts
for script in "$MODPATH/common"/*.sh; do
    [ -f "$script" ] && set_perm "$script" 0 0 0755
done

# Keep the state of an installation that is already there, a panic above all
if [ ! -s "/data/adb/custos/state.db" ] && [ ! -d "/data/adb/custos/.panic" ]; then
    ui_print "- Initializing state database..."
    echo "NORMAL:$(date +%s)" > "/data/adb/custos/state.db"
    chmod 600 "/data/adb/custos/state.db"
fi

# Generate initial boot hash (will be updated on first clean boot)
ui_print "- Recording boot partition hash..."
if [ -e "/dev/block/by-name/boot" ]; then
    sha256sum /dev/block/by-name/boot 2>/dev/null | cut -d' ' -f1 > "$MODPATH/config/boot_hash.txt"
elif [ -e "/dev/block/bootdevice/by-name/boot" ]; then
    sha256sum /dev/block/bootdevice/by-name/boot 2>/dev/null | cut -d' ' -f1 > "$MODPATH/config/boot_hash.txt"
else
    ui_print "! Warning: Could not locate boot partition"
    echo "UNKNOWN" > "$MODPATH/config/boot_hash.txt"
fi

# Setup recovery phrase if not exists
if [ "$HAD_MODULE" = true ] && [ ! -f "/data/adb/custos/recovery_phrase.enc" ]; then
    ui_print ""
    ui_print "╔══════════════════════════╗"
    ui_print "║     RECOVERY PHRASE      ║"
    ui_print "╚══════════════════════════╝"
    ui_print "  A default phrase is set."
    ui_print "  CHANGE IT before you rely"
    ui_print "  on hostile mode: it is the"
    ui_print "  only way back out."
    ui_print ""
    ui_print "  Easiest: the Custos app."
    ui_print "  Or in a root shell:"
    ui_print "  sh /data/adb/modules/custos/common/recovery_validator.sh set \"your phrase\""
    
    # Set default phrase (SHA-512 hash)
    echo -n "custos_recovery_2025" | sha512sum | cut -d' ' -f1 > "/data/adb/custos/recovery_phrase.enc"
    chmod 600 "/data/adb/custos/recovery_phrase.enc"
fi

# Default trigger configuration, without touching the person's own
if [ ! -f "/data/adb/custos/triggers.conf" ]; then
    ui_print "- Installing trigger configuration..."
    cp "$MODPATH/config/triggers.conf" "/data/adb/custos/triggers.conf" 2>/dev/null
    chmod 600 "/data/adb/custos/triggers.conf"
fi

# Verify SELinux policy rules
if [ -f "$MODPATH/sepolicy.rule" ]; then
    ui_print "- SELinux policy rules installed ✓"
else
    ui_print "! Warning: SELinux policy file missing"
fi

##########################################################################################
# CUSTOS APP
#
# Bundled in this module (prebuilt/custos.apk) and installed offline. Android checks its
# signature against any copy that is already installed.
##########################################################################################
ui_print " "
ui_print "- Custos app..."

APP_PKG="io.github.e1digitalpf.custos"
APP_APK="$MODPATH/prebuilt/custos.apk"
APP_READY=false

app_version_code() {
    dumpsys package "$APP_PKG" 2>/dev/null | sed -n 's/.*versionCode=\([0-9]*\).*/\1/p' | head -n 1
}

install_app() {
    local expected actual ours theirs result
    [ -f "$APP_APK" ] || { ui_print "  ! The app is not in this ZIP."; return 1; }
    expected=$(tr -dc 'a-f0-9' < "$MODPATH/prebuilt/custos.sha256" 2>/dev/null)
    actual=$(sha256sum "$APP_APK" 2>/dev/null | cut -d' ' -f1)
    [ -n "$expected" ] && [ "$actual" = "$expected" ] || { ui_print "  ! The app is damaged."; return 1; }
    theirs=$(app_version_code)
    ours=$(grep '^versionCode=' "$MODPATH/module.prop" | cut -d= -f2)
    if [ -n "$theirs" ] && [ "$theirs" -ge "$ours" ]; then
        ui_print "  Already installed."
        return 0
    fi
    # Through a pipe: Android's services may not open files in /data/adb, not even as
    # standard input.
    result=$(cat "$APP_APK" | pm install -r -S "$(stat -c %s "$APP_APK")" 2>&1)
    case "$result" in
        *Success*) ui_print "  Installed." ;;
        *) ui_print "  ! Android refused it:"; ui_print "  $result"; return 1 ;;
    esac
}

if command -v pm >/dev/null 2>&1 && pm path android >/dev/null 2>&1; then
    install_app && APP_READY=true
else
    ui_print "  ! Android is not running."
fi
# Only needed here; the app keeps its own copy.
rm -rf "$MODPATH/prebuilt"

# Final verification
ui_print ""
ui_print "- Verifying installation..."

INSTALL_OK=true

[ ! -f "$MODPATH/service.sh" ] && INSTALL_OK=false && ui_print "! Missing: service.sh"
[ ! -f "$MODPATH/post-fs-data.sh" ] && INSTALL_OK=false && ui_print "! Missing: post-fs-data.sh"
[ ! -f "$MODPATH/common/usb_defense.sh" ] && INSTALL_OK=false && ui_print "! Missing: usb_defense.sh"
[ ! -f "$MODPATH/common/adb_neutralizer.sh" ] && INSTALL_OK=false && ui_print "! Missing: adb_neutralizer.sh"
[ ! -f "$MODPATH/common/hostile_mode.sh" ] && INSTALL_OK=false && ui_print "! Missing: hostile_mode.sh"

[ "$INSTALL_OK" = true ] || abort "! Installation verification failed"

if [ "$HAD_MODULE" = false ] && [ "$APP_READY" = true ]; then
    # Nobody needs this module any more: Magisk drops it at the next restart. Its
    # uninstaller must not run, because it stops the app's engine too.
    rm -f "$MODPATH/uninstall.sh"
    touch "$MODPATH/remove"
    NEXT="open"
elif [ "$HAD_MODULE" = false ] && [ "$APP_ENGINE" = false ]; then
    # A new module without the app would start with the public default phrase.
    abort "! Get the app from github.com/E1DIGITALPF/Custos"
elif [ "$APP_ENGINE" = true ] && { [ "$HAD_MODULE" = false ] || [ -e "$OLD_MODULE/disable" ]; }; then
    # The app does the work already. Magisk switches an updated module on again, and then
    # it would take the work back.
    touch "$MODPATH/disable"
    NEXT="done"
else
    NEXT="switch"
fi

ui_print ""
ui_print "╔══════════════════════════╗"
ui_print "║        NEXT STEPS        ║"
ui_print "╚══════════════════════════╝"
case "$NEXT" in
    open)
        ui_print "  Custos is an app now."
        ui_print "  Open it and follow the"
        ui_print "  screen."
        ui_print "  Magisk removes this module"
        ui_print "  at the next restart."
        ;;
    done)
        ui_print "  The app is already doing"
        ui_print "  the work. This module"
        ui_print "  stays switched off. You"
        ui_print "  can delete it in the app."
        ;;
    switch)
        ui_print "  1. Restart the phone."
        if [ "$APP_READY" = true ]; then
            ui_print "  2. Open the Custos app."
        else
            ui_print "  2. Get the Custos app:"
            ui_print "     github.com/E1DIGITALPF/"
            ui_print "     Custos/releases"
        fi
        ui_print "  3. Menu: Use the app"
        ui_print "     engine. Restart."
        ui_print "  4. Menu: Delete the"
        ui_print "     Magisk module."
        ui_print ""
        ui_print "  Until then this module"
        ui_print "  keeps protecting you."
        ui_print "  It gets no more updates."
        ;;
esac
