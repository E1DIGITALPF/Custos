# Self-audit

How to check that Custos works on your phone. Do it after installing, after updating Android, Magisk or Custos, and before a trip.

## In the app

1. The screen says **Protected**.
2. **Panic buttons**, **USB blocking** and **ADB blocking** say **Active**.
3. **Recovery phrase** says **Yours**.
4. Restart the phone, wait a minute and check the same again.

## With a computer

Connect the phone by cable, with Custos in its normal state.

- No storage appears in the file manager.
- `adb devices` does not list the phone, even if you switch USB debugging on. Custos switches it off again.

A phone may appear for a moment when you connect it, because Android can open the port before Custos closes it. If it stays visible, USB blocking does not work on your phone.

## Panic mode

Make a backup first: panic mode deletes sign-in files from apps. The test never restarts the phone, even with [restart on panic](../README.md#restart-on-panic) on.

1. ⋮ > **Test panic mode**. The screen locks and the phone vibrates three times.
2. Check airplane mode, and that the fingerprint does not unlock the phone.
3. Unlock with your PIN, open Custos and enter your phrase. It should say **Protected** again.
4. Check that the network and the fingerprint are back.
5. Press volume down 5 times quickly and leave with your phrase again. This time there is no 5-minute exit.

If step 2 or 4 fails, that part does not work on your phone. Do not rely on it, and please report it.

## From a terminal

Optional. You need root. With the old module, use `/data/adb/modules/custos` instead.

```sh
su -c 'sh /data/adb/custos-app/common/audit.sh full'
```

`[OK]` is fine, `[WARN]` is worth a look, `[FAIL]` needs fixing. The exit code is 0, 1 or 2 in the same order. With the app's engine, **"SELinux policy rules not found" is expected**: the app does not install them.

`audit.sh quick` gives a short version. Its "ADB neutralizer ready" line only means that the file exists. `audit.sh triggers` starts the real panic mode, with no automatic exit after 5 minutes.

Other useful commands:

```sh
# Monitors that are running
su -c 'pgrep -lf "custos-app/common"'

# Recent activity
su -c 'logcat -d -s CUSTOS | tail -n 50'

# Time left until panic mode ends by itself
su -c 'sh /data/adb/custos-app/common/failsafe_timer.sh remaining'

# What Custos last found wrong at start-up
su -c 'cat /data/adb/custos/boot_anomaly.log'
```

## Common problems

| Problem | What to do |
|---------|------------|
| **Custos needs root** | In Magisk, go to **Superuser** and turn Custos on. If it is not in the list, tap **+**. Magisk 31.1 and later never ask |
| A monitor is **Stopped** | Restart. The watchdog also retries every 30 seconds |
| Volume buttons do nothing | Run `su -c getevent -l`, press volume down, and look for `KEY_VOLUMEDOWN`. If another name appears, Custos does not recognise that button |
| Alert after an update | Expected once. Custos saves the new boot image hash |
| Alert at every start | Look at `boot_anomaly.log` |
| Panic mode by accident | Look at `hostile_activations.log` for the source. Raise the count of `volume_down` in `triggers.conf` |

## Reporting

Use ⋮ > **Copy diagnostics**. It holds the Android and Magisk versions, the monitors and the recent Custos log. It does not hold your phrase, its hash, accounts or serial numbers. Read it before you post it.
