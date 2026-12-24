---
name: verify-wyram
description: "Use before shipping Wyram features or changing a verified guarantee. Prove Elixir with Lynx and Lean, check TLA+ protocols, verify Rust with Kani, and audit implementation drift."
---

# Verify Wyram

Run `mise run verify` from the repo root. Read [the proof guide](../../../verification/README.md)
for setup, evidence types, extension points and the handoff format. Also run
`mise run check` and `mise run test` on Windows. A blocked tool leaves its
claim open. Keep runtime authority in Elixir and use the public plugin API.

## Coverage and last review

Paths are relative to the repo root. Each row records the product revision
last compared with its check. Read the source at the working revision too.

| Promise and harm | Product code | Evidence and scope | Sync commit |
| --- | --- | --- | --- |
| Each signed axis has one chunk and local offset. A bad split sends edits across seams. | `apps/wyram_engine/lib/wyram/engine/world.ex` — `address/1`, Elixir `Integer.floor_div/2` and `Integer.mod/2` | Lynx + Lean `Address.address` and `Address.fromLocal` connect the implementation to `Packed.splitAxis` for every signed integer triple and 16³ chunks. `apps/wyram_engine/test/packed_address_test.exs` samples 36 negative X/Z positions via live edits. Excludes world bounds, routing and storage. | `880e702fa4bbfd4fe24c6263b4bad54c90b70ed4` |
| Two local blocks cannot share an index. Aliasing would corrupt edits. | `native/crates/wyram_core/src/lib.rs` — `index` | Lean `Packed.roundTrip` and `Packed.distinct` for 16³. Kani `packed_address` exercises actual Rust on all x86-64 usize triples including invalid ones. No claims about allocation, NIFs or persistence. | `aee58451806dbaead08611a4e951912599835190` |
| Never accept an obsolete mesh completion. Late work could restore edited or unloaded terrain. | `native/crates/wyram_client/src/world.rs` — `invalidate`, `forget`, `mesh_job`, `mesh_is_current`. `native/crates/wyram_client/src/meshing.rs` — `MeshPipeline::update` | TLC `Mesh.NoStaleUpload`, one key, one job, three fresh generations, no wrap. Rust tests `unload_reload_and_descriptor_changes_reject_old_results` and `work_is_bounded_and_stale_results_never_upload`. Excludes liveness, GPU display and terrain handover. | `aee58451806dbaead08611a4e951912599835190` |
| Packets from before a teleport or out of order move nobody, and every press of jump, flight or the hook counts once. Otherwise a key does nothing, or a character jumps twice or runs on from where it no longer is. | `apps/wyram_engine/lib/wyram/engine/characters.ex` — the input messages, `earlier`, `start_over`. `apps/wyram_plugin_api/lib/wyram/character/input.ex` — `press/2` | TLC `Presses` with 3 packets, 1 press of each kind, 1 teleport, 2 clients, and with 2 packets, 2 presses, 1 teleport, 1 client: `CurrentEpoch`, `InOrder`, `SwitchesOnce`, `JumpsOnce`, `JumpsSoon`. Lynx + Lean `Press.released`, `Press.pressed` and `Press.unchanged` connect `press/2` to the model for every count. `characters_test.exs` replays the protocol. A Space that stays down through a pause of 250 ms, a menu or a teleport counts once more. | `bbe15d07dc015f6a5462112cbb174d3aca85a710` |
| While an action goes on, only its owner moves the creature. An ability that fails changes nothing for others. Otherwise two abilities would fight over a creature, or a broken plugin would throw it around. | `apps/wyram_plugin_api/lib/wyram/character/runner.ex` — `walk/5`, `visit/5`, `runs?/3`, `action?/2`, `react/3`, `act/2`, `stay/1` | Lynx + Lean `Runner.*` for any abilities, any number of them and any order. An action starts only for its own ability, where the turn is free. That `free` and `passed` fit together over a whole step is tested in `character_ability_test.exs`, not proved. | `bbe15d07dc015f6a5462112cbb174d3aca85a710` |
| No ability makes a creature faster than its body allows. Otherwise it could outrun loaded terrain and collision. | `apps/wyram_plugin_api/lib/wyram/character/motion.ex` — `limit/2`, `integrate/3`, `redirect/7` | Lynx + Lean `Limits.*` on the floats of the game. Up and down the limit is exact, sideways it is within a relative 1/2^47. Bodies from 0.01 to 100 blocks per second, proposals up to 1,000,000. `character_promises_test.exs` plays 48,000 steps with all abilities. | `bbe15d07dc015f6a5462112cbb174d3aca85a710` |
| From the ground, hands take no edge higher than the reach, and the feet stay less than a block above it, by any sequence of jump, scramble, hang and leap. Otherwise walls that should stop a player don't. | `apps/wyram_plugin_api/lib/wyram/ability/` — `edge.ex` `ground/4`, `hang.ex` `in_reach?/2`, `leap/1`, `climb/1`, `lift/1`, `scramble.ex` `highest/1` | Lynx + Lean `Reach.*`, `Rise.*` and `Climb.*` bound each function. `Trace.reach` follows by induction for up to 300,000 steps in the air, gravity from 36, a reach from 2 to 8 blocks and hands that pull at up to 8 blocks per second. The player has 36, 4 and 6. `Trace.reached` shows that the bound is met. That each step of the engine is a step of the trace is tested by `character_promises_test.exs`. Excludes flying, bouncing, liquids and ropes, and trusts the native sweep to go no further than it was told. | `bbe15d07dc015f6a5462112cbb174d3aca85a710` |
| A rope lets a creature get no further from the hook than its length, or than it was. Otherwise it stretches, or pulls. | `apps/wyram_plugin_api/lib/wyram/ability/hook.ex` — `arrive/1`, `hold/3`, `distance/2` | Lynx + Lean `Rope.arrive`: a place that it keeps is within 1/400,000 of a block of that. Otherwise it always asks for another place. `character_promises_test.exs` checks the steps of the engine. The swing isn't covered. | `bbe15d07dc015f6a5462112cbb174d3aca85a710` |
| Bounces lose speed and end, and a press adds no height beyond `highest` or the impact. Otherwise a trampoline is a way to fly. | `apps/wyram_plugin_api/lib/wyram/ability/bounce.ex` — `boosted/3`, `speed/3`, `bounces/1` | Lynx + Lean `Bounce.boosted`, `Bounce.fall` and `Bounce.side`. `Bounce.ends`: fewer than 200 bounces without a press, if a flight adds no more than a twentieth to the speed. `character_promises_test.exs` checks that over 60 random drops, and `character_bounce_test.exs` late presses and walls. | `bbe15d07dc015f6a5462112cbb174d3aca85a710` |
| Swimming adds no speed beyond its pace, so leaps out of the water don't get higher. Otherwise a pool is a way to fly. | `apps/wyram_plugin_api/lib/wyram/ability/swim.ex` — `push/4` | Lynx + Lean `Swim.push`, for a part of the speed that the liquid leaves between 0 and 1. `exp` isn't translated, so that range is taken for granted. `character_promises_test.exs` leaps out 46 times. | `bbe15d07dc015f6a5462112cbb174d3aca85a710` |

