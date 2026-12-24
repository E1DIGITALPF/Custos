#!/usr/bin/env bash
#
# Exercises app_ctl.sh and the real engine scripts end to end in a throwaway root file
# system (own PID and mount namespaces), with the Android commands stubbed out.
# Needs root, a static busybox (Debian/Ubuntu: busybox-static), pgrep and pkill.
set -euo pipefail

APP="$(cd "$(dirname "$0")/../.." && pwd)"
if [ "${1:-}" != inside ]; then
    "$APP/tool/pack_engine.sh" >/dev/null
    exec unshare --pid --mount --uts --fork "$0" inside
fi

R="$(mktemp -d)"
mount -t tmpfs tmpfs "$R"
mkdir -p "$R"/{bin,system/bin,proc,dev,tmp,data/adb/magisk,data/app,data/local/tmp,data/misc/adb,data/misc_ce/0,stub}
mount -t proc -o ro proc "$R/proc"
mknod -m 666 "$R/dev/null" c 1 3
cp "$(command -v busybox)" "$R/data/adb/magisk/busybox"
ln -s /data/adb/magisk/busybox "$R/bin/sh"
ln -s /data/adb/magisk/busybox "$R/system/bin/sh"
for tool in pgrep pkill; do
    cp "$(command -v $tool)" "$R/stub/$tool"
    ldd "$(command -v $tool)" | grep -o '/[^ ]*' | while read -r lib; do
        mkdir -p "$R${lib%/*}"; cp -L "$lib" "$R$lib"
    done
done

# Android stand-ins: every call is recorded in /tmp/calls.
for c in input cmd am svc pm start stop setprop resetprop dumpsys logcat vdc chattr swapoff swapon reboot; do
    printf '#!/bin/sh\necho "%s $*" >> /tmp/calls\n' "$c" > "$R/stub/$c"
