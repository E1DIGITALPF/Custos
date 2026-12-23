#!/usr/bin/env bash
#
# Custos - release version sync
#
# Runs inside .github/workflows/release-please.yml, and only after release-please
# has merged a release PR and created the GitHub Release + tag. It syncs module.prop
# (version, versionCode) and the landing page to the new release and commits them.
# The app is built from that commit.
#
# Required env (set by the workflow): TAG, MAJOR, MINOR, PATCH.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"

: "${TAG:?missing TAG}"
: "${MAJOR:?missing MAJOR}"
: "${MINOR:?missing MINOR}"
: "${PATCH:?missing PATCH}"

BRANCH="master"

# versionCode must be a strictly increasing integer. major*10000+minor*100+patch
# stays monotonic across semver bumps (1.3.0 -> 10300, 1.4.0 -> 10400, ...).
VERSION_CODE=$(( MAJOR * 10000 + MINOR * 100 + PATCH ))
echo "[release] ${TAG} -> versionCode ${VERSION_CODE}"

# 1) Sync module.prop to the new release.
sed -i -E "s|^version=.*|version=${TAG}|"                   module.prop
sed -i -E "s|^versionCode=.*|versionCode=${VERSION_CODE}|"  module.prop

# 2) Rewrite the landing page to the same version. Pages deploys when these
#    files land on master; the APK job later asks Pages to deploy again once
#    the APK and its SHA-256 file are attached to the GitHub Release.
bash tools/website/sync.sh

# 3) Commit it, so that the app builds with the new version and the site
#    names the same release.
git config user.name  "github-actions[bot]"
git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
git add module.prop website/index.html website/es/index.html website/donate/index.html website/es/donate/index.html website/llms.txt website/sitemap.xml
if git diff --cached --quiet; then
  echo "[release] module.prop and website already in sync."
else
  git commit -m "chore(release): sync module.prop and website for ${TAG}"
  git push origin "HEAD:${BRANCH}"
fi
