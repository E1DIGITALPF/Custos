#!/usr/bin/env bash
#
# Builds the release APK with the version in module.prop, so the app, the engine it
# carries and the GitHub Release always share one number. The emulator needs android-x64.
set -euo pipefail

APP="$(cd "$(dirname "$0")/.." && pwd)"
PROP="$(dirname "$APP")/module.prop"
cd "$APP"

NAME="$(sed -n 's/^version=v//p' "$PROP")"
CODE="$(sed -n 's/^versionCode=//p' "$PROP")"

tool/pack_engine.sh
flutter build apk --release --target-platform "${1:-android-arm64}" \
    --build-name "$NAME" --build-number "$CODE"
