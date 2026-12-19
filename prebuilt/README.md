# Bundled companion app — MMRL

This folder ships **MMRL** (`com.dergoogler.mmrl`), the app Custos uses to render its
graphical control panel on Magisk (KernelSU/APatch render module WebUIs natively).

- `mmrl.apk` — the MMRL application package, installed offline at flash time by
  `customize.sh` after its SHA-256 is verified against `mmrl.sha256`.
- `mmrl.sha256` — the expected SHA-256 of `mmrl.apk`.
- `mmrl.version` — the bundled F-Droid `versionCode`.

These files are maintained automatically by the upkeep workflow
(`.github/workflows/upkeep.yml` / `tools/upkeep/check.sh`): it fetches the newest MMRL
build from the official IzzyOnDroid F-Droid repository, verifies its hash, and commits
the refreshed APK here.

## License / source (GPL-3.0)

MMRL is free software, licensed under the **GNU General Public License v3.0**. It is
redistributed here unmodified, for user convenience. Custos neither owns nor endorses it.

- Source code: https://github.com/DerGoogler/MMRL
- License: https://github.com/DerGoogler/MMRL/blob/master/LICENSE
- Official distribution: https://apt.izzysoft.de/fdroid/index/apk/com.dergoogler.mmrl

The corresponding source for the exact bundled build is available at the MMRL project
above (the tag matching `mmrl.version`). To run Custos without the bundled binary, delete
`mmrl.apk` and install MMRL yourself from F-Droid / IzzyOnDroid.
