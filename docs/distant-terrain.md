# Distant terrain

Beyond the loaded chunks, the client draws coarse terrain in rings. With the default near radius of 11 chunks, the first ring uses cells of 2 blocks and reaches 352 blocks. The settings menu selects 0 to 4 rings; `WYRAM_DISTANT_RINGS` overrides the saved choice. Each further ring doubles both the cell size and the distance, up to cells of 16 blocks at 2,816 blocks.

## Data

A tile is 32 by 32 cells of the full world height. Each cell holds the column of blocks in its middle as runs of equal blocks, so islands, overhangs, trees and structures survive. Trunks and structure parts thinner than a cell are widened. Caves appear only where they open the surface.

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