done
printf '#!/bin/sh\necho "$*" >> /tmp/log\n' > "$R/stub/log"
printf '#!/bin/sh\n[ "$1" = sys.boot_completed ] && echo 1\ncat "/tmp/prop.$1" 2>/dev/null\nexit 0\n' > "$R/stub/getprop"
printf '#!/bin/sh\necho "settings $*" >> /tmp/calls\nexit 0\n' > "$R/stub/settings"
printf '#!/bin/sh\nexec sleep 1000\n' > "$R/stub/getevent"
chmod 755 "$R"/stub/*

cp -r "$APP/assets/engine/." "$R/data/app/"
tar -tf "$R/data/app/engine.tar" >/dev/null

IN="chroot $R /data/adb/magisk/busybox env -i PATH=/stub:/bin"
ctl() { $IN /data/adb/magisk/busybox sh /data/app/app_ctl.sh "$@" || true; }
in_sh() { $IN /data/adb/magisk/busybox sh -c "$1"; }
b64() { printf '%s' "$1" | base64 -w0; }
count() { { $IN pgrep -f "$1" || true; } | wc -l; } # not through sh -c: it would match itself
stop_all() { in_sh 'pkill -9 -f /data/adb/' || true; sleep 0.3; }

PASS=0; FAILED=0
check() { # check <name> <expected substring> <actual>
    case "$3" in
        *"$2"*) PASS=$((PASS + 1)); echo "ok   $1" ;;
        *) FAILED=$((FAILED + 1)); echo "FAIL $1: expected '$2', got '$3'" ;;
    esac
}

A=/data/adb/custos-app
M=/data/adb/modules/custos
PH="$(b64 'mi frase ñ $(id) "x"')"

# --- no module ---
S="$(ctl status)"
check "fresh phone has no engine" '"engine":"none"' "$S"
check "status is valid JSON" valid "$(printf '%s' "$S" | python3 -Ic 'import json,sys; json.load(sys.stdin); print("valid")' 2>&1 || true)"
check "panic without engine" no_engine "$(ctl panic)"
check "setup without phrase" phrase_required "$(ctl setup)"
check "setup with short phrase" phrase_rejected "$(ctl setup "$(b64 abc)")"
check "nothing half-installed" 0 "$(in_sh "ls -d $A $A.new /data/adb/service.d 2>/dev/null | wc -l")"
check "setup" '"ok":true' "$(ctl setup "$PH")"
sleep 1.5
S="$(ctl status)"
check "app engine owns boot" '"engine":"app"' "$S"
check "app engine running" '"app_running":true' "$S"
check "adb monitor survives its own start" '"adb_running":true' "$S"
check "usb monitor running" '"usb_running":true' "$S"
check "service loops survive" 1 "$([ "$(count "$A/service.sh")" -ge 4 ] && echo 1)"
check "status reports the engine id" "$(cat "$APP/assets/engine/engine.id")" "$S"

# --- panic and recovery ---
check "panic" '"ok":true' "$(ctl panic)"
sleep 3
check "state is hostile" '"state":"HOSTILE"' "$(ctl status)"
check "airplane mode asked for" "airplane-mode enable" "$(cat "$R/tmp/calls")"
check "enforcement loop alive" 1 "$([ "$(count 'hostile_mode.sh activate')" -ge 1 ] && echo 1)"
check "monitors survive panic" '"adb_running":true' "$(ctl status)"
check "no phrase change while hostile" hostile_active "$(ctl set-phrase "$(b64 'otra frase')")"
check "no removal while hostile" hostile_active "$(ctl remove)"
check "wrong phrase" invalid_phrase "$(ctl recover "$(b64 'no es esta')")"
check "failure counted" '"failures":1' "$(ctl status)"
check "right phrase" '"ok":true' "$(ctl recover "$PH")"
S="$(ctl status)"
check "back to normal" '"state":"NORMAL"' "$S"
check "failure counter cleared" '"failures":0' "$S"
sleep 2
check "enforcement loop ended" 0 "$(count 'hostile_mode.sh activate')"
check "change phrase" '"ok":true' "$(ctl set-phrase "$(b64 'segunda frase')")"

D="$(ctl diagnose | python3 -Ic 'import json,sys,base64; print(base64.b64decode(json.load(sys.stdin)["text"]).decode())')"
check "diagnose lists the monitors" "adb_neutralizer.sh monitor" "$D"
check "diagnose sees the fix" "fixed=1" "$D"
check "diagnose hides the phrase hash" clean "$(grep -qF "$(cat "$R/data/adb/custos/recovery_phrase.enc")" <<<"$D" || echo clean)"

# --- PIN of the app ---
CE="$R/data/misc_ce/0/custos"
P2="$(b64 'segunda frase')"
ago() { awk -v s="$1" '{print $1, $2, $3 - s}' "$CE/app_pin_failures" > "$R/tmp/f"; cat "$R/tmp/f" > "$CE/app_pin_failures"; }
check "no PIN by default" '"pin_set":false' "$(ctl status)"
check "a PIN needs 4 digits" bad_arg "$(ctl set-pin "$(b64 123)")"
check "a PIN is only digits" bad_arg "$(ctl set-pin "$(b64 '12a4')")"
check "set the PIN" '"ok":true' "$(ctl set-pin "$(b64 0123)")"
check "status knows the PIN" '"pin_set":true,"pin_wait":0' "$(ctl status)"
check "PIN file is private" "700 600" "$(stat -c %a "$CE") $(stat -c %a "$CE/app_pin")"
check "PIN is not stored" clean "$(grep -q '0123$' "$CE/app_pin" || echo clean)"
check "right PIN" '"ok":true' "$(ctl check-pin "$(b64 0123)")"
check "wrong PIN" wrong_pin "$(ctl check-pin "$(b64 123)")"
check "empty PIN" wrong_pin "$(ctl check-pin)"
check "a wrong phrase does not reset it" invalid_phrase "$(ctl reset-pin "$(b64 'no es esta')")"
check "the third mistake makes it wait" pin_wait "$(ctl check-pin "$(b64 0123)")"
check "the phrase waits too" pin_wait "$(ctl reset-pin "$P2")"
S="$(ctl status)"
check "PIN mistakes never count for the lockdown" '"failures":0' "$S"
check "nor change the state" '"state":"NORMAL"' "$S"
echo "3 another-boot 0" > "$CE/app_pin_failures"
check "a restart does not shorten the wait" "$(awk '{print ($1 < 30) ? "pin_wait" : "\"ok\":true"}' /proc/uptime)" "$(ctl check-pin "$(b64 0123)")"
echo "3 $(cat /proc/sys/kernel/random/boot_id) $(cut -d. -f1 /proc/uptime)" > "$CE/app_pin_failures"
ago 31
check "the wait ends" '"pin_wait":0' "$(ctl status)"
check "the next mistake" wrong_pin "$(ctl check-pin "$(b64 9999)")"
ago 31
check "waits longer" pin_wait "$(ctl check-pin "$(b64 0123)")"
ago 31
check "right PIN after the wait" '"ok":true' "$(ctl check-pin "$(b64 0123)")"
check "forgets the mistakes" gone "$([ -e "$CE/app_pin_failures" ] || echo gone)"
check "panic does not ask for the PIN" '"ok":true' "$(ctl panic)"
sleep 1
check "no phrase guessing through the PIN in a panic" hostile_active "$(ctl reset-pin "$P2")"
check "nor a new PIN" hostile_active "$(ctl set-pin "$(b64 5555)")"
check "recovery does not ask for the PIN" '"ok":true' "$(ctl recover "$P2")"
check "the PIN outlives a panic" '"pin_set":true' "$(ctl status)"
mv "$R/data/adb/custos/recovery_phrase.enc" "$R/tmp/phrase"
check "no phrase, no PIN" '"pin_set":false' "$(ctl status)"
mv "$R/tmp/phrase" "$R/data/adb/custos/recovery_phrase.enc"
check "the phrase resets it" '"ok":true' "$(ctl reset-pin "$P2")"
check "PIN gone" '"pin_set":false' "$(ctl status)"
ctl set-pin "$(b64 0123)" >/dev/null
check "switch it off" '"ok":true' "$(ctl clear-pin)"
check "PIN gone again" '"pin_set":false' "$(ctl status)"
ctl set-pin "$(b64 0123)" >/dev/null

# --- lockdown never hangs the app ---
ctl panic >/dev/null; sleep 1
ctl recover "$(b64 'mal uno..')" >/dev/null; ctl recover "$(b64 'mal dos..')" >/dev/null
check "third failure reports lockdown" lockdown "$(ctl recover "$(b64 'mal tres.')")"
check "recover refused in lockdown" lockdown "$(ctl recover "$PH")"

# --- living with the module ---
stop_all
in_sh "rm -rf /data/adb/custos $A /data/adb/service.d /data/adb/post-fs-data.d; mkdir -p $M /data/adb/custos"
tar -C "$R$M" -xf "$APP/assets/engine/engine.tar"
in_sh "setsid sh $M/service.sh </dev/null >/dev/null 2>&1 &"
sleep 1
check "active module is the engine" '"engine":"module"' "$(ctl status)"
check "setup refused next to module" module_active "$(ctl setup "$PH")"
check "phrase through module" '"ok":true' "$(ctl set-phrase "$PH")"
check "panic through module" '"ok":true' "$(ctl panic)"
sleep 1
check "recover through module" '"ok":true' "$(ctl recover "$PH")"
check "takeover" '"ok":true' "$(ctl takeover)"
S="$(ctl status)"
check "takeover does not start a second engine" '"app_running":false' "$S"
check "module still running until reboot" '"module_running":true' "$S"
boot() { stop_all; for h in post-fs-data.d service.d; do in_sh "setsid sh /data/adb/$h/custos-app.sh </dev/null >/dev/null 2>&1 &"; [ "$h" = service.d ] || sleep 1; done; sleep 1.5; }
boot
S="$(ctl status)"
check "after reboot the app engine runs" '"app_running":true' "$S"
check "after reboot the module does not" '"module_running":false' "$S"
in_sh "rm $M/disable"
boot
check "hook yields if the module is enabled again" '"app_running":false' "$(ctl status)"
in_sh "touch $M/disable"; boot
check "handback" '"ok":true' "$(ctl handback)"
check "module enabled again" '"engine":"module"' "$(ctl status)"
in_sh "touch $M/disable"; stop_all
check "setup next to disabled module" '"ok":true' "$(ctl setup)"
sleep 1
check "remove" '"ok":true' "$(ctl remove)"
check "the PIN goes with the engine" gone "$([ -e "$CE" ] || echo gone)"
check "nothing left behind" 0 "$(in_sh "ls $A /data/adb/*.d 2>/dev/null | grep -c custos-app" || true)"
check "nothing left running" 0 "$(count "$A/")"

# --- deleting the module ---
# Same order as Magisk at boot: general post-fs-data scripts, then modules marked for
# removal (running their uninstall.sh), then the service scripts.
boot_removing() {
    stop_all
    in_sh "sh /data/adb/post-fs-data.d/custos-app.sh </dev/null >/dev/null 2>&1"
    in_sh "[ -f $M/uninstall.sh ] && sh $M/uninstall.sh </dev/null >/dev/null 2>&1; rm -rf $M" || true
    in_sh "setsid sh /data/adb/service.d/custos-app.sh </dev/null >/dev/null 2>&1 &"
    sleep 1.5
}
add_module() {
    in_sh "rm -rf $M; mkdir -p $M"
    tar -C "$R$M" -xf "$APP/assets/engine/engine.tar"
    cp "$APP/test/engine/old_module_uninstall.sh" "$R$M/uninstall.sh"
}
for how in app magisk; do
    stop_all
    in_sh "rm -rf $A /data/adb/custos"
    add_module
    check "[$how] takeover" '"ok":true' "$(ctl takeover "$PH")"
    in_sh "setsid sh $M/service.sh </dev/null >/dev/null 2>&1 &"; sleep 1
    check "[$how] module cannot go while it runs" module_active "$(ctl remove-module)"
    boot
    if [ $how = app ]; then check "[$how] delete module" '"ok":true' "$(ctl remove-module)"
    else in_sh "touch $M/remove"; fi
    boot_removing
    S="$(ctl status)"
    check "[$how] module gone" '"module_installed":false' "$S"
    check "[$how] app engine running" '"app_running":true' "$S"
    check "[$how] usb and adb running" '"usb_running":true,"adb_running":true' "$S"
    check "[$how] phrase kept" '"phrase_ready":true' "$S"
    check "[$how] state kept" '"state":"NORMAL"' "$S"
    ctl panic >/dev/null; sleep 1
    check "[$how] same phrase leaves panic" '"ok":true' "$(ctl recover "$PH")"
done

# --- a phone that never had the module, across a reboot ---
stop_all
in_sh "rm -rf $M $A /data/adb/custos /data/adb/modules /data/adb/service.d /data/adb/post-fs-data.d"
check "clean setup" '"ok":true' "$(ctl setup "$PH")"
boot
S="$(ctl status)"
check "clean setup survives a reboot" '"engine":"app","state":"NORMAL"' "$S"
check "clean setup runs everything" '"triggers_running":true,"usb_running":true,"adb_running":true,"phrase_ready":true' "$S"

# --- the phrase can be typed in hostile mode ---
stop_all
in_sh "rm -rf $M"
ctl setup >/dev/null
sed -i 's/^UNLOCK_GRACE=.*/UNLOCK_GRACE=6/' "$R$A/common/functions.sh"
printf '#!/bin/sh\ncat "/tmp/dumpsys.$1" 2>/dev/null\nexit 0\n' > "$R/stub/dumpsys"
echo 'Display Power: state=ON' > "$R/tmp/dumpsys.power"
echo 'mInputRestricted=true' > "$R/tmp/dumpsys.window"
presses() { grep -c 'input keyevent' "$R/tmp/calls" || true; }
ctl panic >/dev/null; sleep 4
check "panic locks with the sleep key" "input keyevent 223" "$(cat "$R/tmp/calls")"
check "PIN screen is left alone" "$(presses)" "$(sleep 3; presses)"
echo 'mInputRestricted=false' > "$R/tmp/dumpsys.window"
check "no lock right after unlocking" "$(presses)" "$(sleep 3; presses)"
N="$(presses)"; sleep 6
check "locks again after the grace period" more "$([ "$(presses)" -gt "$N" ] && echo more)"
check "recover after unlocking" '"ok":true' "$(ctl recover "$PH")"

