# World generation foundation

This document describes implemented generation contracts. The [world vision](game-design/world-vision.md) guides environment and scale authoring, and the [game design roadmap](game-design/roadmap.md) separates generated landscapes from playable frontier depth.

Wyram uses sea level **Y=0** in a **2,048-block** world: **-1,024 through 1,023**, inclusive. Chunk coordinates span **-64 through 63** vertically. The bounds and the sea level belong to the selected game plugin, rather than the renderer. Rock with caves reaches down to Y=-1,016.

A plugin chooses its own `min_y` and `height`. The height is a multiple of 16 from 64 to 2,048, and the world lies between -4,096 and 4,095. The shape of the land, its climate and its biomes follow from the sea level and don't change with the height of the world. Blocks can be placed and dug from the lowest layer to the highest one. New Wyram worlds have [twenty Surface families](#surface-families). The underworld is the [crystal dark](#rooms) and the skies are the [high meadows](#islands). The ocean has open sea and [kelp forests](#kelp-forests).

## Pipeline and ownership

1. Resolve the saved seed and validate the plugin's `Wyram.WorldGen.Config`.
2. Sample continuous continentalness, erosion, tectonics, temperature, humidity and detail fields in world coordinates.
3. Combine continental elevation and ridged uplift with erosion-weighted plains, narrow valley cuts, buildable shelves and finer local relief into ground height; altitude cools temperature and the coast affects humidity.
4. Fix the coast, the depth of the sea and the roof of the underworld. No biome changes them.
5. For each realm on its own, compute normalized weights of its biomes from the climate and pick one biome per column, shifted by smooth noise so that each biome forms connected areas. The surface and the ocean use six dimensions: temperature, humidity, continentalness, erosion, elevation and tectonics. Elevation counts from the sea: 0 is 192 blocks below it, 0.375 is the sea level, and 1 is 320 blocks above. The underworld and the skies have a temperature and a humidity of their own. Blend elevation offsets continuously. Add disconnected floating islands in the skies.
6. Open the [rooms](#rooms) of the underworld and the ways between them and down to them. Then apply bounded cave or rift carvers, preserving the bottom layer and each carver's surface buffer.
7. Fill the underworld with the rock of its biome and put [cover](#cover) beside its caves, apply the surface/soil/rock layers of the ground and the islands, and fill the sea with the liquid source block of the ocean biome.
8. Place seeded features on dry land, on the sea floor, on the floors and ceilings of caves in the underworld and on islands.
9. Place seeded structures, which replace terrain, water and features. Dense voxel loops and packed writes stay native.

Elixir owns the validated public contracts, block identity resolution, world seed, save compatibility and region ownership. A single immutable native resource is shared by region actors. No callback runs per block, and no process is created per feature or voxel. Region generation and renderer transport run in bounded batches.

Continuous fields supply the initial relief. New Wyram worlds reconstruct regional movement, old drainage and local spreading before play. See [the measured crossings](atlas/surface/crossings.md) and [the geology plan](superpowers/plans/2026-12-31-surface-geology.md#regional-geology).

### Surface drainage

The Surface and Ocean share a sea datum. A river or lake can have a higher local level. The column, packed chunk, uniform chunk shortcut, spawn search and distant tile use that same level. See the [seed 2026 survey](atlas/surface/hydrology.md#the-archwood-crossing-on-seed-2026).

* A 20,000-block geological district has a 100 by 100 drainage graph. Each node samples relief and enduring climate. A priority queue expands from sea and terminal basins through eight neighbours. A newly reached bed drains to an already processed neighbour. On a flat, that ordering prevents cycles. Accumulating supply in reverse order accounts for tributaries and losses. Rebuilding an evicted graph from the seed leaves the same courses.
* At a river, distance from the curved channel sets bank, bed and local depth. The original meander and the surviving trunk must intersect for a detour. A lake in a flooded valley checks uncut relief along the course to the depression at intervals of up to twelve blocks per axis. Narrow intervening ridges remain a sampling limit. The graph represents regional drainage and does not simulate individual parcels of water.
* New worlds record the source, ordered flow levels and falling handle for each Surface liquid. The generator reads a 16 × 16 patch with an eight-block margin. One block lets a source spill onto the lower bed, and up to seven carry the shallows outward. Only air can receive flow. A solid interrupts the fall. The fan at the foot stays on the wet bed. A thinning sheet can project its last supported level over another drop. The cache retains up to 512 patches per generator and never needs to load neighbouring regions or schedule the Ocean.
* Point reads, spawn clearance, chunks and one-block tiles include this extra water. Wider distant cells keep the underlying source elevation. Worlds saved without a flow palette keep the earlier generation rules. Ordinary edits still wake [local flow](../apps/wyram_engine/lib/wyram/engine/liquid_flow.ex). The [before and after views](atlas/surface/water-views.md#the-ford-and-the-cascade) show the visible steps between fill levels.
* Saturated beds, spring hollows and galleries carry ordinary sources. Where a channel cuts deep into soluble rock, a roof can survive above the wet floor. The source retains the grade of the stream. A permanent ice tongue is a separate quarryable material. Weather cover is stored above shallow sources. An interrupted weather sweep cannot replay a missed thaw.
* The world sampler exposes drainage, sediment, ice and older courses. Atmosphere observations add salinity, groundwater depth, moisture and visibility. A 32 by 32 palette index grid at 96-block intervals anchors the colour of water to world coordinates. Both drawing distances interpolate the same four samples. Beyond the last sample the renderer holds the edge colour. These values leave inventory and drinking unchanged.

### Crust and continental margins

`geology` takes either an empty list (including older saved settings) or the 145 block references in [Wyram’s palette order](../plugins/wyram/lib/world_gen.ex). The offsets are 0 for 88 rock varieties, 88 for deposits, 94 for ores, 102 for minerals, 119 for soils, 127 for transported material and 133 for altered stone. The optional final three entries are petrified Archwood bark, petrified Archwood wood and bubble ice. The plugin owns their names, art and use. The native and web readers share the same layers. Explicit authored bands take priority.

Each 20,000-block square reconstructs the two sides of a margin. Their accumulated motion affects relief, shortening, shear and the original coordinates of older rock. The starting district retains its archipelago. A shelf fades to deep water before the edge. The largest possible diameter of the dry envelope is 19,700 blocks. A dry component spanning at least 8,000 blocks counts as a continent in the field survey. Smaller components are islands.

Trace material up to two 480-block reaches against the former gradient or upwind. Source coordinates survive in the deterministic reconstruction. A gravel bar can carry another district’s stone. Sorting, weathering and depth select the ground below vegetation. Mineral bodies end within their source cells. Local cavities can open into larger rooms, existing chasms and the sea. These processes reconstruct the past on demand. They do not advance when a player returns.

### Rift valleys

The Surface atlas opts into `rift_spread: 96` on new worlds. The public setting takes an integer from 0 to 96 blocks. The default and missing saved values are zero. Only a complete twenty-profile map uses the setting. Older saves retain their ground. The native and web readers use the same generation code.

For each 2,048-block square, the seed chooses an axis, a sinuous trace and a finite length. Reconstruct both edges from their original join through six ages. Three episodes divide the spreading budget between the banks and lower the positive side. Ground drops with the width of the opening. Relief fades toward the ends, the hinterland and sea level. Directions are local to the trace. Its center stays within 352 blocks of the middle of the square, and the affected width reaches less than 224 blocks farther on either side. The length extends at most 895 blocks each way. Each query can therefore recover the complete local history even when an edge moved across a region boundary.

Above the deep roof, a five-block limestone bed predates the movement. The four-block sandstone bed nine blocks above its original base arrived during the last stages of spreading or after them. Each records only motion since its deposition. Local terrain and soil can truncate or hide either bed. Explicit biome bands take precedence. The atlas supplies limestone and sandstone from its shared bed palette. The same ordered bed reader supplies blocks, chunks and distant columns.

See [the measured walk](atlas/surface/rift.md). This first model has separate local boundaries. It neither simulates global collisions nor changes terrain with the passage of play.

## Realms

A world has four realms above each other. Each one picks its biomes on its own, so new biomes in one realm leave all others as they were. There is one exception: the [ways down](#rooms) belong to the surface and the underworld together. A structure above a chasm, or ground of another height, can move the chasm with its ramp or remove it. So a room can lose its only way up when you change the biomes or the structures of the surface.

| Realm | Heights in Wyram | What it is |
| --- | --- | --- |
| `:skies` | 548 to 1,000 | floating islands |
| `:surface` | -4 to 650 | land, inland pools and river beds |
| `:ocean` | -300 to 0 | the sea and its floor |
| `:underworld` | -1,000 to -100 | rock with caves, below everything, also below the ocean |

`realms: Wyram.WorldGen.Realms.new!(%{...})` in the world generation settings changes the heights. They count from the sea level:

| Field | Default | Meaning |
| --- | --- | --- |
| `highest_land` | 500 | no biome lifts the land higher |
| `deepest_sea` | -300 | the sea reaches this depth far from the shore |
| `underworld` | `{-1000, -100}` | its lowest and highest place |
| `skies` | `{500, 1000}` | islands lie between these heights, see [islands](#islands) |

Wyram sets `highest_land` to 650 and `skies` to `{548, 1000}`. Exceptional summits can meet low islands. Where they overlap, ground buries the lower part of the island.
- The underworld stays at least 96 blocks below the ground before biomes move it, so it begins deeper below the ocean. Its roof is uneven by up to 16 blocks. Its rock goes on to the bottom of the world.
- The coast lies in the same place whatever the biomes are. An `elevation_offset` fades out toward the shore, so land never sinks into the sea and no sea floor rises out of it.
- Heights may lie beyond the world. A world that ends above -100 has no underworld. Islands must fit into the world, so one that ends lower must not list biomes of the skies.
- A realm without biomes costs nothing. Without ocean biomes, the biomes of the surface go on below the sea, with their soil on top, and their `water` fills it. Without biomes of the underworld, the rock of the ground goes on to the bottom. Without biomes of the skies there are no islands. A world always needs a biome of the surface, where players start.
- A large structure may reach into the realm above or below. Everything else stays in its own.

Wyram has these biomes:

| Biome | Where | What one finds there |
| --- | --- | --- |
| Woodland | temperate hills and valleys | seven woods with their own logs, bark, leaves, roots and branches, soil-specific grass, local outcrops, living and hollow giants, Crownback remains and petrified groves |
| Grasslands | drier plains and sheltered folds | prairie loam and turf, dry grass, blue flax, poppies and scattered umbrella trees |
| Needlewoods | colder ridges and bogs | black spruce, amber larch, flag pine, peat and fallen needles |
| Wetlands | wet lowlands | pools between fen mats, reeds, knee cypresses and alder islands |
| Riverlands | low valleys | flood silt, willow banks, sand and gravel bars, river mint and water in deeper channels |
| Sinklands | warm carbonate country | limestone hollows with bare rims, chalk, flowstone, well figs and ferns |
| Boughlands | warm, wet valleys | ladder figs with woven walks, drop pears, sun orchids and basket moss |
| Tundra | wind-scoured cold plains | heath turf, crust lichen, willow carpet and frost cotton above frozen loam |
| Icefields | coldest high country | packed snow, seams of ash ice and outcrops of bubble ice |
| Rainforests | hot, wet lowlands | wall ceibas, red palms, curtain vines and scarlet fruit |
| Thornlands | hot, dry slopes | bottle trees and spreading umbrella trees over candle thorn and scrub |
| Red Desert | dunes and stepped mesas | ironstone, sandstone gravel, cacti and hooked scrub |
| Salt Basins | dry inland depressions | white and pink salt, gravel beaches and tamarisk near fresh ground |
| Firelands | volcanic ridges and bowls | basalt, red cinder, black sand and stands of kilnwood |
| High Ranges | folded mountain belts | marble and slate peaks, alpine turf, packed snow and moraine gravel |
| Cloud Forests | wet uplands | orchid mats, cloud lichen, comb yew and crook laurel |
| Chalice Fields | magic-rich grasslands | giant cups on green stalks, fallen petals and dry husks |
| Glass Reefs | dry mineral flats | sailglass ridges with frosted tips, glass chips and lee broom |
| Winter Gardens | cold sheltered pockets | ice arches, pane plums, spring moss and winter bloom |
| Coasts | the last slopes and strand above the sea | shell sand, gravel, chalk steps, black sand and sheltered palms or mangroves |
| Open sea | cold and deep water away from the coasts | a wide, dark floor of silt with a few boulders and thin sea grass, now and then a pale coral as the only light, remains half sunk in the silt; the sky is gray and often misty |
| Kelp forest | warm, shallow water along the coasts, on a floor lifted by up to 32 blocks | shell sand, kelp up to the surface, coral, sea grass |
| Crystal dark | -100 down to the bottom of the world | halls of dark rock lit by blue crystals, chasms from the land, remains with halls around them, sealed caverns behind violet veins |
| High meadows | islands from 548 to 1,000 | meadows with bushes and low, wide trees that hold on with their roots, ponds, brooks that fall into mist, the youngest remains |

### A walk through the realms

Start a new world with seed 2026. The first seven stops visit all four realms near the start. The rest take you farther afield to see every Surface family. Follow the coordinates in the corner of the screen. V switches flying on and off.

1. **Needlewoods**, `288 58 1440`. Look for flag pine and black spruce near the fireweed. Fallen needles cover patches of the forest floor.
2. **Spruce stand**, `710 15 835`. A few spruce reach onto the heath. Look beneath the turf for frozen loam and granite.
3. **Chasm**, `894 41 712`. Follow the [650-step winding ramp](atlas/surface/crossings.md) to `855 -196 667` and back.
4. **Crystal dark**, the hall itself. Blue crystals are the only light.
5. **Sealed cavern**. Violet veins show in the rock near `870 -233 1064`. Dig along them, down to the hall around `863 -293 1054`.
6. **Kelp forest**, `850 -8 462`. Dive between the stems. The pale coral shines at night. Where the floor drops into the dark and turns to silt, the open sea begins.
7. **Islands**, `168 572 560`. Fly up beside it, at `300 0 700`, through the rain clouds, which lie from 600 to 664 above the sea. Water runs from the pond over the rim.
8. **Wetlands**, `608 18 1408`. Stand on the fen mat and look for peat and flood silt beside the pools.
9. **Riverlands**, `594 2 1728`. Look for river mint along the silty bank.
10. **Woodland**, `1152 81 1728`. Follow the roots of a mantle oak across the grass. Dig just below the grass to find red clay.
11. **Boughlands**, `288 54 2304`. Look for ladder figs and drop pears above the tree ferns. Search the ground for basket moss and sun orchids. At `412 94 2366` a birch meadow crosses between two living giants.
12. **Sinklands**, `2304 37 2592`. Look for a well fig among tree ferns and bird’s nest ferns.
13. **Grasslands**, `-2016 26 -5184`. Fly out to the prairie. Look beneath the dry grass for prairie loam.
14. **Tundra**, `1056 52 416`. Follow the strips of willow carpet across the heath.
15. **Icefields**, `-5344 122 5792`. Look for air pockets and dark streaks in the ice beside the moraine.
16. **Rainforests**, `-2272 27 5536`. Walk under wall ceibas and look for the red palms through the vines.
17. **Thornlands**, `-2272 155 -5728`. Look for the broad umbrellas and rounded trunks above the thorns.
18. **Red Desert**, `-3168 68 -5344`. Follow the sandstone gravel up to a shelf of ironstone.
19. **Salt Basins**, `5392 23 19716`. Look for smoke tamarisk on the old lake margin. The low pan continues to `5208 2 20696`.
20. **Firelands**, `800 27 7328`. Climb from black sand to the red cinder beds.
21. **High Ranges**, `-7776 457 -96`. Fly above the last patches of alpine turf. Look down the marble face.
22. **Cloud Forests**, `1184 163 2848`. Find orchid mats under the crooked canopy.
23. **Chalice Fields**, `4768 121 -5216`. Look over the rim of a red cup and down into the bowl.
24. **Glass Reefs**, `-96 42 -6880`. Walk between the green sails. Look for chips around their bases.
25. **Winter Gardens**, `-1120 84 -96`. Look for pink flowers and moss near the foot of a roof of ice.
26. **Coasts**, `-2528 6 -2528`. Follow the flag pines across the last dunes to the shell sand.

Look for these remains in the same world. The strays call for diving or a trip underground.

- **Youngest generation**, `-2590 63 -1763`. Look among the woodland trees for bright bones tapering to narrow tips. Look for more bright bone at the riverbank at `3178 10 1705`.
- **Second generation**, `701 59 2113`. Follow the exposed bone down toward the slope.
- **First generation**, `-1027 14 -3126`. Look for weathered bone in the cut.
- **Off the coast**, `-1277 -30 2516`. Dive to the bright forequarters of a young Furrowhorn.
- **Underground**, `2251 -492 -4153`. A hall has opened around a second-generation ribcage.
- **Stone trunk**, `-3105 40 -3362`. Look down over the grass and leaves on the broken top. The rings show through the gaps.
- **Hollow giant**, `1771 58 -397`. One can go in at the foot and look up the shaft.

`scripts/test-realms.exs` visits the same places in the packaged game and fails if a realm or its blocks are missing. Change both together.

A game can use biomes from every plugin that it depends on. The [example plugin](../plugins/example/lib/example/world_gen.ex) adds biomes to the underworld and the skies of Wyram's world.

## Public authoring API

Select a `worldgen Module` in game composition, or pass `worldgen:` to `Wyram.Game.Config.new!/1` in a procedural builder. Biomes own the palettes; no game palette is needed. The simple layered generator uses an explicit `palette:` instead. The Wyram plugin provides a working example in `plugins/wyram/lib/world_gen.ex`.

```elixir
alias Wyram.WorldGen.{Biome, Config, Feature}

Config.new!(%{
  min_y: -1024,
  height: 2048,
  sea_level: 0,
  biomes: [
    Biome.new!(%{
      id: "my_game:wilderness",
      realm: :surface,
      climate: %{temperature: 0.55, humidity: 0.7},
      surface: Blocks.Grass.ref(),
      soil: Blocks.Dirt.ref(),
      rock: Blocks.Stone.ref(),
      water: Blocks.Water.ref(),
      features: [
        Feature.new!(%{
          kind: :tree, block: Blocks.Wood.ref(), accent: Blocks.Leaves.ref(),
          spacing: 32, density: 0.4, radius: 4, height: 14, salt: 101
        })
      ]
    })
  ]
})
```

Use a typed biome catalog in an owned plugin module:

```elixir
defmodule MyGame.Biomes do
  use Wyram.Plugin.Catalog, kind: :biome
  alias MyGame.Blocks
  alias Wyram.WorldGen.{Air, Feature, Weather}

  defbiome Wilderness, id: "wilderness" do
    %{realm: :surface, climate: %{humidity: 0.7},
      surface: Blocks.Grass, soil: Blocks.Dirt, rock: Blocks.Stone}
  end

  defbiome OpenSea, id: "open_sea" do
    %{realm: :ocean, water: Blocks.Water,
      surface: Blocks.Sand, soil: Blocks.Sand, rock: Blocks.Stone}
  end

  defbiome EmberCaves, id: "ember_caves" do
    %{
      realm: :underworld,
      climate: %{temperature: 0.8},
      rock: Blocks.Basalt,
      features: [%Feature{kind: :crystal, block: Blocks.Ember, accent: Blocks.Ember, height: 9}],
      weather: %Weather{clouds: 0, rain: 0, fog: 0.4},
      air: %Air{haze: 4, color: {255, 150, 90}}
    }
  end
end
```

The plugin entry links it with `catalog MyGame.Biomes`. A world-generation catalog declares `defworldgen Wilderness, id: "wilderness" do %{biomes: [MyGame.Biomes.Wilderness, MyGame.Biomes.OpenSea, MyGame.Biomes.EmberCaves]} end`, and the game composition selects that preset with `worldgen MyGame.WorldGen.Wilderness`. Persistent biome IDs derive from the application's name and local ID. Module aliases are typed references resolved after compilation; arbitrary calls do not execute inside declarations. Biomes can be split across included family catalogs. The compiler validates every biome, feature, and world-generation preset, including unselected content. The public data constructors remain available to explicit procedural builders.

The realm decides which fields a biome needs:

| Field | Surface | Ocean | Underworld | Skies |
| --- | --- | --- | --- | --- |
| `surface`, `soil`, `rock` | layers of the land | layers of the sea floor | only `rock` | layers of the islands |
| `water` | only used without ocean biomes | fills the sea | no | no |
| `climate` | all axes | all axes | temperature, humidity | temperature, humidity |
| `elevation_offset` | yes | yes | no | no |
| `mesas`, `bands` | optional | no | no | no |
| `features` stand | on dry land | on the sea floor, in the water | on the floor of caves, or hang from the ceiling | on islands |
| `rooms`, `cover` | no | no | yes | no |
| `structures` stand | on dry land | on the sea floor, in the water | at any depth: inside the rock, or in a [hall](#halls) | on islands that hold all of them |

A field that is missing or means nothing in the realm fails the build. So does a biome in no realm or in an unknown one: `invalid biome Elixir.MyGame.Biomes.Wilderness: unknown realm :sky; expected one of :surface, :ocean, :underworld, :skies`. Each realm can have 32 biomes with 64 feature placement grids in total. The seven tree forms share one draw per grove. Forest profiles reserve a second draw between the first set of positions. Other features each take one grid.

`Biome` is the common data model for these declarations. Game builders can assemble multiple biomes and transition biomes. Unspecified climate axes default to 0.5. A transition biome is a separately named biome with its own climate center, surface palette and feature rules; placing it between other centers gives it weight through that region. `blend` controls how broadly centers overlap. Elevation offsets blend continuously, while each column takes the materials, features and structures of one biome per realm. All realms share `blend` and `borders`.

`borders` is the noise field that shapes the edges between biomes. Where two biomes have similar weights, it gives winding borders and patches about as large as its `scale` (default 96 blocks); where one is clearly stronger, only that biome appears. A larger scale gives broader regions, and more octaves give rougher edges. `borders: nil` picks a biome separately for every column, which mixes the materials of neighboring biomes block by block.

`terrain: Wyram.WorldGen.Terrain.new!(%{...})` tunes the balance between buildable land and rugged detail. `roughness` (0..32, default 12) controls finer relief; `valley_depth` (0..64, default 20) cuts narrow erosion channels. `plains_strength` (0..1, default 0.8) suppresses channels and fine roughness in high-erosion regions. `shelf_height` (2..16, default 8) and `shelf_strength` (0..1, default 0.65) form broad, smoothly connected shelves. The detail field sets local scales, while erosion controls where rugged or gentler terrain occurs. Setting roughness, valley depth and shelf strength to zero restores the broad terrain profile. These are procedural shape controls, not physical erosion simulation.

Each field has scale in blocks, octave count and a salt. Ten required field names are checked, so misspellings fail during plugin compilation. Four of them are `underworld_temperature`, `underworld_humidity`, `skies_temperature` and `skies_humidity`. Carvers have their own fields, thresholds, vertical limits and surface buffers. The limits may lie beyond the world, so the default caves fit into a world of any height. The lowest layer is never opened, and neither are the three blocks below the floor of a [room](#rooms) or a way. `caverns` is the grid of the rooms. [Islands](#islands) have settings of their own; `islands: nil` disables them. Empty `carvers` disables carving. Biomes can add an elevation offset between -64 and 64 blocks.

In addition to the seven [grove forms](#woodland-stands), feature kinds are `:tree`, `:boulder`, `:crystal` for a single spire, `:cactus`, `:cluster` for slender shards that lean out from one place, `:waterfall` for the water of [islands](#islands) and `:kelp` for the [kelp forests](#kelp-forests). A `:cactus` is a stem half to all of its configured height, with the accent at its tips. Stems at least five blocks high can turn arms up at the given radius when it is at least two. Coarse cells leave out the arms. Their block and accent materials remain logical plugin references. Placement has spacing, density, size and salt, and the realm of the biome decides where they stand. Radius is bounded to 16 blocks and height to 64. Each grid anchor evaluates in global coordinates; adjacent chunks recompute all anchors whose footprints touch them. This supports large trees crossing chunk and region boundaries without depending on generation order. Biomes sort by realm and ID, features sort by salt, and overlaps use that stable priority. A salt must be unique within its biome. Features fill empty cells. The buried ends of [roots](#trees-with-roots) can also replace ground. Those of the ocean also take the place of its water, but end at its surface. Those of the underworld end at its roof, stand on any floor with air above it and have no `support_depth`. With `hangs: true` they hang from the ceiling instead, upside down. This works only in the underworld. `support_depth` defaults to **0**, which preserves gaps and overhangs (for fallen logs and other intentionally suspended features). A positive value up to 64 extends only the base footprint downward with the feature's block material: tree trunks, rock bases or crystal bases, never canopies. Supports stop at the local terrain or island surface, preserving caves below it. Unsupported footprint columns beyond the configured depth, or beyond an island edge, are trimmed rather than left floating. The expanded vertical footprint participates in chunk overlap, so support fill is independent of chunk generation order. Wyram opts its island trees and boulders into support fill.

### Kelp forests

On seed 2026, start at X 950, Z 455 and head west. The shore slopes into a shelf of pale shell sand. Look for the red and turquoise light of fire coral and moon coral between the stalks. In deep water the forest gives way to open sea.

An ocean biome can grow kelp with two thin blocks. Give them separate tags. Let the stalk hold both tags and the seabed. Each blade holds only the stalk, leaving water between neighboring leaves.

```elixir
%Wyram.WorldGen.Feature{
  kind: :kelp,
  block: %Wyram.Block.Submerged{block: Blocks.Kelp, liquid: Blocks.Water},
  accent: %Wyram.Block.Submerged{block: Blocks.KelpBlade, liquid: Blocks.Water},
  spacing: 7, density: 0.58, radius: 3, height: 52, salt: 701
}
```

- Both blocks must carry the water of their biome. Distant tiles keep that water. Taking out a stalk or blade leaves its source in place.
- Give the plant a `radius` from 1 to 3 and a `support_depth` of 0. Set `spacing` from 4 to 128, large enough for the whole width (twice the radius plus one). The first kelp feature to sprout on a given grid claims that square. Wyram uses the same spacing for kelp, both corals and sea grass so they cannot cut through one another.
- Tall plants share part of the draw against `density` with their neighbors, so groves alternate with clearings. Shoots bend with a common current and spread their leaves below the surface. A sideways step stops at a slope. A blade always touches a stalk. The water depth and `height` both limit the tallest shoot.
- With a configured height of up to 6 the same feature grows a low fan of the stalk material. These plants draw independently. Wyram uses them for small tufts of grass and forks of luminous coral.

### Surface families

Start a fresh world to explore the [twenty families](game-design/surface-atlas.md). The [regional map](../native/crates/wyram_core/src/worldgen/regions.rs) recognizes one [grove](../apps/wyram_plugin_api/lib/wyram/world_gen/grove.ex) per profile. A catalog with just the first seven profiles uses their smaller map. Other combinations use the ordinary climate picker.

Temperature and humidity pick the broad country. Elevation cools ridges, continentalness limits wet lowlands, and separate fields favor carbonate beds, uplift, volcanic heat and magic. The first seven families establish the underlying landscape. Each newcomer needs a strong compatible neighbor in the [crossing table](game-design/surface-crossings.md#field-index). A strong incompatible rival leaves a stretch of the underlying country between them. Weather and air blend using the same scores. Smaller patches vary with the stand, bedrock and local magic fields.

To change the size of the country in a plugin, scale the Surface `temperature` and `humidity` fields together in the world generation settings. Their defaults of 1,024 and 768 give regional wavelengths of 6,144 blocks. Halve both for shorter trips, or double both for broader regions. The coast, individual trees, planting grid, 380-block stand field and 640-block magic field retain their own scales. A region can end early at water. There is no size slider in the client yet.

Rivers and marshes cut into the existing terrain. Only depressions that reach the water table fill, using the same water as the ocean. Inland pools retain their Surface climate and never grow kelp. Sinklands hollows can have a steep lip, broken by gentler saddles. Some drops still require a climb. These fields do not simulate water flowing from a watershed.

Coasts follow the original shoreline. Their upper edge wanders between five and fourteen blocks above the sea on the underlying terrain. Any family can face the sea. Only compatible neighbors exchange vegetation on the sheltered side. The wash extends from sea level through at least the next two blocks of elevation. The same deposit rules apply at the waterline, so the foot of a gravel bank stays mineral. An inland pool keeps its own family.

Where two compatible families are nearly tied, they can trade patches of ground and vegetation. Their score gap sets the reach. A slow change in climate makes for a wider crossing. On ground at least three blocks above sea level, a 37-block field picks out groves and smaller 13- and 15-block fields break up the edges of the soil and vegetation separately. Turf and its matching soil travel together. Deeper rock, terrain height and landmark ownership stay local. Exposed sinkhole lips stay clear. High river terraces and grassland slopes drain in patches even when they are close to a channel.

Each family uses the same 17-block planting grid. The grove at a planting position picks one tree or leaves a gap. Woodland, Needlewoods, Boughlands, Rainforests and Cloud Forests also try the space between four neighboring squares. This second position can shift a block in each direction. The original row of ladder figs can still carry an upper walk. The other fifteen families keep a single opportunity per square in their interiors. A clump of forest can bring the second position across the edge.

For field notes, see [climates](game-design/playable-climates.md), [geology](game-design/playable-geology.md) and [wonders and coasts](game-design/playable-wonders.md). The [route](#a-walk-through-the-realms) gives a seed and coordinates for each family.

Each neighboring grove shares Woodland's structures unless it defines its own population with the same salt. One Crownback, petrified trunk or ancient tree can straddle a transition. Around exposed Crownbacks and petrified groves, ordinary trees leave a clearing 16–36 blocks in radius according to the reach of the remains. Buried finds give no such clue. The Boughlands also have their own [Upper Pasture](../plugins/wyram/lib/upper_pasture.ex) on a separate 208-block grid.

A neighboring profile supplies six ordered `local` blocks.

| Profile | Local blocks in order |
| --- | --- |
| `:grasslands` | `PrairieLoam`, `PrairieLoamGrass`, `DryGrass`, `RedPoppy`, `BlueFlax`, `RainkeeperLeaf` |
| `:needlewoods` | `NeedleLitter`, `SnowCrust`, `Fireweed`, `BellCone`, `CharredWood`, `Peat` |
| `:wetlands` | `Peat`, `FloodSilt`, `FenMat`, `Cane`, `MarshMarigold`, `Cottongrass` |
| `:riverlands` | `FloodSilt`, `FloodSiltGrass`, `RiverGravel`, `QuartzSand`, `RedOsier`, `RiverMint` |
| `:sinklands` | `Chalk`, `LimestoneGravel`, `Flowstone`, `SpringMoss`, `BirdsNestFern`, `TreeFern` |
| `:boughlands` | `WovenBough`, `ForkHumus`, `BasketMoss`, `SunOrchid`, `Fallfruit`, `TreeFern` |
| `:tundra` | `Peat`, `SnowCrust`, `FrostCotton`, `CrustLichen`, `WillowCarpet`, `SunCup` |
| `:icefields` | `PackedSnow`, `Ice`, `BubbleIce`, `AshIce`, `MoraineGravel`, `NoonIce` |
| `:rainforests` | `FloodSilt`, `FloodSiltGrass`, `TreeFern`, `CurtainVine`, `ScarletPalmFruit`, `SkyLeaf` |
| `:thornlands` | `Sand`, `SandstoneGravel`, `HookScrub`, `CandleThorn`, `DryGrass`, `CompassBriar` |
| `:red_desert` | `DryGrass`, `HookScrub`, `Ochre`, `Ironstone`, `RibbonStone`, `Cactus` |
| `:salt_basins` | `SaltCrust`, `RoseSalt`, `QuartzSand`, `FloodSilt`, `SaltGrass`, `RedSamphire` |
| `:firelands` | `Basalt`, `RedCinder`, `BlackSand`, `Steamstone`, `EmberCrust`, `TreeFern` |
| `:high_ranges` | `RidgeSlate`, `Marble`, `AlpineTurf`, `PackedSnow`, `MoraineGravel`, `WillowCarpet` |
| `:cloud_forests` | `Basalt`, `Peat`, `CloudLichen`, `WetMoss`, `OrchidMat`, `MistThread` |
| `:chalice_fields` | `ChaliceStem`, `RedPetal`, `ChaliceHusk`, `NightPetal`, `ChaliceBud`, `PetalFall` |
| `:glass_reefs` | `PaleSiltstone`, `AmberSailglass`, `GreenSailglass`, `FrostedSailglass`, `GlassChips`, `LeeBroom` |
| `:winter_gardens` | `RoofIce`, `Steamstone`, `WinterBloom`, `IceBlossom`, `SpringMoss`, `TreeFern` |
| `:coasts` | `Ice`, `Pumice`, `MoonShell`, `BlackSand`, `FloodSilt`, `Chalk` |

Woodland is the default profile and leaves `local` empty. Each tree slot supplies the complete wood, including its own root and branch. The [biome catalog](../plugins/wyram/lib/biomes.ex) gives the climate, weather, air and species substitutions for each family.

### Woodland stands

A [grove](../apps/wyram_plugin_api/lib/wyram/world_gen/grove.ex) is optional on a Surface biome. The [Wyram plugin](../plugins/wyram/lib/biomes/surface.ex) sets the stand scale to 380 blocks and magic to 640 with different salts. These are noise scales. They do not fix a boundary at either distance. Temperature, humidity, erosion and height also influence the stand.

| Place | Trees and understory |
| --- | --- |
| Bluebell Wood | Mantle oak, copper hazel and wing maple around grassy openings and bluebells |
| Nursery Wood | White birch with wing maple on cooler shoulders, with bracken and patches of moss |
| Hazel Banks | Copper hazel, flag alder and red willow on wet clay, with Potter’s Star and bracken. Reeds mark low banks. |
| Hollow Wood | Rain Comb and Puffcaps can grow against tall sheltered walls of the giants. |
| Root Vaults | Seam elms prefer limestone and the margins of openings. A tree by itself does not guarantee a passage. |
| Lantern Bark | Some oaks in high magic hold amber light in their bark at dusk. This leaves terrain and water unchanged. |

The seven forms share a 17-block grid. Single-family Woodland keeps one planting opportunity per square. The spreading tree's salt places the candidate. A single draw selects a form from local conditions, then its density decides whether it grows. Each species has its own solid crowns and passable fringe. Some trees are young, broken or fallen. Plants grow as crossed cutouts. Leaf litter lies flat on a single cutout face. Moss and turf form solid layers measured in eighths of a block. Distant terrain omits this fine growth.

Grass on forest loam, sandy loam, red clay and granite gravel has four distinct block IDs. Each keeps the underlying soil's side pixels and horizontal drawing when moved. Uncovered banks can also show cobbles, gravel or wet mud. Granite, sandstone, slate and limestone form the rock below. Within a grove the anchor's rock supplies a whole boulder, including its supports. The six shapes are split blocks, slumped slabs, stepped ledges, monoliths, fallen pieces and clusters. Each anchor picks its orientation and companion pieces once.

Worlds without a grove keep their original tree and boulder shapes. A missing grove stays absent from the saved generator. To try the new stands, create a world even if you already played the first Woodland build.

### Trees with roots

For a tree with roots and branches, give a biome of the surface or the skies a feature like this one.
The four blocks belong to the plugin. See [tags and connecting blocks](plugins.md#roots-and-branches)
for how to make them meet.

```elixir
%Wyram.WorldGen.Feature{
  kind: :tree, block: Blocks.Wood, accent: Blocks.Leaves,
  root: Blocks.Root, branch: Blocks.Branch,
  spacing: 19, density: 0.8, radius: 8, height: 22, support_depth: 8, salt: 101
}
```

- Set both `root` and `branch`, or omit both for the straight trunk and round
  crown. Earlier saved trees keep that shape. The new form needs dry land or
  the meadow of an island. In the sea and in caves the game refuses it. Allow 4 to 16 blocks of radius, 10 to 64 of height and
  2 to 64 of `support_depth` below the first log. These are limits.
- Each tree takes a height, spread and turn from its seed and grid square.
  Three to five branches climb in steps from the trunk. Each ends in a tuft
  of leaves. The center has a crown of its own.
- Roots try the four sides of the first logs. They turn and follow the slope
  for up to five steps. They stop before a rise or drop over two blocks, an
  exposed cliff, the shore, a change of biome or an opening in the top six
  blocks. A blocked first step leaves that side bare. A root buries its end
  in the last safe column, down to at most four blocks below the surface.
  It stays inside `support_depth`. Structures still take precedence.
- On an island, roots stay inside the rock. A root stops where fewer than five blocks
  lie below the top, so it never comes out underneath or hangs over the rim. It also
  stops at the bed of a brook, wet or dry, and no such tree stands in a bed. A trunk near
  the thin rim may have few roots or none.
- `height` and `radius` shape the tree. Wyram's mantle oak uses 22 and 9. The high meadows
  use 12 and 8, which gives low trunks and flat, wide crowns, as if the wind had pressed
  them down.
- A chunk plans the same paths from the same anchor even when a tip crosses
  a region border. The plain rock shortcut skips chunks that a root can reach.
  Distant tiles keep the trunk and leaf clusters. They leave out generated
  thin wood and show the original ground over buried tips. This keeps a root
  from turning into a ridge as wide as a distant cell.

### Rooms

A biome of the underworld can have caves that one walks through: rooms, passages and ramps between them, and ways down from the ground. Unlike the caves of carvers, they are planned, so every floor can be walked and every room has the size it should have.

```elixir
rooms: %Wyram.WorldGen.Rooms{
  density: 0.75, radius: {18, 48}, height: {16, 60},
  passages: 0.55, ramps: 0.4, entrances: 0.35
}
```

| Field | Default | Meaning |
| --- | --- | --- |
| `density` | 0.7 | chance that a cell of the grid holds a room on a level |
| `radius` | `{16, 48}` | the least and the most, in blocks |
| `height` | `{14, 60}` | the least and the most, in blocks |
| `passages` | 0.5 | chance that two rooms beside each other in a group are joined |
| `ramps` | 0.4 | chance that a ramp leads up to the room above |
| `entrances` | 0.3 | chance that a chasm leads down to the uppermost room of a cell |
| `sealed` | `nil` | rooms that nothing opens, see [sealed caverns](#sealed-caverns) |

All rooms lie on one grid, `caverns: %Wyram.WorldGen.Caverns{}` in the world generation settings. A cell is `spacing` (192) blocks wide, and a level is `level` (100) blocks high. The biome in the middle of a cell decides about it. The build fails if a biome wants larger rooms than the grid has space for: a radius of 48 and a height of 60 with the default grid.

- **Not one maze.** Two by two cells form a group. Passages and ramps join only rooms of the same group, so there is always rock between two groups. `closed` (0.35) is the chance that nothing joins two levels of a group. Whoever wants to go on has to dig, or finds another way down.
- **The way down.** A chasm winds down around its room. It is open to the sky for the first 30 to 70 blocks and goes on as a cave. Some are wide bowls and some narrow clefts. It rises half a block per block, so nobody has to jump or dig. Ground less than three blocks above the sea is never opened, so no water stands over a hole. Where no dry land lies above a room, it has no way down. The way belongs to the surface as well: a structure above it, or ground of another height, can move or remove it with its ramp. A room can lose its only way up like this, so never count on one certain way to a place that players must reach.
- **What stays closed.** Rooms, passages and ramps end at the roof of the underworld. A way below the sea or a valley keeps eight blocks of rock above it. The lowest layer is never opened.
- Players never start above a chasm, and no tree stands over one. No chasm opens below a [structure](#structures).
- Each part opens at most one stretch of a column. The cost therefore follows from the number of columns and not of blocks, and a chunk that no part touches stays [plain](#plain-chunks).

`Wyram.Engine.Native.cave_rooms/3` lists the rooms in an area and where their ways down begin, for testing content. In Wyram, `carvers` only make small caves above Y=-96. The rooms take their place below.

### Sealed caverns

`sealed` closes some of the rooms for good. Such a cavern has at least four blocks of rock on every side, in any world. No room, passage, ramp, chasm or carver opens a way to it. A room that wants a way down of its own is never sealed. Whoever wants to get in has to dig.

```elixir
rooms: %Wyram.WorldGen.Rooms{
  sealed: %Wyram.WorldGen.Sealed{distance: 160, trail: Blocks.VioletVein, reach: 60}
}
```

| Field | Default | Meaning |
| --- | --- | --- |
| `distance` | 160 | about how far one sealed cavern is from the next, 128 to 1,024 blocks |
| `trail` | `nil` | the block that leads there, or none |
| `reach` | 60 | how far from the cavern the trail begins, 24 to 96 blocks |
| `salt` | 601 | gives other caverns and veins in the same world |
| `features` | `[]` | up to four features that grow only in sealed caverns, before those of the biome, but no waterfalls or kelp |

- **Large ones first.** The larger a room, the more often it is sealed. The grid and the `density` of the rooms limit how close sealed caverns can be.
- **The trail.** Veins of the block run through the rock around the cavern. From every side they become more frequent and thicker toward it. Each vein is a chain of blocks that touch face to face and ends inside the cavern, so whoever follows one gets there. A vein also shows in the floor or the wall of another cave that it meets.
- **Very low caverns** can have a floor that rises above the place where the veins meet. Such a cavern gets no trail. With rooms 6 blocks high that is one in about 4,000. None was found with rooms from 14 blocks.
- **The trail block** should be solid and look unlike the rock and its [cover](#cover). It replaces only the rock of the underworld. The trail ends at the roof of the underworld and leaves the lowest layer alone.
- **For new generator code:** whatever opens rock must respect `Column::is_kept`, as `Column::opened` does for carvers and `halls::lay` for [halls](#halls). Otherwise it could open a sealed cavern.
- Only planned caverns count. A room that happens to have no way in is not listed as sealed and has no trail.
- Distant tiles leave out these caverns. They show a trail only on floors that one can see from the sky.

`Wyram.Engine.Native.cave_rooms/3` tells for each room whether it is `sealed`.

### Cover

`cover` puts another block in the place of the rock where it touches a cave, for example moss on the floor or crystals in the ceiling. A biome of the underworld can have four, and the first one that fits a place wins.

| Field | Default | Meaning |
| --- | --- | --- |
| `on` | `:floor` | `:floor` or `:ceiling` |
| `block` | | what takes the place of the rock |
| `field` | scale 16 | the noise that shapes the patches |
| `threshold` | 0.5 | 0 covers everything, 0.5 about half, and hardly anything lies above 0.8 |
| `depth` | 1 | how far it reaches into the rock, up to 4 blocks |

The crystal dark of Wyram uses all of this. Its rock is dark, and nothing but its crystals gives light: clusters of shards on the floor and on the ceiling, and rock with small crystals in it as cover. Violet veins lead to its sealed caverns, where larger clusters grow. See `plugins/wyram/lib/biomes/underworld.ex`.

### Mesas and bands

Surface biomes can raise mesas and expose beds of rock. Either setting works alone.
For example, add these fields to a surface biome with a rock palette.

```elixir
mesas: %{field: %Wyram.WorldGen.Field{scale: 112, octaves: 4, salt: 201}, height: 111},
bands: [
  %{from: 29, block: Blocks.Ochre},
  %{from: 33, block: Blocks.RedRock}
]
```

The field shapes the footprint. A broad bench rises to two thirds of the summit
height, and smaller buttes rise to the summit. Height counts from sea level and
ranges from 1 to 500. Higher ground stays in place. The lift fades near the
shore and where the biome has less than 90% of the climate weight. It stops
at 80%. The coast and the roof of the underworld stay in place.

Each band starts at an absolute world Y and lasts until the next one. The example
uses ochre at Y=29 through 32, even on cliffs of different heights. Below the
first band the usual rock remains. The surface and three blocks of soil cover
the rock except on exposed walls between ledges. Use up to 32 bands in
increasing order, from -4096 to 4095.

The original two-family fixture still tests mesa uplift and rock bands.
The current Red Desert takes its stepped relief from the regional map and
its deposits from local ground conditions. Plugins can still specify mesa and band settings.
Distant tiles keep the bands at their original heights, including at the rim.

### Islands

The islands of the skies are flat on top and hang down in bare rock. Each takes the `surface`, `soil` and `rock` of the biome of the skies at its place. `islands: Wyram.WorldGen.Islands.new!(%{...})` sets them for the whole world:

| Setting | Default | Meaning |
| --- | --- | --- |
| `field` | scale 384 | the distance between the largest islands, which are up to two thirds of it wide. Smaller ones lie in groups between them |
| `layers` | all of the skies | up to 8 layers as `{lowest, highest}` heights above the sea, each at least 8 blocks tall |
| `thickness` | 40 | how far the rock of the largest islands hangs below the meadow. Smaller islands are thinner |
| `relief` | 8 | how far the hills of a meadow rise and fall |
| `threshold` | 0.62 | how much of the sky stays empty, from 0.5 to 0.9 |

- An island lies in one layer, and no block of it lies outside. The heights between two layers stay free. Wyram uses `[{548, 585}, {615, 735}, {765, 935}, {965, 1000}]`, which leaves room for clouds at 600, 750 and 950.
- At most one island lies in each column, so islands never hang above each other. One can still see higher ones beyond the rim of a lower one.
- Each island lies inside one square. The largest squares are as wide as the scale of the field, the others a half or a quarter of that. A place knows its island from its squares alone, so chunks, distant tiles and any order of loading agree.
- Most islands wider than 36 blocks have a pond and the bed of a brook that bends its way to the rim, in a dale of its own. Wide ones can have two. The water lies below every hill of the meadow, so it never stands above its banks.

A `:waterfall` in a biome of the skies fills these beds. The water runs to the rim, falls up to `height` blocks and ends in mist in the air:

```elixir
%Feature{kind: :waterfall, block: Blocks.Brook, accent: Blocks.Mist, density: 0.6, radius: 12, height: 64, salt: 401}
```

- `density` is the share of the islands whose brooks carry water. The beds of the others stay dry.
- `radius` is 8 to 16 and `support_depth` stays 0. `spacing` is not used.
- `block` is the water and `accent` the mist. **Neither may be a liquid.** A liquid would flow on from the foot of the fall and flood the land below, at the latest when someone builds beside it or the world is opened again. A block that is no liquid stays where the world put it: `Liquid.stays` in `verification/lean/Liquid.lean` proves this of the flow rule. The game refuses to load a waterfall made of a liquid, with the error `:liquid_waterfall` and a message that names the plugin, the biome, the feature and the block. `scripts/test-skies.exs` checks on a running world that a fall stays as it is.
- Give both blocks `%Collision{shape: :none}`, a `:blended` material and a texture with `motion`, as Wyram's `Blocks.Brook` and `Blocks.Mist` do. One can't swim in them.
- The water is a feature like any other: it fills only empty cells, within `radius` of points along the brook. Plain chunks and distant tiles therefore need no rule of their own for it. A distant tile shows a fall as wide as one of its cells.

Try seed 2026 and fly to `168, 600, 544` for a wide island with two falls, or to `468, 830, 496` for a small one high up.

### Weather

`weather: Wyram.WorldGen.Weather.new!(%{...})` tells what the sky above a biome does. All values lie between 0 and 1:

| Field | Default | Meaning |
| --- | ---: | --- |
| `clouds` | 0.35 | how cloudy it is while it is dry |
| `rain` | 0.2 | share of the time with rain |
| `storms` | 0.3 | share of the rain that comes with lightning |
| `fog` | 0.15 | share of the time with fog |

Weather comes in spells of four hours, which last four minutes, and each one takes a minute to become the next. It is a function of the seed and the time, so nothing but the time is saved. All biomes use the same draws: a spell that brings rain to a dry biome also brings it to every wetter one, and near borders the weather of the neighbors mixes. Like other settings, the weather of a saved world stays as it was; it changes only how the world looks. The weather above a player is that of the realm they are in, so the underworld can be dry while it rains on the land.

The clouds of a weather belong to three layers. Up to 0.5, all are scattered clouds and veils. Above that, rain clouds gather and the scattered ones become fewer. From 0.85 on, rain clouds cover the whole sky. Rain and lightning never exceed the rain clouds, so the sky closes before the first drop falls. In the skies, the rain clouds, the rain and the storms of the land below stay as they are, so a storm does not end because someone rises through it.

### Clouds

`clouds: Wyram.WorldGen.Clouds.new!(%{...})` in the world's configuration sets how high each layer of clouds begins, in blocks above the sea:

| Field | Default | Meaning |
| --- | ---: | --- |
| `rain` | 600 | heavy clouds; rain falls only below this height |
| `scattered` | 750 | single clouds |
| `veils` | 950 | thin stripes |

Heights go from 1 to 4096, and each layer lies at least 64 blocks above the one below. Layers that are close together become thinner. They may lie above the top of the world. Clouds never change the terrain. In Wyram, the lowest islands lie below the rain clouds and get wet. The second layer of islands begins just above their base, so most of these islands rise out of a storm, and a few lie inside it. Worlds that were saved without this setting use the defaults. See [lighting](lighting.md#clouds) for how clouds look.

### Air

`air: Wyram.WorldGen.Air.new!(%{...})` tells what the air of a biome is like in any weather:

| Field | Default | Meaning |
| --- | --- | --- |
| `haze` | 1.0 | how thick the air always is, from 0 for none to 20; 1 is usual clear air |
| `color` | `{255, 255, 255}` | tints the sky and the fog; white changes nothing |

Weather and air mix between neighboring biomes of a realm, and between realms: over 64 blocks below the skies, over 32 blocks below the roof of the underworld, and near the shore. Weather that a player chooses in the menu holds everywhere, but the air stays that of the place.

### Structures

A biome's `structures` are landmarks too large for features, up to 512 blocks across. A structure is a list of rounded parts, given in blocks relative to its anchor on the ground:

```elixir
alias Wyram.WorldGen.{Part, Structure}

%Structure{
  spacing: 512, density: 0.4, scale: {0.8, 1.3}, max_slope: 0.4, offset: -5, salt: 500,
  parts: [
    # a spine that arches over the ground
    %Part{block: Blocks.Bone, from: {0, 14, -70}, via: {0, 44, 0}, to: {0, 12, 70}, radius: {4, 5}},
    # seven pairs of ribs along it
    %Part{block: Blocks.Bone, from: {2, 27, -36}, via: {42, 30, -36}, to: {20, -4, -36},
          radius: {2.6, 1.4}, mirror: true, repeat: 7, step: {0, 0, 11}},
    # a skull, then its hollow inside
    %Part{block: Blocks.Bone, from: {0, 16, -92}, to: {0, 11, -112}, radius: {15, 8}},
    %Part{from: {0, 9, -90}, to: {0, 5, -116}, radius: {8, 5}}
  ]
}
```

A part runs from `from` to `to` with a `radius`, or a `{start, finish}` pair that tapers it. `via` bends it, `mirror` copies it to the other side, and `repeat` with `step` places it several times. Later parts replace earlier ones, and a part without a block cuts an opening in them without removing terrain.

A structure gets a random heading and a size within `scale` (0.25 to 2). A negative `offset` buries lower parts. The bottom layer of the world always remains. The generator chooses equally among `parts` and up to 15 other lists of parts in `alternatives`. Each choice has a limit of 1,024 straight segments. A bent part uses eight. No choice can reach more than 256 blocks horizontally from the anchor at the largest size.

Choose one way to place a structure.

- Set `distance` (64 to 4096) for an approximate mean distance to the nearest neighbor in blocks. All biomes of one realm with the same distance and salt share one population. The generator tries up to 32 sites in the inner 80% of each square of side `round(distance * 1.4)`. Each suitable site has a chance of acceptance given by its biome's `preference` (0 to 1, default 1). The first accepted site wins. Sparse islands, steep land and very low preferences can leave empty squares and increase the distance.
- For direct control, set `spacing` (64 to 4096, default 512) and `density` (0 to 1, default 0.5). Each square of that side has one candidate and that chance of using it. The two fields cannot be used with `distance`.

A biome can have six structures with different salts. A structure's reach must fit within one grid spacing. On land and on the seabed a structure leans with the slope around it. Places steeper than `max_slope` (0 to 1, default 0.5) get none. With `follow_ground: true`, endpoints follow local slopes instead. The generator interpolates ground heights sampled every 16 blocks around the anchor. Parts in the underworld stay level.

For ground-following structures, each of the eight slopes sampled from the center must also fit `max_slope`. This keeps opposing cliffs from cancelling out in the average. Smaller dips between samples can still bury parts.

On land and the sea floor, `follow_ground: true` also accepts `burial: {chance, cover}`.
The ground can rise around such a structure. Its ends follow falling ground, but
their bed never rises above the ground at the center. At the chosen share of
sites (0 to 1), the generator sinks the whole find until its highest solid
endpoint, including its scaled radius, has at least `cover` blocks above it
(1 to 256). A deeper offset stays deeper. Cuts and unchosen alternatives do
not count toward the height. Sharp drops between samples or caves may still
expose parts. Distant tiles keep buried parts at their true thickness.

Surface structures can carry `soil_cover` (0 to 1, default 0) and an optional
`sprout` block. A higher threshold lets more of a continuous noise field
collect soil. The edge of a patch has one surface block. Its center can
carry subsoil, a surface block and a plant. The highest surviving solid in
the column supports the patch, even across a chunk boundary. A cut that
tapers to a point below its wide end can leave an upward-facing break.
Soil can settle there if a solid block remains directly under the break.
Open shafts, submerged columns and finds chosen for burial get no growth. The local
biome supplies its own surface and soil and the planting rule with the
same structure salt. If that rule is absent the column stays bare.

The sea floor also accepts `water_depth: {least, most}` in whole blocks from
1 to 4096. Both limits count. The depth is measured at the center before
placing anything. A long part can still cross the beach.

The realm of the biome decides where a structure stands.

- **On the sea floor** it stands as on land. Its solid blocks replace the water, and water fills every place that it leaves free, so no air is caught between its parts. A block that is not a whole cube needs `Wyram.Block.Submerged` to stand in water.
- **On an island** it stands only if the island holds all of it. The anchor and the whole reach of the structure, at its largest size and at every heading, must lie inside the circle that the outline of the island never leaves. That circle has about two thirds of the radius of the island. So only structures much smaller than an island stand in the skies, and no part hangs over the rim. A structure stays level there. With `follow_ground: true` its endpoints follow the top of the island, sampled every 8 blocks, or every 16 for a structure that reaches more than 120 blocks.
- **In the underworld** it lies level in the rock at any depth below the roof, and a cave meets it only by chance. Give it a [hall](#halls) to decide what lies around it.

Distances count for each realm on its own. A population of the underworld does not thin out the one above it.

#### Halls

Set `hall` on a structure of the underworld:

```elixir
alias Wyram.WorldGen.{Hall, Structure}

%Structure{
  distance: 500,
  salt: 502,
  hall: %Hall{open: 0.6, partly: 0.25, margin: {8, 32}, headroom: {6, 16}},
  parts: [...]
}
```

| Field | Default | Meaning |
| --- | --- | --- |
| `open` | 0.6 | the share of sites where a hall holds all of the structure |
| `partly` | 0.25 | the share where a hall holds one end, 45% of the longer side, and the rest sticks in the rock |
| `margin` | `{8, 32}` | the least and the most blocks between the structure and the walls, 4 to 48 |
| `headroom` | `{6, 16}` | the least and the most blocks between the top of the structure and the ceiling, 4 to 48 |

The two shares add up to 1 at most. The sites that are left are buried: four blocks of rock stay closed on every side, and no room, passage, ramp or carver opens them. One has to dig.

- **The shape.** A hall follows the outline of its structure. Its walls come nearer and stand back in bays about 56 blocks wide, anywhere between the two margins, so a wide range gives deep bays. The floor and the ceiling are those of a [room](#rooms): banks along the walls, bumps on the floor and an uneven vault. Each site draws its headroom once. A hall is at least 10 blocks high in the middle.
- **The ground.** The structure lies on the level of the floor. Four blocks of rock below it stay whole, also below a part that reaches deeper. Rooms, passages, ramps, carvers and the hall itself end on that rock. So no part hangs over a pit.
- **A way in.** A structure with a hall lies on the floor of a room that ways lead to, in its own square of the room grid, if such a floor fits between the lowest layer and the roof. Its hall opens into that room. Where none fits, it lies at any depth, and its hall may have no way in.
- **Light.** A hall is part of the caves. The `cover` and the features of the biome grow in it, between the parts of the structure too. In a biome with glowing crystals they are the light by which one sees it.
- **Limits.** A hall keeps below the roof of the underworld and above the lowest layer, and the sea stays out, as for every cave. It never opens a [sealed cavern](#sealed-caverns): where the two would meet, the hall ends. A hall is no part of a group of rooms, so a wide one may reach the caves of a neighboring group and join the two.
- `hall` in another realm fails the build: `hall: works only in the realm :underworld`.

`Generator::structures_lying` in `wyram_core` tells tools and tests how each structure of an area lies.

#### Builders

A biome can also set `structures: {Wyram.Crownbacks, :woodland}`. The named zero-argument function must belong to the plugin. It runs at catalog compilation and returns a list of `%Structure{}` values. Use block modules in parts just as in a literal declaration. The compiler resolves and checks the references before saving the data. No generator callback runs in play.

The compiler groups consecutive segments of a builder that use the same block.
Use `Structure.segments/1` to read the straight parts in their original order.

Set `wear` on a structure to a number from 0 to 1. Zero is the default and keeps
every part intact. For example, `%{structure | wear: 0.7}` pits the surface and
can break off thin ends. The seed and world coordinates fix the pattern.
Increasing wear deepens those same pits. Openings never shrink. Placement uses
the original reach, so the site, heading and scale stay the same. Distant cells
widen thin parts before applying wear except on finds chosen for burial.

A part that tapers to nothing over a hundredth of a block ends flat at its wide
end, because beyond the narrow end it has no width. As a cut it is half a ball
with a flat face, and breaks a thick part off straight:

```elixir
# a trunk 40 blocks wide, broken off 60 blocks up
%Part{block: Blocks.Bark, from: {0, -10, 0}, to: {0, 60, 0}, radius: 20},
%Part{block: Blocks.Wood, from: {0, -10, 0}, to: {0, 60, 0}, radius: 17},
%Part{from: {0, 60, 0}, to: {0, 59.99, 0}, radius: {23, 0}}
```

The cut removes what lies within its radius on the side away from `to`. End
the part at the break and let the cut reach around its rounded end, or a dome
stays above the break. The farthest [distant terrain](distant-terrain.md) draws
exposed solid parts at least half a cell diagonal (about 22.63 blocks) in radius and a cut no wider than it
is. So make such a cut at least that wide at the smallest size of the
structure, also for a thinner part. Parts around one axis with smaller and smaller radii
are layers: whoever breaks or digs the outer one finds the next inside. Wear
moves all layers inward together, so the outer one still covers the others.
[Distant terrain](distant-terrain.md) shows an inner layer only a whole cell
deep, so a thin outer layer keeps its color from far away.
With `follow_ground`, keep both ends of such a cut in one column or level with
each other. Then no slope can turn the face over. A face with level ends leans
as much as the ground below it.

The [Crownbacks builder](../plugins/wyram/lib/crownbacks.ex) gives the
[three breeds](game-design/art/crownbacks/README.md) equal shares of each
generation. The Sixpeak has high shoulders. The Furrowhorn lies low between
its claws and a heavy tail. The Windcomb rests its long neck on the ground
in a sweep or a tight curve.

| Generation | Remains | Material | Salt | Surface distance |
| --- | --- | --- | ---: | ---: |
| First | Fragments up to 500 blocks across, with cracked skulls, torn plates, broken rib arches, claws, long bones or spinal joints | Gray, pitted `wyram:weathered_bone` | 500 | 1,700 |
| Second | A skull with attached spine, a broken ribcage or a limb section from a 150–300 block adult | Cracked ivory `wyram:bone` | 501 | 850 |
| Third | A whole 30–60 block skeleton or the forequarters of one | Warm, smooth `wyram:bright_bone` and its shaft, slender and tip shapes | 502 | 500 |

G1 can lodge in a hillside with a slope up to 0.65. G2 has less wear and
keeps the spine above, below or to one side of the ribs. There are no whole
G2 bodies. In G3 the shafts, smaller bones and tips have connecting cores
6, 4 and 2 pixels wide. The skull and large joints keep solid walls. All
these shapes share the same bright bone texture and bone tag.

On the Surface the chance of burying the whole find is 30% for G1, 27% for G2
and 23% for G3. On the seabed it remains 72%, 66% and 60% respectively.
The target cover is 14, 7 and 3 blocks in both realms.
The other finds straddle the bed at the height of the particular pose.

Forest loam, its grass and mantle oak leaves collect on G1 and G2 at thresholds
of 0.56 and 0.37. G3 keeps its fine ribs exposed wherever the ground leaves
them clear. A suitable Surface site gets a 30% chance on each attempt.
The [spacing survey](superpowers/specs/2026-12-25-woodland-surface.md#spacing)
counts buried and exposed sites separately from what a traveler can see.

Add breeds to the alternatives of each generation to share the sites.
Keep the same maximum reach to keep the slope samples in the same places.

The Crownbacks lie in every realm, and each realm counts its own distances.
Outside the Surface, generation distances remain 3,000, 1,300 and 500 blocks.
[`Wyram.Remains`](../plugins/wyram/lib/remains.ex) lists them for each biome.

| Realm | Biomes | Generations | Chance of a site | How they lie |
| --- | --- | --- | ---: | --- |
| Surface | all 20 families | all three | 30% | among the roots or under the ground |
| Underworld | crystal dark | all three | 0.5% | 12% in a hall, 23% with one end in a hall, 65% buried |
| Ocean | open sea, kelp forest | all three | 4% | in the coastal shelf, 1–48 blocks of water for G1 and G2, 24–48 for G3 |
| Skies | high meadows | only the third | 15% | on the meadow of an island that holds all of it |

The surface is the home of Crownbacks. These chances apply to each of up
to 32 attempts per square. The survey in `scripts/test-sixpeak.exs` counts
the winners in seed 2026. For each generation the surface has more sites
than the other three realms combined, including finds that take digging.

The halls of the Crownbacks are wide, with walls 8 to 40 blocks away and 8 to 24 blocks
above the back. The crystals of the cavern grow between the ribs and light them.

On the surface the oldest trees stand beside them. The [builder of the stone trunks](../plugins/wyram/lib/stone_trunks.ex)
makes ten sites from short recipes: trunks that still stand up to 176 blocks
high, stumps, trunks on the ground in pieces, slabs and chips. A trunk is up to
60 blocks wide. Its roots flare at the foot, its top is torn off at a slant,
and some are hollow with a cleft to walk in through. Every break shows the
rings, because a trunk is made of layers: `wyram:petrified_bark`, pale
`wyram:petrified_wood`, dark `wyram:petrified_ring` and a `wyram:petrified_heart`
with a little faded color.

| Remains | Wear | Salt | Distance |
| --- | ---: | ---: | ---: |
| Trunks turned to stone, first generation | 0.3 | 510 | 1,600 |

A petrified grove shares a bed. Each grove has a 34% chance of selection
for burial with 14 blocks of cover above the tallest solid part. Short
stumps, chips and fallen trunks in the same grove can lie much deeper.
At exposed sites, banks can enclose the lower pieces. Soil collects on the
broken tops and logs, with oak leaves where the cover is thickest. The two younger generations keep their own
roots, branches and foliage.

The groves have a grid of their own and move no colossus. Stone outlasts
bone, so they are less worn than the colossi of their generation. Woodland
uses `structures: {Wyram.Remains, :woodland}` to join all three builders.
A biome holds up to six structures.
`Wyram.Engine.Native.structure_anchors/3` finds anchors in an area for content tests.

#### Remains of your own

A lineage is a builder that returns one structure per generation. The
[Coilbacks](../plugins/example/lib/example/coilbacks.ex) of the example plugin are a small one:
long bodies in a coil, in three generations. They lie in its amber caves and on its amber islands.

```elixir
defmodule MyGame.Coilbacks do
  alias MyGame.Blocks
  alias Wyram.WorldGen.{Hall, Structure}

  # One function for each kind of biome.
  def desert, do: generations(1.0)
  def woodland, do: generations(0.15)

  def caves do
    for remains <- generations(1.0), do: %{remains | hall: %Hall{open: 0.6, partly: 0.25}}
  end

  # Only the youngest are small enough for an island.
  def islands, do: [List.last(generations(0.6))]

  defp generations(preference) do
    [
      %Structure{salt: 900, distance: 2400, wear: 0.9, scale: {1.4, 2.0},
                 parts: arches(Blocks.OldBone), alternatives: [skull(Blocks.OldBone)]},
      %Structure{salt: 901, distance: 1100, wear: 0.2, scale: {1.0, 1.4}, parts: whole(Blocks.Bone)},
      %Structure{salt: 902, distance: 450, scale: {0.25, 0.35}, parts: whole(Blocks.YoungBone)}
    ]
    |> Enum.map(&%{&1 | preference: preference, follow_ground: true, max_slope: 0.3, offset: -1})
  end

  # arches/1, skull/1 and whole/1 return lists of %Part{}.
end
```

- **Generations.** Write each shape once, as a function of its block, and call it for every age. Give the older ones a larger `scale`, a larger `distance` and more `wear`. Let the oldest leave single pieces: put each piece in `alternatives`.
- **Blocks.** Give every generation a block of its own, so that one can tell its age up close. Take none that is the ground or the rock of a biome where they lie, or nobody will find them there.
- **Salts.** Use one salt per generation, and the same one in every biome of that lineage. Two lineages with the same salt and distance in one realm share their sites. Wyram uses 500 to 502 and 510 to 512.
- **Places.** The biome decides where they lie: on land, on the sea floor, in the rock or on an island. Only `hall` needs the underworld. On the default islands keep the largest reach under 45 blocks: at 60 only a few places are left, and beyond 80 none.
- **Shape.** A piece needs an outline that nothing else in the world has, such as arches, horns or a row of joints. A lump of gray blocks looks like a rock.
- **Trees** are made in the same way. See [woodland giants](#woodland-giants) for trunks, roots and branches.

A biome only shows its remains in a world that lists it under `biomes:`, and only a plugin with
a `game` starts a world. To see your lineage, let the `worldgen` of your game list your biome.
Then ask for the anchors around the start in a running engine, and fly to one of them:

```elixir
alias Wyram.Engine.{Native, World}
{:ok, places} = Native.structure_anchors(World.generation().resource, {-2000, -2000}, {2000, 2000})
```

The list holds `{x, y, z}` for the structures of all biomes in that area, at most 16,384 blocks
on each side.

### Woodland giants

The woodland also has two younger generations. Each has its own grid.

| Tree | Salt | Typical distance | Wear |
| --- | ---: | ---: | ---: |
| Second generation, hollow | 511 | 1,450 | 0.04 |
| Third generation, living | 512 | 640 | 0 |

Small trees grow on the broken rim and in the forks of the old limbs.
One of five hollow forms has a living branch of its own. Archwood, Wellheart and Broadmast retain their own materials across all three generations.
Branches and roots grip their weathered trunks through the `wyram:log` tag.
Mantle oaks can take root high on the shoulders of a hollow tree.

To grow your own, return a list of `Wyram.WorldGen.Structure` values from a
builder and set `structures: {MyGame.Giants, :woodland}` in your biome.
See [the two builders](../plugins/wyram/lib/giant_trees.ex). Join tapered
`Wyram.WorldGen.Part` pieces at common endpoints, set `follow_ground: true`
and sink the feet below the slope. Use solid logs for the heavy limbs and
connecting blocks at their tips. Put parts without a block last to cut a
shaft and doors through all the wood. Keep the shaft straight even if the
trunk bends. A radius of 14 at scale 0.84 leaves 11.76 blocks clear, enough
to include the nearest sample on a grid of 16-block cells.

Woodland features give way to solid parts. An opening leaves the ground and
any ordinary trees inside it alone. Where remains overlap, the earlier
population keeps its blocks. The woodland lists bones and stone trunks
before the hollow trees, then the living trees.

## Bounds, streaming and spawning

Generation produces air outside the configured range, and ordinary block edits outside it are rejected. Native chunk keys and field samples are bounded to the game's supported horizontal coordinate limit of roughly one million blocks. Generation validates dimensions before allocating packed chunks. The native batch cap is 32 chunks. Client streaming requests batches of 16 chunks and prioritizes proximity to the observer. The default view loads up to 5,575 chunks. Including chunks kept along the way, the client holds up to 9,171 chunks, or under 72 MiB of packed voxel data (much less with [plain chunks](#plain-chunks)) before metadata, meshing and transport. See [distant terrain](distant-terrain.md).

A region makes a chunk when somebody asks for it. Every 30 seconds it forgets the unedited chunks that nobody asked for since the last check, so a flight through the whole height does not collect them. A full region of 2,048 chunks would take about 4.5 MiB. Edited chunks stay until the region unloads, which saves them first.

Height support does not by itself establish an FPS result; view distance and GPU costs need separate measurement.

Wyram opts into `spawn: :surface` on its public game config: characters are relocated to dry ground near the initial seed's origin, with surface/feature clearance and their relative X/Z offsets. The default `spawn: :configured` preserves authored character positions, including for other games with a custom generator. Spawning in a configured world with no dry ground falls back to the sea surface; fully oceanic games should supply an appropriate starting environment before relying on walking locomotion.

Generated ocean cells are stable source blocks. They do not enqueue entire oceans in the liquid simulation; nearby edits wake liquid neighborhoods. Existing liquid movement limitations still apply.

A thin block of a feature or a structure would leave air around it in the sea. Name its water with it, as `%Wyram.Block.Submerged{block: Blocks.Reed, liquid: Blocks.Water}`. The place is then a source like the water around it. See [blocks in liquids](plugins.md#blocks-in-liquids).

## Plain chunks

Most chunks of a world hold only air, only water or only one kind of rock. The generator recognizes most of them from their columns, before it computes any block:

- Air lies above the ground and the sea, between or beyond islands, and away from plants.
- Rock lies at least four blocks below the top of the ground or of an island, in biomes with the same rock. No carver may reach it, and no [room](#rooms) or way may come near enough to open or [cover](#cover) it. No [trail](#sealed-caverns) may run through it. The largest value of the noise in a chunk follows from its values at a few corners, see `noise::limits`.
- Water lies between the ground and the sea level.
- No structure may touch the chunk.

If any of this is not certain, every block is computed. New content that can change a block must therefore be added to `worldgen/plain.rs` as well. Distant tiles have a rule of their own, see [distant-terrain.md](distant-terrain.md#data). `mise run verify` proves that a plain chunk holds what the full computation gives, for every place and any noise within its limits, see `verification/kani/plain.rs`. Extend that proof along with the rules. The tests in `worldgen_plain.rs` compare plain chunks with the full computation. After a change to the rules, also run the long comparison:

```powershell
mise exec -- cargo test --release --manifest-path native/Cargo.toml -p wyram_core --test worldgen_plain -- --ignored
```

A plain chunk is kept and sent as its single block of two bytes, any other chunk as 8,192 bytes. `Wyram.Engine.ChunkData` and the native `ChunkData` describe both. Native calls accept either and always return full data after an edit. Saves hold full data. Code that reads places out of the data itself has to call `Wyram.Engine.ChunkData.full/1` first.

## Persistence and inspection

Each world has a directory, `worlds/<name>`, in the game data directory. `world.json` (format 3) records the seed, the complete resolved generation settings with the name of the native algorithm, the plugin versions and the numeric handle of every block name. `regions/r.<x>.<z>.bin` holds the edited chunks of one region. Nothing is written until the first edit, so an unedited world follows changes to the game's generation.

An edited world always uses its own saved settings. Changing biomes, relief or other settings, or the game's default seed, affects new worlds only; terrain around existing edits never changes. Start a new world to see new generation:

```powershell
mise run dev -- -World mountains            # a seed derived from the name
mise run dev -- -World mountains2 -Seed 41  # a chosen seed
```

`WYRAM_WORLD` and `WYRAM_SEED` do the same for other launch methods; names use letters, digits, `-` and `_`. The world without a name is `default`.

A world needs its native algorithm, every block name it uses, and its plugins at the saved version or newer. If one is missing, the game leaves that world unchanged and plays the next free name instead (`default-2`, and so on). It writes the reason to the log and shows it on screen each time it starts, for the first 15 seconds of play. This also happens to worlds of `density-2`, the generator from before worlds could be taller than 512 blocks, and of `density-3`, the one from before the realms. To play such a world, use an older version of the game. Damaged world metadata stops the game with an error, and a damaged region file is renamed and logged rather than overwritten. When native code would generate different terrain from the same settings, give the algorithm a new name in `Wyram.Engine.WorldGenerator`, and keep the old implementation only if its worlds should keep opening. A new optional setting needs no new name if worlds saved without it get a default that keeps their terrain.

The [playground](playground.md) uses the algorithm `flat-1`: endless flat ground with its top at Y=0 and a saved place to start. Plugins cannot choose it for a game.

The first versions kept one world in `worlds/world.json`. It cannot be opened any more. As long as there is no world `default`, the file is reported in the same way and left unchanged.

`mise exec -- mix run scripts/worldgen-atlas.exs` exports a 256 by 256 sample of actual generation fields over an 8192-block square, plus a measured generation time for full columns within two chunks. Output defaults to `.tools/worldgen-atlas.json`; pass an output path as the script argument to change it. Select Wyram in a clean `WYRAM_DATA_DIR` containing its package, and use a missing `WYRAM_CLIENT` path for a headless run. Generated outputs stay out of source control.

Tests cover the coordinate datum, finite bounds, negative coordinates, independent seed streams, normalized biome weights, realms that don't change each other, the heights of the realms, chunk-order/seam consistency, connected biome areas, optional grounded feature support and overhangs across boundaries, structures across regions, sampled buildable patches and rugged relief, cave disabling, dry-land spawning, compiled block reference ownership, native batch validation, liquid behavior, and reopening saved seeds and settings.
