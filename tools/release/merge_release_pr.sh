#!/usr/bin/env bash
#
# Custos - merge the open release-please PR, if there is one.
#
# GitHub does not start a new `on: push` workflow when this merge uses
# GITHUB_TOKEN, so the Release workflow runs release-please again in the same
# job after this script succeeds. Call approve_release_pr_checks.sh first so
# the release PR's pull_request runs are not left waiting for approval.
#
# HEAD_SHA is the commit sync_version.sh left on the PR. The merge is refused if the PR
# is at any other commit, so the release is never tagged without the synced module.prop.
#
# This repository allows squash merges only.
set -euo pipefail

: "${GITHUB_REPOSITORY:?missing GITHUB_REPOSITORY}"
: "${GITHUB_OUTPUT:?missing GITHUB_OUTPUT}"

HEAD_BRANCH="release-please--branches--master"

pr_number="$(
  gh pr list \
    --repo "$GITHUB_REPOSITORY" \
    --base master \
    --head "$HEAD_BRANCH" \
    --state open \
    --json number \
    --jq '.[0].number // empty'
)"

if [[ -z "$pr_number" ]]; then
  echo "[release] no open release PR to merge."
  echo "merged=false" >> "$GITHUB_OUTPUT"
  exit 0
fi

: "${HEAD_SHA:?missing HEAD_SHA}"
echo "[release] merging release PR #${pr_number} at ${HEAD_SHA}"

merged=false
for attempt in 1 2 3 4 5 6; do
  if gh pr merge "$pr_number" --repo "$GITHUB_REPOSITORY" --squash --delete-branch --match-head-commit "$HEAD_SHA"; then
    merged=true
    break
  fi
  echo "[release] merge of #${pr_number} is not ready yet (${attempt}/6)"
  sleep 10
done

if [[ "$merged" != true ]]; then
  echo "[release] failed to merge release PR #${pr_number}" >&2
  echo "[release] if master requires reviews, enable Settings > Actions > General > Allow GitHub Actions to create and approve pull requests, and allow the workflow to merge." >&2
  exit 1
fi

state="$(gh pr view "$pr_number" --repo "$GITHUB_REPOSITORY" --json state --jq .state)"
if [[ "$state" != "MERGED" ]]; then
  echo "[release] release PR #${pr_number} is ${state}, not MERGED" >&2
  exit 1
fi

echo "[release] merged release PR #${pr_number}"
echo "merged=true" >> "$GITHUB_OUTPUT"
echo "pr_number=${pr_number}" >> "$GITHUB_OUTPUT"
