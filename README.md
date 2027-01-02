# Custos

Custos is an Android app for rooted phones. It blocks data over USB and ADB, and adds a **panic mode** that closes the phone down until you enter a recovery phrase. It is meant for people whose phone may be taken from them: at a border, at a checkpoint or in a robbery.

> **Prototype.** Tested on one real phone, with Android 13 and Magisk, and automatically in emulators with Android 13 to 17 and Magisk. KernelSU and APatch are untested. Custos has not been tested against any forensic product. Read [what it cannot do](#what-it-cannot-do) before you rely on it.

- [What it does](#what-it-does)
- [What it cannot do](#what-it-cannot-do)
- [Install](#install)
- [Use](#use)
- [Update and remove](#update-and-remove)
- [Triggers](#triggers)
- [How it works](#how-it-works)
- [The Magisk module](#the-magisk-module)
- [Documentation](#documentation)

## What it does

**All the time**, while Custos is on:

- USB is for charging only. File transfer, tethering and wired Android Auto do not work.
- ADB is shut down whenever it starts, developer options are switched off, and authorized computers are forgotten.
- Volume and power buttons, the SIM and the way the phone started are watched for the [triggers](#triggers).

**In panic mode**, it also:

- locks the screen, and locks it again 2 minutes after each unlock;
- turns airplane mode on and keeps it on. If it was already on, it stays on afterwards;
- blocks Android's safe mode, and has Android itself refuse USB file transfer and debugging;
- stops any app from being uninstalled, so that nobody removes the screen that takes your phrase. Someone with your PIN who uses root can still undo this;
- switches the fingerprint setting off;
- signs you out of apps by deleting files that look like sign-in data, and clears the clipboard, notifications and learned keyboard words;
- stays on after a restart.

Panic mode ends with your recovery phrase, or by itself after 72 hours. Each restart begins the 72 hours again.

## What it cannot do

- **It does not remove the encryption key from memory.** On Android 10 and later, a root process cannot evict the key of the user who is unlocked. Only a restart or a shutdown does that. Turning the phone off before a checkpoint is the strongest step you can take. A [restart on panic](#restart-on-panic) can be switched on.
- **It does not help once the phone is unlocked** for someone, or against someone who knows your PIN. They can use root and undo Custos.
- **It cannot block Magisk's safe mode.** Panic mode blocks Android's own, but Magisk checks the volume key before it starts Custos, and also skips it after two failed starts in a row. The phone still needs its PIN, but Custos is off until the next normal start. The app then reports it.
- **It has no decoy profile or duress PIN**, and does not hide that it is installed: its name shows in the launcher and in the Android settings, and so does Magisk's. See [the Magisk app](docs/SCENARIOS.md#the-magisk-app).
- **It does not stop hardware attacks** (chip-off, JTAG, ISP), or exploits in the kernel, the bootloader or the chip.
- **It does not make root safe.** An unlocked bootloader makes some attacks easier.
- **Panic mode deletes some app files.** Photos, videos and documents are not touched, but an app can lose settings, or data that it keeps in a file with "token", "session", "auth" or a similar word in its name. Keep a backup.

## Install

You need Android 8.0 or later, an ARM64 phone and root with Magisk.

1. Download `custos-app-vX.Y.Z.apk` from the [latest release](https://github.com/E1DIGITALPF/Custos/releases/latest) and install it.
2. Open Custos and give it root. In Magisk 31.1 or later, open Magisk, go to **Superuser**, tap **+** and turn Custos on: that version no longer asks. Older versions ask when Custos opens.
3. Choose a recovery phrase of at least 8 characters and tap **Turn on Custos**.
4. Restart, open the app again and check that it says **Protected**.
5. Back up what matters, then run **Test panic mode** from the ⋮ menu. It is the real panic mode, but it ends by itself after 5 minutes.

There is nothing to flash.

From the release after v1.12.3, the APK is also signed with its origin. Check a download with the [GitHub CLI](https://cli.github.com): `gh attestation verify custos-app-vX.Y.Z.apk --repo E1DIGITALPF/Custos`.

## Use

| To | Do this |
|----|---------|
| Start panic mode | Press volume down 5 times within 3 seconds, or hold the red button in the app |
| Leave panic mode | Unlock with your PIN, open Custos and enter your recovery phrase |
| Keep others out of the app | ⋮ > **Settings** > **PIN to open Custos**. Optional. Panic mode and the recovery phrase work without it |
| Read the full guide | Tap **?** at the top of the app. It works offline, in English and Spanish |
| Ask for help | ⋮ > **Copy diagnostics**. The report never holds your phrase |

**The third wrong phrase in panic mode is final.** Custos erases the phrase, and neither the app nor the 72-hour timer can end panic mode. Your files are kept. The guide explains how to reset Custos from a root terminal.

## Update and remove

**Update:** install the new APK over the old one, open it, tap **Update engine** if it asks, and restart. The app has no internet permission, so it does not check for new versions. ⋮ > **Look for a new version** opens the download page in your browser.

**Remove:** choose ⋮ > **Remove the engine** first, restart, and then uninstall the app. Uninstalling alone leaves the engine running. The phrase hash, settings and activity records stay in `/data/adb/custos` until you delete that folder.

## Triggers

| Event | Result |
|-------|--------|
| Volume down 5 times in 3 seconds | Panic mode |
| SIM removed while the USB port has power, or USB power within the alert that follows | Panic mode |
| Start-up signs of tampering: recovery or EDL mode, verified boot `red`, known extraction-tool files | Panic mode |
| SIM removed | Alert |
| Power button 7 times in 5 seconds | Alert |
| Airplane mode switched 3 times in 5 seconds | Alert |
| Smaller start-up changes, such as a new boot image after an update | Alert |

An alert lasts 30 seconds. It vibrates, and makes USB power after a removed SIM start panic mode.

The app switches the volume and SIM triggers in ⋮ > **Settings**. All settings are in `/data/adb/custos/triggers.conf` and apply at once.

### Known problems

- **Version 1.4.0 and earlier can crash the phone when you leave panic mode.** Seen on one phone: it restarts after the right phrase, sometimes back into panic mode. Update before you use panic mode.
- **In version 1.6.0 and earlier, USB and ADB blocking can pause for up to a minute.** It happens if the phone restarts, or Android ends Custos, just while it is closing the port. Seen in simulation only.
- Signing out of apps is incomplete. The search through every app's settings and databases does not work, so only a few well-known apps and cached files are covered.
- `lockscreen_fail` (5 wrong PINs) is not reliable. It needs all 5 failures within one 5-second check, depends on a log message that may not exist on your phone, and ignores the settings file.
- `screen_off_usb`, `hostile_min_duration`, `trigger_cooldown`, `trusted_device_recovery` and the logging options in that file do nothing.

### Restart on panic

Switch on ⋮ > **Settings** > **Restart on panic**. Panic mode then restarts the phone, which takes the encryption key out of memory. You need your PIN to unlock it and your phrase to leave panic mode.

The restart comes first, so signing out of apps may not finish. **Test panic mode** never restarts the phone. From a terminal, the switch is the file `/data/adb/custos/panic_reboot.enabled`.

## How it works

The app carries the engine, a set of POSIX shell scripts, and installs it in `/data/adb/custos-app`. Two small hooks in Magisk's `post-fs-data.d` and `service.d` start it with the phone. The app itself only sends commands and shows the state.

```
app/                 Flutter app
  assets/engine/     app_ctl.sh, the only script the app runs as root
  assets/guide/      user guide, English and Spanish
common/              engine
  usb_defense.sh       USB blocking
  adb_neutralizer.sh   ADB blocking
  hostile_mode.sh      panic mode, buttons
  key_eviction.sh      sign-out, key and memory clean-up, restart on panic
  recovery_validator.sh, failsafe_timer.sh, state_machine.sh
  profiles.sh          traveler mode (terminal only)
service.sh           starts the monitors, SIM checks and the watchdog
post-fs-data.sh      early start-up checks
config/triggers.conf default triggers
```

Phrase hash, state, settings and records live in `/data/adb/custos`, readable by root only. Nothing leaves the phone. Build steps are in [app/README.md](app/README.md).

## The Magisk module

Custos began as a Magisk module with the same engine. The app replaced it, and its files are no longer in this repository.

[Version 1.6.0](https://github.com/E1DIGITALPF/Custos/releases/tag/v1.6.0) is the last one with a module. It installs the app for you and keeps protecting the phone until you switch, but it gets no more fixes. New users should install the app only.

If you still have the module:

1. Update the module in Magisk or install the app yourself. Restart, open the app and choose ⋮ > **Use the app engine**. Your phrase and settings stay.
2. Restart and check that it says **Protected**.
3. Choose ⋮ > **Delete the Magisk module** and restart.

Until you switch, keep two things in mind. The module starts with the public phrase `custos_recovery_2025`, so change it. And it never clears its count of wrong phrases after a successful recovery, so three mistakes made on different days still end in a permanent lock. The app does clear it.

## Support / Donate

Custos is free and released under GPLv3. Donations are voluntary and fully optional, and there are no paid features.

If you want to support the project, send ETH or tokens on Ethereum or another EVM-compatible network to:

`0xFfFff1ef0d87a5240774B5f5c0f70B4732b08C40`

Double-check the address and the network before you send. Details: [custos.e1digital.xyz/donate](https://custos.e1digital.xyz/donate/).

## Documentation

| Document | For |
|----------|-----|
| Guide in the app ([English](app/assets/guide/en.md), [Spanish](app/assets/guide/es.md)) | Everyone |
| [Scenarios](docs/SCENARIOS.md) | Planning for theft, a border or a seizure |
| [Self-audit](docs/SELF_AUDIT.md) | Checking that it works on your phone |
| [Panic mode](docs/HOSTILE_CUSTODY_PROFILE.md) | Exact behaviour, step by step |
| [Traveler mode](docs/TRAVELER_MODE.md) | An extra terminal-only mode |
| [Whitepaper](docs/WHITEPAPER.md) | Threat model and design |
| [Security policy](SECURITY.md) | Reporting a vulnerability |
| [App](app/README.md), [releases](tools/release/README.md), [landing page](tools/website/README.md), [upkeep](tools/upkeep/README.md) | Developers |

## Legal

Custos is for protecting your own device. Some places punish refusing to unlock a phone, or deleting data, and panic mode deletes sign-in files. Find out what applies to you.

Released under the GNU General Public License v3.0. Changes are listed in [CHANGELOG.md](CHANGELOG.md).
