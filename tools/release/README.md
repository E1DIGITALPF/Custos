# Automated releases

Versioning and releases are driven by [release-please] from the project's
Conventional Commits. No version number is bumped by hand.

## How it works

1. Every push to `master` runs `.github/workflows/release-please.yml`.
2. release-please reads the `feat:` / `fix:` / `perf:` ... commits since the last
   release and keeps an open **release PR** that bumps the version (semver) and
   updates `CHANGELOG.md`.
3. Merging that release PR creates the `vX.Y.Z` tag and a **GitHub Release**.
4. `tools/release/sync_version.sh` writes the version into `module.prop` and commits it
   to `master`.
5. `.github/workflows/app-apk.yml` tests and builds the app with that version, signs it
   and attaches `custos-app-vX.Y.Z.apk` (+ `.sha256`).

If step 5 fails, fix the cause and re-run the failed jobs of the **Release** run.

`update.json` is what installed copies of the old Magisk module ask for updates. It stays
at v1.6.0, the last version with a module, which hands over to the app. Do not change it,
and do not delete the module ZIP from that release.

## What decides the next version

| Commit type              | Example                         | Bump  |
| ------------------------ | ------------------------------- | ----- |
| `fix:`                   | `fix: guard FBE key eviction`   | patch |
| `feat:`                  | `feat: add decoy profile`       | minor |
| `feat!:` / `BREAKING CHANGE:` footer | breaking change     | major |

`docs:` and `refactor:` commits have a section in the changelog, and a push with only
those also proposes a patch release (v1.3.2 came from a single `docs:` commit).
`chore:`, `ci:` and `test:` commits ship in the next release without triggering one.

## versionCode

`versionCode` is derived as `major*10000 + minor*100 + patch` (e.g. `1.4.0` ->
`10400`), which stays strictly increasing across releases.
Android refuses to install a lower one over a higher one.

[release-please]: https://github.com/googleapis/release-please
