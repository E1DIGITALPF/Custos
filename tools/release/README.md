# Automated releases

Versioning and releases are driven by [release-please] from the project's
Conventional Commits. No version number is bumped by hand.

## How it works

1. Every push to `master` runs `.github/workflows/release-please.yml`.
2. release-please reads the `feat:` / `fix:` / `perf:` ... commits since the last
   release and keeps an open **release PR** that bumps the version (semver) and
   updates `CHANGELOG.md`.
3. The same workflow approves the release PR's `pull_request` checks (GitHub
   holds those runs for approval because release-please uses `GITHUB_TOKEN`) and
   waits until they finish. `tools/release/sync_version.sh` then writes the version
   into `module.prop`, rewrites the landing page (`tools/website/sync.sh`) and
   commits both to the release PR, whose checks run once more.
4. The workflow squash-merges the PR, only if it is still at that synced commit. A
   merge made with `GITHUB_TOKEN` does not start a new `on: push` run, so the
   workflow runs release-please again immediately. That creates the `vX.Y.Z` tag on
   the merge commit and a **GitHub Release**.
5. `.github/workflows/app-apk.yml` checks out the tag, tests and builds the app, signs
   it and attaches `custos-app-vX.Y.Z.apk` (+ `.sha256`).
6. After those assets are on the release, the APK workflow asks GitHub Pages to deploy
   again, so the site names an APK that can already be downloaded.

If step 5 fails for a passing reason, re-run the failed jobs of the **Release** run. If
the cause is in the code, fix it with a new release: the APK of a tag is only ever built
from that tag.

Leave the merge of the release PR to the workflow. Merged by hand before the sync commit
of step 3, its tag would hold the previous version, and step 5 refuses to build that.

## Building from a tag

From v1.12.3 on, `module.prop` in the tag names the same `version` and `versionCode` as
the published APK, so `app/tool/build_apk.sh` run on a checkout of `vX.Y.Z` gives that
version and the same `engine.id`. The files inside come out identical with the Flutter
version named in `app-apk.yml`, and `apksigcopier compare PUBLISHED.apk --unsigned
BUILT.apk`, the check F-Droid makes, passes. Up to v1.12.2 the version was committed right after the
tag: to build one of those, use the commit titled
`chore(release): sync module.prop and website for vX.Y.Z`.

The landing page is also rewritten at Pages deploy time from `module.prop`, and
`tools/website/check.sh` fails a pull request if `website/` still names another
version. See [tools/website/README.md](../website/README.md).

`update.json` is what installed copies of the old Magisk module ask for updates. It stays
at v1.6.0, the last version with a module, which hands over to the app. Do not change it,
and do not delete the module ZIP from that release.

F-Droid and IzzyOnDroid read `fastlane/metadata/android/<locale>/changelogs/<versionCode>.txt`.
Add that file for the next `versionCode` in the same change that should appear in the
store listing. `sync_version.sh` does not write it.

## What decides the next version

| Commit type              | Example                         | Bump  |
| ------------------------ | ------------------------------- | ----- |
| `fix:`                   | `fix: guard FBE key eviction`   | patch |
| `feat:`                  | `feat: add decoy profile`       | minor |
| `feat!:` / `BREAKING CHANGE:` footer | breaking change     | major |

`docs:` and `refactor:` commits have a section in the changelog, and a push with only
those also proposes a patch release (v1.3.2 came from a single `docs:` commit).
`chore:`, `ci:` and `test:` commits ship in the next release without triggering one.

The squash-merge title of a pull request is the commit release-please reads. Use a
Conventional Commit title (`feat:` or `fix:`) when the merge should open a release.

## versionCode

`versionCode` is derived as `major*10000 + minor*100 + patch` (e.g. `1.4.0` ->
`10400`), which stays strictly increasing across releases.
Android refuses to install a lower one over a higher one.

[release-please]: https://github.com/googleapis/release-please
