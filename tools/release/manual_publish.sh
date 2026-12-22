#!/usr/bin/env bash
#
# Custos - manual release publisher (CI only)
#
# Publishes the version currently committed in module.prop as a GitHub Release:
# it builds the ZIP, refreshes the Release with the ZIP + checksum,
# and publishes update.json - the Magisk / KernelSU in-app update channel. It
# runs from .github/workflows/manual-release.yml on workflow_dispatch.
#
# The TAG input must equal module.prop's version, so a release always matches
# the module it ships. Required env: TAG, GH_TOKEN.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"

: "${TAG:?missing TAG}"
if ! printf '%s' "$TAG" | grep -qE '^v[0-9]+\.[0-9]+\.[0-9]+$'; then
  echo "::error::manual-release: tag must look like vX.Y.Z (got '$TAG')" >&2
  exit 1
fi

MOD_VERSION="$(grep -E '^version=' module.prop | cut -d= -f2)"
if [ "$TAG" != "$MOD_VERSION" ]; then
  echo "::error::manual-release: tag '$TAG' does not match module.prop version '$MOD_VERSION'. Bump module.prop first (or let release-please drive the release)." >&2
  exit 1
fi

# Ship the exact versionCode that is in the module, so users are never prompted
# to "update" to the same build.
VERSION_CODE="$(grep -E '^versionCode=' module.prop | cut -d= -f2 | tr -dc '0-9')"
OWNER_REPO="E1DIGITALPF/Custos"
BRANCH="master"
echo "[manual-release] ${TAG} (versionCode ${VERSION_CODE})"

# 1) Build the flashable ZIP. build.sh derives the name from module.prop, so the
#    output path is deterministic: release/custos-${TAG}.zip. The release must already
#    carry the signed app (Actions > App APK).
bash tools/release/bundle_app.sh "$TAG"
bash build.sh
ZIP_PATH="release/custos-${TAG}.zip"
if [ ! -f "$ZIP_PATH" ]; then
  echo "::error::manual-release: expected build output ${ZIP_PATH} not found" >&2
  exit 1
fi

# 2) Create (or refresh) the GitHub Release and attach the ZIP + checksum.
NOTES_ARG=()
if [ -f "tools/release/RELEASE_NOTES_${TAG}.md" ]; then
  NOTES_ARG=(--notes-file "tools/release/RELEASE_NOTES_${TAG}.md")
elif [ -f tools/release/RELEASE_NOTES.md ]; then
  NOTES_ARG=(--notes-file tools/release/RELEASE_NOTES.md)
else
  NOTES_ARG=(--generate-notes)
fi
if gh release view "$TAG" --repo "$OWNER_REPO" >/dev/null 2>&1; then
  gh release upload "$TAG" "$ZIP_PATH" "${ZIP_PATH}.sha256" --clobber --repo "$OWNER_REPO"
else
  gh release create "$TAG" "$ZIP_PATH" "${ZIP_PATH}.sha256" \
    --repo "$OWNER_REPO" --title "Custos $TAG" --latest "${NOTES_ARG[@]}"
fi

# 3) update.json - the channel Magisk / KernelSU poll for in-app updates.
cat > update.json <<EOF
{
  "version": "${TAG}",
  "versionCode": ${VERSION_CODE},
  "zipUrl": "https://github.com/${OWNER_REPO}/releases/download/${TAG}/custos-${TAG}.zip",
  "changelog": "https://github.com/${OWNER_REPO}/releases/tag/${TAG}"
}
EOF

# 4) Commit update.json to the default branch so module.prop's updateJson= URL
#    resolves to the current release.
git config user.name  "github-actions[bot]"
git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
git add update.json
if git diff --cached --quiet; then
  echo "[manual-release] update.json already current."
else
  git commit -m "chore(release): publish ${TAG} update channel"
  git push origin "HEAD:${BRANCH}" \
    || echo "::warning::manual-release: could not push update.json (branch protection?)"
fi

echo "[manual-release] done: https://github.com/${OWNER_REPO}/releases/tag/${TAG}"
