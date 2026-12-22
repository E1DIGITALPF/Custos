#!/usr/bin/env bash
#
# Puts the signed app of a release where build.sh expects it: bundle_app.sh vX.Y.Z
# Required env: GH_TOKEN.
set -euo pipefail

cd "$(dirname "$0")/../.."
TAG="${1:?usage: bundle_app.sh vX.Y.Z}"
APK="custos-app-${TAG}.apk"
DIR="$(mktemp -d)"
trap 'rm -rf "$DIR"' EXIT

gh release download "$TAG" --repo E1DIGITALPF/Custos --dir "$DIR" \
  --pattern "$APK" --pattern "$APK.sha256"
(cd "$DIR" && sha256sum -c "$APK.sha256")
mv "$DIR/$APK" prebuilt/custos.apk
cut -d' ' -f1 "$DIR/$APK.sha256" > prebuilt/custos.sha256