sed -i 's/^TEST_SECONDS=.*/TEST_SECONDS=6/' "$R/data/app/app_ctl.sh"
check "panic test" '"ok":true' "$(ctl panic-test)"
sleep 2; check "panic test is real" '"state":"HOSTILE"' "$(ctl status)"
sleep 8; check "panic test ends by itself" '"state":"NORMAL"' "$(ctl status)"
sleep 2; check "its enforcement loop ended" 0 "$(count 'hostile_mode.sh activate')"

# --- settings ---
C="$R/data/adb/custos"
S="$(ctl settings)"
check "settings are valid JSON" valid "$(printf '%s' "$S" | python3 -Ic 'import json,sys; d=json.load(sys.stdin); assert d["ok"] and d["triggers"]["volume_down"] and not d["panic_reboot"]; print("valid")' 2>&1 || true)"
check "unknown setting refused" bad_arg "$(ctl set lockscreen_fail off)"
# Five real key presses through the monitor, as getevent prints them.
printf '#!/bin/sh\n[ "$1" = -pl ] && { echo KEY; exit; }\nfor i in 1 2 3 4 5; do echo "EV_KEY KEY_VOLUMEDOWN DOWN"; done\nexec sleep 1000\n' > "$R/stub/getevent"
mkdir -p "$R/dev/input"; [ -e "$R/dev/input/event0" ] || mknod "$R/dev/input/event0" c 1 3
press() { in_sh "setsid sh $A/common/hostile_mode.sh monitor </dev/null >/dev/null 2>&1 &"; sleep 2; }
check "volume off" '"ok":true' "$(ctl set volume_down off)"
check "volume off is stored" '"volume_down":false' "$(ctl settings)"
stop_all; press
check "volume off: presses do nothing" '"state":"NORMAL"' "$(ctl status)"
check "volume on" '"ok":true' "$(ctl set volume_down on)"
stop_all; press
check "volume on: presses start panic" '"state":"HOSTILE"' "$(ctl status)"
check "no settings change while hostile" hostile_active "$(ctl set volume_down off)"
check "recover after volume panic" '"ok":true' "$(ctl recover "$PH")"
printf '#!/bin/sh\nexec sleep 1000\n' > "$R/stub/getevent"
check "sim off" '"ok":true' "$(ctl set sim_removed off)"
in_sh "sh $A/common/hostile_mode.sh handle_sim_trigger" || true
check "sim off: removal does nothing" '"state":"NORMAL"' "$(ctl status)"
check "sim on" '"ok":true' "$(ctl set sim_removed on)"
check "sim on keeps the alert level" 'sim_removed:alert' "$(cat "$C/triggers.conf")"

