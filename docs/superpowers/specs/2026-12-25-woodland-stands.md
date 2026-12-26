# Woodland across the Surface

Continue the [first build](2026-12-25-woodland-surface.md) with the agreed [family](../../game-design/woodland.md), [tree studies](../../game-design/woodland-trees.md) and [physical detail](../../game-design/woodland-details.md). Finish Woodland before adding another family. The test world for the first build is an existing save.

## Playable slices and obligations

1. **Grow a stand.** Keep a single Surface biome. In any valid grove, pick at most one of seven tree forms for each planting opportunity. Repeating seven independent 80% draws on one hillside would multiply tree cover and let roots compete for the same space. Share the grid instead. Keep a dominant and companion wood over many clearings. Apply separate stand and magic fields. Preserve ordinary land without light effects.
2. **Build in the wood.** Every tree part retains its species, including after placement. Keep historical materials to read earlier saves. Keep the three ages of giant trees, the Crownbacks, burial, placement distances and existing structure slots. Check the actual installed plugin and a restart with edits. This slice and the first can proceed together.
3. **Read the ground.** Use the same column to choose rock, soil and tree preferences. Widespread Bluebell Wood, Nursery Wood and Hazel Banks should have different vegetation and exposed materials. Keep openings and support visible. Associate Root Vaults with a real passage and Hollow Wood with the existing giants. Interleave bark with ordinary oaks where magic allows it. Work from the first two slices.
4. **Touch the plants.** Require passable, individually targetable sprays and a solid crown core. Leaf litter adds one horizontal cutout to the supporting face. A solid layer would hide the soil and lift a walker by an eighth. Keep the soil visible through the drawing and in reach of a hook. A downward edit lifts the litter alone. Preserve the same contact for thin wood and low layers under water and on land. A grounded walker with headroom climbs up to half a block per step. Check consecutive half steps, a blocked rise of five eighths, moving onto a pad, stepping into mud, reaching through flowers, landing on a Puffcap and lifting a submerged reed. Group visual changes without per-plant processes. Keep dusk color local to bark. This needs the palette in slice 2.
5. **Walk and revisit.** Verify chunk, point and batched generation on both sides of chunk borders, including negative coordinates and the first cell of air in a new chunk. Never claim a plain air chunk where a clump can grow. Regenerate an edited world under its saved settings. Check forms in the client, package size and matched costs. This follows all four slices.

## Boundaries

Use the current building and placement tools. Preserve distinct block identities for later recipes. The wider inventory economy, live forest succession, seasons, magic storms and the other families have their own design work. Candidate encounters and measurements in the studies guide the implementation. They do not promise a particular arrangement at every site.

Use the engine and plugin suites on Windows. Run verification and deliberate breaks only on hosted runners. The older branch geometry argument applies to its original builder. Exercise the new forms and world distribution separately.

## Field checks

In a new world with seed 2026, walk west from spawn to the granite outcrop at `633 11 678`. A second outcrop at `716 31 720` crosses a chunk boundary. A shoulder near `704 80 1008` has granite gravel under grass. Dig through a cap and look at its sides from the cut. The lower pixels and bottom use the same mineral drawings as the soil. Carry the cap to another site and it keeps its soil.

At `634 70 739`, use a 70-degree field of view, near radius 11 and three distant rings. At noon, tilt the camera from the clouds to just below the horizon. On an early build the sky abruptly went dark on both DirectX 12 and Vulkan. Distant terrain kept the blue of the air and looked like holes in the sky. The sky and rain now share the world pipeline layout, so drawing nearby foliage before the sky keeps the same light bindings. The GPU check in `view_sheets.rs` samples the same patch of daylight with and without reeds.

### Local timing notes

These measurements are exploratory. They come from a Windows laptop during builds and playtesting. They cannot establish the [frame-time target](../../game-design/woodland-details.md#a-performance-check-for-the-first-playable-study).

- With a warm native generator, sample 630 terrain chunks near spawn in batches of up to 128. Six alternating runs gave a median of 407 ms for the new stands and 358 ms for a control using the old oak and boulder features on the same land, with the grove disabled. This measures generation, including the new soil fields and planting rules.
- Render the same 32-view turn in daylight in a 960 × 540 offscreen debug client at the above position. Keep all meshes loaded and omit only the crossed sheets on alternate runs, reversing order each round. On an RTX 4050 laptop GPU, the median of ten whole-turn averages per setting was 39.3 ms per frame with the sheets and 38.8 ms without. Individual averages ranged from 26 to 61 ms. This includes CPU submission and a wait for the GPU at the end of each turn. A quiet run in the optimized client is still needed for tail latency.

### Investigating a reported drop in frame rate

A player reported roughly half the usual FPS. The following offscreen comparisons at `634 70 739` isolate parts of the frame. The test world and the replay both ran on the same laptop. The replay used the performance build, clear default light at 10:00, a 70-degree field of view, near radius 11 and three distant rings. These comparisons do not establish the cause or resolution of the reported drop.

- On the RTX 4050 at 1880 × 1210, alternate the old and corrected sky bindings over the same Woodland meshes. Six rounds of 16 frames per view gave median round averages within 1% at the horizon, looking down and looking up. Removing the crossed sheets saved up to 1.4 ms. The running game shared this adapter.
- Load the former Surface and Woodland at the same point with the current renderer, before indexing. The old scene held 1,399,872 solid vertices. Woodland held 1,914,846 solid vertices and another 297,492 for the sheets. The downward view showed the largest increase in median GPU time, from 48.2 to 54.7 ms in the instrumented replay. Drawing shadows took the most time. Sharing the GPU and waiting after every measured frame make these timings unsuitable for estimating the player's FPS.
- On Intel Arc with Vulkan at 940 × 605, alternate the same Woodland meshes with and without shared corner indices. Measure 40 frames per view after warmup. In the downward view the median fell from 25.0 to 22.0 ms and p95 from 35.7 to 31.5 ms. At the horizon the median fell from 25.3 to 24.8 ms. A second downward angle went from 24.2 to 23.4 ms. This comparison used the prototype of the indexed draw path.

The client now uploads four vertices for every opaque face and crossed sheet. The two triangles reuse opposite corners through a common index buffer. The same buffer serves the shadow maps without adding a draw per face. This saves one third of the vertex storage in these batches, before counting the shared indices. Blended surfaces keep their existing sort. Keep checking actual gameplay on an otherwise idle machine, particularly sustained FPS, frame-time tails, streaming and dusk.
