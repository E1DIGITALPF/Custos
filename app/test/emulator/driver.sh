#!/system/bin/sh
# The test itself. It runs inside the emulator, as root, once per start of Android, and does
# the next stage each time. It cannot use ADB, because Custos shuts it down, so it talks to
# run.sh through the kernel log: "ok"/"FAIL" are results, "shot" asks for a picture.

D=/data/local/e2e
PKG=io.github.e1digitalpf.custos
C=/data/adb/custos
PHRASE='frase de prueba'
PIN=1234
export PATH="$PATH:/debug_ramdisk" # as Android sets it: Magisk picks a folder of it for su

say() { echo "<3>custos-e2e: $*" > /dev/kmsg; }
ok() { say "ok   [$STAGE] $1"; }
bad() { say "FAIL [$STAGE] $1"; }
explain() { # the last words of what failed
    { head -n 3 $D/out; tail -n 2 $D/out; } | cut -c1-300 | while read -r line; do say "     $line"; done
}
within() { # within <seconds> <name> <command...>
    local left="$1" name="$2"
    shift 2
    while ! "$@" >$D/out 2>&1; do
        left=$((left - 1))
        [ "$left" -gt 0 ] || { bad "$name"; explain; return 1; }
        sleep 1
    done
    ok "$name"
}
check() { local name="$1"; shift; within 1 "$name" "$@"; }
not() { ! "$@"; }
is() { [ "$1" = "$2" ]; }
next() { echo "$1" > $D/stage; sync; }
restart() { sync; sleep 2; svc power reboot; sleep 120; }

# As the app does it: through Magisk's su, with the command on its standard input
ctl() { echo "sh $D/engine/app_ctl.sh $* </dev/null" | su --mount-master | tee $D/last; }
b64() { printf '%s' "$1" | base64 -w0; }
reply() { local want="$1"; shift; ctl "$@"; grep -qF "$want" $D/last; }
state() { [ "$(cut -d: -f1 $C/state.db)" = "$1" ]; }
running() { pgrep -f 'custos-app/common/hostile_mode.sh monitor'; }
buttons_watched() { # one getevent for each device; the volume keys are not on the first
    pgrep -f "getevent -l $(getevent -lp 2>/dev/null | awk '/add device/ {d = $4} /KEY_VOLUMEDOWN/ {print d; exit}')\$"
}
press_volume() { # on a loaded machine these can take longer than the 3 seconds a panic allows
    local try start
    for try in $(seq 10); do
        start=$(date +%s%3N)
        sh $D/volume_key.sh 5
        [ $(($(date +%s%3N) - start)) -lt 3000 ] && return 0
        sleep 5
        state HOSTILE && return 0
    done
    return 1
}
safe_mode() { [ "$(getprop ro.sys.safemode)" = 1 ]; }
restricted() {
    local r all
    all=$(dumpsys user)
    for r in no_safe_boot no_debugging_features no_usb_file_transfer no_uninstall_apps; do
        case "$all" in *"$r"*) ;; *) return 1 ;; esac
    done
    [ "$(settings get global safe_boot_disallowed)" = 1 ]
}
unrestricted() {
    case "$(dumpsys user)" in *no_safe_boot*|*no_debugging_features*|*no_usb_file_transfer*|*no_uninstall_apps*) return 1 ;; esac
    [ "$(settings get global safe_boot_disallowed)" != 1 ]
}
installed() { pm path $PKG; }
uninstall() { pm uninstall $PKG </dev/null 2>&1; }
uninstall_refused() { uninstall | tee $D/uninstall; grep -q RESTRICTED $D/uninstall && installed; }
airplane() { settings get global airplane_mode_on; [ "$(settings get global airplane_mode_on)" = "$1" ]; }