# BusyBox has its own svc applet, so here the engine falls through to setprop.
reboots() { grep -cE '^(svc power|setprop sys.powerctl) reboot' "$R/tmp/calls" || true; }
check "restart on panic" '"ok":true' "$(ctl set panic_reboot on)"
N="$(reboots)"
check "panic test with restart on" '"ok":true' "$(ctl panic-test)"
sleep 3; check "panic test does not restart" "same" "$([ "$(reboots)" = "$N" ] && echo same)"
check "recover from the test" '"ok":true' "$(ctl recover "$PH")"
check "real panic" '"ok":true' "$(ctl panic)"
sleep 3; check "real panic restarts" more "$([ "$(reboots)" -gt "$N" ] && echo more)"
sleep 5; check "an old test never ends a real panic" '"state":"HOSTILE"' "$(ctl status)"
check "recover from the real panic" '"ok":true' "$(ctl recover "$PH")"
sed -i 's/panic_test_running/gone/' "$R$A/common/key_eviction.sh"
check "test refused on an old engine" engine_outdated "$(ctl panic-test)"
check "restart off" '"ok":true' "$(ctl set panic_reboot off)"

# --- connections come back after a panic that restarted the phone ---
# Stateful airplane mode, and a slow USB step, so a pass of the enforcement loop that began
# before the recovery ends after it.
printf '#!/bin/sh\necho "cmd $*" >> /tmp/calls\ncase "$*" in *"airplane-mode enable") echo 1 > /tmp/airplane ;; *"airplane-mode disable") echo 0 > /tmp/airplane ;; esac\n' > "$R/stub/cmd"
cat > "$R/stub/settings" <<'STUB'
#!/bin/sh
echo "settings $*" >> /tmp/calls
case "$*" in
    "get global airplane_mode_on")
        # As on a phone: the settings service may not write to a file in /data/adb
        case "$(readlink /proc/$$/fd/1)" in /data/adb/*) echo "Failed transaction"; exit 1 ;; esac
        cat /tmp/airplane ;;
    "put global airplane_mode_on "*) echo "$4" > /tmp/airplane ;;
esac
exit 0
STUB
airplane() { cat "$R/tmp/airplane"; }
panic_and_restart() { # panic_and_restart <airplane mode before the panic>
    stop_all
    in_sh "rm -rf $A /data/adb/custos"
    echo "$1" > "$R/tmp/airplane"
    ctl setup "$PH" >/dev/null
    ctl panic >/dev/null; sleep 2
    sed -i 's/^enforce_charge_only() {/&\n    [ -e \/tmp\/slow ] \&\& sleep 3/' "$R$A/common/usb_defense.sh"
    touch "$R/tmp/slow"
    boot; sleep 1
}
panic_and_restart 0
check "airplane mode stays on until the phrase" "1 HOSTILE" "$(airplane) $(cut -d: -f1 "$R/data/adb/custos/state.db")"
check "recover after the restart" '"ok":true' "$(ctl recover "$PH")"
sleep 6
check "airplane mode is off again" 0 "$(airplane)"
panic_and_restart 1
check "recover with airplane mode on before" '"ok":true' "$(ctl recover "$PH")"
sleep 6
check "airplane mode from before the panic is kept" 1 "$(airplane)"
printf 0x10 > "$R/tmp/prop.debug.atrace.tags.enableflags"
panic_and_restart 0
check "an odd boot does not end the panic" HOSTILE "$(cut -d: -f1 "$R/data/adb/custos/state.db")"
check "the phrase still ends it" '"ok":true' "$(ctl recover "$PH")"
sleep 6
check "airplane mode is off after an odd boot too" 0 "$(airplane)"
rm -f "$R/tmp/prop.debug.atrace.tags.enableflags"
SF="$R/data/adb/custos/state.db"
after_boot() { boot; sleep 1; echo "$(cut -d: -f1 "$SF") $(airplane)"; }
panic_and_restart 0; stop_all; : > "$SF"
check "empty state after a panic is still a panic" "HOSTILE 1" "$(after_boot)"
stop_all; : > "$SF"; rmdir "$R/data/adb/custos/.panic"
check "also without the second witness" "HOSTILE 1" "$(after_boot)"
stop_all; echo NORMAL:1 > "$SF"
check "an old state brought back is still a panic" "HOSTILE 1" "$(after_boot)"
check "the phrase ends a repaired panic" '"ok":true' "$(ctl recover "$PH")"
sleep 6
check "and brings the connections back" "NORMAL 0" "$(cut -d: -f1 "$SF") $(airplane)"
check "no witness after recovering" gone "$([ -d "$R/data/adb/custos/.panic" ] || echo gone)"
check "a normal restart stays normal" "NORMAL 0" "$(after_boot)"
stop_all; : > "$SF"; mv "$R/data/adb/custos/recovery_phrase.enc" "$R/tmp/phrase"
check "empty state without a phrase cannot lock anyone out" NORMAL "$(after_boot)"
mv "$R/tmp/phrase" "$R/data/adb/custos/recovery_phrase.enc"
: > "$SF"; check "engine update repairs an empty state" '"ok":true' "$(ctl setup)"
check "to normal" '"state":"NORMAL"' "$(ctl status)"

# The phone dies while the connections are being restored, right after a correct phrase.
panic_and_restart 0; rm -f "$R/tmp/slow"
cp "$R/stub/cmd" "$R/tmp/cmd.good"
printf '#!/bin/sh\ncase "$*" in *"airplane-mode disable") pkill -9 -f "custos-app/|app_ctl" ;; esac\n' > "$R/stub/cmd"
timeout 5 $IN /data/adb/magisk/busybox sh /data/app/app_ctl.sh recover "$PH" >/dev/null 2>&1 || true
check "cut short with airplane mode still on" "NORMAL 1" "$(cut -d: -f1 "$SF") $(airplane)"
cp "$R/tmp/cmd.good" "$R/stub/cmd"
check "the restart ends the recovery, not brings the panic back" "NORMAL 0" "$(after_boot)"
T="$(cat "$R/data/adb/custos/trace.log")"
check "the trace shows it" "phrase accepted, state saved" "$T"
check "and how it ended" "recovery finished" "$T"
check "diagnostics include the trace" "phrase accepted" "$(ctl diagnose | python3 -Ic 'import json,sys,base64; print(base64.b64decode(json.load(sys.stdin)["text"]).decode())')"
# The way out of a permanent lock that the guide gives
ctl panic >/dev/null; for i in 1 2 3; do ctl recover "$(b64 "mal $i.....")" >/dev/null; done
stop_all; boot; sleep 1
check "a permanent lock survives a restart" LOCKDOWN "$(cut -d: -f1 "$SF")"
in_sh "$(sed -n "s/^ *su -c '\(rm -rf .*state.db.*\)'$/\1/p" "$APP/assets/guide/en.md")"
check "the command in the guide ends it" "NORMAL" "$(after_boot)"
check "and a new phrase can be chosen" '"ok":true' "$(ctl setup "$PH")"
echo 0 > "$R/tmp/airplane" # step 4 of the guide: the person switches it off
# Automatic panics after a recovery never restart the phone, whatever starts them.
ctl set panic_reboot on >/dev/null; N="$(reboots)"
date -d @$(($(date +%s) - 120)) +%s > "$R/data/adb/custos/.recovered_at"
in_sh "setsid sh $A/common/hostile_mode.sh activate usb_data </dev/null >/dev/null 2>&1 &"; sleep 5
check "an automatic panic two minutes later" HOSTILE "$(cut -d: -f1 "$SF")"
check "does not restart the phone" "$N" "$(reboots)"
ctl recover "$PH" >/dev/null; ctl set panic_reboot off >/dev/null

# Seen on a phone: Android keeps linking its USB data functions, before and after the
# recovery. That must not bring the panic back (and with restart on panic, a boot loop).
rm -f "$R/tmp/slow"
# The full eviction is slow on a phone with many apps. The phrase has to stop it.
mkdir -p "$R/data/data/app/cache"
cp "$R$A/common/key_eviction.sh" "$R/tmp/eviction.good"
sed -i 's|find_during_panic /data/data/\*/cache -type f -name "\*token\*".* .. return|find_during_panic /data/data/ -maxdepth 0 -exec sleep 60 \\; \|\| return|' "$R$A/common/key_eviction.sh"
ctl panic >/dev/null; sleep 4
check "the full eviction is searching" yes "$(in_sh 'pgrep -f "^slee[p] 60" >/dev/null && echo yes')"
echo session > "$R/data/data/app/cache/my_session"
check "recover during the eviction" '"ok":true' "$(ctl recover "$PH")"
sleep 3
check "the eviction stops" gone "$(in_sh 'pgrep -f "key_eviction.sh evict-al[l]" >/dev/null || echo gone')"
check "and the trace says so" "eviction stopped by the recovery" "$(cat "$R/data/adb/custos/trace.log")"
check "without deleting anything more" session "$(cat "$R/data/data/app/cache/my_session")"
cp "$R/tmp/eviction.good" "$R$A/common/key_eviction.sh"
ctl panic >/dev/null; sleep 4; ctl recover "$PH" >/dev/null
check "an eviction left alone still deletes sessions" gone "$([ -e "$R/data/data/app/cache/my_session" ] || echo gone)"
G=/config/usb_gadget/g1/configs/b.1; mkdir -p "$R$G" "$R/sys/class/udc/musb-hdrc"
UDC="$R/config/usb_gadget/g1/UDC"; : > "$R$G/ffs.mtp"; echo musb-hdrc > "$UDC"
ctl panic >/dev/null; sleep 3
check "a panic detaches USB" none "$(cat "$UDC")"
check "and leaves the functions linked" ffs.mtp "$(ls "$R$G")"
check "recover with a USB controller" '"ok":true' "$(ctl recover "$PH")"; sleep 3
check "the recovery never binds USB: that crashed a phone" none "$(cat "$UDC")"
in_sh "sh $A/common/usb_defense.sh restore --force"
check "nor does removing the engine" none "$(cat "$UDC")"
sleep 5
check "linked functions without a controller are no attack" NORMAL "$(cut -d: -f1 "$SF")"
in_sh "setsid sh -c 'while [ -d $G ]; do : > $G/ffs.mtp; echo musb-hdrc > ${G%/configs*}/UDC; sleep 0.05; done' </dev/null >/dev/null 2>&1 &"
ctl set panic_reboot on >/dev/null; ctl panic >/dev/null; sleep 1; boot; sleep 4
N="$(reboots)"
check "still in panic after the restart" HOSTILE "$(cut -d: -f1 "$SF")"
L="$(wc -l < "$R/tmp/calls")"
check "the phrase ends it with USB busy" '"ok":true' "$(ctl recover "$PH")"
sleep 10
check "the panic does not come back" "NORMAL 0" "$(cut -d: -f1 "$SF") $(airplane)"
check "nor does the phone restart again" "$N" "$(reboots)"
check "ADB is not opened by the recovery" closed "$(tail -n "+$L" "$R/tmp/calls" | grep -qE '^start adbd|adb_enabled 1' || echo closed)"
check "a person can still panic right after" '"ok":true' "$(ctl panic)"
sleep 1; ctl recover "$PH" >/dev/null; ctl set panic_reboot off >/dev/null
rm -rf "$R/config"
rm -f "$R/tmp/slow" "$R/tmp/prop.debug.atrace.tags.enableflags"
printf '#!/bin/sh\necho "settings $*" >> /tmp/calls\nexit 0\n' > "$R/stub/settings"

