#!/usr/bin/env bash
#
# Custos - fail if the landing page does not match the current release.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"

MODULE_VERSION="$(sed -n 's/^version=//p' module.prop | head -n1)"
MANIFEST_VERSION="$(sed -n 's/.*"\.": *"\([^"]*\)".*/\1/p' .release-please-manifest.json | head -n1)"
TAG="$MODULE_VERSION"
SEMVER="${TAG#v}"
APK="custos-app-${TAG}.apk"
SHA256="${APK}.sha256"
DOWNLOAD_URL="https://github.com/E1DIGITALPF/Custos/releases/download/${TAG}/${APK}"

fail() {
  echo "[website] $*" >&2
  exit 1
}

[[ "$TAG" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail "module.prop version is missing or not vX.Y.Z: '${TAG}'"
if [[ -n "$MANIFEST_VERSION" && "v${MANIFEST_VERSION}" != "$TAG" ]]; then
  # Expected on the first commit of a release-please PR: the manifest names the
  # next version, and sync_version.sh has not updated module.prop and the landing yet.
  echo "[website] warning: module.prop (${TAG}) and .release-please-manifest.json (${MANIFEST_VERSION}) disagree; checking against module.prop." >&2
fi

need() {
  local file="$1"
  local needle="$2"
  grep -Fq "$needle" "$file" || fail "${file} is missing: ${needle}"
}

need website/index.html "$TAG"
need website/index.html "$APK"
need website/index.html "$SHA256"
need website/index.html "\"softwareVersion\": \"${SEMVER}\""
need website/index.html "$DOWNLOAD_URL"
need website/es/index.html "$TAG"
need website/es/index.html "$APK"
need website/es/index.html "$SHA256"
need website/es/index.html "\"softwareVersion\": \"${SEMVER}\""
need website/es/index.html "$DOWNLOAD_URL"
need website/llms.txt "$TAG"
need website/llms.txt "$APK"
need website/llms.txt "$SHA256"
need website/llms.txt "Version ${SEMVER}"

DONATION_ADDRESS="0xFfFff1ef0d87a5240774B5f5c0f70B4732b08C40"
need website/donate/index.html "$DONATION_ADDRESS"
need website/es/donate/index.html "$DONATION_ADDRESS"
need website/donate/index.html "donate-qr.svg"
need website/es/donate/index.html "donate-qr.svg"
need website/llms.txt "https://custos.e1digital.xyz/donate/"
need website/llms.txt "https://custos.e1digital.xyz/es/donate/"
need .github/FUNDING.yml "https://custos.e1digital.xyz/donate/"
need README.md "$DONATION_ADDRESS"
need README.md "https://custos.e1digital.xyz/donate/"
[[ -f website/donate-qr.svg ]] || fail "website/donate-qr.svg is missing"
[[ -f website/donate.js ]] || fail "website/donate.js is missing"
extra_funding="$(grep -E '^(github|patreon|open_collective|ko_fi|tidelift|community_bridge|liberapay|issuehunt|otechie|lfx_crowdfunding):' .github/FUNDING.yml || true)"
if [[ -n "$extra_funding" ]]; then
  echo "$extra_funding" >&2
  fail "FUNDING.yml must list only the custom donate URL"
fi

# Any leftover Custos version on the landing must be the current release.
# Android versions on the page are written without a leading "v".
stale="$(
  grep -EHo 'v[0-9]+\.[0-9]+\.[0-9]+|custos-app-v[0-9]+\.[0-9]+\.[0-9]+\.apk(\.sha256)?' \
    website/index.html website/es/index.html website/donate/index.html website/es/donate/index.html website/llms.txt website/sitemap.xml \
    | grep -Ev "${TAG}|${APK}|${SHA256}" || true
)"
if [[ -n "$stale" ]]; then
  echo "$stale" >&2
  fail "landing page still names a version other than ${TAG}"
fi

# Honesty checks that must stay true for every release of this prototype.
need website/index.html "Android 13 and Magisk"
need website/index.html "KernelSU and APatch are untested"
need website/index.html "has not been tested against any forensic product"
need website/index.html "no internet permission"
need website/index.html "GPLv3"
need website/es/index.html "Android 13 y Magisk"
need website/es/index.html "KernelSU y APatch no están probados"
need website/es/index.html "no se ha probado contra ningún producto forense"
need website/es/index.html "no tiene permiso de internet"
need website/es/index.html "GPLv3"
need website/llms.txt "Tested on one real phone, with Android 13 and Magisk"
need website/llms.txt "Not tested against any forensic product"

echo "[website] landing page matches ${TAG}"
