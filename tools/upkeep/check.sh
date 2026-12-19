#!/usr/bin/env bash
#
# Custos upkeep watcher
# ---------------------
# Flags upstream changes that may affect this module, so maintenance keeps pace
# with Android and the root ecosystem. Designed to run in GitHub Actions with the
# built-in GITHUB_TOKEN (no extra secrets). It:
#   1. Reads the last-seen baselines from tools/upkeep/state.json
#   2. Checks the latest Magisk release, Android Security Bulletin and MMRL build
#   3. Writes any findings to $FINDINGS_FILE (Markdown) for the workflow to post
#   4. Rewrites state.json with the new values (+ a timestamp)
#
# Empty baselines self-initialize silently: the first value seen is recorded but
# not reported, so a fresh install does not raise a noisy "everything is new"
# issue. Every network call is best-effort: a failed source is skipped, never
# fatal, so one unreachable site cannot block the others.
#
# Run it by hand with:  bash tools/upkeep/check.sh

set -uo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
STATE_FILE="$ROOT/tools/upkeep/state.json"
FINDINGS_FILE="${FINDINGS_FILE:-$ROOT/findings.md}"
UA="custos-upkeep-bot"

: > "$FINDINGS_FILE"

prev() { jq -r "$1 // \"\"" "$STATE_FILE" 2>/dev/null || printf ''; }
add_finding() { printf '%s\n' "$1" >> "$FINDINGS_FILE"; }

# Start from the existing state so sources we could not reach keep their last
# known value instead of being blanked out.
NEW_STATE="$(cat "$STATE_FILE" 2>/dev/null || echo '{}')"
set_state_str() { # key  string-value
  NEW_STATE="$(printf '%s' "$NEW_STATE" | jq --arg k "$1" --arg v "$2" '.[$k]=$v')"
}
set_state_num() { # key  numeric-value
  NEW_STATE="$(printf '%s' "$NEW_STATE" | jq --arg k "$1" --argjson v "$2" '.[$k]=$v')"
}

# --------------------------------------------------------------------- Magisk
MAGISK_PREV="$(prev '.magisk_tag')"
MAGISK_JSON="$(curl -fsSL --max-time 30 -A "$UA" \
  -H 'Accept: application/vnd.github+json' \
  ${GITHUB_TOKEN:+-H "Authorization: Bearer $GITHUB_TOKEN"} \
  https://api.github.com/repos/topjohnwu/Magisk/releases/latest 2>/dev/null || true)"
MAGISK_TAG="$(printf '%s' "$MAGISK_JSON" | jq -r '.tag_name // ""' 2>/dev/null || true)"
MAGISK_URL="$(printf '%s' "$MAGISK_JSON" | jq -r '.html_url // ""' 2>/dev/null || true)"
echo "[upkeep] Magisk latest: ${MAGISK_TAG:-unavailable} (prev ${MAGISK_PREV:-none})"
if [ -n "$MAGISK_TAG" ]; then
  set_state_str magisk_tag "$MAGISK_TAG"
  if [ -n "$MAGISK_PREV" ] && [ "$MAGISK_TAG" != "$MAGISK_PREV" ]; then
    add_finding "### New Magisk release: \`$MAGISK_TAG\` (was \`$MAGISK_PREV\`)"
    add_finding "- Release: $MAGISK_URL"
    add_finding "- Re-verify against Custos: the \`action.sh\` button, the WebUI bridge, Zygisk, and the ConfigFS / \`svc usb\` USB-lockdown behaviour."
    add_finding ""
  fi
fi

# ----------------------------------------------------------- MMRL (IzzyOnDroid)
# The pinned companion app. Read the F-Droid index to get the newest versionCode
# and its SHA-256, so the pin in customize.sh (and any bundled APK) can be bumped.
MMRL_PKG="com.dergoogler.mmrl"
MMRL_PREV_VC="$(prev '.mmrl_versioncode')"
MMRL_INDEX="$(curl -fsSL --max-time 90 --compressed -A "$UA" \
  https://apt.izzysoft.de/fdroid/repo/index-v1.json 2>/dev/null || true)"
# Fallback: some mirrors only ship the signed jar; extract the json from it.
if [ -z "$MMRL_INDEX" ] || [ "${MMRL_INDEX:0:1}" != "{" ]; then
  TMPJAR="$(mktemp)"
  if curl -fsSL --max-time 90 -A "$UA" -o "$TMPJAR" \
       https://apt.izzysoft.de/fdroid/repo/index-v1.jar 2>/dev/null; then
    MMRL_INDEX="$(unzip -p "$TMPJAR" index-v1.json 2>/dev/null || true)"
  fi
  rm -f "$TMPJAR"
