## Custos v1.3.0

First release since v1.0.0. It brings the Android 13–17 modernization, an easy-setup control panel, the bundled MMRL companion, and the automated upkeep/release tooling.

### Highlights
- **USB lockdown modernized** for Android 13–17: `svc usb setFunctions none` + ConfigFS gadget detach + `deny_new_usb`, replacing the legacy `/sys/class/android_usb` path.
- **Honest FBE key handling**: removed dead FDE `vdc cryptfs` calls; added an opt-in panic reboot (BFU) and an FDE-only `dm-crypt` guard.
- **Control panel (WebUI)** for no-terminal setup: recovery phrase, panic triggers, panic reboot and live status.
- **MMRL bundled in the ZIP** and installed offline at flash time, verified by SHA-256.
- **Upkeep watcher** (GitHub Actions) tracks Magisk, MMRL and the Android patch month.
- **Automated releases** via release-please from here on.

### Install
Download `custos-v1.3.0.zip` below and flash it in Magisk / KernelSU / APatch. On first boot, change the default recovery phrase immediately — see the README.

The ZIP's SHA-256 is published alongside it in `custos-v1.3.0.zip.sha256`.
