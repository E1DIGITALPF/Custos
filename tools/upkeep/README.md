# Upkeep watcher

Custos has to keep working as Android, Magisk and the companion app evolve. This
small automation watches the upstream pieces that the engine depends on and opens a
GitHub issue when one of them changes, so that Custos gets checked again in time.

It runs entirely inside GitHub Actions with the built-in `GITHUB_TOKEN` - there
are **no stored secrets** and nothing is tied to a personal account.

## What it checks

| Source | Why it matters |
| --- | --- |
| **Magisk** latest release (`topjohnwu/Magisk`) | New Magisk versions can change the module Action button, the WebUI bridge, Zygisk, and USB/ConfigFS behaviour. |
| **Android Security Bulletin** (`source.android.com`) | Each monthly bulletin is a prompt to re-confirm FBE key handling, USB gadget paths and `sepolicy.rule` still hold on current Android. |
| **MMRL** build on IzzyOnDroid (`com.dergoogler.mmrl`) | The app that shows the Magisk module's control panel. The watcher downloads a new build, checks its SHA-256 and commits it to `prebuilt/`. Only the module uses it; the Custos app does not. |

## How it behaves

- **Schedule:** Mondays 08:00 UTC (`.github/workflows/upkeep.yml`), plus a manual
  **Run workflow** button (`workflow_dispatch`).
- **Baselines** live in [`state.json`](state.json). Empty fields self-initialize
  silently on the first run, so a fresh setup does not raise a noisy
  "everything is new" issue. Only later *changes* are reported.
- **Output:** when something changes it opens, or comments on, a single open
  issue labelled `upkeep`. Close that issue once you have reviewed the items; the
  next change opens a fresh one.
- **Best-effort:** every network call is independent. If one source is
  unreachable that check is skipped - it never blocks the others.
- After each run the refreshed `state.json` is committed by the
  `github-actions[bot]` so the same change is not reported twice. If the default
  branch is protected against the Actions bot pushing, the run still posts the
  issue but logs a warning; allow the bot to push (or commit `state.json`
  yourself) to stop repeats.

## Running the checks locally

```sh
bash tools/upkeep/check.sh      # writes findings.md and updates state.json
```

Needs `curl`, `jq` and `unzip` (all present on GitHub runners).

## Status

Runs weekly. It only watches: a new version still needs a person
to check Custos on a phone.
