# Wyram development rules

## Feature workflow

Follow `$grill-with-docs` → `$to-spec` → `$to-tickets` → [`$pdd`](.agents/skills/pdd/SKILL.md) + `$implement`. Resume from the existing spec or approved tickets when work is already underway.

1. **`$grill-with-docs`** — Resolve design questions with the user. Record terminology in the glossary and durable decisions in ADRs.
2. **`$to-spec`** — Capture the agreed behavior, scope, correctness guarantees and test boundaries in the spec.
3. **`$to-tickets`** — Split the spec into independently verifiable slices, identify blockers and get the user's approval before publishing tickets.
4. **`$pdd` + `$implement`** — For each unblocked ticket, state one obligation before writing the behavior. Look for counterexamples, use the evidence to choose the design, then implement and test that slice. Record what the proof changed or justified.

## Verification

- Run formal checks **only on GitHub-hosted runners**, including first attempts, model exploration, deliberate mutations and clean reruns. Never run `mise run verify`, Lean, Lynx, TLC or Kani locally, including in WSL.
- Use the PR's `verification` job. For earlier feedback or a deliberate break, push the commit to a dedicated `proofs/<topic>` branch as described in the [proof guide](verification/README.md). If Actions is unavailable, report the claim as blocked.
- To try one proof or mutation, end the commit message on that branch with `Proofs: part_of_its_name`. Only the matching proofs run, and the result counts for nothing else.
- CI skips a check if the files that it reads have already passed it, and links that run in the summary of its `plan` job. That run is the evidence. When a check starts to read another file, add the file to [checks.toml](.github/ci/checks.toml).
- Before shipping, follow [verify-wyram](.agents/skills/verify-wyram/SKILL.md). Check the latest PR revision and link the runs. Record affected guarantees, assumptions, bounds, implementation tests, the failing mutation and remaining gaps. Explain any behavior outside formal scope. Keep unresolved findings visible.
- Run `mise run check` and `mise run test` locally before publishing changes. Keep Windows CI green.

## Architecture and delivery

- Keep gameplay authority and plugin contracts in Elixir. Native code owns packed voxel operations and presentation.
- Do not put a process behind every block or entity. Region actors own dense chunk data.
- The Wyram game plugin must use only the public plugin API.
- Keep native calls and renderer messages batched. Never block the renderer on a GenServer call.
- Never commit downloaded tools, generated assets, saves, logs, or build outputs.
- Make changes in an isolated worktree on a descriptive branch and publish through a PR targeting main. Never push changes directly to main; preserve unrelated checkout changes.
