#!/system/bin/sh
##########################################################################################
#
# Custos Anti-Forensic Defense Module
# Action Script (the single "Action" button in Magisk 27+, KernelSU, APatch)
#
# Magisk cannot render a module WebUI on its own, so this button prints a quick
# human-readable status and tells the user how to open the full control panel.
# It is read-only and makes no changes.
#
##########################################################################################

MODDIR="${0%/*}"
DATA_DIR="/data/adb/custos"
STATE_FILE="${DATA_DIR}/state.db"
PANIC_FLAG="${DATA_DIR}/panic_reboot.enabled"
PHRASE_HASH_FILE="${DATA_DIR}/recovery_phrase.enc"

DEFAULT_PHRASE_HASH="$(printf '%s' 'custos_recovery_2025' | sha512sum | cut -d' ' -f1)"

state=$(cut -d: -f1 "$STATE_FILE" 2>/dev/null)
[ -z "$state" ] && state="UNKNOWN"

if [ ! -f "$PHRASE_HASH_FILE" ]; then
    phrase="NOT SET"
elif [ "$(cat "$PHRASE_HASH_FILE" 2>/dev/null)" = "$DEFAULT_PHRASE_HASH" ]; then
    phrase="DEFAULT  <-- change this!"
else
    phrase="set"
fi

[ -f "$PANIC_FLAG" ] && panic="ON" || panic="off"
pgrep -x adbd >/dev/null 2>&1 && adb="running" || adb="neutralized"

echo "╔══════════════════════════╗"
echo "║     CUSTOS - Status      ║"
echo "╚══════════════════════════╝"
echo " Mode      : $state"
echo " Phrase    : $phrase"
echo " Panic BFU : $panic"
echo " ADB       : $adb"
echo "──────────────────────────"
echo " Full control panel"
echo " (phrase, triggers, panic):"
echo "  - KernelSU/APatch: the"
echo "    WebUI opens right here."
echo "  - Magisk: open Custos in"
echo "    the MMRL app."
if [ "$phrase" != "set" ]; then
    echo "──────────────────────────"
    echo " ! Set your OWN phrase"
    echo "   before relying on"
    echo "   hostile mode - it is"
    echo "   the only way out."
fi
echo "──────────────────────────"
