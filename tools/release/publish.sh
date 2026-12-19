#!/usr/bin/env bash
#
# Custos - release publisher
#
# Runs inside .github/workflows/release-please.yml, and only after release-please
# has merged a release PR and created the GitHub Release + tag. It:
#   1. syncs module.prop (version, versionCode, updateJson) to the new release,
#   2. builds the flashable ZIP with build.sh,
#   3. uploads the ZIP (and its checksum) as Release assets,
#   4. writes update.json - the channel Magisk/KernelSU poll for in-app updates,
#   5. commits the synced module.prop + update.json back to the default branch.
#
# Required env (set by the workflow): TAG, MAJOR, MINOR, PATCH, GH_TOKEN.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"

: "${TAG:?missing TAG}"
: "${MAJOR:?missing MAJOR}"
: "${MINOR:?missing MINOR}"
: "${PATCH:?missing PATCH}"

OWNER_REPO="E1DIGITALPF/Custos"
BRANCH="master"
RAW_BASE="https://raw.githubusercontent.com/${OWNER_REPO}/${BRANCH}"
UPDATE_JSON_URL="${RAW_BASE}/update.json"
CHANGELOG_URL="${RAW_BASE}/CHANGELOG.md"

# versionCode must be a strictly increasing integer. major*10000+minor*100+patch
# stays monotonic across semver bumps (1.3.0 -> 10300, 1.4.0 -> 10400, ...).
VERSION_CODE=$(( MAJOR * 10000 + MINOR * 100 + PATCH ))
echo "[release] ${TAG} -> versionCode ${VERSION_CODE}"

# 1) Sync module.prop to the new release.
sed -i -E "s|^version=.*|version=${TAG}|"                   module.prop
sed -i -E "s|^versionCode=.*|versionCode=${VERSION_CODE}|"  module.prop
sed -i -E "s|^updateJson=.*|updateJson=${UPDATE_JSON_URL}|" module.prop

# 2) Build the flashable ZIP. build.sh derives the name from module.prop,
#    so the output path is deterministic: release/custos-${TAG}.zip.
bash build.sh
ZIP_PATH="release/custos-${TAG}.zip"
ZIP_NAME="custos-${TAG}.zip"
if [ ! -f "$ZIP_PATH" ]; then
  echo "::error::release: expected build output ${ZIP_PATH} not found" >&2
  exit 1
fi
echo "[release] built ${ZIP_NAME}"

# 3) Attach the ZIP and its checksum to the GitHub Release.
gh release upload "${TAG}" "${ZIP_PATH}" "${ZIP_PATH}.sha256" \
  --clobber --repo "${OWNER_REPO}"

# 4) update.json - the in-app update channel for Magisk / KernelSU.
ZIP_URL="https://github.com/${OWNER_REPO}/releases/download/${TAG}/${ZIP_NAME}"
cat > update.json <<EOF
{
  "version": "${TAG}",
  "versionCode": ${VERSION_CODE},
  "zipUrl": "${ZIP_URL}",
  "changelog": "${CHANGELOG_URL}"
}
EOF

# 5) Commit the synced metadata back to the default branch.
git config user.name  "github-actions[bot]"
git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
git add module.prop update.json
if git diff --cached --quiet; then
  echo "[release] module.prop / update.json already in sync."
else
  git commit -m "chore(release): sync module.prop and update.json for ${TAG}"
  git push origin "HEAD:${BRANCH}" \
    || echo "::warning::release: could not push metadata sync (branch protection?)"
fi
