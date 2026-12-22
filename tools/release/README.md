# Automated releases

Versioning and releases are driven by [release-please] from the project's
Conventional Commits. No version number is bumped by hand.

## How it works

1. Every push to `master` runs `.github/workflows/release-please.yml`.
2. release-please reads the `feat:` / `fix:` / `perf:` ... commits since the last
   release and keeps an open **release PR** that bumps the version (semver) and
   updates `CHANGELOG.md`.
3. Merging that release PR creates the `vX.Y.Z` tag and a **GitHub Release**.
4. `tools/release/publish.sh` then runs and:
   - syncs `module.prop` (`version`, `versionCode`, `updateJson`),
   - builds the flashable ZIP with `build.sh`,
   - attaches `custos-vX.Y.Z.zip` (+ `.sha256`) to the Release,
   - writes `update.json` and commits it to `master`.
5. `.github/workflows/app-apk.yml` then tests and builds the companion app with the
   same version, signs it and attaches `custos-app-vX.Y.Z.apk` (+ `.sha256`). If that
   job fails, fix the cause and run it again from **Actions > App APK**.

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
