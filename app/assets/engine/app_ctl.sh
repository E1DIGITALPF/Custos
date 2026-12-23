#!/system/bin/sh
##########################################################################################
#
# Custos app - root-side controller
#
# The app runs this as root for everything it does. It installs the Custos engine without
# a Magisk module (boot hooks in /data/adb/*.d) and steps aside when the Custos module is
# active, so the same monitors never run twice.
#
# Usage: app_ctl.sh <command> [base64 phrase or PIN]
#   status             one line of JSON
#   setup [b64]        install/update the app's engine, optionally setting the phrase
#   takeover [b64]     setup + disable the Custos Magisk module (after a reboot)
#   handback           undo takeover: module on again, app's engine removed
#   remove-module      delete the disabled module, now that the app does its work
#   panic              enter hostile mode
#   panic-test         the same, but it undoes itself after 5 minutes
#   settings           one line of JSON with the switches below
#   set <name> <on|off>  volume_down, sim_removed or panic_reboot
#   set-phrase <b64>   change the recovery phrase
#   recover <b64>      leave hostile mode
#   remove             uninstall the app's engine
#   seen-missed        forget the starts without Custos that status reports
#   set-pin <b64>      ask for this PIN when the app opens
#   check-pin <b64>    is this the PIN?
#   clear-pin          stop asking for it
#   reset-pin <b64>    the same with the recovery phrase, for a forgotten PIN
#   diagnose           what is running and the recent Custos log, for bug reports
#
# POSIX sh only: no arrays, no [[ ]], no flock (see the notes in common/).
##########################################################################################

SELF_DIR="${0%/*}"

# Run under the root manager's BusyBox in standalone mode, the environment Magisk gives
# boot scripts, so the engine behaves here exactly as it does at boot.
if [ -z "$CUSTOS_BB" ]; then
    for bb in /data/adb/magisk/busybox /data/adb/ksu/bin/busybox /data/adb/ap/bin/busybox; do
        if [ -x "$bb" ]; then
            export CUSTOS_BB="$bb" ASH_STANDALONE=1
            exec "$bb" sh "$0" "$@"
        fi
    done
    echo '{"ok":false,"error":"no_busybox"}'
    exit 1
fi

MODULE_DIR="/data/adb/modules/custos"
ENGINE_DIR="/data/adb/custos-app"
DATA_DIR="/data/adb/custos"
HOOK_POST="/data/adb/post-fs-data.d/custos-app.sh"
HOOK_SERVICE="/data/adb/service.d/custos-app.sh"
PANIC_FLAG="${DATA_DIR}/panic_reboot.enabled"
PHRASE_FILE="${DATA_DIR}/recovery_phrase.enc"
# Encrypted until the phone is first unlocked, unlike /data/adb: a PIN is short enough to
# guess from its hash, and people reuse the one of their screen. Clearing the app's data
# does not remove it either.
PIN_DIR="/data/misc_ce/0/custos"
PIN_FILE="${PIN_DIR}/app_pin"
PIN_FAILURES="${PIN_DIR}/app_pin_failures"
DEFAULT_PHRASE_HASH=$(printf '%s' 'custos_recovery_2025' | sha512sum | cut -d' ' -f1)

ok()   { echo '{"ok":true}'; exit 0; }
fail() { echo "{\"ok\":false,\"error\":\"$1\"}"; exit 1; }
bool() { if "$@"; then echo true; else echo false; fi; }

# --- facts -----------------------------------------------------------------

module_installed() { [ -f "${MODULE_DIR}/service.sh" ] && [ ! -e "${MODULE_DIR}/remove" ]; }
module_active()    { module_installed && [ ! -e "${MODULE_DIR}/disable" ]; }
app_installed()    { [ -f "${ENGINE_DIR}/service.sh" ] && [ -x "$HOOK_SERVICE" ]; }
running_from()     { pgrep -f "$1/common/hostile_mode.sh monitor" >/dev/null 2>&1; }
monitor_running()  { pgrep -f "$1.sh monitor" >/dev/null 2>&1; }

current_state() { cut -d: -f1 "${DATA_DIR}/state.db" 2>/dev/null; }