fi
MMRL_LATEST="$(printf '%s' "$MMRL_INDEX" | jq -r --arg p "$MMRL_PKG" \
  '(.packages[$p] // []) | max_by(.versionCode) | "\(.versionCode)\t\(.hash)\t\(.apkName)"' \
  2>/dev/null || true)"
echo "[upkeep] MMRL latest: ${MMRL_LATEST:-unavailable} (pinned ${MMRL_PREV_VC:-none})"
if [ -n "$MMRL_LATEST" ] && [ "$MMRL_LATEST" != "null" ]; then
  MMRL_VC="$(printf '%s' "$MMRL_LATEST" | cut -f1)"
  MMRL_HASH="$(printf '%s' "$MMRL_LATEST" | cut -f2)"
  MMRL_APK="$(printf '%s' "$MMRL_LATEST" | cut -f3)"
  if printf '%s' "$MMRL_VC" | grep -qE '^[0-9]+$'; then
    set_state_num mmrl_versioncode "$MMRL_VC"
    set_state_str mmrl_sha256 "$MMRL_HASH"
    if [ -n "$MMRL_PREV_VC" ] && [ "$MMRL_VC" != "$MMRL_PREV_VC" ]; then
      add_finding "### New MMRL build: versionCode \`$MMRL_VC\` (pinned \`$MMRL_PREV_VC\`)"
      add_finding "- APK: https://apt.izzysoft.de/fdroid/repo/$MMRL_APK"
      add_finding "- SHA-256: \`$MMRL_HASH\`"
      add_finding "- Update the pin in \`customize.sh\` (\`MMRL_URL\` / \`MMRL_SHA256\`). If the APK is bundled, replace \`prebuilt/mmrl.apk\` with this build."
      add_finding ""
    fi
  fi
fi

# ------------------------------------------------- Android Security Bulletin
# Find the most recent monthly bulletin by probing the canonical page URLs
# (source.android.com/docs/security/bulletin/YYYY-MM-01) and taking the newest
# that exists (HTTP 200). More robust than scraping the index HTML. Best-effort.
BULLETIN_PREV="$(prev '.android_bulletin')"
BULLETIN_LATEST=""
for off in 0 1 2 3 4; do
  ym="$(date -u -d "$(date -u +%Y-%m-01) -${off} month" +%Y-%m-01 2>/dev/null || true)"
  [ -z "$ym" ] && continue
  code="$(curl -sS -o /dev/null -w '%{http_code}' --max-time 20 -A "$UA" \
    "https://source.android.com/docs/security/bulletin/$ym" 2>/dev/null || true)"
  if [ "$code" = "200" ]; then BULLETIN_LATEST="$ym"; break; fi
done
echo "[upkeep] Android bulletin latest: ${BULLETIN_LATEST:-unavailable}"
if [ -n "$BULLETIN_LATEST" ]; then
  set_state_str android_bulletin "$BULLETIN_LATEST"
  if [ -n "$BULLETIN_PREV" ] && [ "$BULLETIN_LATEST" != "$BULLETIN_PREV" ]; then
    add_finding "### New Android Security Bulletin: \`$BULLETIN_LATEST\` (was \`$BULLETIN_PREV\`)"
    add_finding "- Bulletin: https://source.android.com/docs/security/bulletin/$BULLETIN_LATEST"
    add_finding "- Re-confirm Custos's assumptions still hold on current Android: FBE key handling, USB gadget / ConfigFS paths, and \`sepolicy.rule\`."
    add_finding ""
  fi
fi

# ----------------------------------------------------------------- Persist state
if printf '%s' "$NEW_STATE" | jq -e . >/dev/null 2>&1; then
  printf '%s' "$NEW_STATE" \
    | jq --arg ts "$(date -u +%Y-%m-%dT%H:%M:%SZ)" '.updated_utc=$ts' > "$STATE_FILE"
else
  echo "::warning::upkeep: could not rebuild state.json; leaving it unchanged" >&2
fi

# ----------------------------------------------------------------------- Report
if [ -s "$FINDINGS_FILE" ]; then
  echo "Upkeep: upstream changes found:"
  cat "$FINDINGS_FILE"
  [ -n "${GITHUB_OUTPUT:-}" ] && echo "changed=true" >> "$GITHUB_OUTPUT"
else
  echo "Upkeep: no upstream changes."
  [ -n "${GITHUB_OUTPUT:-}" ] && echo "changed=false" >> "$GITHUB_OUTPUT"
fi
exit 0
