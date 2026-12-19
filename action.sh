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

echo "=================================================="
echo "  CUSTOS — Anti-Forensic Defense"
echo "=================================================="
echo "  Mode             : $state"
echo "  Recovery phrase  : $phrase"
echo "  Panic reboot(BFU): $panic"
echo "  ADB              : $adb"
echo "--------------------------------------------------"
echo "  Full control panel (set phrase, triggers, panic):"
echo "   - KernelSU / APatch: open Custos' WebUI here."
echo "   - Magisk: install the 'MMRL' app (or KsuWebUI)"
echo "     and open Custos from there."
echo "--------------------------------------------------"
if [ "$phrase" != "set" ]; then
    echo "  WARNING: set your own recovery phrase before you"
    echo "  rely on hostile mode — it is the only way out."
fi
echo "=================================================="
