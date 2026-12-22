#!/usr/bin/env bash
#
# Custos upkeep watcher
# ---------------------
# Flags upstream changes that may affect Custos, so maintenance keeps pace
# with Android and the root ecosystem. Designed to run in GitHub Actions with the
# built-in GITHUB_TOKEN (no extra secrets). It:
#   1. Reads the last-seen baselines from tools/upkeep/state.json
#   2. Checks the latest Magisk release and Android Security Bulletin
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
    add_finding "- Re-verify against Custos: the root shell the app opens, the \`post-fs-data.d\` and \`service.d\` hooks, and the ConfigFS / \`svc usb\` USB-lockdown behaviour."
    add_finding ""
  fi
fi

# ------------------------------------------------- Android Security Bulletin
# Android ships a monthly Security Bulletin (patch level YYYY-MM-01). Rather than
# scrape or probe Google's docs (unreliable from CI: bot-UA blocks, redirects and
# client-rendered markup all defeat it), fire a re-verify nudge when the calendar
# month rolls over. Deterministic and network-free; the maintainer confirms the
# bulletin itself. The weekly Monday cron catches each new month near publish day.
BULLETIN_PREV="$(prev '.android_bulletin')"
BULLETIN_LATEST="$(date -u +%Y-%m-01)"
echo "[upkeep] Android patch month: $BULLETIN_LATEST (prev ${BULLETIN_PREV:-none})"
set_state_str android_bulletin "$BULLETIN_LATEST"
if [ -n "$BULLETIN_PREV" ] && [ "$BULLETIN_LATEST" != "$BULLETIN_PREV" ]; then
  add_finding "### New month - re-check the Android Security Bulletin (\`$BULLETIN_LATEST\`)"
  add_finding "- Bulletin (Google publishes it early each month): https://source.android.com/docs/security/bulletin/$BULLETIN_LATEST"
  add_finding "- Re-confirm Custos's assumptions still hold on current Android: FBE key handling and USB gadget / ConfigFS paths."
  add_finding ""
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
