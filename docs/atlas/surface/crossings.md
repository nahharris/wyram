[The Atlas of Wyram](../README.md) / [Geology](geology.md)

# From shell sand to the Crystal Dark

*1 January 2027 · Seed 2026 · Balanced · [Terrain and survey code](https://github.com/nahharris/wyram/tree/82cb66a1b3e9feba7e12bf1ba4c901e6c8fcf67e) · Windows development engine, release native library and packaged Wyram plugin. Coordinates give the cell at the dwarf’s feet.*

![Plan and profile of a returnable walk. The stair winds around its destination and crosses beneath the approach.](plates/descent.svg)

*I.41 · Field survey. Stations every 40 steps and at each endpoint. The lines join stations directly. A crossing of lines in plan can put one traveler hundreds of blocks above the other. Horizontal distances on the lower drawing follow the path.*

## Two turns from the heath

Stand at (672, 12, 672). Walk north to (672, 1, 634). Shell sand marks the last dry ground. One block farther north, water runs continuously to the kelp forest. The survey followed 347 adjacent water cells after entering the sea, ending at (850, 0, 468). Dive nearby to see the kelp.

Back on the heath, head south, then east. Keep the rising ground ahead of you. At (894, 41, 712) the way down curls north. The ramp passes below the approach and comes around again. Stop at (855, −196, 667). The rim is now 237 blocks above you. Reverse the turns to climb out. The sealed chamber near (863, −293, 1054) belongs to a different group.

## Where two realms meet

Far to the west, walk north from (−54663, 578, 5125). In one step you stand on the edge of a low island at Y 579. The ridge ends underneath it. Compare the island at X 168, Z 560, where the air gap below the island exceeds 400 blocks. Quarrying a lifted block leaves its neighbors aloft.

## How the routes were checked

The [release survey](../../../scripts/survey-geology.exs) searches populated blocks, accepting cardinal steps of at most one block up or down, headroom in both directions and dry ground independent of roots. The survey sweeps the dwarf’s body both ways across each step, separating the rise from the horizontal movement. These are engine measurements. The [rift](rift.md) has first-person photographs and a separate walk driven by movement input.

With `WYRAM_SURVEY_STARTS=1`, the survey also samples ten starts. It classifies the nearest dry component on a 125-block grid surrounded by ocean and tries the nearest entrance by the sum of the east–west and north–south distances. Grid spacing can miss thin bridges and channels. Counts below use individual populated blocks and stop at a foothold near the room center. Only the routes above receive the additional body sweeps.

| Seed | Sampled land | To entrance | To hall |
| --- | --- | ---: | ---: |
| 2026 | Mainland | 278 | 653 |
| 1 | Mainland | 371 | 542 |
| 2 | Mainland | 798 | 625 |
| 3 | Mainland | No dry route found | — |
| 4 | Mainland | 1,052 | 773 |
| 5 | Mainland | 159 | 594 |
| 6 | Mainland | No dry route found | — |
| 7 | Mainland | 342 | 718 |
| 8 | Mainland | 548 | 728 |
| 811 | Island | No dry route found | — |

Seven of nine mainland approaches met the 1,800-step aim. Two descents were shorter than the usual 600–900. The seed 2026 plan stops three steps short of the center. No successful count includes a jump across a gap, a swim, a root bridge or a player edit. An unsuccessful search leaves other entrances and routes open to exploration.
