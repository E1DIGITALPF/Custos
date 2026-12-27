#!/usr/bin/env bash
#
# Custos - release version sync
#
# Runs inside .github/workflows/release-please.yml, after release-please has opened or
# updated the release PR and before that PR is merged. It syncs module.prop (version,
# versionCode) and the landing page to the new version and commits them to the release
# PR. The squash merge, and so the vX.Y.Z tag, then holds the exact files the app is
# built from.
#
# release-please cannot write these itself: its file updaters have no way to compute
# versionCode, and module.prop cannot carry their marker comments on a value line.
set -euo pipefail

: "${GITHUB_REPOSITORY:?missing GITHUB_REPOSITORY}"
: "${GITHUB_OUTPUT:?missing GITHUB_OUTPUT}"

HEAD_BRANCH="release-please--branches--master"

# A function, so that bash has read all of it before the checkout below can replace this file.
main() {
  cd "$(dirname "$0")/../.."

  local pr_number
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
    echo "[release] no open release PR to sync."
    return 0
  fi

  git fetch --quiet --depth 1 origin "$HEAD_BRANCH"
  git checkout --quiet --detach FETCH_HEAD

  # The release PR has already written the new version here.
  local version
  version="$(jq -r '."."' .release-please-manifest.json)"
  if [[ ! "$version" =~ ^([0-9]+)\.([0-9]+)\.([0-9]+)$ ]]; then
    echo "::error::.release-please-manifest.json does not name an X.Y.Z version: '${version}'"
    return 1
  fi

  # versionCode must be a strictly increasing integer. major*10000+minor*100+patch
  # stays monotonic across semver bumps (1.3.0 -> 10300, 1.4.0 -> 10400, ...).
  local tag="v${version}"
  local code=$(( BASH_REMATCH[1] * 10000 + BASH_REMATCH[2] * 100 + BASH_REMATCH[3] ))
  echo "[release] PR #${pr_number}: ${tag} -> versionCode ${code}"

  sed -i -E "s|^version=.*|version=${tag}|"          module.prop
  sed -i -E "s|^versionCode=.*|versionCode=${code}|" module.prop
  bash tools/website/sync.sh

  git config user.name  "github-actions[bot]"
  git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
  git add module.prop website/index.html website/es/index.html website/donate/index.html website/es/donate/index.html website/llms.txt website/sitemap.xml
  if git diff --cached --quiet; then
    echo "[release] module.prop and website already in sync."
  else
    git commit --quiet -m "chore(release): sync module.prop and website for ${tag}"
    git push --quiet origin "HEAD:refs/heads/${HEAD_BRANCH}"
  fi

  # The next steps read the PR from the API: wait until it shows this commit, so that
  # they check and merge this one and not the one before it.
  local sha
  sha="$(git rev-parse HEAD)"
  for _ in {1..30}; do
    if [[ "$(gh pr view "$pr_number" --repo "$GITHUB_REPOSITORY" --json headRefOid --jq .headRefOid)" == "$sha" ]]; then
      echo "[release] release PR #${pr_number} is at ${sha}"
      echo "head_sha=${sha}" >> "$GITHUB_OUTPUT"
      return 0
    fi
    sleep 2
  done
  echo "::error::release PR #${pr_number} does not show the synced commit ${sha}"
  return 1
}

main
exit
