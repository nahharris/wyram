[The Atlas of Wyram](../README.md) / [Geology](geology.md#tectonics)

# A walk through the rift

*1 January 2027 · Seed 2026 · Balanced · A fresh world in the Windows development client. These are game captures and a measured section. The terrain code matches [7a2358be](https://github.com/nahharris/wyram/tree/7a2358bea59bad8ed2054d66f9949b405c104990). The pictures record eye coordinates. The section records blocks.*

## The pale step

![Looking uphill from the trough. A pale stripe and a thinner ochre band cross a grey outcrop.](plates/rift-bank.png)

*I.37 · In game. XYZ (3743.50, 23.125, −1206.375), looking north. Clear weather, morning light. A dwarf can walk down from the pale shelf at Z −1238.*

At the edge of Riverlands, look for limestone underfoot. Here it starts at Y 33. Step down toward the grass and turn around. The pale stone runs along the grey bank. Above it lies a shorter stretch of sandstone. From the floor, both look level.

![A low limestone ledge at the edge of Woodland. Soil and turf lie on the next step.](plates/rift-woodland.png)

*I.38 · In game. XYZ (3743.50, 29.125, −1129.50), looking north from the Woodland side.*

On the opposite bank the pale step reappears ten blocks lower. The ground above it has changed family. Take a block from either bank and put it back. Both yield limestone. That observation alone cannot tell you whether the beds belong together.

## Look beneath the cover

![Two measured sections on seed 2026. The north and south limestone outcrops are displaced. East of the walk a sandstone bed bridges the gap.](plates/rift-section.svg)

*I.39 · Survey. Each section samples 175 consecutive columns, north to south, from Z −1264 to −1090. Green follows the ground. The dashed line repeats the survey with the same starting fields and spreading disabled. Pale and ochre marks show actual limestone and sandstone blocks. Brown groups the rest of the terrain below the profile. The diagram omits vegetation and individual openings.*

Compare the [folded and faulted ground imagined in plate I.6](geology.md#two-ages-of-mountains) with this first working example. Here two plate edges have pulled apart. The bed beneath the southern bank has gone down with it. Follow the trough east 97 blocks. In section B a younger bed at Y 42 spans the break in the older one. Follow it past the break and even this younger stripe has a gap. A material lookup can establish the gap. It cannot explain every missing block.

![At the bottom of a narrow hand-dug shaft a tan block appears below red and grey walls.](plates/rift-shaft.png)

*I.40 · In game. XYZ (3782.50, 47.125, −1166.50), looking straight down. The shaft lies between the two sections. Its floor is sandstone at Y 45.*

## Field notes

We used the game controls to walk from the Riverlands rim to the low ground and to break through the cover at a separate station. We used development travel between stations. We placed a limestone marker above the shaft and reopened the save. The marker, empty shaft and sandstone floor persisted. Nine unedited chunks near the buried section matched freshly generated chunks.

The [current rule](../../world-generation.md#rift-valleys) reconstructs one local spreading boundary at a time. The game has no instrument that identifies a regional formation by name. Continuous travel between every station, a worldwide plate network and the later erosion that might cut a valley through the deposits are outside this field observation.

[Back to the chapter](geology.md) · [List of plates](../README.md#list-of-plates)