## Before shipping

1. Identify each new or affected promise and its player-visible failure.
   Run the existing checks first. Inspect `git log --oneline <sync>..HEAD -- <paths>`,
   `git diff <sync> -- <paths>` and new files. Follow moves, new callers and
   other writers of the same state. Check the bounds and atomic steps against
   the implementation even on a green run.
2. For each change, record no effect, model drift, deliberate contract change
   or possible bug. Update the model from the code. For a deliberate change
   record both wordings and cite the decision. Never shrink bounds or add
   assumptions to hide a violation. Explain any necessary reduction.
3. Add the strongest appropriate check and an independent implementation
   test. Follow the proof guide. Read every TLC result with pstack
   `/statechart` when available, including passing charts. If unavailable,
   inspect TLC output and disclose the missing chart review.
4. In a throwaway copy, break the guarded behavior. Confirm the intended
   assertion fails, then discard the copy and rerun clean. For example,
   replace `Integer.floor_div` with `div` on X in `World.address/1`,
   drop X in Rust `index`, or accept any loaded key in place of the exact
   mesh generation. A model alone cannot detect a Rust edit. Exercise the
   corresponding implementation test too.
5. Replay failures against the code in order. An impossible step means drift.
   A feasible violation is a finding. Record a short trace, harm, introducing
   commit if known and a reproducible regression case. Keep product fixes
   separate and within the user's scope. Never weaken a property to get green.
6. Report **in sync**, **updated**, **bug** or **blocked** per claim. Add or
   revise the row with paths, symbols, bounds and evidence. Advance its sync
   commit only to a product revision you actually compared and checked.
   Commit the product change first when recording its SHA. Leave blocked rows
   at their prior revision. After merges, use this loop or pstack
   `/maintain-formal-verification-skill` to recover missed reviews.