# States that only a valid phrase (or the failsafe) may end.
locked_state() {
    case "$(current_state)" in
        HOSTILE|RECOVERY|LOCKDOWN) return 0 ;;
        *) return 1 ;;
    esac
}

phrase_ready() {
    [ -s "$PHRASE_FILE" ] && [ "$(cat "$PHRASE_FILE")" != "$DEFAULT_PHRASE_HASH" ]
}

# Without a phrase a forgotten PIN could not be reset, so then it does not count.
pin_set() { [ -s "$PIN_FILE" ] && phrase_ready; }

boot_id()   { cat /proc/sys/kernel/random/boot_id; }
uptime_s()  { cut -d. -f1 /proc/uptime; }
hash_of()   { printf '%s' "$1" | sha512sum | cut -d' ' -f1; }

# Longer after each mistake, but it always ends and nothing is ever erased.
pin_delay() {
    case "$1" in
        0|1|2) echo 0 ;;
        3) echo 30 ;;
        4) echo 60 ;;
        5) echo 120 ;;
        6) echo 300 ;;
        *) echo 900 ;;
    esac
}

# Counts by uptime, so changing the clock does not skip the wait. A restart begins it again.
pin_wait() {
    local left
    set -- $(cat "$PIN_FAILURES" 2>/dev/null) # failures, boot id, uptime
    [ $# -eq 3 ] || { echo 0; return; }
    left=$(($(pin_delay "$1") - $(uptime_s)))
    [ "$2" = "$(boot_id)" ] && left=$((left + $3))
    [ "$left" -gt 0 ] && echo "$left" || echo 0
}

# The copy of the engine that commands must use: the one that owns the boot.
engine_root() {
    if module_active; then echo "$MODULE_DIR"
    elif app_installed; then echo "$ENGINE_DIR"
    fi
}

lockout_remaining() {
    local since left
    since=$(cat "${DATA_DIR}/.recovery_lockout" 2>/dev/null)
    [ -n "$since" ] || { echo 0; return; }
    left=$((since + 300 - $(date +%s)))
    [ "$left" -gt 0 ] && echo "$left" || echo 0
}

max_failures() {
    local n
    n=$(grep '^recovery_max_attempts:' "${DATA_DIR}/triggers.conf" 2>/dev/null | cut -d: -f2)
    echo "${n:-3}"
}

number_in() {
    local n
    n=$(cat "$1" 2>/dev/null | tr -dc '0-9')
    echo "${n:-0}"
}

# --- commands --------------------------------------------------------------

cmd_status() {
    local root engine state
    root=$(engine_root)
    case "$root" in
        "$MODULE_DIR") engine=module ;;
        "$ENGINE_DIR") engine=app ;;
        *)             engine=none ;;
    esac
    state=$(current_state)
    printf '{"ok":true,"engine":"%s","state":"%s",' "$engine" "${state:-UNKNOWN}"
    printf '"module_installed":%s,' "$(bool module_installed)"
    printf '"app_engine_id":"%s",' "$(cat "${ENGINE_DIR}/engine.id" 2>/dev/null)"
    printf '"bundled_engine_id":"%s",' "$(cat "${SELF_DIR}/engine.id" 2>/dev/null)"
    printf '"module_running":%s,' "$(bool running_from "$MODULE_DIR")"
    printf '"app_running":%s,' "$(bool running_from "$ENGINE_DIR")"
    printf '"triggers_running":%s,' "$(bool monitor_running hostile_mode)"
    printf '"usb_running":%s,' "$(bool monitor_running usb_defense)"
    printf '"adb_running":%s,' "$(bool monitor_running adb_neutralizer)"
    printf '"phrase_ready":%s,' "$(bool phrase_ready)"
    printf '"pin_set":%s,' "$(bool pin_set)"
    printf '"pin_wait":%s,' "$(pin_wait)"
    printf '"missed_boots":%s,' "$(number_in "${DATA_DIR}/.boots_missed")"
    printf '"failures":%s,' "$(number_in "${DATA_DIR}/.recovery_failures")"
    printf '"max_failures":%s,' "$(max_failures)"
    printf '"lockout_seconds":%s}\n' "$(lockout_remaining)"
}

