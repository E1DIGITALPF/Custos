#!/system/bin/sh
##########################################################################################
#
# Custos Anti-Forensic Defense Module
# Key Eviction Component
#
# Evicts encryption keys from memory on hostile events
# Defeats: Physical extraction and memory forensics
#
##########################################################################################

MODDIR="${0%/*}/.."
. "${MODDIR}/common/functions.sh"

# When this flag file exists, a key-eviction event ends by rebooting the device
# back to the Before-First-Unlock (BFU) state. See panic_reboot_bfu() for why
# this is the ONLY reliable way to evict the live user's FBE key from RAM.
PANIC_REBOOT_FLAG="/data/adb/custos/panic_reboot.enabled"

STARTED_AT=$(date +%s)

# True once the phrase has ended the panic this eviction belongs to. The full eviction takes
# a while, and must not go on deleting sessions from a phone that is back to normal.
panic_is_over() {
    local since
    case "$(get_current_state)" in RECOVERY|NORMAL|ALERT|TRAVELER) ;; *) return 1 ;; esac
    since=$(cat /data/adb/custos/.recovered_at 2>/dev/null)
    [ -n "$since" ] && [ "$since" -ge "$STARTED_AT" ]
}

##########################################################################################
# KEY EVICTION FUNCTIONS
#
# IMPORTANT — what is and isn't possible on modern Android (Android 10+ / FBE):
#   * All disk-encryption keys are File-Based Encryption (FBE) keys owned by
#     `vold`, held in the kernel's fscrypt keyring (fscrypt v2).
#   * Full-Disk Encryption (FDE, the old `vdc cryptfs` / dm-crypt world) was
#     REMOVED in Android 10, so those commands are no-ops on every target device.
#   * A root shell CANNOT cleanly evict the *currently-unlocked* primary user's
#     CE key: the key stays pinned in RAM by the running user session until the
#     device returns to the BFU state. `keyctl` only touches the caller's
#     keyrings, not vold's fscrypt keyring.
#   * Therefore the honest, effective "evict keys from memory" primitive is a
#     REBOOT to BFU (panic_reboot_bfu). Everything below is best-effort layering
#     in front of that; it is not a substitute for it.
##########################################################################################

evict_fbe_keys() {
    log_info "Evicting FBE (File-Based Encryption) keys (best-effort)"

    # Best-effort: clear the caller-visible keyrings. NOTE: this does NOT reach
    # vold's fscrypt v2 keyring for the running user, so on its own it does not
    # evict the data-encryption key. Kept because it is cheap and harmless.
    if command -v keyctl >/dev/null 2>&1; then
        keyctl clear @u 2>/dev/null
        keyctl clear @us 2>/dev/null
        keyctl clear @s 2>/dev/null
        for key in $(keyctl list @u 2>/dev/null | awk '{print $1}'); do
            keyctl invalidate "$key" 2>/dev/null
            keyctl revoke "$key" 2>/dev/null
        done
        log_debug "Caller keyrings cleared via keyctl (best-effort)"
    fi

    # Optional native helper that can call FS_IOC_REMOVE_ENCRYPTION_KEY directly.
    # Not shipped in this repo yet; the branch is a no-op unless you build one.
    if [ -x "/data/adb/custos/bin/key_evictor" ]; then
        /data/adb/custos/bin/key_evictor --evict-all 2>/dev/null
    fi

    # Lock all secondary/managed users (work profiles etc.). This genuinely
    # evicts THEIR CE keys via vold without touching the foreground user.
    if command -v vdc >/dev/null 2>&1; then
        for uid in $(ls /data/user 2>/dev/null); do
            [ "$uid" = "0" ] && continue   # never the primary user (would need reboot anyway)
            vdc fbe lock_user_key "$uid" 2>/dev/null
            vdc cryptfs lock_user_key "$uid" 2>/dev/null
        done
    fi

    log_info "FBE best-effort eviction done; real eviction needs a BFU reboot"
}

evict_dm_crypt_keys() {
    # Only meaningful on genuine Full-Disk-Encryption devices (ro.crypto.type=block),
    # which means pre-Android 10. On FBE devices (ro.crypto.type=file) suspending
    # dm-* targets would hit dm-verity / dm-default-key and can HANG the device,
    # so we hard-guard against running it there.
    local crypto_type
    crypto_type=$(getprop ro.crypto.type 2>/dev/null)
    if [ "$crypto_type" != "block" ]; then
        log_debug "Skipping dm-crypt eviction (device is FBE, type='${crypto_type}')"
        return 0
    fi

    log_info "Evicting dm-crypt keys (legacy FDE device)"
    for dm_device in /dev/block/dm-*; do
        if [ -b "$dm_device" ]; then
            dmsetup suspend "$dm_device" 2>/dev/null
            dmsetup resume "$dm_device" 2>/dev/null
        fi
    done
    log_debug "dm-crypt key eviction attempted"
}