# --- Android's own restrictions, and starts without Custos ---
# Stateful stand-ins: Android keeps both across a restart, whether Custos runs or not.
stop_all
cp "$R/stub/pm" "$R/tmp/pm.good"; cp "$R/stub/settings" "$R/tmp/settings.good"
printf '#!/bin/sh\necho "pm $*" >> /tmp/calls\n[ "$1" = set-user-restriction ] && echo "$3" > "/tmp/restriction.$2"\nexit 0\n' > "$R/stub/pm"
printf '#!/bin/sh\n[ "$*" = "get global boot_count" ] && cat /tmp/boot_count\nexit 0\n' > "$R/stub/settings"
set_all() { for r in no_safe_boot no_debugging_features no_usb_file_transfer no_uninstall_apps; do echo "$1" > "$R/tmp/restriction.$r"; done; }
restrictions() { echo $(cat "$R"/tmp/restriction.*); }
android_boot() { echo $(($(cat "$R/tmp/boot_count") + 1)) > "$R/tmp/boot_count"; }
missed() { ctl status | grep -o '"missed_boots":[0-9]*'; }
in_sh "rm -rf $A /data/adb/custos"; echo 40 > "$R/tmp/boot_count"
ctl setup "$PH" >/dev/null; sleep 1
set_all 1; android_boot; boot
check "restrictions of someone else are left alone" "1 1 1 1" "$(restrictions)"
set_all 0
ctl panic >/dev/null; sleep 2
check "a panic sets the restrictions" "1 1 1 1" "$(restrictions)"
set_all 0; android_boot; boot; sleep 1
check "a restart sets them again if Android lost them" "1 1 1 1" "$(restrictions)"
check "normal starts are not reported" '"missed_boots":0' "$(missed)"
ctl recover "$PH" >/dev/null; sleep 3
check "the phrase lifts them" "0 0 0 0" "$(restrictions)"
check "and forgets them" gone "$([ -e "$C/.restricted" ] || echo gone)"
ctl panic >/dev/null; sleep 2; stop_all; android_boot; android_boot; android_boot; boot; sleep 1
check "starts without Custos are counted" '"missed_boots":2' "$(missed)"
check "the panic is back after them" '"state":"HOSTILE"' "$(ctl status)"
echo 1 > "$C/.recovery_failures"; ctl recover "$(b64 'mal uno..')" >/dev/null; ctl recover "$(b64 'mal dos..')" >/dev/null; sleep 2
check "a permanent lock keeps the restrictions" "LOCKDOWN 1 1 1 1" "$(cut -d: -f1 "$SF") $(restrictions)"
in_sh "$(sed -n "s/^ *su -c '\(rm -rf .*state.db.*\)'$/\1/p" "$APP/assets/guide/en.md")"
android_boot; boot
check "the way out in the guide lifts them" "NORMAL 0 0 0 0" "$(cut -d: -f1 "$SF") $(restrictions)"
check "the count waits to be seen" '"missed_boots":2' "$(missed)"
check "seen" '"ok":true' "$(ctl seen-missed)"
check "and gone" '"missed_boots":0' "$(missed)"
ctl setup "$PH" >/dev/null
printf '#!/bin/sh\nexit 1\n' > "$R/stub/pm"
ctl panic >/dev/null; sleep 2; ctl recover "$PH" >/dev/null; sleep 3
check "what Android did not lift is remembered" kept "$([ -e "$C/.restricted" ] && echo kept)"
printf '#!/bin/sh\n[ "$1" = set-user-restriction ] && echo "$3" > "/tmp/restriction.$2"\nexit 0\n' > "$R/stub/pm"
set_all 1
check "remove the engine" '"ok":true' "$(ctl remove)"
check "that lifts it too" "0 0 0 0" "$(restrictions)"
set_all 1
in_sh "$(sed -n "s/^ *su -c '\(for r in .*custos-app\)'$/\1/p" "$APP/assets/guide/en.md")"
check "so does the rescue command in the guide" "0 0 0 0" "$(restrictions)"
cp "$R/tmp/pm.good" "$R/stub/pm"; cp "$R/tmp/settings.good" "$R/stub/settings"

