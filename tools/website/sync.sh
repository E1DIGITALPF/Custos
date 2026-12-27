#!/usr/bin/env bash
#
# Custos - keep the landing page on the current release.
#
# Reads the version from module.prop (the same source the APK build uses) and
# rewrites every release-dependent value in website/: version labels, APK and
# SHA-256 filenames, download URLs, JSON-LD, llms.txt and the sitemap lastmod.
#
# Safe to run more than once. Does not commit.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"

MODULE_VERSION="$(sed -n 's/^version=//p' module.prop | head -n1)"
MANIFEST_VERSION="$(sed -n 's/.*"\.": *"\([^"]*\)".*/\1/p' .release-please-manifest.json | head -n1)"

if [[ ! "$MODULE_VERSION" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "[website] module.prop version is missing or not vX.Y.Z: '${MODULE_VERSION}'" >&2
  exit 1
fi

# On a new release PR the manifest already names the new version and module.prop
# still names the previous one until sync_version.sh commits to that PR. The APK
# is built from module.prop, so the landing page follows that file.
if [[ -n "$MANIFEST_VERSION" && "v${MANIFEST_VERSION}" != "$MODULE_VERSION" ]]; then
  echo "[website] warning: module.prop (${MODULE_VERSION}) and .release-please-manifest.json (${MANIFEST_VERSION}) disagree; using module.prop." >&2
fi

TAG="$MODULE_VERSION"
SEMVER="${TAG#v}"
APK="custos-app-${TAG}.apk"
SHA256="${APK}.sha256"
LASTMOD="$(date -u +%Y-%m-%d)"

FILES=(
  website/index.html
  website/es/index.html
  website/donate/index.html
  website/es/donate/index.html
  website/llms.txt
  website/sitemap.xml
)

for file in "${FILES[@]}"; do
  if [[ ! -f "$file" ]]; then
    echo "[website] missing ${file}" >&2
    exit 1
  fi
done

replace_in() {
  local file="$1"
  # Longest names first, then the bare vX.Y.Z labels. Download URLs contain
  # both the tag and the APK name, so the last pass finishes those paths.
  sed -i -E \
    -e "s|custos-app-v[0-9]+\\.[0-9]+\\.[0-9]+\\.apk\\.sha256|${SHA256}|g" \
    -e "s|custos-app-v[0-9]+\\.[0-9]+\\.[0-9]+\\.apk|${APK}|g" \
    -e "s|\"softwareVersion\": \"[0-9]+\\.[0-9]+\\.[0-9]+\"|\"softwareVersion\": \"${SEMVER}\"|g" \
    -e "s|Version [0-9]+\\.[0-9]+\\.[0-9]+|Version ${SEMVER}|g" \
    -e "s|\\bv[0-9]+\\.[0-9]+\\.[0-9]+\\b|${TAG}|g" \
    "$file"
}

for file in "${FILES[@]}"; do
  replace_in "$file"
done

# Keep sitemap lastmod on the day the landing was last synced to a release.
if grep -q '<lastmod>' website/sitemap.xml; then
  sed -i -E "s|<lastmod>[0-9]{4}-[0-9]{2}-[0-9]{2}</lastmod>|<lastmod>${LASTMOD}</lastmod>|g" website/sitemap.xml
else
  sed -i -E "s|<loc>([^<]+)</loc>|<loc>\\1</loc>\\n    <lastmod>${LASTMOD}</lastmod>|g" website/sitemap.xml
fi

echo "[website] synced landing page to ${TAG} (${APK})"
