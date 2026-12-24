#!/system/bin/sh
##########################################################################################
#
# Custos Anti-Forensic Defense Module
# Main Service Script (late_start service)
#
# This script is executed after boot is completed
#
##########################################################################################

MODDIR="${0%/*}"
. "${MODDIR}/common/functions.sh"

# --------------------------------------------------------------------------------------
# Launch a long-running monitor DETACHED from this service's session.
#
# On Android 12+ (phantom-process killing) and once service.sh itself exits, a plain
# `sh script &` child started from here is reaped shortly after boot. That silently
# stopped the trigger monitors (notably the volume-panic key listener), so the physical
# triggers never fired. `setsid` puts each monitor in its own session, where it survives;
# nohup and a plain background job are fallbacks for minimal shells.
# --------------------------------------------------------------------------------------
run_detached() {
    if command -v setsid >/dev/null 2>&1; then
        setsid "$@" </dev/null >/dev/null 2>&1 &
    elif command -v nohup >/dev/null 2>&1; then
        nohup "$@" </dev/null >/dev/null 2>&1 &
    else
        "$@" </dev/null >/dev/null 2>&1 &
    fi
}

# Best-effort: relax Android's phantom-process killer so our background monitors are not
# culled. Silently ignored on devices/policies that do not permit it (setsid above is the
# primary safeguard).
relax_phantom_process_killer() {
    settings put global settings_enable_monitor_phantom_procs false >/dev/null 2>&1
    device_config set_sync_disabled_for_tests persistent >/dev/null 2>&1
    device_config put activity_manager max_phantom_processes 2147483647 >/dev/null 2>&1
}

# Wait for system to fully boot
wait_for_boot_complete 180

log_info "Custos service starting..."

relax_phantom_process_killer

# Verify module integrity
if ! verify_module_integrity; then
    log_error "Module integrity check failed - possible tampering detected"
    set_state "HOSTILE"
fi

# Load current state
CURRENT_STATE=$(get_current_state)
log_info "Current state: $CURRENT_STATE"

# The panic may have ended outside the app, such as with the commands in the guide
in_panic || unrestrict_android

count_missed_boots

# If we were in hostile mode before reboot, re-enforce it
if [ "$CURRENT_STATE" = "HOSTILE" ]; then
    log_warn "Hostile mode persisted from previous session - enforcing defenses"
    run_detached sh "${MODDIR}/common/hostile_mode.sh" enforce
fi

# A restart in the middle of a recovery: the phrase was right, so finish the job.
if [ -e "${DATA_DIR}/.restoring" ] && ! is_hostile_mode; then
    run_detached sh "${MODDIR}/common/hostile_mode.sh" finish_recovery
fi

# ALERT written by post-fs-data.sh, or left over from before the reboot, has no timer
# behind it and would last forever. Re-enter it properly: that starts the timeout and
# replaces any old reason, so a stale "SIM removed" cannot turn a charger into HOSTILE.
if [ "$CURRENT_STATE" = "ALERT" ]; then
    run_detached sh "${MODDIR}/common/hostile_mode.sh" alert boot
fi

# Always start USB defense monitor (even in normal mode, we monitor for attempts)
log_info "Starting USB defense monitor..."
run_detached sh "${MODDIR}/common/usb_defense.sh" monitor

# Start ADB neutralizer (persistent background process)
log_info "Starting ADB neutralizer..."
run_detached sh "${MODDIR}/common/adb_neutralizer.sh" monitor

# Start hostile mode trigger monitors
log_info "Starting hostile mode trigger monitors..."
run_detached sh "${MODDIR}/common/hostile_mode.sh" monitor

# Start failsafe timer checker
log_info "Starting failsafe timer..."
run_detached sh "${MODDIR}/common/failsafe_timer.sh" monitor

# Start recovery validator service
log_info "Starting recovery validator..."
run_detached sh "${MODDIR}/common/recovery_validator.sh" service

# Initial USB lockdown enforcement
if is_hostile_mode; then
    log_info "Enforcing USB lockdown due to hostile state"
    sh "${MODDIR}/common/usb_defense.sh" enforce
fi