# --- boot alerts ---
stop_all
in_sh "rm -rf $M"
check "setup for boot checks" '"ok":true' "$(ctl setup)"
prop() { printf '%s' "$2" > "$R/tmp/prop.$1"; }
state() { cut -d: -f1 "$R/data/adb/custos/state.db"; }
in_sh "sed -i 's/^alert_timeout:.*/alert_timeout:3/' /data/adb/custos/triggers.conf; touch /data/adb/custos/.sim_was_present"
prop debug.atrace.tags.enableflags 0
prop gsm.sim.state NOT_READY
mkdir -p "$R/sys/class/power_supply/usb"; echo 1 > "$R/sys/class/power_supply/usb/online"
boot; sleep 6
check "charger + SIM still starting is a normal boot" NORMAL "$(state)"
prop debug.atrace.tags.enableflags 0x10
echo sim_removal > "$R/data/adb/custos/.alert_reason"
boot
check "weak anomaly alerts" ALERT "$(state)"
sleep 4
check "boot alert expires, charger does not escalate it" NORMAL "$(state)"
rm -f "$R/data/adb/custos/.recovered_at" # automatic triggers rest for a minute after a recovery
prop gsm.sim.state LOADED; sleep 2.5
prop gsm.sim.state ABSENT; sleep 8
check "real SIM removal + USB still escalates" HOSTILE "$(state)"

