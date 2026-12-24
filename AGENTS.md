# Wyram development rules

- Keep gameplay authority and plugin contracts in Elixir. Native code owns packed voxel operations and presentation.
- Do not put a process behind every block or entity. Region actors own dense chunk data.
- The Wyram game plugin must use only the public plugin API.
- Keep native calls and renderer messages batched. Never block the renderer on a GenServer call.
- When designing or changing a correctness guarantee, use [`$pdd`](.agents/skills/pdd/SKILL.md) to state the obligation and look for counterexamples before implementing it. Record how the evidence shaped the design.
- Use `mise run check` and `mise run test` before publishing changes. Keep Windows CI green.
- Before shipping a feature, follow [verify-wyram](.agents/skills/verify-wyram/SKILL.md) and run `mise run verify`. Prove or model-check new and affected correctness guarantees, exercise the implementation, and record assumptions, bounds, a failing mutation and remaining gaps in the PR. Explain any behavior outside formal scope. Keep unresolved findings visible.
- Never commit downloaded tools, generated assets, saves, logs, or build outputs.
- Make changes in an isolated worktree on a descriptive branch and publish through a PR targeting main. Never push changes directly to main; preserve unrelated checkout changes.