##########################################################################################
# BFU REBOOT — the only reliable key eviction on modern Android
##########################################################################################

panic_reboot_bfu() {
    local state
    # A device that has been rebooted but not yet unlocked once (Before First
    # Unlock) holds NO usable CE key in RAM. This is the state forensic tools
    # (Cellebrite et al.) struggle with most. Rebooting is therefore the single
    # most effective "evict keys from memory" action we have.
    log_warn "PANIC: rebooting to Before-First-Unlock state to evict keys"
    echo "EVICTION:$(date +%s):REBOOT_BFU" >> /data/adb/custos/eviction.log
    trace "restart on panic"
    state=$(get_current_state)
    write_state "${state:-HOSTILE}"
    sync
    # Prefer a clean framework reboot; fall back to the toolbox/kernel paths.
    svc power reboot 2>/dev/null || \
        setprop sys.powerctl reboot 2>/dev/null || \
        reboot 2>/dev/null
}

# The app's panic test undoes itself with a timer that a reboot would kill. Its marker
# holds the boot id, so one left over from before a restart does not count.
panic_test_running() {
    local boot marker
    boot=$(cat /proc/sys/kernel/random/boot_id 2>/dev/null)
    marker=$(cat /data/adb/custos/.panic_test 2>/dev/null)
    [ -n "$boot" ] && [ "${marker%% *}" = "$boot" ]
}

# Whatever goes wrong, automatic triggers must not trap the phone in a restart loop: for
# ten minutes after a recovery only a person's own panic restarts it.
repeated_automatic_panic() {
    local since
    case "$CUSTOS_TRIGGER" in app_button|volume_panic|power_button|manual|"") return 1 ;; esac
    since=$(cat /data/adb/custos/.recovered_at 2>/dev/null)
    [ -n "$since" ] && [ $(($(date +%s) - since)) -lt 600 ]
}

# Reboot only if the operator opted in via the flag file (see top of this file).
maybe_panic_reboot() {
    # The slow part of the eviction may finish after the phrase has ended the panic.
    case "$(get_current_state)" in RECOVERY|NORMAL|ALERT|TRAVELER) return ;; esac
    if [ -f "$PANIC_REBOOT_FLAG" ] && panic_test_running; then
        log_info "panic test running; skipping BFU reboot"
    elif [ -f "$PANIC_REBOOT_FLAG" ] && repeated_automatic_panic; then
        trace "no restart: automatic panic soon after a recovery"
    elif [ -f "$PANIC_REBOOT_FLAG" ]; then
        panic_reboot_bfu
    else
        log_info "panic_reboot not enabled; skipping BFU reboot (enable via $PANIC_REBOOT_FLAG)"
    fi
}

evict_keystore_keys() {
    log_info "Evicting Android Keystore keys"
    
    # Clear keystore daemon cache
    # This forces re-authentication for app-level encryption keys
    
    # Signal keystore to flush
    pkill -USR1 keystore 2>/dev/null
    pkill -USR1 credstore 2>/dev/null
    
    # For Android 12+, use identity credential system
    pkill -USR1 credstore_aidl 2>/dev/null
    
    # Lock the keystore
    # This requires PIN/password to unlock again
    cmd lock_settings lock 2>/dev/null
    
    log_debug "Keystore keys evicted"
}

##########################################################################################
# SESSION AND TOKEN PURGE
##########################################################################################

# A search through every app can take a minute. This one ends when the panic does.
find_during_panic() {
    local search
    find "$@" 2>/dev/null &
    search=$!
    while kill -0 "$search" 2>/dev/null; do
        if panic_is_over; then
            kill "$search" 2>/dev/null
            return 1
        fi
        sleep 1
    done
}

