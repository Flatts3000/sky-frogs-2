# Session context: Sky Frogs 2
Updated: 2026-11-28

## Decisions
- 2026-11-28: The repo stays public, and CI runs on GitHub-hosted `ubuntu-latest`, never the AWS fleet. Why: public repos must not use self-hosted compute (fork PRs would run on our machines), and hosted minutes are free for public repos.
- 2026-11-28: Keep Skyblock Builder (ChaoticTrials, CF 446691) for 26.1.2 instead of the datapack void-preset fallback; this is D-4. Why: it now has 26.1.2 NeoForge betas (26.1.4, 2026-10-03), so `/skyblock create` team islands are not lost.

## Rejected
- AWS fleet CI for this repo - public repo, see Decisions.
- `sky-block-mod` ("Sky Block Builder", a different mod) - unneeded now the real Skyblock Builder has a 26.1.2 build.

## In progress
- 2026-11-28: PR CI (#2) and D-4 Skyblock Builder pin (#3) are merged. Next step: launch the pack once to prove Skyblock Builder and LibX load with the stack.
- 2026-11-28: `main` has branch protection (no force push, conversation resolution) but no required status check. Next step: add `parse + tests` as required, with the user's OK.

## Pointers
- `docs/ci.md` - runner, gate and lanes for this repo.
