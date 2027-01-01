# Surface geology · From the rift to the four realms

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

The owner expanded the same PR to all of #410. The field results below extend the three rift steps. The full roster of remains returns in Chapter VI.

## Regional geology

[Product and regression tests](https://github.com/nahharris/wyram/tree/fe9550621ad3613d1e362f48f7fc66bb66031772) · [Release survey and exceptions](../../atlas/surface/crossings.md)

4. **Keep the Ocean reachable.** Two neighboring land envelopes must leave a passage even west or north of zero. A signed remainder mishandles negative positions. Use Euclidean division, center the district and fade the shelf before radius 9,850. The [hosted mutation](https://github.com/nahharris/wyram/actions/runs/53124849596/job/164508136838) grew the radius to 10,000. Kani rejected `ocean_passage(x, z)`. The [restored run](https://github.com/nahharris/wyram/actions/runs/53124849609/job/164508125032) passed the signed edge and distant band checks. The first pair of builds stopped on a moved palette in the comparison fixtures. Cloning the shared settings let both harnesses run. The tested offset and envelope functions are unchanged in the product commit. Kani covers the predicate, excluding final relief, structures, navigation and edits. At 16,384 positions on each of two test worlds the Rust survey counted 10,027 and 9,896 sea columns. The tolerance is 55–65%. The [Atlas](../../atlas/surface/crossings.md) distinguishes mainland and island starts from walking distances.
5. **Retain parentage.** Using the present position for both source ages silently moves younger beds through older events. Rewind only the relative travel since each formation was laid down. Earlier joins, shear and differential uplift leave separate belts. Lookup spans a fixed number of ages and reaches regardless of visits. The game registers 88 ordinary varieties and 57 deposit, mineral, soil, transport and altered entries. Existing fossil wood and bone retain their own identities. Missing saved palettes use the original path. The native and Wasm readers agree across the rift, salt basin and deep rock on the comparison seeds.
6. **Keep transported material recoverable.** Preserve the former catchment and its cobbles, then apply bounded mineral lenses, local weathering and soil. A surface cap hid shallow placer grains. Reusing the selection bit for the metal could also exclude one metal. The generated river test now recovers both silver and gold. Plain and computed chunks agree, including an ocean column. A separate no-Underworld test guards the lowest block in chunks and tiles. Selected slopes, weathered contacts, glacial and coastal deposits and dry basins combine with the existing family relief. Active weather and flowing drainage belong to later chapters.
7. **Cross realm boundaries.** Preserve a parent seam beneath altered stone and permit low islands to meet high ridges. Local openings distinguish dissolution, lava, fracturing, collapse, ledges, surf, melting and springs. Mineral pockets add crystal-lined spaces. Flooded cuts must carry sea water across the dry side of the shore. Existing cave groups, descents and sealed chambers remain in use. A populated route must work in reverse without root support. The release survey checks clearance with the packaged dwarf and records unsuccessful starts as well as successes.
8. **Build and return.** The hotbar samples a nearby placeable block by its existing ID. The client test covers selection and rejection. The packaged game checks all 145 IDs and icons, steps the dwarf down the rift with walking input and removes and replaces limestone on each bank through player reach and overlap checks. Fresh saves recover terrain, an edited plain bed and original generation settings. The legacy test reopens old terrain with its original IDs. The automated release test runs the engine headlessly and checks client startup separately. It does not replay a physical mouse click or check crafting. The earlier photographs retain their original build dates.

### Regional generation cost

Using the same near and far requests as above, alternate the empty and complete geological palettes twice in a running Windows release engine. Keep rift spreading at 96. Readings include the whole VM for memory and exclude native allocations outside it.

| Palette | Open | Near batch | Far batch | Total BEAM memory |
| --- | --- | --- | --- | --- |
| Empty | 6.6–7.2 ms | 22.3–27.4 ms | 17.4–21.2 ms | 121–136 MB |
| Complete | 6.8–7.1 ms | 26.4–29.5 ms | 6.3–6.6 ms | 123–124 MB |

The remote columns can contain different terrain between configurations. A cheap empty batch can dominate the difference. This is a bounded cost observation during other test activity, with no claim of a speedup.
