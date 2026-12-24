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
| Never accept an obsolete mesh completion. Late work could restore edited or unloaded terrain. | `native/crates/wyram_client/src/world.rs` — `invalidate`, `forget`, `mesh_job`, `mesh_is_current`. `native/crates/wyram_client/src/meshing.rs` — `MeshPipeline::update` | TLC `Mesh.NoStaleUpload`, one key, one job, three fresh generations, no wrap. Rust tests `unload_reload_and_descriptor_changes_reject_old_results` and `work_is_bounded_and_stale_results_never_upload`. Excludes liveness, GPU display and terrain handover. | `aee58451806dbaead08611a4e951912599835190` |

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
