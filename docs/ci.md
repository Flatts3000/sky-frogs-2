# CI for this repo

Policy and design: `F:\hestia\docs\ci_platform_plan.md` and `~/.claude/rules/common/ci-cost.md`. Edit this file with any change to the workflows.

- Runner: `ubuntu-latest`, hardcoded in every job. This repo is public, so it never runs on self-hosted compute (the AWS fleet or the laptop): a fork PR would run its code on our machines. Hosted minutes are free for public repos, so there is no cost reason to move. Do not add the `CI_RUNNER` expression and do not set `CI_RUNNER` on this repo.
- Workflows: `check.yml` is the PR gate. `release.yml` runs only on a `v*` tag and publishes to GitHub, CurseForge and Discord.
- Gate: `parse + tests` is the job meant to be the required status check on `main`. As of 2026-11-28 it is not yet required: branch protection exists but lists no status checks. It passes only when every needed job passed or was skipped on purpose.
- What the gate checks: `pack/index.toml` matches the committed files (`tools/pack_refresh.py` leaves the tree unchanged), and `packwiz curseforge export` builds. The zip is discarded, never uploaded.
- Lanes (from `.github/scripts/classify_change.sh`, tuned in `.github/ci_lanes.conf`): docs = classifier only, the pack job is skipped; workflow and full = the pack job. Anything under `pack/` or `tools/` is always full. A manual run is always full.
- Draft PRs run nothing. Marking a PR ready starts the run.
- Local check before any PR: `runq -- python tools/pack_refresh.py`, then `git status --short pack/` must be empty.
- Nightly: none. The pack only changes through PRs, and the gate checks the exact tree that merges, so there is nothing for a nightly to catch yet. Revisit when quests or KubeJS scripts land.
- Tools the jobs expect on the runner image: Go (via `actions/setup-go`), Python 3, git.
