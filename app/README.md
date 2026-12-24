# Custos app (prototype)

A Flutter app that installs and controls the Custos engine on a rooted phone, with nothing to flash. It shows the current state, has a hold-to-activate panic button, and sets or uses the recovery phrase. It replaces the Custos Magisk module, which ended with v1.6.0.

Root is required (Magisk; KernelSU and APatch are untested). Android 8.0 or later. The app has no internet permission.

## How it works

- `tool/pack_engine.sh` packs the engine scripts from the root of the repository (`common/`, `config/`, `service.sh`, `post-fs-data.sh`) into the app's assets.
- `assets/engine/app_ctl.sh` is the only thing the app runs as root. It installs the engine in `/data/adb/custos-app` and starts it at boot from `/data/adb/post-fs-data.d` and `/data/adb/service.d`.
- State, phrase and triggers stay in `/data/adb/custos`, the same place the old module used.
- **Phones that still have the module:** while it is enabled, the app controls the module's engine and the boot hooks do nothing, so monitors never run twice. "Use the app engine" disables the module (it is not deleted); "Go back to the module" reverses it. Both need a restart.
- The module is never needed. After switching and restarting, "Delete the Magisk module" marks it for removal and drops its uninstaller, which would otherwise act on the engine they share.
- The settings page switches two triggers (volume down, SIM removed) and the restart on panic. `lockscreen_fail` and `screen_off_usb` have no switch because the engine never fires them today.
- The optional PIN to open the app is a barrier in the app only. `app_ctl.sh` keeps its salted hash and the growing wait after mistakes in `/data/misc_ce/0/custos`, which is encrypted until the first unlock and outlives clearing the app's data. The panic button and the recovery phrase never need it, it resets with the phrase, and its mistakes do not touch the engine's own counter.
- With no internet permission the app cannot look for updates; the menu opens the Releases page in the browser.
- The engine runs in Magisk's own root domain and installs no SELinux rules.
- Commands reach the root shell over stdin. Magisk logs `su -c` arguments, and that would record the phrase.

A short tutorial opens on first launch, before the app first asks for root, and can be repeated from the menu. Its panic mode rehearsal (`lib/tutorial.dart`) has no access to the engine, so it cannot start the real one.

Remove the engine from the app's menu **before** uninstalling the app. Uninstalling alone leaves the engine running.

## User guide

`lib/guide.dart` shows the guide behind the **?** button. The text is in `assets/guide/en.md` and `assets/guide/es.md`, bundled so that it opens with no connection, no root and during panic mode. Change both files together, and update them with any change to a label or to what the engine does. `test/guide_test.dart` checks that both languages have the same structure and commands, and that the buttons they name exist.

## Build

```sh
cd app
tool/pack_engine.sh      # again after any change to the engine scripts
flutter test
tool/build_apk.sh        # packs the engine and builds with the version in module.prop
```

Release signing reads `android/key.properties` (`storeFile`, `storePassword`, `keyAlias`, `keyPassword`); without it the debug key is used.

## Releases

The version is in `module.prop`, at the root of the repository. Each release gets `custos-app-vX.Y.Z.apk` from `.github/workflows/app-apk.yml`, signed by `tool/sign_apk.sh` with the `APP_SIGNING_KEY` repository secret (base64 of a `tar.gz` with `release.jks` and `key.properties`). Losing that key means users must uninstall the app before they can update.

`sudo test/engine/run.sh` runs the controller and the real engine scripts in a throwaway root file system with stubbed Android commands (needs `busybox-static`, `pgrep` and `pkill`).

`test/emulator/run.sh <x64 APK> <system image>` is the closest to a real phone. It roots an Android emulator with Magisk, installs the app, and goes through panic mode, several restarts, recovery and both safe modes, with the real volume key and the app's own screen. It needs KVM and `ANDROID_HOME`; build its APK with `tool/build_apk.sh android-x64`. `.github/workflows/android-emulator.yml` runs it on Android 13 to 17 for every pull request that touches the app or the engine. An emulator has no real USB port, no SIM tray and none of a maker's changes to Android, so those still need a phone.

## Look

Every block is a card from `lib/cards.dart`: icon and title on the left, value or switch on the right, explanation below. Colors and shapes are in the theme in `lib/main.dart`. The typeface is IBM Plex Sans, bundled in `assets/fonts` under the SIL Open Font License.
