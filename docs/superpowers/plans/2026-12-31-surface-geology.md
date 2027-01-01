# First geology milestone · Walk a rift

Approved sequence for [#410](https://github.com/nahharris/wyram/issues/410) · [Surface geology specification](../specs/2026-12-31-surface-geology.md) · [Atlas chapter I](../../atlas/surface/geology.md)

**Demonstration.** Walk down into a rift, recognize a displaced bed across it and find a younger deposit that covers the old break. Return after reopening the world and check the same cut. Use existing materials. Track all three steps under the geology issue and deliver them in a single PR. See the [field results](../../atlas/surface/rift.md).

## 1. Walk a rift made by moving plates

**First step.** Start with the terrain a dwarf can walk.

A dwarf in a fresh Balanced world can reach a trough whose opposing sides moved apart. Generate successive seeded plate positions through the agreed ages and derive this first visible effect from their relative motion. Leave unrelated land on the existing terrain path. A fixed demonstration map or a trench painted over stationary noise cannot demonstrate the decision.

- [x] With identical initial terrain, compare separation against stationary plates. The moving case opens a trough in generated ground at a recorded site. The control leaves the test ground intact. Include a second seed and a point beyond the affected area.
- [x] Generate both sides of a boundary in both orders and different batches, including negative coordinates. Compare the same unedited blocks across runs. Reopen a fresh world after placing a marker and visit an adjacent region for the first time. The marker remains and the new side matches a clean run.
- [x] Walk from rim to floor in the installed game. Archive the build, seed, coordinates and first photograph. Record startup, per-region work and memory against the current generator at comparable settings, including a distant request.

**First obligation.** For fixed seed and saved settings, each unedited terrain sample has one final value independent of request order. Try to break this with a plate whose initial position lies outside the first requested region but whose movement crosses the shared edge. Compare a region-local reconstruction with one accounting for incoming movement. Bound how far motion can affect the requested sample. Record the counterexample or the evidence that rules it out before settling on storage or replay.

## 2. Follow a bed across the break

**Blocked by** 1. Uses the actual movement and terrain from the first walk.

- [x] Place a recognizable existing stone bed in the history before separation. Find corresponding exposed ends across the break, with a different Surface family on the far side. Keep a same-colored unrelated bed as a control.
- [x] A dwarf can collect and place the material on either side. Compare the observed displaced ends with the movement and the unbroken control. Verify the bed continues through a chunk seam and persists on reload.
- [x] Record a section and the two outcrops from the player's perspective. The test distinguishes common origin from mere color similarity.

## 3. Read the order of events in the cut

**Blocked by** 2. Needs the displaced bed as a reference.

- [x] A younger deposit covers part of the old break without inheriting its offset. Keep a nearby window open onto the earlier bed. Verify the section by digging through the cover.
- [x] Hold rock types and the movement fixed. Move the time of deposition across the event. Only material already present can inherit its displacement. Include a case where a later event cuts both beds.
- [x] Revisit the route on a fresh save and after reopening it. Pair a real view with the geological section in the Atlas and record what a player can actually infer.

## Verification

**1 January 2027 · Windows · Balanced · seed 2026.** See [plates I.37–40](../../atlas/surface/rift.md) for the development client, route and measured sections. The packaged Wyram plugin supplies the materials. The world survey uses the engine's block read and edit operations. It removes and replaces both outcrops. The client walk and excavation are separate observations. Inventory and crafting are outside these checks.

1. At X 3840 the join starts at Z −1167. The moving bank crosses the region edge at −1152. Searching only the region for initial joins loses this bank. Reconstruct both edges from the same district instead. The original trace stays within 352 blocks of the district center across its width. Movement and the outer slope add less than 224 more. The trace ends within 895 blocks along its length. Neither direction can reach the next district. Tests compare reversed requests against batches at negative coordinates on seeds 2026 and 811, with stationary ground and an unaffected point as controls.
2. The Riverlands limestone begins at Y 33 and the Woodland end at 23. Holding the edges still leaves both at 33. A separate district exposes the same material at 41 and 31. A shared block ID cannot establish common origin. The Windows and Wasm readers agreed on the chunks, heights and samples at both ends and the intervening cover in the comparison suite.
3. Moving deposition across the last episode changes the actual blocks at the join. At X 3840 sandstone at Y 42 continues from Z −1210 through −1130 across several chunks. In a separate fresh save, replace the sandstone at (3839, 42, −1167) with limestone and save before crossing east. After restarting the engine the marker remained, the neighboring sandstone continued at X 3840 and all twelve newly requested chunks (X 240–243, Y 2, Z −74 through −72) matched clean generation. The photographed shaft also survived a separate restart.

The hosted [deliberate error](https://github.com/nahharris/wyram/actions/runs/53081311815/job/164371525163) applied all earlier lowering to a new bed. Kani rejected both the reconstructed eastern height and the identity case at deposition. The [clean run](https://github.com/nahharris/wyram/actions/runs/53081936508/job/164373536288) passed the age and distant protection checks. See the [verification ledger](../../../.agents/skills/verify-wyram/SKILL.md#coverage-and-last-review) for bounds and exclusions. These checks establish the displacement rule and protected height within their bounds. Distribution, appearance and access remain field observations.

### Generation cost

Alternate spreading off and on twice in one running Windows VM. Time opening the generator with the same seed and settings, then average five requests for each 4 × 4 × 2 chunk batch starting at (234, 1, −75) and (−58999, 1, 58111). Ranges span the two passes at each setting.

| Spread in blocks | Generator open | Near batch | Far batch | Total BEAM memory after requests |
| --- | --- | --- | --- | --- |
| 0 | 10.0–12.3 ms | 25.9–36.2 ms | 25.6–28.3 ms | 132–143 MB |
| 96 | 6.7–8.7 ms | 29.2–33.2 ms | 26.5–27.0 ms | 130–140 MB |

Opening measures `WorldGenerator.open` inside the running engine. Memory is a snapshot for the whole VM in decimal MB. It excludes native allocations outside the VM. These short, warm samples do not establish a speed change, peak memory or client startup time.

## Review boundary

Review the three steps together in one PR. Apply the [shared checks](../specs/2026-12-31-surface-geology.md#testing-decisions) to each. Changes to public configuration must reach all readers in the same slice. Keep the comparison cases out of normal gameplay.

After the walk, use the measured cost and evidence of continuity to plan wider plate interactions and continental geography. Subsequent milestones cover regional formations and the material collection, erosion and soils, landforms, caves and realm crossings. The full roster of remains returns in Chapter VI.