purge_session_tokens() {
    log_info "Purging session tokens and auth data"
    
    # Clear authentication tokens from apps
    # These are used by forensic tools for cloud extraction
    
    # Common token file patterns
    # Newline-separated (POSIX sh has no arrays). These entries contain glob
    # characters, so `set -f` disables pathname expansion while we split them;
    # each pattern is handed verbatim to `find -name`.
    TOKEN_PATTERNS="*token*
*session*
*auth*
*cookie*
*credential*
*oauth*
*refresh*
*access*"

    # Clear shared preferences containing tokens
    set -f
    for pattern in $TOKEN_PATTERNS; do
        panic_is_over && break
        find /data/data/*/shared_prefs -name "$pattern" -type f -exec rm -f {} \; 2>/dev/null
    done

    # Clear databases that might contain sessions
    for pattern in $TOKEN_PATTERNS; do
        panic_is_over && break
        find /data/data/*/databases -name "$pattern" -type f -exec rm -f {} \; 2>/dev/null
    done
    set +f
    panic_is_over && return
    
    # Clear cache directories that might contain tokens
    find_during_panic /data/data/*/cache -type f -name "*token*" -exec rm -f {} \; || return
    find_during_panic /data/data/*/cache -type f -name "*session*" -exec rm -f {} \; || return
    
    # Clear account manager cached credentials
    rm -rf /data/system_ce/*/accounts_ce.db-journal 2>/dev/null
    rm -rf /data/system_de/*/accounts_de.db-journal 2>/dev/null
    
    # Specific high-value targets for cloud extraction
    # Newline-separated (POSIX sh has no arrays). org.thoughtcrime.securesms is Signal.
    SENSITIVE_APPS="com.google.android.gms
com.google.android.gsf
com.whatsapp
com.facebook.orca
com.facebook.katana
org.telegram.messenger
com.instagram.android
com.twitter.android
com.snapchat.android
com.discord
org.thoughtcrime.securesms"

    for app in $SENSITIVE_APPS; do
        panic_is_over && return
        app_dir="/data/data/$app"
        if [ -d "$app_dir" ]; then
            # Clear shared prefs with tokens
            rm -rf "${app_dir}/shared_prefs/"*token* 2>/dev/null
            rm -rf "${app_dir}/shared_prefs/"*session* 2>/dev/null
            rm -rf "${app_dir}/shared_prefs/"*auth* 2>/dev/null
            
            # Clear cache
            rm -rf "${app_dir}/cache/"* 2>/dev/null
            
            log_debug "Purged tokens from: $app"
        fi
    done
    
    log_info "Session token purge completed"
}

##########################################################################################
# MEMORY SCRUBBING
##########################################################################################

