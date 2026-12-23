#!/usr/bin/env bash
#
# Custos - approve and wait for checks on the open release-please PR.
#
# release-please opens that PR with GITHUB_TOKEN. GitHub then starts
# pull_request workflows on it in an approval-required state. If the Release
# workflow squash-merges the PR while those runs are still waiting, GitHub
# marks them failed ("required approval but was not approved before it
# expired"). This script approves the waiting runs and waits until they finish
# so the release PR can go green before it is merged.
set -euo pipefail

: "${GITHUB_REPOSITORY:?missing GITHUB_REPOSITORY}"

HEAD_BRANCH="release-please--branches--master"
APPEAR_SECONDS="${RELEASE_PR_CHECKS_APPEAR_SECONDS:-120}"
WAIT_SECONDS="${RELEASE_PR_CHECKS_WAIT_SECONDS:-600}"
POLL_SECONDS="${RELEASE_PR_CHECKS_POLL_SECONDS:-5}"

pr_json="$(
  gh pr list \
    --repo "$GITHUB_REPOSITORY" \
    --base master \
    --head "$HEAD_BRANCH" \
    --state open \
    --json number,headRefOid \
    --jq '.[0] // empty'
)"

if [[ -z "$pr_json" ]]; then
  echo "[release] no open release PR; skipping check approval."
  exit 0
fi

pr_number="$(jq -r '.number' <<<"$pr_json")"
sha="$(jq -r '.headRefOid' <<<"$pr_json")"
echo "[release] waiting for pull_request checks on release PR #${pr_number} (${sha})"

list_runs() {
  gh api \
    --method GET \
    "repos/${GITHUB_REPOSITORY}/actions/runs?head_sha=${sha}&event=pull_request&per_page=50" \
    --jq '.workflow_runs[] | [.id, .name, .status, (.conclusion // "")] | @tsv'
}

needs_approval() {
  local status="$1"
  local conclusion="$2"
  [[ "$status" == "action_required" || "$status" == "waiting" || "$conclusion" == "action_required" ]]
}

approve_run() {
  local run_id="$1"
  local name="$2"
  echo "[release] approving ${name} run ${run_id}"
  gh api --method POST "repos/${GITHUB_REPOSITORY}/actions/runs/${run_id}/approve" >/dev/null
}

deadline=$((SECONDS + APPEAR_SECONDS))
runs=""
while (( SECONDS < deadline )); do
  # The release branch can move if release-please updates the PR again.
  sha="$(gh pr view "$pr_number" --repo "$GITHUB_REPOSITORY" --json headRefOid --jq .headRefOid)"
  runs="$(list_runs || true)"
  if [[ -n "$runs" ]]; then
    break
  fi
  sleep "$POLL_SECONDS"
done

if [[ -z "$runs" ]]; then
  echo "[release] no pull_request checks started for release PR #${pr_number}; continuing."
  exit 0
fi

deadline=$((SECONDS + WAIT_SECONDS))
while (( SECONDS < deadline )); do
  sha="$(gh pr view "$pr_number" --repo "$GITHUB_REPOSITORY" --json headRefOid --jq .headRefOid)"
  runs="$(list_runs || true)"
  if [[ -z "$runs" ]]; then
    sleep "$POLL_SECONDS"
    continue
  fi

  pending=0
  failed=0
  while IFS=$'\t' read -r run_id name status conclusion; do
    [[ -z "${run_id}" ]] && continue
    if needs_approval "$status" "$conclusion"; then
      approve_run "$run_id" "$name"
      pending=1
      continue
    fi
    case "$status" in
      queued|in_progress|pending|requested|waiting)
        pending=1
        ;;
      completed)
        case "$conclusion" in
          success|skipped|neutral)
            ;;
          *)
            echo "[release] ${name} run ${run_id} finished with ${conclusion}" >&2
            failed=1
            ;;
        esac
        ;;
      *)
        pending=1
        ;;
    esac
  done <<<"$runs"

  if (( failed )); then
    exit 1
  fi
  if (( pending == 0 )); then
    echo "[release] release PR #${pr_number} checks are green."
    exit 0
  fi
  sleep "$POLL_SECONDS"
done

echo "[release] timed out waiting for release PR #${pr_number} checks" >&2
exit 1
