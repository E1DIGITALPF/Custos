#!/system/bin/sh
##########################################################################################
#
# Custos Anti-Forensic Defense Module
# Common Functions Library
#
##########################################################################################

# Configuration paths
MODDIR="${MODDIR:-/data/adb/modules/custos}"
DATA_DIR="/data/adb/custos"
STATE_FILE="${DATA_DIR}/state.db"
PANIC_WITNESS="${DATA_DIR}/.panic"
LOG_TAG="CUSTOS"

# Logging functions
log_info() {
    log -t "$LOG_TAG" -p i "$1"
}

log_warn() {
    log -t "$LOG_TAG" -p w "$1"
}

log_error() {
    log -t "$LOG_TAG" -p e "$1"
}

log_debug() {
    [ "$DEBUG" = "1" ] && log -t "$LOG_TAG" -p d "$1"
}

# What starts and ends a panic, written to disk at once: a phone that dies in the middle
# of it leaves nothing in logcat. Never pass the phrase or anything personal here.
TRACE_FILE="${DATA_DIR}/trace.log"
trace() {
    log_info "$*"
    echo "$(date +%s) $*" >> "$TRACE_FILE"
    dd if=/dev/null of="$TRACE_FILE" conv=notrunc,fsync 2>/dev/null
}

# State management
get_current_state() {
    if [ -f "$STATE_FILE" ]; then
        cat "$STATE_FILE" 2>/dev/null | cut -d':' -f1
    else
        echo "UNKNOWN"
    fi
}

get_state_timestamp() {
    if [ -f "$STATE_FILE" ]; then
        cat "$STATE_FILE" 2>/dev/null | cut -d':' -f2
    else
        echo "0"
    fi
}

# A panic can restart the phone within a second. A plain `echo > file` still in the page
# cache then comes back EMPTY (seen on Android 13) and the panic is forgotten. So: flush a
# temporary file, rename it over the old one, and keep a directory as a second witness.
write_state() {
    local tmp="${STATE_FILE}.tmp.$$" line
    line="$1:$(date +%s)"
    echo "$line" | dd of="$tmp" conv=fsync 2>/dev/null
    [ -s "$tmp" ] || echo "$line" > "$tmp"
    chmod 600 "$tmp"
    mv -f "$tmp" "$STATE_FILE"
    case "$1" in
        HOSTILE|RECOVERY|LOCKDOWN)
            mkdir -p "$PANIC_WITNESS"
            # In the background: locking the screen must not wait for a busy disk.
            sync >/dev/null 2>&1 &
            ;;
        *) rmdir "$PANIC_WITNESS" 2>/dev/null ;;
    esac
    return 0
}

# At boot: decide what a lost state meant. An unreadable state is most likely a panic cut
# short, so go back to it, but only if a phrase of the person's own can end it.
repair_state() {
    local state phrase default
    state=$(get_current_state)
    case "$state" in
        HOSTILE|RECOVERY|LOCKDOWN) return 0 ;;
        NORMAL|ALERT|TRAVELER) [ -d "$PANIC_WITNESS" ] || return 0 ;;
    esac
    phrase=$(cat "${DATA_DIR}/recovery_phrase.enc" 2>/dev/null)
    default=$(printf '%s' 'custos_recovery_2025' | sha512sum | cut -d' ' -f1)
    if [ ! -d "$PANIC_WITNESS" ] && [ ! -e "$STATE_FILE" ]; then
        write_state NORMAL
    elif [ -n "$phrase" ] && [ "$phrase" != "$default" ]; then
        trace "state '$state' lost or cut short, back to HOSTILE"
        write_state HOSTILE
    else
        trace "state '$state' lost and no personal phrase, back to NORMAL"
        write_state NORMAL
    fi
}

set_state() {
    local new_state="$1"
    write_state "$new_state"
    log_info "State changed to: $new_state"
}

is_hostile_mode() {
    [ "$(get_current_state)" = "HOSTILE" ]
}

is_alert_mode() {
    [ "$(get_current_state)" = "ALERT" ]
}

