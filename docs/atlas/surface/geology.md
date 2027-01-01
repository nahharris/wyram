[The Atlas of Wyram](../README.md) / Volume I · The Surface

# I. Geology and the ancient landscape

*31 December 2026 · [Design review #410](https://github.com/nahharris/wyram/issues/410) · [Geology specification](../../superpowers/specs/2026-12-31-surface-geology.md) · [Implementation and field results](../../superpowers/plans/2026-12-31-surface-geology.md)*

[Five in-game views of the new ground](field-views.md) · [Measured journeys](crossings.md) · [Walk through a rift](rift.md)

## A western margin

![A broken island chain follows a mountain coast. Inland, a river cuts a red plateau. Lower hills ring a pale-edged inland sea.](plates/western-margin.png)

*I.1 · Concept map. West is left. The sheet shows a possible stretch of coast and its interior. The edges continue into unexplored country. Distances, drainage divides and the courses of individual rivers are provisional.*

**Agreed.** A [rock formation can continue under several forests](../../adr/0011-rock-and-sediment-cross-biome-boundaries.md). A river can carry fragments of that rock far beyond its outcrops. The ancient world belongs in the landscape from the beginning. The [three generations of trees and colossi](../../game-design/world-vision.md#a-world-that-shrank) need places to live, to be buried and to emerge again.

**Study.** Let each continent carry the marks of several ages. On this coast an offshore chain follows a young, steep mountain belt. Farther inland, a canyon cuts across a raised bed of stone. Beyond the plateau, an older range has worn down to long backs of low hills. A dwarf approaching from the east encounters their roots first, in the cobbles along an inland sea.

| Look for | A possible history | A choice on the journey |
| --- | --- | --- |
| Broken islands and dark headlands | Several eruptions built an island chain above the waves. Some summits still lie under water. | Follow the sheltered passages or cross a wider channel to bypass a headland. |
| A dark mountain wall | Compression folded older beds. The same band appears on more than one ridge. | Follow a softer bed toward a saddle, or climb a spur to see the next valley. |
| Steps cut into a red plateau | Sand and mud accumulated in layers before the land rose. A river cut through them and left benches behind. | Stay near water in the gorge, or follow a broad ledge above the blind bends. |
| A pale ring around an inland sea | The lake once stood higher. Its former shore now crosses a dry plain. | Search the old gravel shore for a firm route, or descend to the young delta. |
| Low eastern hills | Long wear exposed stone once buried deep inside an older range. | Follow a distinctive pebble upstream to find blocks big enough to build with. |

The route works in reverse. A traveler arriving by sea could use the mountain wall as a guide for days. A traveler returning from the basin might recognize the same divide from a single familiar notch.

## The world and its shores

**Agreed.** The world is a finite square plane about two million blocks on each side. A traveler can encounter cold country, a volcanic coast or an old mountain belt again in a remote part of the world. There is no single equator or pair of poles organizing all journeys. A traveler reaching an edge sees the terrain cut off and void beyond. For now there is no special border landscape and no passage to the opposite edge.

Aim for **60% Ocean and 40% land** across the world. An individual map sheet can be almost all sea or almost all land. Continents occupy the **8,000–20,000 block** range on Balanced. The largest stop at 20,000. Beyond a continent there is room for new seas, archipelagos and other continents. [The Ocean stays within reach](../../adr/0015-the-ocean-stays-within-reach.md) because each of the four realms deserves to be part of a dwarf’s travels.

![Two idealized continents with the same span. A gulf reduces the distance from the marked site to the Ocean from ten thousand to three thousand blocks.](plates/continental-reach.svg)

*I.5 · Coastline study. Both maps use the same scale. The marked site is an example, with no special rule for where a dwarf starts. The lines measure straight distances to the nearest sea from that site. Real journeys depend on traversable ground.*

**Study.** Give a long coast a deep gulf, a drowned valley or a low corridor through the hills. Leave room for dry interiors and unbroken mountain walks. On the western margin in plate I.1, the inland sea could be a magnificent destination. While it remains enclosed, a dwarf still has to find a way over the divide to reach the Ocean.

### What counts as a way through

Keep the [first clear, dry starting place](../../game-design/mechanics/reaching-the-realms.md#g-the-start). Judge the geography from there and from difficult places farther inland. Follow [the rule of reach](../../game-design/mechanics/reaching-the-realms.md#a-the-rule-of-reach) on foot or by swimming, with no creative flight or special equipment.

| Destination | A journey to look for | A misleading shortcut |
| --- | --- | --- |
| Ocean | Descend to a shore and swim out over the shallow shelf. | The nearest blue on the map is an enclosed lake, or the gulf ends in sheer cliffs. |
| Underworld | Follow a natural descent into the first halls. | An opening ends in a sealed drop. |
| Skies | Climb to a crossing and set foot on a low island. | A summit gives a view of the island across an uncrossable gap. |

**In the game.** The [world service](../../../apps/wyram_engine/lib/wyram/engine/world.ex) and [collision code](../../../native/crates/wyram_core/src/collision.rs) use a coordinate limit of ±1,000,000. The [movement test](../../../native/crates/wyram_core/src/collision_tests.rs) expects an outward step to stop at that limit and allows a step back. This is an explicit limit. Numeric precision, visibility of the last chunk and the exact cut through the terrain are separate questions. The continental cap and the journeys above remain design goals.

Keep the [Balanced walking targets](../../game-design/surface-biomes.md#distance-on-foot) as a first ruler. A family typically takes four to six uninterrupted minutes to cross on level ground. A mountain belt may stay in sight through several changes of family. An individual tree, bone or cliff keeps its own scale when the size of the country changes.

## Tectonics

**Agreed.** Natural processes give the land its underlying structure. Extraordinary geology takes a familiar process to an exceptional scale. A folded mountain wall might rise high enough to meet the lowest islands. Magical geology adds a rule of its own. Where rock hangs in the air, the rule should leave clues a traveler can recognize elsewhere. [Magic has its own geography](../../adr/0008-magic-varies-independently-of-climate.md).

**Agreed.** [Plate motion belongs to world creation](../../adr/0016-plate-motion-belongs-to-world-creation.md). Reconstruct successive movements from the seed. A collision can fold an existing bed, a later rift can separate its two ends, and younger sediment can conceal the break. Each stage inherits the changes made before it. By the time the first dwarf sets out, that history is over. Tectonic activity during play is outside the present design.

### Six ages of the world

**Agreed.** Six broad ages order the history of a world. The names are working titles. The three generations describe the changing scale of life. Between the first and second generations, whole seas had time to open. The same age might leave a long sequence of beds in one basin and a gap in the record on the ridge beside it.

| Age | What changes | What a dwarf might find |
| --- | --- | --- |
| I · Formation | The first crust, volcanic provinces, oceans and continental foundations take shape before the known colossi. | Ancient rock exposed at the heart of a worn range. |
| II · The First World | The largest colossi and trees live among great ranges and basins on vast lands, including supercontinents. | An old soil under the root fins of a petrified Archwood. |
| III · Fragmentation | Rifts split ancient landmasses. Seas advance. Deposits bury first-generation remains and some groves turn to stone. | The same grove on distant shores, or a rib sealed beneath marine beds. |
| IV · The Second World | New collisions raise mountains. Inland seas and volcanic provinces shape the country of the second generation. | A buried shoreline high in a pass, or a hollow giant rooted in the worn top of a much older bed. |
| V · The Third World | Ice, rivers and erosion shape increasingly familiar continents. The third generation lives among older remains. | A living giant on a terrace above a valley once filled with ice. |
| VI · The Present | Modern coasts, soils and habitats cover much of the record. A fresh cut can reveal several ages at once. | A workshop site with a gravel bar, an exposed root and a stone layer older than either. |

The [20,000-block limit](../../adr/0015-the-ocean-stays-within-reach.md) applies to present continents. A traveler might have to cross several seas to retrace an ancient range. Regional histories vary within this order. The end of the colossi remains unexplained.

### Reading time in a handful of gravel

**Agreed.** Preserve enough geological history for a dwarf to identify a formation, compare its age with its neighbors, trace material carried from elsewhere and reconstruct an older landscape. These discoveries are optional. The tools and methods of investigation remain open.

**Study.** A worn pebble lies in a young gravel bar. Its dark slate and thin ochre vein match the cliff above the next bend. Walk upstream. If the pebbles continue past that cliff, there may be a second source. The stone can be far older than the gravel bar, and the closest matching outcrop can be the wrong one. A useful discovery gives the traveler a reason to look again.

### Two ages of mountains

![A plate descends beneath an offshore volcanic chain. Across the strait folded mountain beds disappear under a younger red plateau.](plates/western-tectonics.svg)

*I.6 · Study. Look north along the western margin of plate I.1, with the Ocean on the left. Distances and depths are compressed. The deep section reconstructs a possible past and sets no playable depth.*

Start at a beach on the mainland. On a clear morning the peaks across the strait look like a continuation of the range behind you. Now pick up a piece of the pale stone on the beach. Which way would you go to find more of it?

In this study an early collision folded the pale bed into the mainland range. A stream cuts the same bed twice on its way down to the beach. Follow the stones uphill and the outcrop disappears under the path, then rises again a valley away. Farther east, younger red beds cover the worn ends of the folds. The level stripe in the red canyon could belong to a different formation altogether.

Across the strait the islands are younger. The ocean floor bends down into a trench west of the islands. As one plate sinks beneath another, a line of volcanoes builds on the upper plate. One island has a fresh black shore. Farther along the chain only a reef breaks the water. A sailor can guess where the next shoal might lie. A mason looking for the folded stone would stay on the mainland.

### What survives a change of age

**Study.** Carry the history across the shore. A plate can hold ocean floor and dry land, and a mountain belt can outlive the boundary that made it. Let the oldest exposed rocks and the youngest deposits appear within a short walk of one another.

| Setting | Evidence in the landscape | What a traveler might infer |
| --- | --- | --- |
| Continental collision | Repeated beds and long ridges with occasional low saddles | A gap through the first ridge may lead into another parallel valley. |
| Subduction | A deep trench alongside a volcanic arc, offshore or inland | A dark island seen from shore may have a submerged neighbor. |
| Extension | Fault steps facing a long trough, sometimes flooded | The valley may lead to a lake, a gulf or a narrow crossing between seas. |
| Sideways slip | Two ends of a distinctive seam displaced along a fault | Search along the break for the missing half of a quarry face. |
| Old plate interior | Worn hills, broad basins and occasional isolated volcanic chains | The quiet ground between ranges can preserve ancient land surfaces. |

The natural references are NOAA’s [plate boundary guide](https://oceanexplorer.noaa.gov/ocean-fact/tectonic-features/) and [ocean volcanoes](https://oceanservice.noaa.gov/facts/volcanoes.html). The journeys and sequence of events here are Wyram studies.

**A test of age.** Suppose a second-generation animal died on the worn flank long after the folding ended. Its remains can lie in the younger gravel draped across several tilted beds. A later fault could split the deposit and carry one piece away. A fault that last moved before the animal died cannot do that.

### One grove, two shores

![A grove grows, is buried and turns to stone. A rift separates two trunks. A strait opens between the exposed ends.](plates/one-grove-two-shores.svg)

*I.7 · Study. A first-generation grove grows in the First World. Burial and rifting follow during Fragmentation. The last view shows what survives today. The drawings compress distance and time.*

A dwarf finds a fluted [Wellheart](../../game-design/surface-geology-and-trees.md#three-ancient-species) turned to stone halfway up a sea cliff. Under the roots runs a thin ochre bed. A pale deposit covers the stump. The same two bands appear across the strait. Take a boat and search between them. With luck, other trunks from the old grove lie there.

Change the order of events. Open the strait **before** the grove takes root. The ochre bed can still cross the water. The roots of a single continuous grove cannot. A young tree on the far shore may belong to the same species without belonging to the same stand. These two histories should lead a traveler to different conclusions.

### The divided summit

![A dwarf on a ledge faces a floating meadow. Two pale bands enclosing an ochre seam appear in the mountain and again in the silvery cliff overhead.](plates/divided-summit.png)

*I.8 · Concept painting. The repeated bands suggest a shared formation. Their geometry is illustrative. The age of this particular separation remains open.*

**Agreed.** At least part of the Skies came from the Surface. The Skies are the most magical realm. Most of their substance consists of unusual forms of familiar Surface materials. Magical metamorphism gave rock the properties that carry land aloft. Islands separated at different times through geological history. Some had ages to develop isolated habitats. Others still resemble the country they left.

**Study.** In the pass below, slate breaks into dark plates. Above, its grain survives in fine silver leaves. Look for the ochre seam between two pale beds. A second clue, perhaps a vein that stops at the break and continues overhead, could distinguish a related island from a distant one with a similar color. Each half has weathered since they parted. Old separations might leave only a few clues.

### Magical metamorphism

![Three Surface stones above proposed changes in their internal structure. Slate opens into silver leaves, granite develops pale rims around its grains and sandstone forms pores between its bands.](plates/magical-metamorphism.png)

*I.9 · Specimen study. Read each column from top to bottom. The lower samples illustrate suspension. Their exact appearance and handling remain studies.*

**Agreed.** Magical metamorphism occurs in all four realms. The Skies have the greatest concentration and variety of altered materials. The stone has a history before the change and remains related to its parent material. Different formations can rise at different times as fractures and erosion free altered rock from its surroundings.

The change varies in degree through a formation. Follow stone in its ordinary state into partially altered ground and on toward the strongest change. A dwarf can use the transition to prospect. The exact changes for each rock and the number of distinctions a mason makes between them remain open.

**Study.** Start with a feature a mason would recognize. Let the change follow the way the rock is put together.

| Parent rock | Where the change appears | Clue to its origin |
| --- | --- | --- |
| Slate | Thin sheets open into silver-edged leaves. | Fit the leaves together and the broken ochre line becomes a single vein. |
| Granite | Pale rims grow around individual pink grains. | The dark flecks and the shapes of the pink cores survive. |
| Sandstone | Cavities open between delicate arches of stone. | Rust-colored bands run across the arches and continue in the solid rock beside them. |

**Three moments in one cliff.** The stone forms. Magic alters it. The island breaks free. In this study the last two events can be separated by an entire geological age. Look for a partially changed seam in a cliff that stayed behind. It could be the first sample a dwarf finds, long before ever reaching the Skies.

**A test of sequence.** A first-generation trunk may be carried up inside a younger island. On an island that separated before the First World, the presence of such a trunk would need a different history. The age of the rock alone cannot tell a dwarf when the land rose.

**Agreed.** Extraction, transport and working preserve a material’s magical properties. A piece cut from a suspended formation keeps its character even in a workshop far below. See [material identity](../../adr/0010-natural-materials-keep-their-identity.md).

[Island suspension is established during world generation](../../adr/0017-quarrying-an-island-leaves-it-aloft.md). An island stays aloft even if a quarry takes the last of the rock that lifted it. Ordinary attachment and loose material rules still apply to individual blocks.

## The composition of the crust

[Read the field guide to the crust](crust.md). Start with the twelve principal stones in plate I.10 and the [agreed starting collection](crust.md#the-starting-collection). Follow a limestone bed inland in plate I.11, visit the [igneous collection and the Glass Cape](igneous.md) in plates I.12 and I.13, then look for [a river in the wall](sedimentary.md) in plates I.14 and I.15.

From [the folded headland](metamorphic.md) in plates I.16 and I.17, turn inland to [the White Stair](deposits.md#the-white-stair). Plates I.18 through I.20 show the deposits and the ground behind the spring.

[Seven metals and eight mineral finds](minerals.md) fill plates I.21 and I.22. Take the first two copper specimens to [the Green Ford](minerals.md#the-green-ford) in plate I.23.

[Follow the stream from the ford to the Ocean](soils.md) in plates I.24 through I.26. Compare what the river carries today with the buried gravel in its bank.

[Read the shape of the ground](landforms.md) in plates I.27 through I.30. Cross the western margin from the shore to the old hills, climb the Rime Stairs and look under a wooded bank.

[Descend through the roots](caves.md) in plates I.31 through I.34. Follow a dry shelf past the last daylight, then look back from a hall shaped by an ancient rib.

[See what the ground keeps](preservation.md) in plates I.35 and I.36. Find a First World tree at the shore and follow a broken shoulder plate across a fault.

## The river that cut through a giant

![A dwarf looks over a ford toward one exposed curve of bone. A pale stripe crosses the red cliffs on both sides of the valley.](plates/river-cut.png)

*I.2 · Dwarf-eye concept painting. A possible stop along the red plateau river. The curve of bone stands in for a buried find while the lineage is under review.*

Follow the pale line along the bluff. It crosses from the sunny slope to the wooded side at nearly the same height. Down at the bend, a second pale shape breaks the pattern. Its curve disappears into gravel beneath the birches.

![A section across the valley follows the pale bed through the missing middle. The river exposes a rib tip on one side and leaves a petrified trunk buried on the other.](plates/river-section.svg)

*I.3 · Proposed geological section. Vertical scale exaggerated. The dashed line reconstructs the missing layer.*

1. **Before the valley.** A thin pale bed formed between two thicker beds of red sediment. The whole sequence rose together.
2. **The first cut.** The river removed the middle of all three beds. The pale stripe survived on the walls.
3. **The buried valley.** Gravel filled part of the cut. In this study an already petrified trunk lies in an older deposit. A later deposit covers part of a rib on the opposite bank. The two finds need not have lived together.
4. **The river returns.** A bend erodes the foot of the right bank. Only one end of the rib shows. Across the water, a dwarf can put down a workshop without suspecting what lies under the floor.

Try the same walk with the channel a little farther left. Both finds could stay hidden. The matching stripe, the ford and the building shelf should still make the valley worth a visit.

## At the shore

![In-game view across pale blocks toward a hazy kelp coast, with another dwarf to the right.](plates/shore-b3702278.png)

*I.4 · Historical in-game screenshot. Windows production client [b3702278](https://github.com/nahharris/wyram/commit/b3702278829e5857eafd1238e3568c50b45f8498), 25 December 2026. Seed 2026, saved world, XYZ (672.5, 12, 672.5). First frame in the launcher capture sequence, before flight. The save contains player edits.*

The pale foreground meets a wooded bank. Beyond it the sea disappears in haze. From here we can see where the ground changes color. We cannot tell whether the grains came from the cliff, a river or the sea. The proposed landscape should give us a trail to follow.

This visit predates the twenty-family build. The map and canyon above are imagined places. A current field comparison remains open. Start with the [documented seed 2026 route](../../world-generation.md#a-walk-through-the-realms) at the Red Desert (−3168, 68, −5344), then the Coasts (−2528, 6, −2528). Treat them as separate stops until a connecting formation has been observed.

## Later decisions and field work

The [current terrain](../../world-generation.md#pipeline-and-ownership) uses seeded fields for uplift and erosion. [Walk through a generated rift](rift.md) in plates I.37 through I.40 to see the first regional plate movement and the beds it displaced. [From shell sand to the Crystal Dark](crossings.md) follows the water to a kelp forest, the path to a chasm and the turn of the ramp underground.

- The [continental survey](../../world-generation.md#crust-and-continental-margins) measures connected dry land. Time to shore still varies with relief.
- Look for tilted beds under younger cover, intrusions with altered margins, and transported stones that differ from the rock beneath a stream.
- Which conditions and parent materials produce each magical property, how to recognize its strength and how a dwarf can use it.
- Compare the [cave crossing targets](caves.md#where-the-light-ends) with the [ten sampled starts](crossings.md#how-the-routes-were-checked).
- Revisit the [preservation study](preservation.md) in Chapter VI when the remains are redesigned. Keep the [agreed burial principle](sedimentary.md#how-much-of-the-past-survives) in the meantime.
- The follow-up weather study. Bring a front in from the western Ocean, trace it across the divide and check which valleys supply the inland sea.

[Return to the contents and plates](../README.md)
