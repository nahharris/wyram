---
name: verify-wyram
description: "Use before shipping Wyram features or changing a verified guarantee. Prove Elixir with Lynx and Lean, check TLA+ protocols, verify Rust with Kani, and audit implementation drift."
---

# Verify Wyram

Use GitHub-hosted runners for every proof and model check. Use the PR's
`verification` job or push to `proofs/<topic>` for early checks and mutations.
Follow [the proof guide](../../../verification/README.md) and link the runs for
the revisions checked. If blocked, leave the claim open. Never fall back to
local proofs or WSL. Run `mise run check` and `mise run test` on Windows.
Keep runtime authority in Elixir and use the public plugin API.

## Coverage and last review

Paths are relative to the repo root. Each row records the product revision
last compared with its check. Read the source at the working revision too.

| Promise and harm | Product code | Evidence and scope | Sync commit |
| --- | --- | --- | --- |
| Each signed axis has one chunk and local offset. A bad split sends edits across seams. | `apps/wyram_engine/lib/wyram/engine/world.ex` — `address/1`, Elixir `Integer.floor_div/2` and `Integer.mod/2` | Lynx + Lean `Address.address` and `Address.fromLocal` connect the implementation to `Packed.splitAxis` for every signed integer triple and 16³ chunks. `apps/wyram_engine/test/packed_address_test.exs` samples 36 negative X/Z positions via live edits. Excludes world bounds, routing and storage. | `880e702fa4bbfd4fe24c6263b4bad54c90b70ed4` |
| Two local blocks cannot share an index. Aliasing would corrupt edits. | `native/crates/wyram_core/src/lib.rs` — `index` | Lean `Packed.roundTrip` and `Packed.distinct` for 16³. Kani `packed_address` exercises actual Rust on all x86-64 usize triples including invalid ones. No claims about allocation, NIFs or persistence. | `aee58451806dbaead08611a4e951912599835190` |
| A chunk is called plain only if computing each of its blocks gives that one block. Otherwise caves, ground, plants or structures are missing until someone edits there. | `native/crates/wyram_core/src/worldgen/plain.rs` — all functions. `native/crates/wyram_core/src/worldgen/mod.rs` — `natural_block`, `carver`, `opens`, `add_structures`. `native/crates/wyram_core/src/worldgen/features.rs` — `touches` | Kani on the real functions: `every_column_of_a_plain_chunk_counts` (all 256 columns), `joined_columns_agree` with Lean `Columns.all_count`, `a_plain_chunk_holds_one_block_everywhere`, `no_cave_is_missed`, `no_rift_is_missed`, `no_carver_is_forgotten` (up to four carvers), `a_feature_stays_within_its_reach`, `far_structures_change_nothing`, `accepted_settings_are_in_range`. Every chunk in reach, two biomes, one plant, heights within a million. Noise is arbitrary within `Noise.limits_hold`. Rust tests in `worldgen_plain.rs` compare real worlds. Not proven: that `structures::Instance::touches` covers all parts of a structure, and that `compute` writes each block to its place. | `3e02133bb520939b9ef51ebb8f96303ef573b1b4` |
| Noise in a box stays within its limits. Otherwise a plain chunk could hide a cave. | `native/crates/wyram_core/src/worldgen/noise.rs` — `sample`, `limits` | Lean `Noise.limits_hold`: one to five octaves, any random numbers from 0 to 1, any box, all rounding, slack 2^-35. Assumes nearest rounding, exact integers and `floor`, and lattice positions in 32 bits. The definitions are a copy in Lean. `NoiseCheck.lean` compares it with the Rust code bit by bit in 2,000 cases. Kani `random_numbers_lie_between_0_and_1`. | `3e02133bb520939b9ef51ebb8f96303ef573b1b4` |
| A single block and full chunk data are never mistaken for each other. Data of any other size is refused. Otherwise a chunk turns into other blocks. | `native/crates/wyram_core/src/chunk_data.rs` — `parse`, `get`, `to_vec`. `apps/wyram_engine/lib/wyram/engine/chunk_data.ex` — `full/1`, `is_single`, `is_full` | Kani `only_two_sizes_are_chunk_data` (any size), `a_single_block_is_at_every_place`, `a_single_block_expands_to_every_place`, `full_data_holds_two_bytes_for_each_place`. Lynx + Lean `ChunkData.fullStays`, `singleFills`, `othersFail` for every Elixir term. Tests in `chunk_data_test.exs` and `region_save_test.exs`. Not proven: `ChunkWire.encode_chunk/1`, which Lynx cannot translate, and the client's `chunk_wire.rs`. Both have tests. | `3e02133bb520939b9ef51ebb8f96303ef573b1b4` |
| An edit changes exactly one block, also in a plain chunk. A batch changes exactly its blocks or nothing. Otherwise blocks appear or vanish elsewhere. | `native/crates/wyram_core/src/lib.rs` — `write_block`, `put`. `native/crates/wyram_core/src/batch.rs` — `compare_write` | Kani `an_edit_of_a_plain_chunk_changes_one_block`, `an_edit_of_a_full_chunk_changes_one_block`, `a_batch_changes_exactly_its_blocks_or_nothing` (up to three edits of a plain chunk). Rust test `an_edit_reaches_every_corner_and_leaves_all_other_places_alone`. Excludes the NIF and the order of edits in Elixir. | `3e02133bb520939b9ef51ebb8f96303ef573b1b4` |
| A simple hill chunk without a world generator is plain only if it holds one block. | `native/crates/wyram_core/src/lib.rs` — `plain_hill`, `hill_block`, `terrain_height` | Kani `a_plain_hill_holds_one_block` for any seed, place and palette. Rust test `layers_above_and_below_the_surface_are_single_blocks`. | `3e02133bb520939b9ef51ebb8f96303ef573b1b4` |
| A distant column made as runs holds the blocks that visiting each place gives. Otherwise land in the distance has holes, extra layers or walls that vanish up close. | `native/crates/wyram_core/src/worldgen/layers.rs` — `Layers`, `solid_below`. `runs.rs` — `Runs::push`, `change`, `cover`, `thicken`. `settings.rs` — `Carver::reaches`, `Carver::open_down_to` | Kani, module `columns`, runs these functions at one arbitrary height within 4,096 blocks of zero: one step of `Layers::runs` for any layers and floors, 3 pushes, 3 runs with 3 changed blocks, 4 runs over 4, 5 runs to thicken with cells of 1 to 16, 8 steps of the search. Lean `Runs.change_is_visited`, `Runs.cover_is_visited` and `Runs.borders_are_visited` extend change, cover and the layers to any number of runs and blocks, on a model of the loops. `tests/worldgen_distant.rs` compares tiles with chunks in seven kinds of worlds. Noise is arbitrary input. Excludes the reach and shape of plants and structures, the summary of edits, packing, more than 5 runs to thicken, and speed. | `560efc6ceae460226433d4af47f8aa803cd4eeaf` |
| Never accept an obsolete mesh completion. Late work could restore edited or unloaded terrain. | `native/crates/wyram_client/src/world.rs` — `invalidate`, `forget`, `mesh_job`, `mesh_is_current`. `native/crates/wyram_client/src/meshing.rs` — `MeshPipeline::update` | TLC `Mesh.NoStaleUpload`, one key, one job, three fresh generations, no wrap. Rust tests `unload_reload_and_descriptor_changes_reject_old_results` and `work_is_bounded_and_stale_results_never_upload`. Excludes liveness, GPU display and terrain handover, which has its own rows. | `aee58451806dbaead08611a4e951912599835190` |
| Each place in view is drawn by its chunk or by distant terrain, never by both, and never by neither once it was drawn. Dropped terrain does not stay. A break shows holes, doubled land or ghosts. | `native/crates/wyram_client/src/distant/coverage.rs` — `Coverage`. `native/crates/wyram_client/src/distant/mod.rs` — `Distant::receive`, `forget`, `prepare`. `native/crates/wyram_client/src/main.rs` — `replace_mesh`, `forget_mesh`, `render` | TLC `Handover.NeverTwice`, `NeverLost`, `NoGhost`, `MarkMeansMesh`: one place, two rings, six packets, four mesh generations. Rust tests `every_state_of_a_column_keeps_its_places_drawn` (all 27 states of two layers and two rings), `loading_editing_and_dropping_chunks_never_uncovers_a_place` and `every_place_is_drawn_once_in_any_order`. Excludes the count in `unfinished`, liveness, the limit of 16,384 waiting chunks, places that were never drawn and the calls in `main.rs`, which only the model describes. | `c61a425dbdd81719db416fc653f7049f3acecf40` |
| A mark belongs to one place, a tile to its columns, and nothing goes while it is needed. A break hides terrain far away or opens holes. | `native/crates/wyram_client/src/distant/place.rs` — all functions but `loaded` | Kani `marks_belong_to_one_place` (places less than 512 columns and 128 layers apart), `tiles_cover_the_columns_that_find_them`, `the_finest_ready_ring_owns_a_column`, `a_released_chunk_leaves_no_hole`, `a_released_tile_leaves_no_hole` on the real file: all marks, 1 to 128 layers, rings 1 to 4, positions of blocks with 32-bit coordinates. | `c61a425dbdd81719db416fc653f7049f3acecf40` |
| Engine and client agree on which chunks belong to the ball. A difference opens holes, or the client waits for chunks that never come. | `apps/wyram_engine/lib/wyram/engine/chunk_stream.ex` — `box/4`, `loaded?/3`. `native/crates/wyram_client/src/distant/place.rs` — `loaded` | One rule, x² + y² + z² ≤ radius² with the layer in the world, stated in Lean and Kani. Lynx + Lean `Near.ball`: the translated functions for every center, world and radius from 0. Kani `the_client_expects_the_ball` on the real file: radius 1 to 11, 1 to 128 layers, positions of blocks with 32-bit coordinates. The loops around both are only tested: `a ball holds exactly the chunks within its radius that lie in the world` in `chunk_stream_test.exs`, `the_columns_around_a_player_hold_exactly_the_ball` in `coverage_tests.rs`. Excludes the order of loading, full columns, and that both sides hold the same center, radius and world at the same time. | `c61a425dbdd81719db416fc653f7049f3acecf40` |
| Engine and client show the same number of rings, the fewest from 1 to 4 that reach 22 chunks. A difference leaves land missing in the distance or the settings refused. | `apps/wyram_engine/lib/wyram/engine/distant_terrain.ex` — `least_rings/1`. `native/crates/wyram_client/src/rings.rs` — `least_rings` | Near radius 2 to 11. Lynx + Lean `Near.rings` on the translated function, and `Near.oneFewest`: only one number follows the rule. Kani `the_client_shows_the_fewest_rings_that_reach_far_enough` on the real file. A near radius of 1 can't reach 22 chunks. Both sides then give 4, which only the tests `distant terrain always reaches at least 352 blocks` and `distant_terrain_always_reaches_at_least_352_blocks` check. Excludes how settings raise a smaller number. | `c61a425dbdd81719db416fc653f7049f3acecf40` |
| The shader leaves out the faces that the client expects. A difference shows doubled land or cracks. | `native/crates/wyram_client/src/distant/coverage.wgsl` — `gives_way` | Not proven. `the_shader_finds_the_same_owner_and_mark_as_the_client` compares 262,144 random faces on the graphics card, and `land_has_no_cracks_wherever_loaded_chunks_and_distant_terrain_meet` looks for cracks in generated land. Both are run by hand. | `777a6dd30787eb0cda2deef9d91d4a7038e74823` |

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
   test. Review the hosted TLC output, including passing runs. Use pstack
   `/statechart` only on a GitHub-hosted runner. If no chart is available,
   disclose the missing chart review.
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
