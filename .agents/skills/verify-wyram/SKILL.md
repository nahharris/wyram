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
| A body that starts free never ends inside of a block, passes one or leaves the world, on its way along x, then z, then y. Missing terrain stops it. Otherwise players fall through floors and walk through walls. | `native/crates/wyram_core/src/span.rs` — `cells`, `overlaps`, `limit`. `native/crates/wyram_core/src/collision.rs` — `sweep`, `within_world` | Lean `Sweep.sweepStaysOutside`, `neverPasses` and `everyCellIsLookedAt` cover any number of blocks, every place in the world, and bodies and ways up to 8 blocks. They describe the Rust by hand and assume rounding to the nearest float. Kani runs the real functions on one cell and any `f64`: `both_ways_to_be_beside_a_block_agree` and `a_way_ends_inside_the_world` everywhere, the four `a_body_{in_front_of,behind}_a_block_stays_there_in_the_{east,west}`, `a_block_only_shortens_a_way` and `every_cell_on_the_way_is_looked_at` more than 524,288 blocks out, where rounding is worst. The test `a_body_never_enters_a_block_and_tells_the_truth_about_what_stopped_it` runs the whole sweep 12,000 times. Within `EPSILON` a body counts as outside. Excludes the chunks that the engine gathers, and a straight line between start and end. | `31c2b466c1ae1b5cb27ccafd53227f6613ebb05e` |
| A blocked side was really blocked, and the block it names is there and is the one covered most. A wrong one gives a step the grip or bounce of another block. | `collision.rs` — `sweep`, `beside`, `touch`. `span.rs` — `touches`, `covers` | Lean `Sweep.stoppedByABlock` and `oneBlockDecides`, with the scope above. Kani `a_block_ahead_that_stops_a_body_is_right_there` and `a_block_on_the_way_back_that_stops_a_body_is_right_there` on the real floats, more than 524,288 blocks out. Which of several blocks is named rests on the same generated sweeps, `the_block_covered_the_most_is_the_one_touched_and_the_lowest_of_equal_ones` and `a_block_that_the_body_has_left_is_not_the_one_touched`. Areas within 1e-6 square blocks count as equal. | `31c2b466c1ae1b5cb27ccafd53227f6613ebb05e` |
| A ray ends at the first block on its line or at its end, and always ends. A hook would hold on behind a wall, or the game would hang. | `collision.rs` — `ray`, `crossing` | Lean `Ray.firstBlock` for any terrain, with at most 9 cells per axis for 8 blocks and 65 for 64, on the crossing times that the code compares. `timesGrow` and `roomIsEnough` hold for any rounding that keeps order. They describe the Rust by hand. The test `a_ray_meets_the_first_block_that_exact_geometry_finds` runs the real ray 12,000 times against exact whole numbers, with cell, side and position within 1e-9. It may end past its line by a rounding step, about 2e-16 blocks near the origin: `a_ray_ends_no_further_than_rounding_past_its_line` holds 200,000 close calls below 1e-9. A block that the line only grazes may count or not. No Kani proof: dividing any two floats is too hard for it. | `31c2b466c1ae1b5cb27ccafd53227f6613ebb05e` |
| A body is never said to be deeper in a liquid than it is tall, and the depth is right. Otherwise dwarves float in the air or drown on land. | `native/crates/wyram_core/src/immersion.rs` — `immersion`, `settled` | Kani `a_body_is_never_deeper_than_it_is_tall` for any sum, even NaN, and all heights from 0.1 to 8. That the sum is right is tested only: `immersion_is_what_counting_small_cubes_finds` compares 1,500 bodies on a grid of eighths. Missing terrain counts as dry. | `31c2b466c1ae1b5cb27ccafd53227f6613ebb05e` |
| A press of jump, flight or hook isn't lost when a newer input replaces a waiting one, and edits keep their order. A jump would sometimes just not happen. | `native/crates/wyram_client/src/queue.rs` — `Queue`. `packet.rs` — `Presses` | The test `every_order_of_packets_keeps_the_presses_and_the_edits` runs the real queue through all 390,625 orders of eight events. Exhaustive up to that length, and no proof beyond it. Kani runs out of memory in `VecDeque`. A teleport starts the counts over on purpose. Excludes a closed connection. | `31c2b466c1ae1b5cb27ccafd53227f6613ebb05e` |
| A prediction shows at most 40 ms of the approved speed and never passes the target of a hang or a roll. The view would jump back at each snapshot. | `native/crates/wyram_client/src/replica.rs` — `sample`, `approved_delta` | Kani `a_prediction_looks_at_most_forty_milliseconds_ahead` for any age of a snapshot and three speeds, and `a_prediction_never_passes_the_target_of_a_move` for any speed up to 400 and any target up to 16 blocks away. The terrain has a stand-in; the sweep covers it. | `31c2b466c1ae1b5cb27ccafd53227f6613ebb05e` |
| Only two presses of W without Shift within 300 ms make a dwarf run, until the key is released or a menu opens. Someone who sneaks would run off an edge. | `native/crates/wyram_client/src/double_tap.rs` — `DoubleTap` | Kani `only_two_quick_presses_run` for any four events at any time in 136 years. Four reach every state and try every event on it. That `main.rs` passes on keys, Shift and menus is tested in `tapping_forward_twice_runs_until_it_is_released`. | `31c2b466c1ae1b5cb27ccafd53227f6613ebb05e` |
| Camera effects that are off leave the view alone, and effects, also the lean of a swing, never give NaN. The picture would turn black. | `native/crates/wyram_client/src/effects.rs` — `advance`, `feel`, `lean`, `up` | Kani `effects_that_are_off_change_nothing`, `the_first_frame_of_effects_is_made_of_numbers` and `a_view_that_leans_has_a_top` for speeds up to 1,000 blocks per second on each axis, any place, any hook and any direction, knowing only the ranges of `exp`, `sin` and `cos` and their values at 0. Reading the rope from a snapshot has a stand-in. Later frames are tested: `a_long_wild_journey_never_breaks_the_view` runs 300,000 with and without a swing, and holds the lean below `FURTHEST` and the top upright to 1e-4. The field of view stays within 0.001 degrees. | `fa3784b9fbcbde8477f8b41ba2c535442182c11b` |
| A rope never gets longer than its locked length and what Shift let out, up to the range. A growing rope would drop a creature into what it swings over. | `apps/wyram_plugin_api/lib/wyram/ability/rope.ex` — `pay/3`, `swing/3`. `apps/wyram_plugin_api/lib/wyram/ability/hook.ex` — `follow`, `rate` | Lynx + Lean `Rope.pay` for every float with its rounding, `Rope.payExact` and `Rope.paidOutLe` for whole numbers over any number of steps. `Swing.place` in exact numbers puts the end of the rope at its length. `character_swing_test.exs` measures the body in 200 seeded swings of 100 steps, with and without Shift, to 1e-5 blocks. Excludes terrain, which can only stop the body earlier, and floats in the placing itself. | `df501476e72f6ac4f4fcded998249f03047385d9` |
| Without pumping a swing gains no energy, and pumping has a limit. Free speed would fling players out of any swing. | `apps/wyram_plugin_api/lib/wyram/ability/rope.ex` — `energy/3`, `left/3`, `pump/3`, `most/3`, `held`, `around`, `caught`, `at_most`. `apps/wyram_plugin_api/lib/wyram/ability/hook.ex` — `pump` | Lynx + Lean `Rope.energy` and `Rope.pump` for whole numbers. `Swing.flight`, `caught`, `around`, `step`, `pump` and `pumped` are a model in exact numbers of the private float code. `Swing.swinging` and `Swing.pumping` add up an error in each step. `character_swing_test.exs` ties the model to the code with a relative tolerance of 1e-9 in each of 40,000 steps, and drives pumping to its limit. The rounding of floats has no proof. | `df501476e72f6ac4f4fcded998249f03047385d9` |
| One press of jump never both jumps and lets go of the rope, also when it waits for the ground. Both at once would throw a player off a landing. | `apps/wyram_plugin_api/lib/wyram/ability/hook.ex` — `press/3`, `update/1`, `release`. `apps/wyram_plugin_api/lib/wyram/ability/jump.ex` — `update/1`, `launch?`, `early` | Lynx + Lean `Rope.pressOnGround` and `Rope.pressOnRope` for any times. TLC `Press.OnePressOneThing`, one key, three presses, both times 5 steps of 20 ms, any terrain and other abilities. `character_swing_test.exs` presses 0 to 12 steps after an edge, right above the ground and with a slack rope. Excludes liveness, other settings of the two times and a bounce, which may still use the press for its boost. | `df501476e72f6ac4f4fcded998249f03047385d9` |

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
   mesh generation. In the sweep, let a body move on by `EPSILON` more in
   `Span::limit`. A model alone cannot detect a Rust edit. Exercise the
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
