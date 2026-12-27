# Distant terrain

The desktop loads 11 chunks (176 blocks) around the player. A ring with cells of one block keeps full detail through 22 chunks (352 blocks). Three coarser rings reach 704, 1,408 and 2,816 blocks. The browser loads four chunks, skips the extra ring and reaches 512 blocks.

## Full detail past loaded chunks

Loaded controls the chunks kept around the player, from 32 to 256 blocks. Full detail starts at 352 blocks on desktop and can go up to 704. Lowering Loaded leaves that choice alone. Raising Loaded can push Full detail up and the ring count down. Your choices return when they fit again, even after a restart. The rings show how many blocks they add beyond Full detail.

Version 3 upgrades an older file once if it asks for 11 loaded chunks, no separate detail distance and three rings. An explicit distance stays, even 11. The check uses the original values before repairs or the older three-ring upgrade for unversioned files. A missing or null distance in version 3 follows Loaded. In development, `WYRAM_FULL_DETAIL=11` restores the old desktop distance for comparison. This override is never saved.

The optional `detail` field in a view request and its answer has the same unit as `near`. The engine rejects non-integers and values outside `near..44`. Both peers use `near` when the field is absent. At equal distances they omit the field and ring zero. Otherwise ring zero covers the center through `detail`, with one block per cell. The other rings end at `detail × 2ⁿ`. Ring one still begins at the center and supplies ground heights and fallback terrain.

A single-block tile uses the original structure and branch widths. It leaves out small cutouts and closed caves, and shows submerged blocks as liquid. For layers and connecting blocks the packed face keeps the insets of one block in sixteenths. A due edit takes priority over new tiles while this ring is active.

Run `mise run pictures -- -Ways loaded-detail,game,widest-detail -Scenes woodland,lake -Keep` to see the intended differences. For a camera flight over the fixed terrain add `-Views first-person` and set both `WYRAM_PICTURE_MOTION=1` and `WYRAM_PICTURE_FLIGHT=1`. The comparison reports changed pixels as failures.

## Near and far

The engine loads a ball around the chunk that holds the player's eyes. At the default radius of 11 it holds 5,575 chunks unless the world ends sooner. When the player crosses a chunk border, even straight up or down, the engine requests only missing chunks in the ball, nearest first.

The client keeps chunks it has already received up to two chunks beyond the current radius. A swing across a border and back needs no reload. These chunks still receive edits and take the place of distant terrain wherever they are drawn. Reducing the view distance also shrinks the area kept. At the default setting the client can hold at most 9,171 chunks within radius 13. At 16 the ball holds 17,077 chunks and the retained ball holds 24,405. The client lets up to 32,768 dropped chunks wait for replacement terrain.

The settings menu shows the total in blocks. Three rings give 2,816 blocks by default on desktop and 512 in the browser. The total is capped at 352 chunks. Full detail up to 11 chunks fits five rings, 12 to 22 fits four, and 23 to 44 fits three. Land always reaches at least 352 blocks, so the ground stays visible from high above.

| Full detail in chunks | Fewest rings |
| --- | --- |
| 11 to 44 | 1 |
| 6 to 10 | 2 |
| 3 to 5 | 3 |
| 2 | 4 |

`WYRAM_DISTANT_RINGS` overrides the saved choice. The client and the engine both apply this rule (`least_rings` in `rings.rs` and `distant_terrain.ex`).

Games without a native generator have no distant terrain. They load a circle of full columns from the lowest to the highest chunk. The same two-chunk margin applies to the circle.

The simulation does not depend on the ball. Collision, liquids and edits ask the regions, which make a chunk when they need it. The client only predicts movement through chunks that it has, and waits for the engine otherwise.

## Data

