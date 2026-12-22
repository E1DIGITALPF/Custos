# Traveler mode

Traveler mode is an extra, milder mode that you switch on by hand before a trip. **It has no button in the app**: it works from a root terminal only. It has not been tested on a phone as much as panic mode.

You may not need it. USB data and ADB are already blocked all the time while Custos is on.

## Switch it on and off

```sh
su -c 'sh /data/adb/custos-app/common/profiles.sh activate traveler'
su -c 'sh /data/adb/custos-app/common/profiles.sh deactivate'
```

With the old module, use `/data/adb/modules/custos` instead of `/data/adb/custos-app`.

## What it adds

- Signs you out of apps by deleting files that look like sign-in data. **Apps can lose settings or data**, exactly as in [panic mode](HOSTILE_CUSTODY_PROFILE.md#files-that-are-deleted).
- Turns the screen off after 30 seconds without use.
- Hides notifications on the lock screen.
- Stops Android from suggesting open Wi-Fi networks.
- Clears the clipboard once, and asks the launcher to clear recent apps.
- Forgets the computers authorized for debugging.

Calls, apps and mobile data keep working. No phrase is needed to switch it off. All triggers still work, so volume down 5 times starts panic mode as usual.

## Good to know

- Switching it off does not bring back your old screen timeout. Set it again in the Android settings.
- It has no time limit.
- An alert puts the state back to normal when it ends, although the settings above stay. Run `deactivate` anyway.
- There is no notification, tile or shortcut, and the app shows **Protected** as always.

## Settings

Copy the file to the folder below and edit the copy, so that updates do not overwrite it:

```sh
su -c 'mkdir -p /data/adb/custos/profiles && cp /data/adb/custos-app/config/profiles/traveler.conf /data/adb/custos/profiles/'
```

Only these keys have an effect:

| Section | Key | Values |
|---------|-----|--------|
| `usb` | `mode` | `restrict`, `charge` |
| `adb` | `state`, `clear_keys` | `disabled`; `true` or `false` |
| `encryption` | `session_tokens` | `clear`, or `keep` to stay signed in |
| `screen` | `lock_mode`, `timeout_override` | `strict`; seconds |
| `screen` | `hide_notifications` | `true` or `false` |
| `network` | `mode` | `restrict`, `airplane`, `normal` |
| `data` | `clear_clipboard`, `clear_recents` | `true` or `false` |

The rest of the file, including cloud sync, biometrics, escalation, authentication and notifications, is not implemented.