stop_all

# --- locks left by a killed script ---
# A restart or Android can kill a script at any moment. Its lock must not stop the next one.
in_sh 'rm -rf /data/adb/custos/.*_lock*'
mkdir -p "$R$G"; : > "$R$G/ffs.mtp"
for c in svc settings; do cp "$R/stub/$c" "$R/tmp/$c.good"; printf '#!/bin/sh\nexec sleep 30\n' > "$R/stub/$c"; done
cut_short() { in_sh "setsid sh $A/common/$1 </dev/null >/dev/null 2>&1 &"; sleep 1; } # still holds its lock
cut_short "usb_defense.sh enforce"; cut_short "adb_neutralizer.sh neutralize"
check "one USB blocker at a time" refused "$(in_sh "sh $A/common/usb_defense.sh enforce && echo ran || echo refused")"
stop_all
for c in svc settings; do cp "$R/tmp/$c.good" "$R/stub/$c"; done
echo musb-hdrc > "$UDC"; : > "$R/tmp/calls"
in_sh "sh $A/common/usb_defense.sh enforce" || true
check "a killed USB blocker does not stop the next one" none "$(cat "$UDC")"
in_sh "sh $A/common/adb_neutralizer.sh neutralize" || true
check "nor does a killed ADB blocker" "stop adbd" "$(cat "$R/tmp/calls")"
check "no lock is left behind" 0 "$(in_sh 'ls -d /data/adb/custos/.*_lock* 2>/dev/null | wc -l')"
rm -rf "$R/config"

echo "$PASS passed, $FAILED failed"
[ "$FAILED" = 0 ]