set_phrase_with() {
    # set_phrase_with <engine root> <b64>
    local result
    mkdir -p "$DATA_DIR" && chmod 700 "$DATA_DIR"
    result=$(sh "$1/common/webui_backend.sh" set-phrase "$2" 2>/dev/null)
    case "$result" in *'"ok":true'*) return 0 ;; *) return 1 ;; esac
}

write_hook() {
    # write_hook <hook file> <engine script>
    mkdir -p "${1%/*}"
    cat > "$1" <<HOOK
#!/system/bin/sh
# Installed by the Custos app. Starts the app's engine unless the Custos module is active.
M=${MODULE_DIR}
[ -f "\$M/service.sh" ] && [ ! -e "\$M/disable" ] && [ ! -e "\$M/remove" ] && exit 0
[ -f "${ENGINE_DIR}/$2" ] || exit 0
exec sh "${ENGINE_DIR}/$2"
HOOK
    chown 0:0 "$1"
    chmod 755 "$1"
}

install_engine() {
    # install_engine [b64 phrase]
    local new="${ENGINE_DIR}.new" boot
    rm -rf "$new"
    mkdir -p "$new" || fail install_failed
    tar -xf "${SELF_DIR}/engine.tar" -C "$new" || { rm -rf "$new"; fail install_failed; }
    [ -f "$new/service.sh" ] && [ -f "$new/common/hostile_mode.sh" ] \
        || { rm -rf "$new"; fail install_failed; }
    cp "${SELF_DIR}/engine.id" "$new/engine.id"
    chown -R 0:0 "$new"
    chmod -R 755 "$new"

    # Never arm the triggers with no phrase, or with the publicly known default one.
    if [ -n "$1" ]; then
        set_phrase_with "$new" "$1" || { rm -rf "$new"; fail phrase_rejected; }
    fi
    phrase_ready || { rm -rf "$new"; fail phrase_required; }

    [ -s "${DATA_DIR}/state.db" ] || echo "NORMAL:$(date +%s)" > "${DATA_DIR}/state.db"
    [ -f "${DATA_DIR}/triggers.conf" ] || cp "$new/config/triggers.conf" "${DATA_DIR}/triggers.conf"
    chmod 600 "${DATA_DIR}/state.db" "${DATA_DIR}/triggers.conf"

    echo UNKNOWN > "$new/config/boot_hash.txt"
    for boot in /dev/block/by-name/boot /dev/block/bootdevice/by-name/boot; do
        if [ -e "$boot" ]; then
            sha256sum "$boot" 2>/dev/null | cut -d' ' -f1 > "$new/config/boot_hash.txt"
            break
        fi
    done

    rm -rf "$ENGINE_DIR"
    mv "$new" "$ENGINE_DIR" || fail install_failed
    write_hook "$HOOK_POST" post-fs-data.sh
    write_hook "$HOOK_SERVICE" service.sh
}

start_detached() { setsid "$@" </dev/null >/dev/null 2>&1 & }

cmd_setup() {
    locked_state && fail hostile_active
    module_active && fail module_active
    install_engine "$1"
    # Start now only if nothing runs yet; otherwise the next reboot swaps the engine.
    if ! running_from "$MODULE_DIR" && ! running_from "$ENGINE_DIR"; then
        start_detached sh "${ENGINE_DIR}/service.sh"
    fi
    ok
}

cmd_takeover() {
    locked_state && fail hostile_active
    module_installed || fail no_module
    install_engine "$1"
    touch "${MODULE_DIR}/disable" || fail install_failed
    ok
}

cmd_handback() {
    locked_state && fail hostile_active
    module_installed || fail no_module
    rm -f "$HOOK_POST" "$HOOK_SERVICE" "${MODULE_DIR}/disable"
    # A running engine keeps its files until the reboot that brings the module back.
    running_from "$ENGINE_DIR" || rm -rf "$ENGINE_DIR"
    ok
}

cmd_remove_module() {
    locked_state && fail hostile_active
    module_installed || fail no_module
    # Only once the app's engine has really taken over, after the reboot.
    app_installed && ! module_active && ! running_from "$MODULE_DIR" || fail module_active
    # The module's uninstaller kills every Custos process and drops the shared state.
    # That is the app's engine now, so let Magisk delete the module without running it.
    rm -f "${MODULE_DIR}/uninstall.sh"
    touch "${MODULE_DIR}/remove" || fail install_failed
    ok
}

