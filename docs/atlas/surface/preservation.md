[The Atlas of Wyram](../README.md) / [Geology](geology.md) / [Caves and ways down](caves.md)

# What the ground keeps

*Deferred to [Chapter VI](https://github.com/nahharris/wyram/issues/415) · 31 December 2026. The [burial principle](sedimentary.md#how-much-of-the-past-survives) and the effects of later disturbance are agreed. The examples, survival rules, measurements and field signs below are studies for the redesign. They add no requirements to the first geology milestone.*

## The tree in the headland

![A dwarf on a shingle beach looks up at the lobed rings of a petrified Archwood. A white vein crosses the rings and continues into the cliff.](plates/archwood-cliff.png)

*I.35 · Concept painting. A fallen First World Archwood at a modern coast. The sea has opened a window into the grove.*

Start at the cinnamon heart just above the shingle. Follow one pale ring up and round the lobes. The next ring closely follows its bends. The white line takes a different course. It runs straight across the rings and out into the dark rock.

In this reconstruction the tree fell first. Sediment covered it. Mineral-bearing water left its grain in stone. A fracture opened across the bed and filled with a white mineral. Much later the sea cut the cliff. Even without a name for any of the ages, the dwarf can tell that the vein is younger than the tree.

Across the water there might be more of the old grove. To look for it, follow the dark bed between its neighbors and allow for the way it tilts. A second Archwood is possible. So is a mile of empty stone.

## Two banks of the same river

![Four sections show a shoulder plate in a channel. Silt and red clay bury it, a fault drops the right half and a new river uncovers just the left half.](plates/broken-plate.svg)

*I.36 · Geological reconstruction. In the last section the dwarf can see the rim from the water. The cutaway reveals the part a miner would have to find. The section exaggerates thickness.*

1. A Second World shoulder plate settles in a shallow channel. Its hollow underside traps a pocket of water. Silt works in from either end.
2. A thin red clay bed settles above it. For a long time a traveler could walk right over the plate.
3. The ground breaks. The eastern bank drops, carrying clay and ivory the same distance. Younger deposits fill the low side.
4. A new river strips away the cover over the western half. The rim resists the current. Across the break, digging straight ahead at the height of the exposed rim will miss the other piece. **Find the red clay again and look beneath it.**

The [rolled bank](landforms.md#the-rolled-bank) shows what such a rim might look like on foot. A second find is never owed to the traveler. If the river had cut deeper, the other half could be gone.

## What survived and what shows

Use three independent observations. **Completeness** describes which parts still belong together. **Wear** describes how much of each part remains. **Exposure** describes which faces open onto air or water today. A beautifully preserved joint may be the only survivor. A complete young skeleton can lie entirely beneath a field.

For the rule that most remains stay buried, count whole finds after rivers, caves, terrain and seabed are finished. Aim for a majority of surviving colossus finds with no face open to air or water, on land and beneath the seabed separately. Count a split find once even when its two sides have parted. Check petrified groves separately from standing trees. Also measure how much of the surviving material shows. One exposed joint should count as a discovery even on a city-sized piece.

### Where to look

| Place at the time of burial | What it tends to keep | What might uncover it today |
| --- | --- | --- |
| Quiet backwater or lake bottom | Several parts in order, fine edges beneath silt | A gully through a dry lake bed |
| Active channel or gravel bar | Mixed pieces, heavy ends caught at a bend, smaller ones farther on | A river cutting through its own older terrace |
| Ash fall or a rapid slide | A sheltered side under cover, broken ends along the moving front | A ravine through the deposit |
| Coastal shelf or drowned valley | Land remains beneath marine beds, scattered pieces where waves reached them | A dive below a sea cliff or a raised beach inland |
| Bare upland | A few durable pieces in hollows, often nothing | A broad worn edge on an otherwise ordinary ridge |
| Old forest floor | Root fins still in the soil where they grew, fallen trunks crossing it | A cliff or quarry showing the old soil in section |

A small brook can remove silt from a buried shoulder. It cannot carry the shoulder halfway across a continent. Where an old current moved a piece, give it a plausible route and a resting place. Allow an old deposit to be cut, moved and buried again. A dwarf can find First World material in Third World gravel.

### The generations under strain

Read across from the best a site can preserve to what further damage can leave. The table describes [Crownbacks](../../game-design/art/crownbacks/README.md) at their existing scale. Breed and anatomy belong to Chapter VI.

| Generation | Sheltered burial | Broken or shifted ground | Severe loss |
| --- | --- | --- | --- |
| G1 | A tremendous weathered piece with a recognizable edge | Several displaced blocks of the same piece, perhaps on opposite walls of a valley | A surviving inner curve, or no recognizable bone |
| G2 | A joined section such as a shoulder and several ribs | Broken sections retaining their arrangement on each side of a fault | Separate joints or pieces, sometimes nothing |
| G3 | Occasionally a complete small skeleton | Partial skeleton, displaced limbs or a scatter | A few bright pieces or complete loss |

A sheltered G1 fragment can keep a clearer edge than a G3 bone ground through gravel. It remains weathered bone. Only G3 can leave a complete Crownback. A fault carries its passenger with the surrounding bed. A fold can tilt an entire section, while a brittle part breaks at the bend. Apply damage only where the event reached. The far end of a trunk may survive a hot contact that erased its nearer end.

Keep [Archwood, Wellheart and Broadmast](../../game-design/surface-geology-and-trees.md#three-ancient-species) distinct. A rooted G1 grove keeps the spacing of the old forest. A collection of fallen trunks stranded at a bend follows the old current. Preserve lobed rings, flutes or striped grain wherever enough stone survives. G2 hollow giants and G3 living giants stand on the ground of their own time. Their roots can reach down into much older wood.

### When ancient material changes the country

- **Above a resistant piece**, a shallow ridge survives after nearby ground wears away. Thin dry turf on its crest gives way to deep damp soil where it traps washed earth. Let ecology decide what grows there.
- **Below the surface**, a buried edge can divert groundwater or influence a cave. Reserve [hall](caves.md#looking-back-from-the-first-hall) for an opening shaped by the remains. Some buried pieces leave no visible sign at all.
- **Across realms**, a drowned valley keeps its land history. A rising island may carry an older piece enclosed in its rock. Follow the [altered host formation](geology.md#magical-metamorphism) through the break. For this pass the stone supplies suspension. The bone keeps its lineage and the petrified wood its species. A piece brought home supplies the familiar material.
- **After destruction**, let the ground remember a former obstacle. A curved gravel bar may outlast the plate that turned the river. Once the last recognizable material is gone, there is nothing there to quarry. Ordinary small fossils and collectible impressions remain deferred.

## In the game

At c0e378de the [Crownback settings](../../../plugins/wyram/lib/crownbacks.ex) and [stone trunks](../../../plugins/wyram/lib/stone_trunks.ex) already vary burial and local cover. Selecting a site for burial describes an attempt. A cave or a sharp fall in the ground can still uncover it. The present settings alone cannot tell us how many finds a traveler can see. The events in plates I.35 and I.36 are proposed histories.

The [seed 2026 itinerary](../../world-generation.md#a-walk-through-the-realms) and [packaged game survey](../../../scripts/test-realms.exs) agree on the young Sixpeak at (371, 33, 1056) and the coastal find at (−1277, −30, 2516). The same survey checks first-generation bone at (−1027, 14, −3126), second-generation bone at (701, 59, 2113) and a stone trunk at (−3105, 40, −3362). These are examples of the existing lineages. Revisit them when the lineages change. Pair the first glimpse on foot with a section through the same find, including the part that remains hidden.

Natural references include the National Park Service accounts of [petrified wood](https://www.nps.gov/pefo/learn/nature/petrified-wood.htm) and the [Morrison Formation quarry](https://www.nps.gov/dino/learn/nature/morrison-formation.htm). The scale, generations and altered rock are Wyram's own.

[Previous · Caves and ways down](caves.md) · [List of plates](../README.md#list-of-plates)