is_normal_mode() {
    [ "$(get_current_state)" = "NORMAL" ]
}

# Property manipulation (Magisk resetprop)
safe_resetprop() {
    local prop="$1"
    local value="$2"
    
    if command -v resetprop >/dev/null 2>&1; then
        resetprop "$prop" "$value" 2>/dev/null
        return $?
    else
        setprop "$prop" "$value" 2>/dev/null
        return $?
    fi
}

safe_resetprop_delete() {
    local prop="$1"
    
    if command -v resetprop >/dev/null 2>&1; then
        resetprop --delete "$prop" 2>/dev/null
        return $?
    fi
    return 1
}

# Locks
#
# A lock is a symbolic link that names its owner, "boot id:pid". Creating it is atomic and
# works in every shell (Magisk's has no flock, nor descriptors like 200). A script can be
# killed, or the phone restarted, while it holds one, so a lock counts only while its owner
# is alive. The age limit is for an owner that hangs.
LOCK_MAX_AGE=60

lock_owner_alive() {
    local owner since
    owner=$(readlink "$1" 2>/dev/null)
    [ "${owner%:*}" = "$(cat /proc/sys/kernel/random/boot_id)" ] || return 1
    # The same script, in case another process has got the number since
    tr '\0' ' ' < "/proc/${owner##*:}/cmdline" 2>/dev/null | grep -qF "${0##*/}" || return 1
    since=$(stat -c %Y "$1" 2>/dev/null) || return 1
    [ $(($(date +%s) - since)) -le "$LOCK_MAX_AGE" ]
}

take_lock() {
    local me
    me="$(cat /proc/sys/kernel/random/boot_id):$$"
    mkdir -p "${1%/*}" 2>/dev/null
    ln -s "$me" "$1" 2>/dev/null && return 0
    lock_owner_alive "$1" && return 1
    log_warn "Taking over a lock left behind: ${1##*/}"
    rm -f "$1"
    ln -s "$me" "$1" 2>/dev/null
}

release_lock() {
    case "$(readlink "$1" 2>/dev/null)" in *":$$") rm -f "$1" ;; esac
}

# USB state helpers

# The USB controller a ConfigFS gadget is bound to, or nothing when it is detached.
gadget_controller() {
    local udc
    udc=$(cat "$1/UDC" 2>/dev/null)
    [ "$udc" = none ] || echo "$udc"
}

# Drop the data link of a gadget, only if it has one.
#
# NEVER write a controller name to UDC, and never unlink the functions: binding is
# Android's job. Binding a gadget whose functions had been removed crashed the kernel of
# a real phone (inside gadget_dev_desc_UDC_store) on every recovery.
detach_gadget() {
    [ -n "$(gadget_controller "$1")" ] || return 0
    # On disk first: if a kernel cannot take even this, the trace shows it.
    [ "$(wc -c < /data/adb/custos/trace.log 2>/dev/null || echo 0)" -lt 65536 ] && trace "detaching USB"
    echo none > "$1/UDC" 2>/dev/null
    # Kernels without Android's "none" only know the empty name
    [ -z "$(gadget_controller "$1")" ] || echo "" > "$1/UDC" 2>/dev/null
}

get_usb_state_path() {
    if [ -d "/sys/class/android_usb/android0" ]; then
        echo "/sys/class/android_usb/android0"
    elif [ -d "/config/usb_gadget/g1" ]; then
        echo "/config/usb_gadget/g1"
    else
        echo ""
    fi
}

is_usb_connected() {
    local usb_state=$(cat /sys/class/power_supply/usb/online 2>/dev/null)
    [ "$usb_state" = "1" ]
}

get_usb_mode() {
    local path=$(get_usb_state_path)
    if [ -n "$path" ] && [ -f "${path}/functions" ]; then
        cat "${path}/functions" 2>/dev/null
    else
        echo "unknown"
    fi
}

# Screen state helpers
is_screen_on() {
    local state=$(dumpsys power 2>/dev/null | grep "Display Power" | grep -c "ON")
    [ "$state" -gt 0 ]
}