# --- the screen ---
screen() { # uiautomator itself crashes now and then
    local try
    rm -f $D/ui.xml
    for try in 1 2 3; do uiautomator dump $D/ui.xml >&2; [ -s $D/ui.xml ] && return 0; sleep 1; done
    return 1
}
texts() { tr '>' '\n' < $D/ui.xml | grep -oE '(text|content-desc)="[^"]+"' | cut -d'"' -f2 | tr '\n' '|'; echo; }
shows() { screen 2>/dev/null; grep -qF "$1" $D/ui.xml || { texts; false; }; }
place() { # centre of the first node with this text
    screen || return 1
    sed 's/<node/\n<node/g' $D/ui.xml | grep -F "$1" | tail -n 1 \
        | sed -n 's/.*bounds="\[\([0-9]*\),\([0-9]*\)\]\[\([0-9]*\),\([0-9]*\)\]".*/\1 \2 \3 \4/p' \
        | awk '{print int(($1+$3)/2), int(($2+$4)/2)}' | grep .
}
tap() { local at; at=$(place "$1") && input tap $at; }
tap_field() { # Flutter reports the box together with the button below it, so aim at the top
    screen || return 1
    set -- $(sed 's/<node/\n<node/g' $D/ui.xml | grep -F EditText \
        | sed -n 's/.*bounds="\[\([0-9]*\),\([0-9]*\)\].*/\1 \2/p')
    [ -n "$2" ] && input tap $(($1 + 200)) $(($2 + 70))
}
hold() { local at; at=$(place "$1") && input swipe $at $at 1500; }
locked() { dumpsys window policy | grep -qE '^ *showing=true'; }
unlock() { # a slow Android loses what is typed before the PIN box is there
    local try i
    for try in 1 2 3; do
        input keyevent 224; sleep 1
        locked || return 0
        wm dismiss-keyguard; sleep 2
        [ -e $D/pin ] || continue
        for i in $(seq 10); do screen 2>/dev/null; grep -qF pinEntry $D/ui.xml && break; sleep 1; done
        input text $PIN; input keyevent 66
        for i in $(seq 10); do locked || return 0; sleep 1; done
    done
}
open_app() { unlock; am start -n $PKG/.MainActivity >/dev/null 2>&1; sleep 3; }
app_shows() { shows "$1" || { open_app; tap Skip 2>/dev/null; shows "$1"; }; }
protected() { shows Protected || { tap Skip; false; }; }
leave_panic() { # on the app's screen; panic mode locks the phone again every 2 minutes
    state NORMAL && return 0
    app_shows 'Leave panic mode' && tap_field || return 1
    sleep 2
    input keyevent 123; input keyevent $(seq 30 | sed 's/.*/67/') # empties the box
    input text "$(echo "$PHRASE" | sed 's/ /%s/g')"
    sleep 2; input keyevent 111; sleep 2 # closes the keyboard, which may cover the button
    tap 'Leave panic mode' || return 1
    local i
    for i in $(seq 30); do state NORMAL && return 0; sleep 1; done
    return 1
}
power_menu() { unlock; cmd accessibility call-system-action 6; sleep 3; }

STAGE=$(cat $D/stage 2>/dev/null)
[ -n "$STAGE" ] || exit 0
echo on > /proc/sys/kernel/printk_devkmsg
say "stage $STAGE, Android $(getprop ro.build.version.release), $(magisk -v)"
sleep 10

case "$STAGE" in
1)
    say "airplane mode before Custos: $(settings get global airplane_mode_on)"
    check "root works" reply '"ok":true' status || { say "done"; exit; }
    check "set up the engine" reply '"ok":true' setup "$(b64 "$PHRASE")"
    uid=$(cmd package list packages -U $PKG | sed 's/.*uid://')
    magisk --sqlite "REPLACE INTO policies (uid,policy,until,logging,notification) VALUES($uid,2,0,1,0)"
    open_app
    within 40 "the tutorial opens" shows Skip
    within 40 "the app says Protected" protected
    say "shot 1-app"
    next 2; restart
    ;;
