# Surface biomes

Design direction agreed on 25 December 2026. Woodland sets the direction for the first build. The other families are proposals for review. Names, example routes and candidate heights are studies. [World generation](../world-generation.md) describes what the game does today.

## A place worth staying in

The Surface connects all four [realms](../../GLOSSARY.md#the-living-world). A dwarf should be able to spot a reason to take a detour and a place to return to with building materials. A landscape must make that promise before creatures, settlements or interactions arrive, even where all the remains lie buried.

Aim for a mix of roughly 40% familiar landscapes, 40% surprising variations on familiar ones and 20% otherworldly places. These proportions guide the art. The target share of land each occupies is open. Start with the [20 families in the Surface atlas](surface-atlas.md). The roster can grow as we discover which places feel distinct on foot. A landscape can be extraordinary at the mundane end of the magic range.

Use painterly concepts with a legible block scale. Compose each view at [three scales](world-vision.md#a-world-that-shrank). Show something within reach, somewhere a dwarf might live, and a distant silhouette worth walking toward. Ordinary trees growing in the forks of a much older tree make its size clear. Leave some empty ground to occupy.

## The land remembers the Crownbacks

[Crownbacks](art/crownbacks/README.md) ruled the Surface, especially the deserts. They could leave traces in any Surface family. Other lineages also passed through. Treat the remains of colossi and ancient trees as part of the terrain. A river cuts across a buried ribcage. A meadow follows the top of a stone trunk. The ground seen from a distance can make sense as a hillside until a dwarf walks under the lip of a shoulder plate.

| Generation | Crownbacks | Ancient trees |
| --- | --- | --- |
| First | Huge weathered fragments disappear into slopes. Follow a broken edge into the rock. | Petrified wood belongs in the strata. A cliff might expose just a few growth rings. Local soil and vegetation can cover the upper face. |
| Second | Broken sections keep a recognizable pose. Silt can all but hide an overturned ribcage. | Hollow giants keep their shape above ground. New life takes root in the forks and a surviving limb may still carry leaves. |
| Third | Smaller, better preserved finds, sometimes whole. A swift stream might expose only one end. | Living giants still raise a canopy above ordinary trees. |

Most animal remains lie buried. Keep an occasional diagnostic edge visible on exposed ones, such as a horn collar, a rolled plate rim or a pair of rib joints. Let the local ground continue over the broad surfaces. The same bone can carry grass at one end and sand at the other. Never require an exposed find in every valley. [Crownback remains](https://github.com/nahharris/wyram/pull/244) and [first-generation petrified groves](../../plugins/wyram/lib/stone_trunks.ex) already support burial and local overgrowth. Keep hollow and living giants rooted above ground.

Let exceptional remains create local environments. A spring can emerge from a skull, ponds can lie between vertebrae, or a fallen stone trunk can dam a brook and make a wetland. A player following the stream downhill might find pieces of petrified wood from the grove upstream. Give neighboring landscapes a shared history as well as compatible climates.

## What makes two places different

| Influence | What to look for |
| --- | --- |
| Temperature | Permafrost, thaw lines, heat haze, boiling springs and volcanic ground. |
| Humidity | Country with no precipitation, rainforests, mangroves and places wet enough for a second forest floor in the branches. |
| Elevation | Enclosed dry basins below sea level, broad shelves, steep passes and summits reaching the lowest floating islands. |
| Magic | A distinctive local phenomenon and the signs it leaves between appearances. |
| [Geology and soil](surface-geology-and-trees.md) | Named rock formations, the sediments they shed and the soils that develop from these deposits and organic matter. Ground and drainage influence which plants take root. |
| Hydrology | Rivers, groundwater, lakes, drainage and old flood marks. A spring can keep a grove alive where rain never falls. |
| Vegetation | The shapes, density and ages of trees, bushes, grasses and flowers. A fallen trunk can carry a row of saplings. |
| Wind | Exposed ridges, dunes, bent crowns, shelter and the direction a storm travels. |

[Magic has its own geography](../adr/0008-magic-varies-independently-of-climate.md). A warm grassland can contain ordinary umbrella trees. In a more magical valley they might hold dew until afternoon. Farther on, a mature tree might catch a passing cloud. Blue flowers trace the wet ring beneath its crown long after the cloud escapes. A rainless salt pan could instead keep the impressions of yesterday’s shadows. Future uses of magic in play remain open.

Show the history of a place through a dry channel that still feeds trees, fresh growth on an old burn, or a landslide exposing older stone. These clues can be present on the first visit without simulating the events that made them.

## Journeys

Let players spend time in transition biomes. Give them their own routes, weather, vegetation and ground. Climate changes should be intelligible along the walk. One descent from permanent frost might pass through tundra, larch woodland, cold steppe, prairie and thorn savanna before reaching hot red sand. A different watershed should offer a different journey.

Give each connection several forms. These are candidates for the [living world](../superpowers/specs/2026-12-24-living-world-design.md).

| Crossing | Three possible approaches |
| --- | --- |
| Surface to Ocean | Walk along the roots of the Tidewoods above a kelp channel, descend through spray-frozen shrubs to a gravel cove, or cross banks of hollow pumice to a lagoon. |
| Surface to Underworld | Descend past mist-fed ferns in the Breathing Wells, follow a brook under a woodland root vault, or take a cool basalt ledge into an old lava tube. |
| Surface to Skies | Follow rising drops toward the Upfall, cross a wind-scoured table of stone, or climb a ridge edged with rime. |

Exceptional mountains should offer a natural route onto an island. Others can bring a dwarf close enough to see the trees overhead while leaving open air between the two. Explore summits around 550–650 blocks above sea level and selective changes to island heights. Keep room for distant islands. The final heights and crossings need a walk in the world.

## Distance on foot

A dwarf should find reasons to stop much more often than the landscape changes family. Choose the horizontal scale of climatic regions and biome families when creating a world. Offer three presets and a custom scale, with independent controls for each realm in the advanced settings. Keep the size of individual trees, plants, mountains, formations and remains independent of that choice. A larger woodland has room for more places within it.

| Preset | Typical crossing of a family | Walking | Running |
| --- | --- | --- | --- |
| Compact | 600–900 blocks | 2–3 minutes | 1–1½ minutes |
| Balanced (default) | 1,200–1,800 blocks | 4–6 minutes | 2–3 minutes |
| Expansive | 2,400–3,600 blocks | 8–12 minutes | 4–6 minutes |

These are design targets for uninterrupted travel on level ground at 5 blocks per second walking or 10 running. A path across a steep slope, an oblique crossing or a detour around water can take much longer. Judge the actual distribution by walking many worlds.

On Balanced, look for detail over 5–40 blocks, a grove, pool or clearing over 50–200, a distinct variant over 250–700 and a broader climatic region over 4,000–10,000. Let these scales overlap. A spring might sustain an entire tiny oasis. An exceptional forest can occupy an expedition if its interior keeps changing. Avoid starting a player deep in a vast region without a way out on foot.

## Weather in motion

See [a storm coming across the valley](../adr/0009-weather-travels-across-biomes.md). A bank of cloud brings rain to the forest and snow to the pass. The ridge catches much of the moisture. Across the divide, dry grass bends in the same wind. Use prevailing winds, exposure and rain shadows to shape both the long-term vegetation and the weather passing through today.

Compose local, moving weather from wind, precipitation, airborne material, visibility, cloud cover and electrical activity. The place supplies the ingredients. Wind can blow sand over a dry plateau, carry ash from a volcano into a fern forest, lift old snow into a whiteout or carry pollen out of the woods. Rain, drizzle, downpours, sleet, hail and snow depend on local conditions. Fog, blowing spray, cloud height and lightning help a player judge what lies ahead. Leave magical storms for a later decision.

First show the contrast between exposed and sheltered ground. Bend plants in gusts, darken wet stone, show temporary puddles and rising mist, and let snow, ash and sand settle visibly. Physical accumulation, floods, erosion, falling trees and forces on the player are later possibilities. Record which species could lose leaves, which plains could bloom after rain and which waters could freeze. Seasonal simulation waits.

## Family studies

Read the [family studies](surface-atlas.md#family-studies) alongside the [crossings](surface-crossings.md) and the shared [block palettes](surface-palettes.md). The first playable pass covers [Woodland](woodland.md). Review later families with their neighbors so the places where their materials meet receive as much care as their centers.
