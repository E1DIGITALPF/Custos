#!/usr/bin/env bash
#
# Signs an APK with the project's key (CI only): sign_apk.sh IN.apk OUT.apk
#
# APP_SIGNING_KEY is a base64 tar.gz with release.jks and key.properties. The certificate
# is checked because Android refuses an update signed with any other key.
#
# Signing must add nothing but the signing block: F-Droid builds the tag, copies this
# signature onto its own APK and expects it to verify. So the files stay where the build
# put them (apksigner moves them by default) and the v1 signature, which adds files to the
# APK, is left out. Only Android 6 and older need it, and the app starts at Android 8.
set -euo pipefail

CERT_SHA256="86944fa2a40142ca4607447bfc5300e59e223d2ee2aa74b8525500691e10dc0c"

: "${ANDROID_HOME:?missing ANDROID_HOME}"
if [ -z "${APP_SIGNING_KEY:-}" ]; then
    echo "::error::sign_apk: the APP_SIGNING_KEY repository secret is not set" >&2
    exit 1
fi

KEYS="$(mktemp -d)"
trap 'rm -rf "$KEYS"' EXIT
printf '%s' "$APP_SIGNING_KEY" | base64 -di | tar -xz -C "$KEYS"
prop() { sed -n "s/^$1=//p" "$KEYS/key.properties"; }

APKSIGNER="$(ls -d "$ANDROID_HOME"/build-tools/*/ | sort -V | tail -1)apksigner"
STORE_PASS="$(prop storePassword)" KEY_PASS="$(prop keyPassword)" "$APKSIGNER" sign \
    --ks "$KEYS/release.jks" --ks-key-alias "$(prop keyAlias)" \
    --ks-pass env:STORE_PASS --key-pass env:KEY_PASS \
    --alignment-preserved --v1-signing-enabled false --v4-signing-enabled false --out "$2" "$1"

"$APKSIGNER" verify --print-certs "$2" | tee "$KEYS/certs"
if ! grep -q "certificate SHA-256 digest: $CERT_SHA256" "$KEYS/certs"; then
    echo "::error::sign_apk: signed with an unexpected key" >&2
    exit 1
fi