scrub_sensitive_memory() {
    log_info "Scrubbing sensitive memory regions"
    
    # Drop filesystem caches
    # This removes potentially cached decrypted data
    sync
    echo 3 > /proc/sys/vm/drop_caches 2>/dev/null
    
    # Compact memory to overwrite freed pages
    echo 1 > /proc/sys/vm/compact_memory 2>/dev/null
    
    # Clear swap if in use (unlikely on Android, but thorough)
    if [ -f /proc/swaps ]; then
        swapoff -a 2>/dev/null
        swapon -a 2>/dev/null
    fi
    
    # Clear /dev/shm if accessible
    rm -rf /dev/shm/* 2>/dev/null
    
    # Overwrite temp files
    find /data/local/tmp -type f -exec shred -u {} \; 2>/dev/null
    find /cache -type f -exec shred -u {} \; 2>/dev/null
    
    log_debug "Memory scrubbing completed"
}

##########################################################################################
# BIOMETRIC DATA PROTECTION
##########################################################################################

invalidate_biometrics() {
    log_info "Invalidating biometric authentication"
    
    # Cancel any ongoing fingerprint authentication
    cmd fingerprint cancel 2>/dev/null
    
    # Reset fingerprint HAL state
    cmd fingerprint reset 2>/dev/null
    
    # For face unlock
    cmd face reset 2>/dev/null
    
    # Disable biometric unlock temporarily
    settings put secure lock_screen_lock_after_timeout 0 2>/dev/null
    
    # Force lockscreen to require PIN/password
    settings put secure lock_biometric_weak_flags 0 2>/dev/null
    settings put secure lockscreen.biometric_enabled 0 2>/dev/null
    
    log_debug "Biometrics invalidated"
}

##########################################################################################
# CLIPBOARD AND INPUT PROTECTION
##########################################################################################

clear_sensitive_buffers() {
    log_info "Clearing sensitive buffers"
    
    # Clear clipboard
    am broadcast -a clipper.clear 2>/dev/null
    service call clipboard 2 2>/dev/null  # clearPrimaryClip
    
    # Clear recent apps (potential data exposure)
    am broadcast -a com.android.systemui.recents.ACTION_CLEAR_ALL_RECENTS 2>/dev/null
    
    # Clear notification history
    cmd notification cancel_all 2>/dev/null
    
    # Clear keyboard learned words/predictions
    rm -rf /data/data/com.android.inputmethod.latin/files/* 2>/dev/null
    rm -rf /data/data/com.google.android.inputmethod.latin/files/* 2>/dev/null
    
    log_debug "Sensitive buffers cleared"
}

##########################################################################################
# FULL EVICTION SEQUENCE
##########################################################################################

eviction_cut_short() {
    panic_is_over || return 1
    trace "eviction stopped by the recovery"
}

execute_full_eviction() {
    log_info "=== EXECUTING FULL KEY EVICTION SEQUENCE ==="
    
    local start_time=$(date +%s)
    
    # Phase 1: Lock screen immediately
    log_info "Phase 1: Locking screen"
    lock_screen_now
    
    eviction_cut_short && return
    # Phase 2: Evict encryption keys
    log_info "Phase 2: Evicting encryption keys"
    evict_fbe_keys
    evict_dm_crypt_keys
    evict_keystore_keys
    
    eviction_cut_short && return
    # Phase 3: Invalidate biometrics
    log_info "Phase 3: Invalidating biometrics"
    invalidate_biometrics
    
    eviction_cut_short && return
    # Phase 4: Purge tokens
    log_info "Phase 4: Purging session tokens"
    purge_session_tokens
    
    eviction_cut_short && return
    # Phase 5: Clear buffers
    log_info "Phase 5: Clearing sensitive buffers"
    clear_sensitive_buffers
    
    eviction_cut_short && return
    # Phase 6: Memory scrub
    log_info "Phase 6: Scrubbing memory"
    scrub_sensitive_memory
    
    local end_time=$(date +%s)
    local duration=$((end_time - start_time))
    
    log_info "=== KEY EVICTION COMPLETE (${duration}s) ==="

    # Record eviction event
    echo "EVICTION:$(date +%s):FULL" >> /data/adb/custos/eviction.log
    chmod 600 /data/adb/custos/eviction.log

    # Final, decisive step: reboot to BFU so the live FBE key leaves RAM.
    # (Opt-in via the panic_reboot flag; everything above is only preparation.)
    maybe_panic_reboot
}

##########################################################################################
# QUICK EVICTION (FOR PANIC BUTTON)
##########################################################################################

execute_quick_eviction() {
    log_info "=== EXECUTING QUICK KEY EVICTION ==="
    
    # Lock screen
    lock_screen_now
    
    # Critical evictions only
    evict_fbe_keys &
    evict_keystore_keys &
    invalidate_biometrics &
    
    # Wait for critical tasks
    wait
    
    log_info "=== QUICK EVICTION COMPLETE ==="

    echo "EVICTION:$(date +%s):QUICK" >> /data/adb/custos/eviction.log

    # Decisive step: reboot to BFU (opt-in via the panic_reboot flag).
    maybe_panic_reboot
}

##########################################################################################
# MAIN EXECUTION
##########################################################################################

case "$1" in
    "evict-all"|"--evict-all")
        execute_full_eviction
        ;;
    "quick"|"--quick")
        execute_quick_eviction
        ;;
    "fbe")
        evict_fbe_keys
        ;;
    "reboot"|"panic-reboot")
        panic_reboot_bfu
        ;;
    "keystore")
        evict_keystore_keys
        ;;
    "tokens")
        purge_session_tokens
        ;;
    "biometrics")
        invalidate_biometrics
        ;;
    "memory")
        scrub_sensitive_memory
        ;;
    "buffers")
        clear_sensitive_buffers
        ;;
    "status")
        echo "=== Key Eviction Status ==="
        echo "Last eviction: $(tail -1 /data/adb/custos/eviction.log 2>/dev/null || echo 'None')"
        echo "FBE state: $(getprop vold.decrypt)"
        echo "Keystore running: $(pgrep -x keystore >/dev/null && echo 'YES' || echo 'NO')"
        echo "Device locked: $(is_device_locked && echo 'YES' || echo 'NO')"
        ;;
    *)
        echo "Usage: $0 {evict-all|quick|fbe|reboot|keystore|tokens|biometrics|memory|buffers|status}"
        exit 1
        ;;
esac

