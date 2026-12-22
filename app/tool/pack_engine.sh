#!/usr/bin/env bash
#
# Packs the Custos engine (the same scripts the Magisk module ships) into the app's assets.
# Run it before `flutter build`, `flutter run` or `flutter test`, and after any engine change.
set -euo pipefail

APP="$(cd "$(dirname "$0")/.." && pwd)"
REPO="$(dirname "$APP")"
OUT="$APP/assets/engine"

# Fixed order, owner and dates: the same scripts always give the same archive and id.
tar -C "$REPO" --format=ustar --sort=name --owner=0 --group=0 --numeric-owner \
    --mtime='2020-01-01 00:00:00Z' --mode='u=rwX,go=rX' \
    -cf "$OUT/engine.tar" common config service.sh post-fs-data.sh module.prop

VERSION="$(sed -n 's/^version=//p' "$REPO/module.prop")"
printf '%s-%s' "$VERSION" "$(sha256sum "$OUT/engine.tar" | cut -c1-8)" > "$OUT/engine.id"
echo "engine $(cat "$OUT/engine.id") -> assets/engine/engine.tar"