is_device_locked() {
    # mDreamingLockscreen / mShowingLockscreen do not report the lock on every build
    # since Android 10; mInputRestricted (keyguard state monitor) does.
    local locked=$(dumpsys window 2>/dev/null | \
        grep -cE "mDreamingLockscreen=true|mShowingLockscreen=true|mInputRestricted=true|mCurrentFocus.*Keyguard")
    [ "$locked" -gt 0 ]
}

lock_screen_now() {
    # KEYCODE_SLEEP, not KEYCODE_POWER: power is a toggle, so on a screen that is
    # already off it would turn it on.
    input keyevent 223
}

# Keep the screen locked in hostile mode, but leave whoever unlocks it with the PIN time
# to enter the recovery phrase. Locking on every pass made the phrase impossible to type.
# The first pass locks at once if the screen is still open. Call it once per loop pass.
UNLOCK_GRACE=120
UNLOCKED_SINCE=0
relock_screen() {
    if ! is_screen_on || is_device_locked; then
        UNLOCKED_SINCE=""
        return
    fi
    [ -n "$UNLOCKED_SINCE" ] || UNLOCKED_SINCE=$(date +%s)
    if [ $(($(date +%s) - UNLOCKED_SINCE)) -ge "$UNLOCK_GRACE" ]; then
        log_warn "Screen left unlocked in hostile mode - locking"
        lock_screen_now
        UNLOCKED_SINCE=""
    fi
}

# Process management
is_process_running() {
    local process_name="$1"
    pgrep -f "$process_name" >/dev/null 2>&1
}

kill_process_tree() {
    local process_name="$1"
    pkill -9 -f "$process_name" 2>/dev/null
}

# File operations with security
secure_write() {
    local file="$1"
    local content="$2"
    
    echo "$content" > "$file" 2>/dev/null
    chmod 600 "$file" 2>/dev/null
    chown 0:0 "$file" 2>/dev/null
}

secure_delete() {
    local file="$1"
    
    if [ -f "$file" ]; then
        # Overwrite with zeros before deletion
        dd if=/dev/zero of="$file" bs=1 count=$(stat -c%s "$file" 2>/dev/null) conv=notrunc 2>/dev/null
        sync
        rm -f "$file" 2>/dev/null
    fi
}

# Cryptographic helpers
compute_sha512() {
    echo -n "$1" | sha512sum | cut -d' ' -f1
}

compute_sha256() {
    echo -n "$1" | sha256sum | cut -d' ' -f1
}

# System information
get_android_version() {
    getprop ro.build.version.release
}

get_security_patch() {
    getprop ro.build.version.security_patch
}

get_boot_mode() {
    getprop ro.bootmode
}

is_device_encrypted() {
    local state=$(getprop ro.crypto.state)
    [ "$state" = "encrypted" ]
}

# Network control
enable_airplane_mode() {
    # `cmd connectivity airplane-mode` (Android 11+) actually toggles the radios;
    # the settings write + broadcast is a fallback for older/variant builds.
    cmd connectivity airplane-mode enable 2>/dev/null
    settings put global airplane_mode_on 1 2>/dev/null
    am broadcast -a android.intent.action.AIRPLANE_MODE --ez state true 2>/dev/null
    log_info "Airplane mode enabled"
}

disable_airplane_mode() {
    # `cmd connectivity airplane-mode` (Android 11+) actually toggles the radios;
    # the plain settings write + broadcast did not bring the radio back on Android 13
    # (the user had to reboot). Run all three, most reliable first.
    cmd connectivity airplane-mode disable 2>/dev/null
    settings put global airplane_mode_on 0 2>/dev/null
    am broadcast -a android.intent.action.AIRPLANE_MODE --ez state false 2>/dev/null
    log_info "Airplane mode disabled"
}

