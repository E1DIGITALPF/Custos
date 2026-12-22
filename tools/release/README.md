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
6. `tools/release/publish_module.sh` puts that APK inside the module, builds the ZIP with
   `build.sh`, attaches `custos-vX.Y.Z.zip` (+ `.sha256`) and moves `update.json`.

If step 5 fails, nothing is offered to module users. Fix the cause and re-run the failed
jobs of the **Release** run, which also does step 6.

The module is retired: its ZIP only hands over to the app. `test_module.sh` installs it in
a sandbox for each kind of phone (needs root).

`update.json` is the channel Magisk / KernelSU poll for in-app update prompts;
`module.prop`'s `updateJson=` points at the copy on `master`.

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
`10400`), which stays strictly increasing across releases - Magisk's requirement
for the in-app updater. The app uses the same number, and Android also refuses to
install a lower one over a higher one.

[release-please]: https://github.com/googleapis/release-please
