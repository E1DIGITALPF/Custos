# Panic mode reference

The app calls it panic mode. The engine calls the same state `HOSTILE`. This page describes what the code does, in order.

Paths below use the app's engine, `/data/adb/custos-app`. For the old module, use `/data/adb/modules/custos`.

## What starts it

| Source | Name in the record |
|--------|--------------------|
| Red button in the app, or its test | `app_button` |
| Volume down 5 times in 3 seconds | `volume_panic` |
| SIM removed and USB power present, or arriving during the alert | `sim_removal_plus_usb` |
| USB data opened three times within a minute | `usb_data` |
| Strong start-up anomaly | set directly by `post-fs-data.sh`, not recorded there |

Strong anomalies are: a recovery binary or boot mode, EDL mode, verified boot `red`, known extraction-tool files in `/data/local/tmp`, properties named after those tools, or a `magisk` binary without a Magisk installation.

## What happens

1. The state becomes `HOSTILE` and the activation is recorded.
2. The screen locks and `adbd` is killed.
3. Airplane mode goes on. The engine remembers whether it was on before.
4. Quick eviction: clears the caller's keyrings, asks `vold` to lock secondary users, signals the keystore and switches biometric settings off. If [restart on panic](../README.md#restart-on-panic) is on, the phone restarts here.
5. USB is forced to charging only, and ADB is shut down. The `adbd` binaries are covered with a bind mount. The fingerprint setting goes off.
6. Full eviction runs in the background: sign-in files, app caches of a few well-known apps, clipboard, notifications, learned keyboard words, `/cache`, `/data/local/tmp` and file-system caches.
7. The phone vibrates three times.

After that, a loop runs about once a second. It repeats the USB and ADB blocking, restores airplane mode, switches the fingerprint setting off again, and locks the screen when it has been open for 120 seconds.

### Files that are deleted

In app caches, files whose name contains `token` or `session`. In Google services, WhatsApp, Messenger, Facebook, Telegram, Instagram, Twitter, Snapchat, Discord and Signal, the whole cache and the `shared_prefs` files with `token`, `session` or `auth` in the name. Apps can lose settings or data kept in those files. Shared storage (photos, videos, documents) is not touched.

The code also means to search the `shared_prefs` and `databases` folders of every app. That search has a bug and finds nothing.

### What is not done

- The encryption key of the unlocked user **stays in memory** unless the phone restarts.
- Keys are evicted once, when panic mode starts. They are not evicted again on a timer.
- Bluetooth and NFC are only affected as far as airplane mode affects them.

## Restarting

`HOSTILE` survives a restart. The state is flushed to disk, with the folder `.panic` as a second witness. If the state is lost or cut short, the phone comes back in panic mode, but only if a personal phrase can end it. The early script blocks USB and ADB before Android finishes starting, and the service resumes the loop. It also writes a new start time, so **the 72 hours begin again**.

Panic mode also sets four Android user restrictions: `no_safe_boot`, `no_debugging_features`, `no_usb_file_transfer` and `no_uninstall_apps`. Android keeps and enforces them itself. The first one closes Android's safe mode, both from the power menu and with the volume key. The last one keeps the app, which has the screen for the phrase; it holds for every app, and updates still install. Android saves them about two seconds after they are set, so an immediate restart can beat it; the service sets them again at the next start. Leaving panic mode, by phrase or by timer, lifts them. If someone with root removes Magisk during a panic, nothing lifts them until Magisk and Custos are installed again, or the phone is reset.

**Magisk's own safe mode cannot be closed.** It skips the hooks when volume down is held early in the start, or after two failed starts in a row. Until the next normal start only the PIN, the encryption and those restrictions hold. The engine compares Android's count of starts with its own, and the app reports the ones it missed.

## Leaving

**With the phrase.** In the app. In a terminal:

```sh
su -c 'sh /data/adb/custos-app/common/recovery_validator.sh interactive'
```

The accepted phrase is saved to disk first, so a restart from then on only finishes the recovery. The radios are restored, unless airplane mode was on before the panic, and the fingerprint setting is switched on. A full eviction that is still running stops. USB data and ADB stay blocked, as they are at any other time.

For a minute after that, automatic triggers (USB, SIM) are ignored, and for ten minutes they cannot restart the phone. The buttons always work.

**By waiting.** A timer looks every 5 minutes and ends panic mode after `failsafe_hours` (72). It does not act in `LOCKDOWN`.

**Wrong phrases.** Each one adds to a count. At `recovery_max_attempts` (3) the state becomes `LOCKDOWN`: the phrase hash is erased and the screen locks every 10 seconds until the phone restarts. Three failures within a minute also start a 5-minute wait. The app clears the count after a successful recovery. The module and the terminal command do not.

**Resetting `LOCKDOWN`.** Restart, unlock with the PIN and run this in a root terminal. Then restart again and choose a new phrase:

```sh
su -c 'rm -rf /data/adb/custos/state.db /data/adb/custos/.panic /data/adb/custos/.recovery_failures /data/adb/custos/.recovery_lockout'
```

The same command ends panic mode for anyone who has your PIN and root. The phrase protects against people who have neither.

## Testing

Use ⋮ > **Test panic mode**. It is the real thing, with an exit after 5 minutes that does not survive a restart. Make a backup first, because the files above are deleted.

## Records

In `/data/adb/custos`:

| File | Content |
|------|---------|
| `hostile_activations.log` | `source:timestamp` |
| `eviction.log` | each eviction and restart on panic |
| `recovery_attempts.log` | wrong phrases. Emptied after a correct one |
| `state_transitions.log` | some state changes |
| `trace.log` | what started and ended each panic, and boot reasons |
| `failsafe.log` | exits by the timer |
| `boot_anomaly.log` | the last start-up anomaly |

## `hostile_custody.conf`

The file `config/profiles/hostile_custody.conf` is only read by `profiles.sh activate hostile_custody`. The app, the buttons and the other triggers do not use it, and most of its keys are not implemented. Do not start panic mode with that command: its loop does not stop when you enter the phrase, and keeps locking the screen until you restart.