2)
    within 60 "the engine starts with the phone" running
    check "state is normal" state NORMAL
    check "nothing is restricted" unrestricted
    check "no missed starts" reply '"missed_boots":0' status
    locksettings set-pin $PIN && touch $D/pin

    # The emulator can start in airplane mode, and a panic gives back the mode it found
    cmd connectivity airplane-mode disable
    within 10 "airplane mode starts off" airplane 0
    within 30 "the buttons are watched" buttons_watched
    sleep 3
    check "press volume down 5 times within 3 seconds" press_volume
    within 15 "volume down 5 times starts the panic" state HOSTILE
    within 20 "Android's restrictions are on" restricted
    check "Android refuses to uninstall the app" uninstall_refused
    within 60 "airplane mode is on" airplane 1
    within 10 "ADB is off" not pgrep -x adbd
    check "a wrong phrase is refused" reply invalid_phrase recover "$(b64 'no es esta')"
    sleep 5; open_app
    within 20 "the app shows the panic" app_shows 'Panic mode is on'
    within 4 "the phrase, typed in the app, ends the panic" leave_panic
    within 30 "the restrictions are gone" unrestricted
    within 60 "airplane mode is off" airplane 0
    say "shot 2-recovered"

    power_menu
    within 10 "hold Restart in the power menu" hold Restart
    sleep 2
    within 10 "CONTROL: without a panic it offers safe mode" shows 'safe mode'
    say "shot 2-safe-mode-offered"; sleep 3
    input keyevent 4; sleep 1; input keyevent 3; sleep 2

    check "panic from the app" reply '"ok":true' panic
    within 20 "Android's restrictions are on again" restricted
    sleep 5; next 3; unlock; power_menu
    say "shot 2-menu-in-panic"; sleep 2
    within 10 "hold Restart during the panic" hold Restart
    sleep 5
    check "it does not offer safe mode" not shows 'safe mode'
    sleep 20; restart
    ;;
3)
    check "the power menu did not start safe mode" not safe_mode
    check "the panic survives the restart" state HOSTILE
    check "and the restrictions" restricted
    within 60 "the engine runs" running
    next 4; echo late > $D/hold; restart
    ;;
4)
    check "the volume key did not start safe mode" not safe_mode
    check "still in panic" state HOSTILE
    within 60 "the engine runs" running
    check "the phrase ends it after restarts" reply '"ok":true' recover "$(b64 "$PHRASE")"
    within 30 "the restrictions are gone" unrestricted
    next 5; echo late > $D/hold; restart
    ;;
5)
    check "CONTROL: without a panic the volume key starts safe mode" safe_mode
    within 60 "Custos also runs in Android's safe mode" running
    check "panic" reply '"ok":true' panic
    within 20 "the restrictions are on" restricted
    sleep 5; next 6; echo early > $D/hold; restart
    ;;
6)
    sleep 20
    check "CONTROL: Magisk's safe mode skips Custos" not running
    check "Android's safe mode stays closed" not safe_mode
    check "Android keeps the restrictions without Custos" restricted
    check "and still refuses to uninstall the app" uninstall_refused
    check "the panic is not forgotten" state HOSTILE
    next 7; restart
    ;;
7)
    within 60 "the engine is back" running
    check "still in panic" state HOSTILE
    within 20 "the missed start is counted" reply '"missed_boots":1' status
    check "the phrase ends it" reply '"ok":true' recover "$(b64 "$PHRASE")"
    within 30 "the restrictions are gone" unrestricted
    open_app
    within 20 "the app reports the missed start" app_shows 'without Custos'
    say "shot 7-missed-start"; sleep 3
    check "remove the engine" reply '"ok":true' remove
    within 10 "nothing keeps running" not running
    check "nothing is left restricted" unrestricted
    check "CONTROL: without a panic the app can be uninstalled" uninstall
    check "and it is gone" not installed
    next ''; say "done"
    ;;
esac