# Monitor for SIM state changes (with compound trigger support)
log_info "Starting SIM state monitor..."
(
    SIM_ABSENT_READS=0
    while true; do
        # Check for SIM removal via property. Only ABSENT means "no card": NOT_READY is
        # what a present SIM reports while the modem starts or the radio is off. ABSENT
        # can also flash by during boot, so it must hold for 3 reads (about 6 seconds).
        SIM_STATE=$(getprop gsm.sim.state)
        if [ "$SIM_STATE" = "ABSENT" ]; then
            SIM_ABSENT_READS=$((SIM_ABSENT_READS + 1))
            if [ "$SIM_ABSENT_READS" -ge 3 ] && [ -f "${DATA_DIR}/.sim_was_present" ]; then
                log_warn "SIM removal detected"
                rm -f "${DATA_DIR}/.sim_was_present"

                # Use improved handler with compound trigger support
                # This now enters ALERT first, escalates to HOSTILE if USB connected
                sh "${MODDIR}/common/hostile_mode.sh" handle_sim_trigger
            fi
        else
            SIM_ABSENT_READS=0
            case "$SIM_STATE" in
                ""|NOT_READY|UNKNOWN) ;; # says nothing about the card
                *) touch "${DATA_DIR}/.sim_was_present" 2>/dev/null ;;
            esac
        fi
        sleep 2
    done
) &

# Monitor for USB connection during ALERT (compound trigger escalation)
log_info "Starting compound trigger monitor..."
(
    while true; do
        if is_alert_mode; then
            # Check if USB was just connected during alert
            USB_ONLINE=$(cat /sys/class/power_supply/usb/online 2>/dev/null)
            if [ "$USB_ONLINE" = "1" ]; then
                log_warn "USB connected during ALERT mode - checking compound triggers"
                sh "${MODDIR}/common/hostile_mode.sh" handle_compound_check
            fi
        fi
        sleep 1
    done
) &

# Monitor for screen lock failures (lockscreen fail counter)
log_info "Starting lockscreen monitor..."
(
    FAIL_COUNT=0
    LAST_CHECK=$(date +%s)

    while true; do
        # Check logcat for failed unlock attempts
        CURRENT_FAILS=$(logcat -d -s "LockPatternUtils" 2>/dev/null | grep -c "pattern/password incorrect")

        if [ "$CURRENT_FAILS" -gt "$FAIL_COUNT" ]; then
            FAIL_DIFF=$((CURRENT_FAILS - FAIL_COUNT))
            FAIL_COUNT=$CURRENT_FAILS

            # Check if we've exceeded threshold (5 failures)
            if [ "$FAIL_DIFF" -ge 5 ]; then
                log_warn "Multiple unlock failures detected - activating hostile mode"
                run_detached sh "${MODDIR}/common/hostile_mode.sh" activate lockscreen_fail
            fi
        fi

        # Reset counter every hour
        NOW=$(date +%s)
        if [ $((NOW - LAST_CHECK)) -ge 3600 ]; then
            FAIL_COUNT=0
            LAST_CHECK=$NOW
            logcat -c 2>/dev/null  # Clear logcat buffer
        fi

        sleep 5
    done
) &

# Watchdog process - ensures critical processes stay running.
# Restarts are DETACHED (run_detached, inherited from the parent shell) so a
# revived monitor survives the same way the boot-time ones do.
log_info "Starting watchdog..."
(
    while true; do
        sleep 30

        # Android also counts its own restarts, which Custos lives through
        note_boot

        # Check if USB defense is running
        if ! pgrep -f "usb_defense.sh" >/dev/null 2>&1; then
            log_warn "USB defense process died - restarting"
            run_detached sh "${MODDIR}/common/usb_defense.sh" monitor
        fi

        # Check if ADB neutralizer is running
        if ! pgrep -f "adb_neutralizer.sh" >/dev/null 2>&1; then
            log_warn "ADB neutralizer process died - restarting"
            run_detached sh "${MODDIR}/common/adb_neutralizer.sh" monitor
        fi

        # Check if hostile mode monitor is running
        if ! pgrep -f "hostile_mode.sh monitor" >/dev/null 2>&1; then
            log_warn "Hostile mode monitor died - restarting"
            run_detached sh "${MODDIR}/common/hostile_mode.sh" monitor
        fi

        # Re-enforce hostile mode if active
        if is_hostile_mode; then
            sh "${MODDIR}/common/usb_defense.sh" enforce
        fi
    done
) &

log_info "Custos service initialized successfully"
log_info "All defensive monitors active"