cmd_panic() {
    local root i=0
    root=$(engine_root)
    [ -n "$root" ] || fail no_engine
    phrase_ready || fail phrase_required
    [ "$(current_state)" = LOCKDOWN ] && fail lockdown
    start_detached sh "${root}/common/hostile_mode.sh" activate app_button
    while [ "$i" -lt 25 ]; do
        [ "$(current_state)" = HOSTILE ] && ok
        sleep 0.2
        i=$((i + 1))
    done
    fail panic_failed
}

TEST_SECONDS=300
TEST_MARKER="${DATA_DIR}/.panic_test"

cmd_panic_test() {
    local id
    locked_state && fail hostile_active
    [ -n "$(engine_root)" ] || fail no_engine
    phrase_ready || fail phrase_required
    # An older engine ignores the marker: it would reboot and kill the rescue timer.
    [ ! -f "$PANIC_FLAG" ] || grep -q panic_test_running "$(engine_root)/common/key_eviction.sh" \
        || fail engine_outdated
    id="$(date +%s)$$"
    echo "$(cat /proc/sys/kernel/random/boot_id) $id" > "$TEST_MARKER"
    start_detached sh "$0" rescue "$id"
    cmd_panic
}

# Ends a test the person could not end with the phrase. Does not survive a reboot.
cmd_rescue() {
    sleep "$TEST_SECONDS"
    # Gone once the person recovers, so this never ends a real panic that came later.
    case "$(cat "$TEST_MARKER" 2>/dev/null)" in *" $1") ;; *) return ;; esac
    case "$(current_state)" in HOSTILE|RECOVERY) ;; *) return ;; esac
    touch "${DATA_DIR}/.recovery_validated"
    sh "$(engine_root)/common/hostile_mode.sh" deactivate
    rm -f "$TEST_MARKER" "${DATA_DIR}/.recovery_failures" "${DATA_DIR}/.recovery_lockout"
}

cmd_settings() {
    local out
    app_installed && ! module_active || fail no_engine
    out=$(sh "${ENGINE_DIR}/common/webui_backend.sh" status 2>/dev/null)
    case "$out" in
        '{'*) printf '{"ok":true,%s\n' "${out#?}" ;;
        *)    fail settings_failed ;;
    esac
}

cmd_set() {
    # cmd_set <name> <on|off>
    local result
    locked_state && fail hostile_active
    app_installed && ! module_active || fail no_engine
    case "$2" in on|off) ;; *) fail bad_arg ;; esac
    case "$1" in
        panic_reboot) result=$(sh "${ENGINE_DIR}/common/webui_backend.sh" set-panic "$2" 2>/dev/null) ;;
        volume_down|sim_removed)
            result=$(sh "${ENGINE_DIR}/common/webui_backend.sh" toggle-trigger "$1" "$2" 2>/dev/null) ;;
        *) fail bad_arg ;;
    esac
    # Report what was stored, not what was asked for.
    case "$2:$result" in
        on:*':true}'|off:*':false}') ok ;;
        *) fail settings_failed ;;
    esac
}

cmd_set_phrase() {
    local root
    locked_state && fail hostile_active
    root=$(engine_root)
    [ -n "$root" ] || fail no_engine
    set_phrase_with "$root" "$1" || fail phrase_rejected
    ok
}

cmd_recover() {
    local root out result i=0
    root=$(engine_root)
    [ -n "$root" ] || fail no_engine
    [ "$(current_state)" = LOCKDOWN ] && fail lockdown
    [ "$(lockout_remaining)" -gt 0 ] && fail locked_out
    # Detached with a deadline: the failure that reaches LOCKDOWN never returns.
    out="${DATA_DIR}/.app_recover.$$"
    ( umask 077; : > "$out" )
    setsid sh "${root}/common/webui_backend.sh" recover "$1" </dev/null >"$out" 2>/dev/null &
    while [ "$i" -lt 150 ]; do
        result=$(cat "$out")
        [ -n "$result" ] && break
        [ "$(current_state)" = LOCKDOWN ] && break
        sleep 0.2
        i=$((i + 1))
    done
    rm -f "$out"
    case "$result" in
        *'"ok":true'*)
            # The engine never clears this counter, so old typos would add up to LOCKDOWN.
            rm -f "$TEST_MARKER" "${DATA_DIR}/.recovery_failures"
            ok ;;
    esac
    [ "$(current_state)" = LOCKDOWN ] && fail lockdown
    [ -n "$result" ] || fail recover_timeout
    [ "$(lockout_remaining)" -gt 0 ] && fail locked_out
    fail invalid_phrase
}