# Android's own locks
#
# User restrictions are kept and enforced by Android itself, so unlike the rest of the
# panic they also hold in a start where Magisk skips Custos. no_safe_boot closes Android's
# safe mode, both the power menu and the volume key. Set the restriction, never only the
# safe_boot_disallowed setting behind it: the power menu ignores that one, and the leftover
# persist.sys.safemode would make Magisk skip Custos at every start.
# no_uninstall_apps keeps the app, the only screen that takes the recovery phrase. Android
# has no command to protect a single app, so it holds for all of them; updates still install.
# Magisk's own safe mode (volume down early in the start) cannot be closed from here.
RESTRICTIONS="no_safe_boot no_debugging_features no_usb_file_transfer no_uninstall_apps"
RESTRICTED="${DATA_DIR}/.restricted"

in_panic() {
    case "$(get_current_state)" in HOSTILE|RECOVERY|LOCKDOWN) return 0 ;; *) return 1 ;; esac
}

set_restrictions() {
    local name result=0
    for name in $RESTRICTIONS; do
        pm set-user-restriction "$name" "$1" </dev/null >/dev/null 2>&1 || result=1
    done
    return $result
}

restrict_android() {
    # The marker goes first: whatever interrupts this, the restrictions get lifted later.
    touch "$RESTRICTED"
    set_restrictions 1 || log_warn "Android refused a restriction"
    # The panic may have ended meanwhile
    in_panic || set_restrictions 0
}

# Only what a panic of ours has set. The marker stays if Android did not take the change.
unrestrict_android() {
    [ -e "$RESTRICTED" ] || return 0
    set_restrictions 0 && rm -f "$RESTRICTED"
}

# Starts of the phone without Custos (safe mode, or Magisk switched it off). Android counts
# its starts; the engine notes the number while it runs, so a gap is a start it missed.
BOOTS_SEEN="${DATA_DIR}/.boots_seen"
BOOTS_MISSED="${DATA_DIR}/.boots_missed"

note_boot() {
    local now
    now=$(settings get global boot_count 2>/dev/null)
    case "$now" in ''|*[!0-9]*) return ;; esac
    [ "$now" = "$(cat "$BOOTS_SEEN" 2>/dev/null)" ] || echo "$now" > "$BOOTS_SEEN"
}

# Once, when the engine starts
count_missed_boots() {
    local seen now missed
    seen=$(cat "$BOOTS_SEEN" 2>/dev/null)
    note_boot
    now=$(cat "$BOOTS_SEEN" 2>/dev/null)
    [ -n "$seen" ] && [ -n "$now" ] || return 0
    missed=$((now - seen - 1))
    [ "$missed" -gt 0 ] || return 0
    trace "the phone started $missed times without Custos"
    echo $(($(cat "$BOOTS_MISSED" 2>/dev/null || echo 0) + missed)) > "$BOOTS_MISSED"
}

# Biometric control
disable_biometrics() {
    # Cancel any ongoing fingerprint authentication
    cmd fingerprint cancel 2>/dev/null
    
    # Disable fingerprint unlock temporarily
    settings put secure fingerprint_enabled 0 2>/dev/null
    
    log_info "Biometrics disabled"
}

enable_biometrics() {
    settings put secure fingerprint_enabled 1 2>/dev/null
    log_info "Biometrics enabled"
}

# Wait for system boot
wait_for_boot_complete() {
    local timeout=${1:-120}
    local elapsed=0
    
    while [ "$(getprop sys.boot_completed)" != "1" ]; do
        sleep 1
        elapsed=$((elapsed + 1))
        if [ $elapsed -ge $timeout ]; then
            log_warn "Boot wait timeout after ${timeout}s"
            return 1
        fi
    done
    
    log_info "System boot completed"
    return 0
}

# Verify module integrity
verify_module_integrity() {
    for file in \
        "${MODDIR}/service.sh" \
        "${MODDIR}/post-fs-data.sh" \
        "${MODDIR}/common/usb_defense.sh" \
        "${MODDIR}/common/adb_neutralizer.sh" \
        "${MODDIR}/common/hostile_mode.sh"; do
        if [ ! -f "$file" ]; then
            log_error "Critical file missing: $file"
            return 1
        fi
    done
    
    return 0
}

