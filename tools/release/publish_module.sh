#!/usr/bin/env bash
#
# Custos - module publisher
#
# Runs inside .github/workflows/release-please.yml once the signed app is attached to the
# release. It builds the ZIP with the app inside, attaches it, and only then moves
# update.json, the channel Magisk polls, to the new version.
#
# Required env (set by the workflow): TAG, GH_TOKEN.
set -euo pipefail

cd "$(dirname "$0")/../.."
: "${TAG:?missing TAG}"

OWNER_REPO="E1DIGITALPF/Custos"
BRANCH="master"
grep -qxF "version=${TAG}" module.prop \
  || { echo "::error::${TAG} is not the version in module.prop" >&2; exit 1; }
VERSION_CODE="$(sed -n 's/^versionCode=//p' module.prop)"

bash tools/release/bundle_app.sh "$TAG"
bash build.sh
ZIP="release/custos-${TAG}.zip"
gh release upload "$TAG" "$ZIP" "${ZIP}.sha256" --clobber --repo "$OWNER_REPO"

cat > update.json <<EOF
{
  "version": "${TAG}",
  "versionCode": ${VERSION_CODE},
  "zipUrl": "https://github.com/${OWNER_REPO}/releases/download/${TAG}/custos-${TAG}.zip",
  "changelog": "https://raw.githubusercontent.com/${OWNER_REPO}/${BRANCH}/CHANGELOG.md"
}
EOF
git config user.name  "github-actions[bot]"
git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
git add update.json
if git diff --cached --quiet; then
  echo "[release] update.json already current."
else
  git commit -m "chore(release): offer ${TAG} to module users"
  git push origin "HEAD:${BRANCH}"
fi
