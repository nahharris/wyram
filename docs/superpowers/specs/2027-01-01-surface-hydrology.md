# Surface hydrology from headwaters to the Ocean

[Design and implementation #412](https://github.com/nahharris/wyram/issues/412). The owner approved all nine rounds and extended the design ticket to implementation in one PR. [Chapter III](../../atlas/surface/hydrology.md) defines the forms, variant lists, journeys and initial playtest ranges. The ranges describe families of examples, with overlap. They are not spawn quotas.

## Problem

A dwarf can follow a painted cut uphill only to find the water ends at sea level. A flooded basin, a spring and a dry desert need distinct and legible histories. Reading the water should help someone find a crossing, a refuge and the Ocean.

## User stories and decisions

1. As a traveller I can follow a river downhill through tributaries to a basin or the sea. Enduring supply and losses set width. Natural discharge stays fixed at each reach.
2. As a miner I can find ordinary sources in permeable beds, underground streams and springs. Exposing a source uses local flow. No pressure or depletion model.
3. As a builder I can follow gravel bars to collecting sites and see falls, channels and gorges shaped by gradient and sediment.
4. As an explorer I can find water at elevation, marsh margins, ponds and isolated dry or spring-fed basins. Enclosed water cannot count as Ocean access.
5. As a walker I can see a glacial headwater and distinguish short-lived cover from permanent ice. Exposed still water freezes after sustained active cold. I get a warning before losing footing. Preserve the source, the mill channel, permanent ice and placed snow. Thaw never adds river discharge.
6. As a sailor I can reach a shelf through a coastal transition, delta or estuary, then return. Waves and spray leave sea level fixed.
7. As a swimmer I can read smoothly varying colour and clarity across biomes on one water block. Use world coordinates at both draw distances. No new inventory or drinking rules. Reserve foliage blending for later.
8. As a homeowner I can rely on stable wetlands and deserts. No dynamic floods, droughts, dam simulation, tides or rerouting after edits.
9. As a surveyor I can read six ages in the drainage, including older deposits, a resistant obstruction, upstream ponding, an abandoned downstream channel and an alternate journey. A feature must exist before it can affect drainage. Keep most remains buried and leave anatomy and distributions to Chapter VI.

## Flow at generated edges

On first approach, without a nearby edit, water flows over exposed channel steps, reaches the foot of a waterfall and spreads into the receiving water. Use the ordinary flowing and falling states of the same liquid. Preserve every source and obstruction. Neighbour load order must not change the result. Keep the calculation local to generation and retain ordinary liquid updates after construction or digging. The reference crossings on seed 2026 are the [Archwood ford and outlet](../../atlas/surface/water-views.md#the-ford-and-the-cascade).

## Delivery and verification

One ticket, one PR. Start with deterministic drainage and groundwater. Use it for ice, local appearance and the field survey. Compare point queries with actual chunks and distant columns across negative coordinates and in reversed generation order. A dry elevated bed and a lake filled across a divide are both failures. Trace actual wet and dry sites on the same seed. Test source identity, interrupted cold, warning time and thaw through weather contacts. No catch-up during absence. Check colour at and between sample positions and compile the actual shaders. Keep illustrative views separate from field evidence and report unverified journeys. The approved hydrology rules supersede earlier studies of brine, flood cycles and ice. No new colossus designs, seasonal clock or changes to survival needs.