cmd_remove() {
    locked_state && fail hostile_active
    # Before its files go: nothing else would lift what a panic left set in Android.
    (MODDIR="$ENGINE_DIR"; . "${ENGINE_DIR}/common/functions.sh" && unrestrict_android) 2>/dev/null
    rm -f "$HOOK_POST" "$HOOK_SERVICE" "${DATA_DIR}/.boots_seen" "${DATA_DIR}/.boots_missed"
    if running_from "$ENGINE_DIR"; then
        pkill -9 -f "${ENGINE_DIR}/" 2>/dev/null
        if ! running_from "$MODULE_DIR"; then
            sh "${ENGINE_DIR}/common/usb_defense.sh" restore --force >/dev/null 2>&1
            # The engine's restore turns USB debugging on; leave it off, the safe default.
            settings put global adb_enabled 0 >/dev/null 2>&1
            # Undo the one change of the ADB neutralizer that outlives a reboot.
            pm enable com.android.systemui/.usb.UsbDebuggingActivity >/dev/null 2>&1
        fi
    fi
    rm -rf "$ENGINE_DIR" "${ENGINE_DIR}.new" "$PIN_DIR"
    ok
}

# --- PIN of the app -----------------------------------------------------------

cmd_set_pin() {
    local pin salt
    locked_state && fail hostile_active
    phrase_ready || fail phrase_required
    pin=$(printf '%s' "$1" | base64 -d 2>/dev/null)
    case "$pin" in *[!0-9]*|'') fail bad_arg ;; esac
    [ "${#pin}" -ge 4 ] || fail bad_arg
    salt=$(cat /proc/sys/kernel/random/uuid)
    mkdir -p "$PIN_DIR" && chmod 700 "$PIN_DIR" || fail pin_failed
    ( umask 077; echo "$salt $(hash_of "$salt$pin")" > "${PIN_FILE}.new" ) || fail pin_failed
    mv "${PIN_FILE}.new" "$PIN_FILE" || fail pin_failed
    rm -f "$PIN_FAILURES"
    ok
}

# Counts the try as failed before looking at it, so killing the app does not save it.
start_pin_attempt() {
    local n
    [ "$(pin_wait)" -eq 0 ] || fail pin_wait
    n=$(cut -d' ' -f1 "$PIN_FAILURES" 2>/dev/null)
    ( umask 077; echo "$((${n:-0} + 1)) $(boot_id) $(uptime_s)" > "$PIN_FAILURES" ) \
        || fail pin_failed
}

cmd_check_pin() {
    local pin salt hash
    pin_set || ok
    start_pin_attempt
    pin=$(printf '%s' "$1" | base64 -d 2>/dev/null)
    read -r salt hash < "$PIN_FILE"
    [ "$(hash_of "$salt$pin")" = "$hash" ] || fail wrong_pin
    rm -f "$PIN_FAILURES"
    ok
}

cmd_reset_pin() {
    local phrase
    # In panic mode this would be a way around the three attempts.
    locked_state && fail hostile_active
    pin_set || ok
    start_pin_attempt
    # Compared here: the engine's validator counts mistakes towards the permanent lock.
    phrase=$(printf '%s' "$1" | base64 -d 2>/dev/null)
    [ "$(echo -n "$phrase" | sha512sum | cut -d' ' -f1)" = "$(cat "$PHRASE_FILE")" ] \
        || fail invalid_phrase
    rm -rf "$PIN_DIR"
    ok
}

cmd_clear_pin() {
    rm -rf "$PIN_DIR"
    ok
}

