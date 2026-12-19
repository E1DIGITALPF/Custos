#!/system/bin/sh
##########################################################################################
#
# Custos Anti-Forensic Defense Module
# WebUI Backend
#
# Thin, GUI-facing command dispatcher used by webroot/index.html through the root
# manager's WebUI bridge (KernelSU / APatch natively; Magisk via MMRL or KsuWebUI).
# It only reads state and flips simple, reversible settings — it never prints the
# recovery phrase, and secrets are passed in base64 to avoid shell-metachar issues.
#
# Usage:
#   webui_backend.sh status                 -> one line of JSON
#   webui_backend.sh set-phrase <base64>    -> set recovery phrase (decoded from b64)
#   webui_backend.sh recover <base64>       -> validate phrase and, if ok, exit hostile
#   webui_backend.sh set-panic <on|off>     -> toggle BFU panic-reboot flag
#   webui_backend.sh toggle-trigger <name> <on|off>
#
##########################################################################################

MODDIR="${0%/*}/.."
. "${MODDIR}/common/functions.sh"

TRIGGER_CONF="${DATA_DIR}/triggers.conf"
PANIC_FLAG="${DATA_DIR}/panic_reboot.enabled"
PHRASE_HASH_FILE="${DATA_DIR}/recovery_phrase.enc"

# Default (shipped) phrase hash — used to warn when the user never changed it.
DEFAULT_PHRASE_HASH="$(printf '%s' 'custos_recovery_2025' | sha512sum | cut -d' ' -f1)"

# Curated triggers shown in the GUI, with the severity "on" should restore.
# Format: "trigger_name on_severity"
CURATED_TRIGGERS="volume_down enabled
lockscreen_fail enabled
sim_removed alert
screen_off_usb alert"

# --- helpers ---------------------------------------------------------------

json_bool() { [ "$1" = "1" ] && echo true || echo false; }

trigger_on() {
    # on = line exists and its last field is not "disabled"
    local name="$1" line last
    line=$(grep "^${name}:" "$TRIGGER_CONF" 2>/dev/null | head -1)
    [ -z "$line" ] && { echo 0; return; }
    last=${line##*:}
    [ "$last" = "disabled" ] && echo 0 || echo 1
}

set_trigger() {
    # set_trigger <name> <new_last_field>
    local name="$1" state="$2" tmp
    [ -f "$TRIGGER_CONF" ] || return 1
    tmp="${TRIGGER_CONF}.tmp.$$"
    awk -F: -v t="$name" -v s="$state" 'BEGIN{OFS=":"}
        /^#/ {print; next}
        $1==t {$NF=s; print; next}
        {print}' "$TRIGGER_CONF" > "$tmp" 2>/dev/null && {
        chmod 600 "$tmp" 2>/dev/null
        mv "$tmp" "$TRIGGER_CONF" 2>/dev/null
    }
}

default_severity_for() {
    local name="$1" row
    printf '%s\n' "$CURATED_TRIGGERS" | while read -r row; do
        set -- $row
        [ "$1" = "$name" ] && { echo "$2"; return; }
    done
}

# --- commands --------------------------------------------------------------

cmd_status() {
    local state phrase_set phrase_default panic adbd usb_charge
    state=$(get_current_state)
    [ -f "$PHRASE_HASH_FILE" ] && phrase_set=1 || phrase_set=0
    phrase_default=0
    if [ -f "$PHRASE_HASH_FILE" ] && \
       [ "$(cat "$PHRASE_HASH_FILE" 2>/dev/null)" = "$DEFAULT_PHRASE_HASH" ]; then
        phrase_default=1
    fi
    [ -f "$PANIC_FLAG" ] && panic=1 || panic=0
    pgrep -x adbd >/dev/null 2>&1 && adbd=1 || adbd=0
    case "$(getprop sys.usb.config)" in
        charging|"") usb_charge=1 ;;
        *) usb_charge=0 ;;
    esac

    printf '{'
    printf '"state":"%s",' "${state:-UNKNOWN}"
    printf '"phrase_set":%s,' "$(json_bool "$phrase_set")"
    printf '"phrase_default":%s,' "$(json_bool "$phrase_default")"
    printf '"panic_reboot":%s,' "$(json_bool "$panic")"
    printf '"adbd_running":%s,' "$(json_bool "$adbd")"
    printf '"usb_charge_only":%s,' "$(json_bool "$usb_charge")"
    printf '"triggers":{'
    printf '"volume_down":%s,' "$(json_bool "$(trigger_on volume_down)")"
    printf '"lockscreen_fail":%s,' "$(json_bool "$(trigger_on lockscreen_fail)")"
    printf '"sim_removed":%s,' "$(json_bool "$(trigger_on sim_removed)")"
    printf '"screen_off_usb":%s' "$(json_bool "$(trigger_on screen_off_usb)")"
    printf '}}'
}

cmd_set_phrase() {
    local phrase
    phrase=$(printf '%s' "$1" | base64 -d 2>/dev/null)
    if [ -z "$phrase" ] || [ "${#phrase}" -lt 6 ]; then
        echo '{"ok":false,"error":"phrase_too_short"}'
        return 1
    fi
    sh "${MODDIR}/common/recovery_validator.sh" set "$phrase" >/dev/null 2>&1
    if [ -f "$PHRASE_HASH_FILE" ] && \
       [ "$(cat "$PHRASE_HASH_FILE" 2>/dev/null)" != "$DEFAULT_PHRASE_HASH" ]; then
        echo '{"ok":true}'
    else
        echo '{"ok":false,"error":"set_failed"}'
    fi
}

cmd_recover() {
    local phrase result
    phrase=$(printf '%s' "$1" | base64 -d 2>/dev/null)
    result=$(sh "${MODDIR}/common/recovery_validator.sh" validate "$phrase" 2>/dev/null)
    case "$result" in
        OK*|VALID*|SUCCESS*)
            echo '{"ok":true}' ;;
        LOCKED*)
            echo "{\"ok\":false,\"error\":\"locked_out\"}" ;;
        *)
            echo '{"ok":false,"error":"invalid_phrase"}' ;;
    esac
}

cmd_set_panic() {
    case "$1" in
        on)  : > "$PANIC_FLAG"; chmod 600 "$PANIC_FLAG" 2>/dev/null; echo '{"ok":true,"panic_reboot":true}' ;;
        off) rm -f "$PANIC_FLAG" 2>/dev/null; echo '{"ok":true,"panic_reboot":false}' ;;
        *)   echo '{"ok":false,"error":"bad_arg"}' ;;
    esac
}

cmd_toggle_trigger() {
    local name="$1" onoff="$2" sev
    case "$onoff" in
        on)
            sev=$(default_severity_for "$name")
            [ -z "$sev" ] && sev="enabled"
            set_trigger "$name" "$sev" ;;
        off)
            set_trigger "$name" "disabled" ;;
        *)
            echo '{"ok":false,"error":"bad_arg"}'; return 1 ;;
    esac
    echo "{\"ok\":true,\"trigger\":\"${name}\",\"on\":$(json_bool "$(trigger_on "$name")")}"
}

case "$1" in
    status)          cmd_status ;;
    set-phrase)      cmd_set_phrase "$2" ;;
    recover)         cmd_recover "$2" ;;
    set-panic)       cmd_set_panic "$2" ;;
    toggle-trigger)  cmd_toggle_trigger "$2" "$3" ;;
    *)               echo '{"ok":false,"error":"unknown_command"}'; exit 1 ;;
esac
