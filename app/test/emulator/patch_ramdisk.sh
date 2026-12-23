#!/system/bin/sh
# Runs inside the emulator: puts Magisk and the start of our test driver into its ramdisk.
# After scripts/avd_patch.sh of Magisk (GPLv3).
cd /data/local/tmp/magisk || exit 1
if [ -z "$ASH_STANDALONE" ]; then
    chmod 755 ./*
    ASH_STANDALONE=1 exec ./busybox sh "$0"
fi
set -e

./magiskboot decompress ramdisk.img ramdisk.cpio
cp ramdisk.cpio ramdisk.cpio.orig
export KEEPVERITY=true KEEPFORCEENCRYPT=true
{
    echo "KEEPVERITY=true"
    echo "KEEPFORCEENCRYPT=true"
    echo "PREINITDEVICE=$(./magisk --preinit-device)"
} > config
./magiskboot compress=xz magisk magisk.xz
./magiskboot compress=xz init-ld init-ld.xz

# Started by Android's init and not by Magisk, so the driver also runs in the starts where
# Magisk skips everything.
cat > custos-e2e.rc <<'RC'
on post-fs
    start custos-e2e-key

service custos-e2e-key /system/bin/sh ${MAGISKTMP}/volume_key.sh boot
    user root
    group root
    seclabel u:r:magisk:s0
    disabled
    oneshot

on property:sys.boot_completed=1
    start custos-e2e

service custos-e2e /system/bin/sh /data/local/e2e/driver.sh
    user root
    group root
    seclabel u:r:magisk:s0
    disabled
    oneshot
RC

./magiskboot cpio ramdisk.cpio \
    "add 0750 init magiskinit" \
    "mkdir 0750 overlay.d" \
    "mkdir 0750 overlay.d/sbin" \
    "add 0750 overlay.d/custos-e2e.rc custos-e2e.rc" \
    "add 0750 overlay.d/sbin/volume_key.sh volume_key.sh" \
    "add 0644 overlay.d/sbin/magisk.xz magisk.xz" \
    "add 0644 overlay.d/sbin/init-ld.xz init-ld.xz" \
    "patch" \
    "backup ramdisk.cpio.orig" \
    "mkdir 000 .backup" \
    "add 000 .backup/.magisk config"
./magiskboot compress=gzip ramdisk.cpio ramdisk.patched