age_of() {
    local since
    since=$(stat -c %Y "$1" 2>/dev/null) || { echo none; return; }
    echo "$(($(date +%s) - since))s"
}

cmd_diagnose() {
    local text
    # No phrase, hash, account or serial number here: the person may paste it anywhere.
    text=$(
        cmd_status
        echo "android $(getprop ro.build.version.release), $(magisk -c 2>/dev/null)"
        echo "module $(sed -n 's/^version=//p' "${MODULE_DIR}/module.prop" 2>/dev/null)"
        echo "uptime $(cut -d. -f1 /proc/uptime)s"
        echo "locks adb=$(age_of "${DATA_DIR}/.adb_lock") usb=$(age_of "${DATA_DIR}/.usb_lock")"
        echo "alert reason: $(cat "${DATA_DIR}/.alert_reason" 2>/dev/null), sim: $(getprop gsm.sim.state)"
        echo "last boot anomaly ($(age_of "${DATA_DIR}/boot_anomaly.log") ago): $(cat "${DATA_DIR}/boot_anomaly.log" 2>/dev/null)"
        echo "screen: $(dumpsys power 2>/dev/null | grep -m1 'Display Power')"
        echo "lock: $(dumpsys window 2>/dev/null | grep -oE '(mDreamingLockscreen|mShowingLockscreen|mInputRestricted|mIsShowing)=[a-z]+' | tr '\n' ' ')"
        echo "adb_neutralizer fixed=$(grep -c 'adbd\$/ {print' "$(engine_root)/common/adb_neutralizer.sh" 2>/dev/null)"
        echo "airplane now=$(settings get global airplane_mode_on 2>/dev/null) before panic=$(cat "${DATA_DIR}/.airplane_before" 2>/dev/null)"
        echo "last panic: $(tail -n 1 "${DATA_DIR}/hostile_activations.log" 2>/dev/null), now $(date +%s)"
        echo "state file: $(wc -c < "${DATA_DIR}/state.db" 2>/dev/null) bytes, witness $(age_of "${DATA_DIR}/.panic")"
        echo "last eviction: $(tail -n 2 "${DATA_DIR}/eviction.log" 2>/dev/null | tr '\n' ' ')"
        echo "usb: controller=[$(cat /config/usb_gadget/g1/UDC 2>/dev/null)] config=$(getprop sys.usb.config) svc applet=$(busybox --list 2>/dev/null | grep -cx svc)"
        echo "-- trace"
        tail -n 40 "${DATA_DIR}/trace.log" 2>/dev/null
        echo "boot reasons: $(getprop persist.sys.boot.reason.history | tr '\n' ' ')"
        echo "-- state changes"
        logcat -d -s CUSTOS 2>/dev/null | grep -E 'State |Airplane mode|phrase valid|BOOT ANOMALY' | tail -n 15
        echo "-- processes"
        ps -A -o pid,args 2>/dev/null | grep -E 'custos(-app)?/(common|service)' | grep -v grep
        echo "-- log"
        logcat -d -s CUSTOS 2>/dev/null | tail -n 80
    )
    printf '{"ok":true,"text":"%s"}\n' "$(printf '%s' "$text" | base64 | tr -d '\n')"
}

case "$1" in
    diagnose)   cmd_diagnose ;;
    status)     cmd_status ;;
    setup)      cmd_setup "$2" ;;
    takeover)   cmd_takeover "$2" ;;
    handback)   cmd_handback ;;
    remove-module) cmd_remove_module ;;
    panic)      cmd_panic ;;
    panic-test) cmd_panic_test ;;
    rescue)     cmd_rescue "$2" ;;
    settings)   cmd_settings ;;
    set)        cmd_set "$2" "$3" ;;
    set-phrase) cmd_set_phrase "$2" ;;
    recover)    cmd_recover "$2" ;;
    remove)     cmd_remove ;;
    set-pin)    cmd_set_pin "$2" ;;
    check-pin)  cmd_check_pin "$2" ;;
    clear-pin)  cmd_clear_pin ;;
    seen-missed) rm -f "${DATA_DIR}/.boots_missed"; ok ;;
    reset-pin)  cmd_reset_pin "$2" ;;
    *)          fail unknown_command ;;
esac
