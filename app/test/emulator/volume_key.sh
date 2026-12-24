#!/system/bin/sh
# Presses the real volume-down key of the emulator, below Android.
#
#   volume_key.sh 5      five quick presses
#   volume_key.sh boot   holds it while Android starts, as the file "hold" says:
#                        early  from the beginning, which Magisk sees and Android too
#                        late   once Magisk has looked, so that only Android sees it
D=/data/local/e2e

key() { sendevent "$DEV" 1 114 "$1"; sendevent "$DEV" 0 0 0; }
for _ in $(seq 100); do
    DEV=$(getevent -lp 2>/dev/null | awk '/add device/ {d = $4} /KEY_VOLUMEDOWN/ {print d; exit}')
    [ -n "$DEV" ] && break
    sleep 0.1
done

if [ "$1" = 5 ]; then
    for _ in 1 2 3 4 5; do key 1; key 0; sleep 0.1; done
    exit
fi

# Magisk looks right after /data is there and wants the key held for 3 seconds. That is too
# soon to read the file first, so press always, and let go at once when it is not wanted.
key 1
for _ in $(seq 600); do [ -d $D ] && break; sleep 0.05; done
hold=$(cat $D/hold 2>/dev/null)
[ "$hold" = early ] || key 0
[ -n "$hold" ] || exit
rm -f $D/hold
if [ "$hold" = late ]; then
    until [ "$(getprop init.svc.zygote)" = running ]; do sleep 0.05; done
    key 1
fi
until [ "$(getprop sys.boot_completed)" = 1 ]; do sleep 0.5; done
key 0
