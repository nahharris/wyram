# Distant terrain

Beyond the loaded chunks, the client draws coarse terrain in rings. With the default near radius of 11 chunks, the first ring uses cells of 2 blocks and reaches 352 blocks. The settings menu selects 0 to 4 rings; `WYRAM_DISTANT_RINGS` overrides the saved choice. Each further ring doubles both the cell size and the distance, up to cells of 16 blocks at 2,816 blocks.

## Data

A tile is 32 by 32 cells of the full world height. Each cell holds the column of blocks in its middle as runs of equal blocks, so islands, overhangs, trees and structures survive. Trunks and structure parts thinner than a cell are widened. Caves appear only where they open the surface.

The generator makes these runs directly (`worldgen/distant.rs`). It asks for the ground only at the few heights where it can change, and for single blocks only within the reach of plants, structures and edits. So the cost of a tile follows from what is in its columns, and not from the height of the world. New content must keep this rule:

- A border between layers of ground, such as a new kind of soil or a deeper realm, belongs in `Layers::tops`, next to `Layers::block`. A border that is missing there makes the layer too thick or hides it in the distance.
- Whatever places single blocks changes only its own reach, with `Runs::change`.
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

Tiles come from the native generator and create no regions. They take no part in simulation or collision. Games without a native generator have no distant terrain.

Edited chunks are read from their region, or from its file if the region is not loaded. They are compared with the generated chunk, layer by layer and cell by cell:

- New blocks fill a cell once they cover half the length of a one-block wall across it. A single pole therefore only shows in the first ring.
- Digging opens a cell once half of it is air.
- The cell shows its most common block. Air does not count.

About a second after an edit, the tiles that show it are made again. The old ones stay visible until then.

`Wyram.Engine.DistantTerrain` decides which tiles the player needs, nearest first, and generates batches of 4 in at most two tasks. The client receives them as `WYD1` packets after it announces `distant_protocol`, and `forget_distant` lists tiles to drop.

## Drawing

One client thread turns tiles into quads. The render thread uploads them within 1.5 ms per frame.

Each chunk column has one owner: the loaded chunks once all of their layers are ready, otherwise the finest ready tile. A small texture passes the owners to the shader, which discards everything else. Old terrain therefore stays until its replacement can be drawn, and nothing is drawn twice. Walls reach slightly below the surface where two owners can meet, which closes cracks between cell sizes.

Distant faces name their block and direction like those of loaded chunks, and both read colors and drawings from the same tables.

Fog hides the edge of the distant terrain. It follows the nearest column that is still missing and never covers the loaded chunks. Depth is reversed and has no far limit, which keeps it precise at every distance.

Frame captures (see [benchmarking.md](benchmarking.md)) record `distant_draws`, `distant_quads`, `distant_tiles`, `distant_bytes` and `distant_cpu_ms`.