A tile is 32 by 32 cells of the full world height. Each cell holds the column of blocks in its middle as runs of equal blocks, so islands, overhangs, trees and structures survive. A visible crown keeps its trunk. Exposed structure parts widen to at least half the cell diagonal (about 22.63 blocks in the fifth ring). Buried structures retain their original size. Cuts keep their original size too. [A cut that breaks a part off](world-generation.md#structures) has to be as wide as the part is drawn. This means a narrow bore or a broken tip that was visible in ring four can fill in at ring five. A structure part of another block inside an earlier part shows only a whole cell deep, so the cells at the surface keep the block of the outer part, however thin that layer is. Caves and [chasms](world-generation.md#rooms) appear only where they open the surface, with the plants of the underworld on the floors that one can see from there.

In the fifth ring the generator colors the top 32 blocks of a slope before adding features, structures and edits. Doing it afterwards let the crown color replace the entire trunk of a 22-block tree. The first four rings keep their original order.

The generator makes these runs directly (`worldgen/distant.rs`). It asks for the ground only at the few heights where it can change, and for single blocks only within the reach of plants, structures and edits. So the cost of a tile follows from what is in its columns, and not from the height of the world. New content must keep this rule:

- A border between layers of ground, such as a new kind of soil or a deeper realm, belongs in `Layers::tops`, next to `Layers::block`. A border that is missing there makes the layer too thick or hides it in the distance.
- A band of rock starts at the same world height in every ring. Widening thin layers leaves the rock of a banded column intact, right up to the top of an exposed cliff.
- Whatever places single blocks changes only its own reach, with `Runs::change`.
- A plant shows only in samples within its radius. `misses` drops all others early, so a plant must never draw beyond its radius.
- A [submerged block](plugins.md#blocks-in-liquids) becomes its liquid once a column is complete, also where a player put it. So a tile of the sea looks the same with and without kelp.
- Add a world with the new content to `tests/worlds/mod.rs`. The tests there compare tiles and plain chunks with the blocks of each chunk.
- Add the new cases to the checks in `verification/kani/src/columns.rs`. They prove that a column made as runs equals the column visited block by block.

Median times for one tile, in ms, with trees and a large structure, before and after runs were made directly. Both were measured in turn, three times each, while other programs kept the computer partly busy:

| Cell | 512 blocks tall, before | after | 2,048 blocks tall, before | after |
| ---: | ---: | ---: | ---: | ---: |
| 2 | 2.91 | 1.01 | 8.80 | 1.00 |
| 4 | 3.08 | 0.97 | 9.09 | 0.98 |
| 8 | 3.04 | 1.15 | 8.95 | 1.13 |
| 16 | 3.28 | 1.33 | 9.13 | 1.27 |

To repeat it:

```powershell
mise exec -- cargo test --release --manifest-path native/Cargo.toml -p wyram_core --test worldgen_distant -- --ignored --nocapture
```

Tiles come from the native generator and create no regions. They take no part in simulation or collision.

A 32-block cell combines four chunks at each level, counting unedited quarters too. Its border samples reach two chunks into neighboring tiles. Edited chunks are read from their region, or from its file if the region is not loaded. They are compared with the generated chunk, layer by layer and cell by cell:

- New blocks fill a cell once they cover half the length of a one-block wall across it. A single pole therefore only shows in the first ring.
- Digging opens a cell once half of it is air.
- The cell shows its most common block. Air does not count.

About a second after an edit, the tiles that show it are made again. The old ones stay visible until then.

`Wyram.Engine.DistantTerrain` decides which tiles the player needs, nearest first, and generates batches of 4 in at most two tasks. The client receives them as `WYD1` packets after it announces `distant_protocol`, and `forget_distant` lists tiles to drop.

## Drawing

One client thread turns tiles into quads. The render thread uploads them within 1.5 ms per frame.

Distant terrain also covers the area of the loaded chunks and gives way to them one chunk at a time. `Coverage` in `distant/coverage.rs` keeps track of both sides:

- A loaded chunk marks its place as soon as its mesh can be drawn, even if it holds only air. Distant terrain leaves out exactly the marked places.
- In every other place the finest ready tile of the column is drawn.
- When the engine drops a chunk, the client draws it until a tile is ready in its column or it is out of view. Only then does it remove the mark and the mesh, in the same frame.
- When the engine drops a tile, the client draws it until each column under it has another ready tile, has only marked places or is out of view.

Every place is therefore drawn once, and nothing in view disappears before its replacement is ready. The rules for one place are in `distant/place.rs`. [Proofs](../verification/README.md) cover them and the order of events.

Two textures of 1,024 by 1,024 columns pass this to the shaders: the ring that each column shows, and 128 bits for the marks of its layers. Both repeat, after 16,384 blocks sideways and 2,048 blocks up, which is more than the widest view and the highest world. A kept tile can begin 352 + 6 chunks away and extend 63 more. The inclusive span of 843 columns fits without wrapping onto itself. With the old period, columns −256 and +256 shared a mark. `distant/coverage.wgsl` reads both maps and `underground.wgsl` reads the marks. The picture, all shadow maps and the map of water use it, so light and picture always agree. A face on the border between two places belongs to the block behind it.

The overhead map covers the loaded chunks in a square 512 blocks across, centered on the eye. Beyond its edge, a distant face takes its water color and depth from the liquid run touching it. The client keeps wet and dry faces separate when it joins quads. Each distant face carries four bytes for the liquid handle and the height of its surface in quarter blocks. The tile sent by the engine already has these runs. A lake on a floating island therefore colors its own bed while ground beneath the island stays dry.

A tile is not drawn at all while marks cover every block behind its faces, in all columns that show it. `distant/mesh.rs` tells where these blocks are for each column of a tile. The shaders leave such faces out anyway, so the picture stays the same. Chunks and tiles are drawn from near to far. A pixel of a tile that gives way is left before it is lit.

Loaded chunks and tiles can differ in height by a few blocks. Extra faces inside the ground close the cracks where they meet:

- Walls reach 4 blocks below the surface and above each underside at every border between chunk columns, and further between coarser rings.
- Where the ground crosses the border between two layers of chunks less than 4 blocks below its surface, it has a lid there. Undersides have one too.

Clear water at the top of a chunk either ends there or goes on in the chunk above. Such a chunk is drawn once the one above is loaded. Until then distant terrain stays, also at the upper edge of the ball.

The finest tiles also tell how high the ground is, so that caves stay dark although the rock above them is not loaded. See [lighting.md](lighting.md#underground).

### Faces

The graphics card keeps 16 bytes for each face of a tile, and 16 for the tile itself: where it begins, the size of its cells and its ring. The shaders make the four corners from both. The picture, all shadow maps and the map of water read the same record. `distant/packed.rs` tells what each bit means, and `distant/packed.wgsl` takes the same steps in the shaders. The layout follows from what a face can be:

- Sideways, a face covers 1 to 32 whole cells of its tile. Its first cell and its size are numbers of 5 bits, with one less than the size. The cells are 1 to 32 blocks wide, so positions are whole blocks and stay exact up to the border of the world.
- Heights are those of the world. The lower edge is a whole block and has 16 bits, as in the packets, which is more than the highest world needs.
- The upper edge can lie anywhere in a block. Depending on how far a liquid flows, it fills its place in steps from a half to an eighth, and sevenths and fifths share no fixed step. It is stored as the float that the mesher calculated. A shader that added a height to the lower edge could round differently.
- The block, the direction, the opacity and the liquid against the face keep all their bits.

[Proofs](../verification/README.md) show that every face comes out as it went in. A test with a graphics card compares the shaders with the proved code.

Development builds can keep four whole corners for each face instead, as before. Set `WYRAM_PACKED_FACES=0` when the client starts, or compare both ways with `mise run pictures -- -Ways game,loose-faces`.

The solid faces of a tile are sorted by the way they look, and those that point away from the eye are skipped as in [loaded chunks](architecture.md).

Distant faces name their block and direction like those of loaded chunks, and both read colors and drawings from the same tables.

Fog hides the edge of the distant terrain. It follows the nearest column in which nothing is drawn yet and never covers the loaded chunks. Depth is reversed and has no far limit, which keeps it precise at every distance.

Frame captures (see [benchmarking.md](benchmarking.md)) record `distant_draws`, `distant_quads`, `distant_tiles`, `distant_bytes` and `distant_cpu_ms`.

## Loaded distance of 16

For [#286](https://github.com/nahharris/wyram/issues/286), both ends must agree on the ball and the fewest rings at every offered radius. When the engine drops a retained ball still in view, all its marked chunks must be able to wait for replacement terrain. The old limit of 16,384 would release 8,021 chunks early. The test in `coverage_tests.rs` drops the full ball and one more chunk without any replacement, then moves out of view and checks that all are released.

At radius 16 the far face of a retained chunk can be 304 blocks from the eye. The old overhead map ended at 256 before snapping. Above radius 11 its half-width doubles to 512, keeping whole blocks aligned with water texels and the full margin inside the unfaded part of the skylight map. The water search keeps its radius in blocks. No texture grows. For underground light, a normalized ray travels at most 296 blocks before the search ends. Its three axis distances sum to at most 296 × √3. Rounding up each axis to chunk planes and counting the initial chunk takes at most 36 visits, so the existing 48 iterations suffice. Offscreen tests check roofs, water, nearby walls and the dark end of the cave. They sample the renderer, outside the proofs.

### Loading Woodland

On 26 December 2026, with other work running on the reference laptop, we loaded the Woodland picture scene in separate fresh worlds at seed 2026 with three rings. Each row is one run. Memory is peak process working set on Windows and excludes dedicated graphics memory.

| Radius | Chunks | Engine | Engine MiB | Client | Client MiB |
| --- | ---: | ---: | ---: | ---: | ---: |
| 11 | 5,575 | 7.7 s | 222 | 6.3 s | 236 |
| 16 | 17,077 | 21.6 s | 316 | 9.3 s | 307 |

The headless engine used `ChunkLoader` with four requests alongside `DistantTerrain`, through packet encoding and writing the scene, after startup. The optimized client read the saved packets, settled meshes and lighting, and drew the first and settled first-person pictures offscreen at 960 × 540. The stages ran separately. Their sum would overstate the work that must run in sequence during play. The larger view is reasonable as an option for a player willing to wait for more terrain. The default stays at 11. All 19 first-person pictures at 11 across the eight scenes matched the previous client byte for byte.

### Default cost

We ran the whole-picture timing test at 2240 × 1260 in alternating optimized builds, using the same packets. Each invocation compared the game with itself. The table gives milliseconds of graphics time across all passes. For each run we averaged the two reported medians. Before and after are medians of those averages. Change is the median of the differences within adjacent pairs, so it can differ from subtracting the two columns. Noise is the median of the old client's self-comparison bounds.

| Scene | Camera | Pairs | Before | After | Change | Noise |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| Woodland | still | 5 | 7.54 | 8.98 | +0.43 | 0.60 |
| Woodland | moving | 5 | 13.47 | 12.67 | +0.21 | 0.85 |
| Cave | still | 9 | 8.71 | 9.70 | +0.60 | 0.85 |
| Cave | moving | 9 | 9.87 | 10.52 | +0.35 | 0.88 |
| Lake | still | 4 | 10.77 | 9.74 | +0.39 | 1.07 |
| Lake | moving | 4 | 11.81 | 11.51 | +0.28 | 0.89 |
| Underwater | still | 4 | 6.62 | 7.74 | +0.61 | 1.13 |
| Underwater | moving | 4 | 9.07 | 8.21 | −0.45 | 0.77 |

The still cave looked slower in the first five pairs. Four more pairs with each build first twice reversed that result. No median paired change exceeded the self-comparison noise. These are separate processes on a busy laptop, so a small regression remains possible. The old client alone ranged from 4.02 to 13.78 ms in the still cave.

## Cost of the fifth ring

At seed 2026 in the packaged game, the view starts in chunk (56, 48) with 11 loaded chunks of radius and no edits. This counts all requested tiles, including those prepared beyond a ring. Four times in turn we generated the three-ring view and then the five-ring view. Other programs were running. The median ratio of serial native generation times was **3.7×** (2.9–4.0×). This times the optimized generator in batches of up to four, including its return to the engine. It excludes packet encoding, meshing, drawing and startup.

| Payload | Three rings | Five rings |
| --- | ---: | ---: |
| Tiles | 372 | 589 |
| Packed column bytes | 7,819,256 | 12,545,910 |
| Solid and liquid faces, 16 bytes each and 16 for each tile | 18,628,128 | 34,293,008 |
| The same faces before, 80 bytes each | 93,110,880 | 171,417,920 |
| Face masks, heights and surface bytes | 2,082,304 | 10,798,592 |
| Total mesh bytes | 20,710,432 | 45,091,600 |
| Total mesh bytes before | 95,193,184 | 182,216,512 |

A tile of the fifth ring covers 256 times the land of one in the first ring, so its cost comes from finding the trees and structures on it. Most small plants stand between its samples. The generator skips those before it looks up their ground and climate. Without this, the same comparison gave 6.06×, and a tile of the fifth ring took 78 ms instead of 41. All 1,176 tiles around two places kept exactly the same bytes.

Packed columns grow 1.60× and mesh data 2.18×. These are payload lengths for one complete set of tiles. They exclude allocation overhead, spare capacity, shared indices, textures and in-flight work. They do not measure peak process memory or time until a playable frame.

Run from the repository root in a fresh PowerShell session after `mise run check`. The first command that loads the game writes the packets under a new data directory. The ignored client test reads those packets without opening a window.

```powershell
$env:CARGO_BUILD_JOBS = '4'
$env:WYRAM_DATA_DIR = Join-Path $PWD ('.tools/view-' + [guid]::NewGuid().ToString('N'))
$env:WYRAM_CLIENT = Join-Path $env:WYRAM_DATA_DIR 'no-client.exe'
$env:WYRAM_SEED = '2026'
New-Item -ItemType Directory -Path "$env:WYRAM_DATA_DIR/plugins" | Out-Null
mise exec -- powershell -NoProfile -ExecutionPolicy Bypass -File scripts/pack-plugin.ps1 -Name wyram
Copy-Item dist/wyram.wyrplug "$env:WYRAM_DATA_DIR/plugins"
mise exec -- mix run --no-compile bench/view_tiles.exs
mise exec -- cargo test --manifest-path native/Cargo.toml --locked -p wyram_client --bin wyram_client view_mesh_bytes -- --ignored --nocapture
```
