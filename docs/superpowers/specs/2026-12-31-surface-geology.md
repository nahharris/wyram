# Surface geology and the ancient landscape

31 December 2026 · [Atlas chapter I](../../atlas/surface/geology.md) · [Design review #410](https://github.com/nahharris/wyram/issues/410) · [Implementation and field results](../plans/2026-12-31-surface-geology.md)

This specification collects the decisions for geology. It covers the land that weather, water and life inherit. The rift walk and the full regional geology implementation share one PR under the geology ticket. The numbered plates illustrate possibilities. Specific named sites, coordinates and compositions in concept art are examples.

## Problem statement

A dwarf can find stone on a mountain and again on a beach. Today the generator can give both places the same block without ever having moved the mountain, cut a valley or carried anything to the shore. Following a clue into another biome should tell the player something useful about the country ahead.

## Solution

Make one history for each world. Move the plates, lay down and alter rock, cut and refill valleys, and expose the results in the terrain a dwarf can walk and dig. A player can infer an earlier landscape from the present one. A player who never studies geology still gains routes, building sites and distinctive materials.

## User stories

1. As a traveler, I want to reach a real sea from the interior so I can explore all four realms.
2. As a navigator, I want an old ridge or bed to continue across changing vegetation so I can follow it home.
3. As a prospector, I want a transported stone to have a plausible upstream source so I can decide where to search.
4. As a miner, I want to distinguish a displaced seam from a younger bed so I can look for the missing end.
5. As a builder, I want collected stone and useful mixtures to keep their identity when worked and placed.
6. As a settler, I want landforms and soils to explain why a slope stays wet or a terrace offers firm ground.
7. As a caver, I want to recognize a genuine way down and be able to return tired and empty-handed.
8. As a climber, I want to recognize where a high ridge meets a low island and see evidence of its origin.
9. As an explorer, I want rare landscapes to reward detours without making every valley monumental.
10. As a returning player, I want the country across a region boundary to agree with the side I already explored.

## Implementation decisions

### World and travel

- Keep the [finite plane](../../adr/0015-the-ocean-stays-within-reach.md), roughly two million blocks per side, repeated geological and climatic regions, a hard terrain edge and void beyond. No wraparound. Preserve the first clear dry start near the origin.
- On Balanced, present continents span 8,000–20,000 blocks. Smaller lands and archipelagos recur. Ancient landmasses can be larger. Aim for 60% Ocean and 40% land across the world. An individual region can have any balance. An enclosed lake cannot stand in for the Ocean.
- Preserve natural access to the near parts of every realm. Measure a journey along usable ground or through swimmable water. Record shore access separately from straight-line distance. Allow cliffs, detours and optional engineered shortcuts.
- Use the [twelve overlapping landform categories and initial dimensions](../../atlas/surface/landforms.md#a-starting-collection-of-landforms). Keep exceptional wonders geographically distinct. Permit selected summits near Y +650 and low islands to share a height range. Demonstrate a traversable meeting point and an isolated island. Supersede the earlier blanket gap between summits and islands when this slice lands.

### History and formations

- Generate [successive plate movements](../../adr/0016-plate-motion-belongs-to-world-creation.md) from the seed through the [six ordered ages](../../atlas/surface/geology.md#six-ages-of-the-world). Earlier outcomes constrain later events. Plates can carry both land and ocean floor. Preserve the distinction between a current boundary and an old belt left behind by movement.
- An event affects material present within its reach at that time. A later deposit can cover displaced strata without inheriting their displacement. A later event can cut both. Keep evidence of relative age, regional formation identity, parent material and transport source wherever it survives. A repeated block color alone does not establish common origin.
- [Formations cross biome and realm boundaries](../../adr/0011-rock-and-sediment-cross-biome-boundaries.md). Carry them beneath the sea and into the Underworld. Distinctive deep materials become more prevalent with depth. Allow volcanic activity in a region's past even where its present family is woodland.
- Finish plate movement, regional erosion and deposition before play in geological time. World generation may compute an area on demand. The order or date of visits cannot change its history. Never replay history over player edits.

### Materials and ground

- Follow a bed through changes of cover. Ordinary sedimentary contacts overlap as one bed thins and the next thickens. Vary exposure along a slope and retain the buried host. A sharp contact needs a cause visible in section, such as displacement, an intrusion or erosion that cuts across older beds. A survey cell, chunk or family boundary alone cannot explain a break. Avoid alternating single blocks to suggest a blend.

- The [starting collection](../../atlas/surface/crust.md#the-starting-collection) defines 40 entries. Its 30 rocks supply 88 ordinary varieties across [igneous](../../atlas/surface/igneous.md), [sedimentary](../../atlas/surface/sedimentary.md) and [metamorphic](../../atlas/surface/metamorphic.md) groups. The remaining entries include [chemical and organic deposits](../../atlas/surface/deposits.md) and existing bone materials. Keep the agreed catalog and its distinctions without requiring every material in the first milestone.
- Respect [material identity](../../adr/0010-natural-materials-keep-their-identity.md) through extraction, transport, working and placement. Preserve useful mixtures. Apply the agreed [metals, minerals and six deposit shapes](../../atlas/surface/minerals.md). Concentrate rich sources regionally, keep ordinary small sources widespread and bound every deposit.
- Account for weathering, gravity, running water, ice, wind and coastal action across ages. A sediment may have arrived via an older deposit. Preserve enough regional evidence to explain the journey. A depleted source need not yield more material. Apply the [eight initial soil profiles](../../atlas/surface/soils.md#eight-starting-profiles) using depth, texture, organic matter, mineral composition, moisture and salinity. Later chapters own active water, weather and ecology.
- Magical metamorphism can affect all realms, most richly the Skies. Preserve recognizable parentage and degrees of alteration. A lifted formation can be related to its source across the gap. [Quarrying leaves the island aloft](../../adr/0017-quarrying-an-island-leaves-it-aloft.md) and the material retains its properties.

### Caves and the ancient landscape

- At a shallow mouth, open the lip or leave a substantial roof. Check the thickness of the adjoining cliff as well as the cover overhead. Preserve entrances, through routes and broad rock spans.

- Combine the [eight cave origins](../../atlas/surface/caves.md#eight-ways-a-cavity-can-form). Most openings serve local journeys. Keep shelters, local systems, through caves, realm crossings and sealed caverns distinct. Support multiple entrances, flooded Ocean links and genuinely separate networks.
- A natural way down must remain walkable in both directions without running, digging, swimming, crossing lava, placing blocks, using a gadget or relying on a removable root. Test the final populated route. Aim for up to 1,800 blocks of walking to an entrance from most mainland starts on Balanced and 600–900 blocks for an ordinary descent. Report exceptions and actual paths. Keep island starts in the survey as a separate group.
- Keep the [agreed burial principle](../../atlas/surface/sedimentary.md#how-much-of-the-past-survives). Make room for trees and colossi in their own ages and for later burial, disruption, erosion and exposure. An ordinary cave can intersect remains. A hall takes its shape from them. Preserve current finds in the first milestone. Revisit the [preservation study](../../atlas/surface/preservation.md) with Chapter VI before specifying new survival rules or changing distributions.

### Integration

Keep the public plugin contract and game choices in Elixir, dense voxel operations in batched native generation, and region ownership unchanged. Keep generation work bounded independently of the area already visited. Make identical terrain decisions for the same saved generation settings in every reader. Prioritize fresh worlds and their save/reopen cycle. Record any change to the handling of existing worlds before shipping.

## Testing decisions

Test through generated terrain, saved worlds and actual journeys. Use the existing realm survey, generation tests and packaged game as precedents. A history trace can explain a result. It cannot replace observing the resulting blocks.

| Claim | What would disprove it | Evidence |
| --- | --- | --- |
| Earlier movement changes later ground | Removing or reordering the movement leaves the same affected beds in a controlled case | Compare matched histories with known deposition order and a control outside the event |
| Generation is independent of exploration | Reversing region requests, changing batches or reopening changes an unedited column | Compare overlapping samples, including signed coordinates, distant views and fresh saves with a player edit |
| A formation survives a change of family | A bed or its usable material ends solely at the family boundary | Follow, sample, collect and replace it on both sides |
| Continental size and travel meet their goals | Joined land exceeds the cap, a lake counts as Ocean or a route ends at an impassable drop | Inspect complete land components, reachable shores and walking paths. Record censored samples separately |
| A crossing works | The only return requires a root, a jump across a gap or equipment | Walk both ways in the installed game and repeat after removing the root where applicable |

For each slice, state one obligation, test a distinguishing counterexample and keep the regression. Formal obligations and deliberate mutations run only on GitHub-hosted runners. Record assumptions and bounds. A finite survey gives evidence about distributions, travel, performance and appearance within its sample. It cannot establish a universal cap. Run local Windows checks and tests before publication. Record build, seed, coordinates and route with real game captures in the Atlas.

## Out of scope

Active tectonics, regional erosion during play, the full magical effect roster, new player investigation tools, exact recipes, ordinary small fossils, changes to remains or their preservation model, and the remaining six Surface chapters. Future work on atmosphere, hydrology and ecology can use the geological results without gating the first terrain slice.

## Further notes

For field comparisons, take the greater east–west or north–south span of a connected component of dry land. The generator also bounds its diameter in every direction. The two-seed regression allows five percentage points around 60% Ocean. Record travel to the first usable shore separately, with no fixed time limit. See [the regional implementation](../../world-generation.md#crust-and-continental-margins) and [the measured journeys](../../atlas/surface/crossings.md).
