[The Atlas of Wyram](../README.md) / [I. Geology and the ancient landscape](geology.md)

# The composition of the crust

*31 December 2026 · [Design review #410](https://github.com/nahharris/wyram/issues/410). The starting collection and material principles are agreed. Specific outcrops, appearances, mining behavior and building examples are studies.*

A mason wants a pale stair with a dark edge. There is cream limestone by the sea and a loose block of white marble in the stream. Which way should the party take its tools?

![Twelve rock samples. The first row shows four igneous rocks, the second four sedimentary rocks and the third four metamorphic rocks.](plates/crust-specimens.png)

*I.10 · Concept specimens, read from left to right. Each shows one possible appearance. A shell, a vein or a patch of color can vary within a formation. The plate shows neither game textures nor relative abundance.*

## Twelve stones to learn first

All twelve are agreed. The six entries marked **Present** have named blocks in the Wyram game at [c0e378de](https://github.com/nahharris/wyram/tree/c0e378de5ee1d4aac4938e5b1302427b04de2549/plugins/wyram/lib/blocks). **Planned** marks the other six. The plate studies their appearance.

### Top row · Igneous

| Stone | A place to look | A mason’s choice | Block |
| --- | --- | --- | --- |
| Granite | Exposed roots of a range, or a great body cutting across older beds | Coarse pink and gray grains that carry across a broad pier | Present |
| Basalt | Dark lava steps, a black headland or the bed of the Ocean | Fine dark paving with a sharp edge against a pale stair | Present |
| Gabbro | Deep oceanic crust, sometimes raised and exposed on land | Dark green-black stone with large flecks visible on a polished face | Planned |
| Andesite | A chain of volcanic peaks and the broken rock below their flanks | A cool gray wall with scattered pale crystals | Planned |

### Middle row · Sedimentary

| Stone | A place to look | A mason’s choice | Block |
| --- | --- | --- | --- |
| Sandstone | Ancient dunes, beaches and channels | Lay the bands level or turn a block to mark a doorway | Present |
| Limestone | Beds left by a shallow sea, even on land now far inland | Cream blocks or a band of shelly limestone | Present |
| Shale | Fine beds laid down in quiet water | Dark, finely layered garden banks with a ragged edge | Planned |
| Conglomerate | Old gravel bars or a fan at the mouth of a gorge | A wall full of rounded stones from different ground upstream | Planned |

### Bottom row · Metamorphic

| Stone | A place to look | A mason’s choice | Block |
| --- | --- | --- | --- |
| Quartzite | A quartz-rich sandstone bed altered by heat or pressure | A pale, sparkling threshold | Planned |
| Marble | A transformed limestone bed, sometimes at the edge of an intrusion | White stairs with veins that continue across adjoining cuts | Present |
| Slate | A belt of compressed and altered mud-rich rock such as shale | Clean dark leaves to lay across a roof | Present |
| Gneiss | Deeply altered rock exposed in an old mountain core | Folded light and dark bands for a great lintel | Planned |

Read down the first three columns from the middle row. A dune, a shell bed and a muddy basin can leave quartzite, marble and slate respectively. Gneiss has several possible parents, including granite. These are possible histories. A descent by itself tells a traveler little about the changes a bed has experienced.

## The starting collection

**Agreed.** Begin with the twelve principal rocks above and these twenty-eight distinctive finds. The forty entries are a starting collection. Count a material once before adding color varieties, cuts, magical transformations, loose sediment or the later mineral and ore collections. These groups help a dwarf find materials, so they include remains and deposits alongside rocks.

| Collection | Distinctive finds |
| --- | --- |
| [Volcanic](igneous.md) | Obsidian, pumice, scoria, tuff, rhyolite |
| [Intrusions and deep exposures](igneous.md) | Diorite, pegmatite, peridotite |
| [Sedimentary](sedimentary.md) | Chalk, siltstone, mudstone, breccia, ironstone, dolostone |
| [Metamorphic](metamorphic.md) | Schist, phyllite, serpentinite, hornfels |
| [Chemical deposits](deposits.md#what-water-leaves-behind) | Rock salt, gypsum, travertine, flowstone |
| [Organic origins](deposits.md#two-fates-of-buried-plants) | Coal, lignite, petrified wood |
| Ancient bone | Weathered bone, bone, bright bone |

### Choosing a stone

**Agreed.** A natural color variety is a distinct collectible material. A rose granite stair and a white granite stair keep their colors through cutting and placement. They share granite’s general mechanical properties. A mason can choose by color alone. A miner can choose by hardness or fracture. Heat resistance, translucency and the finishes a rock accepts can matter in construction.

Keep [tool kinds and techniques](../../game-design/mechanics/collect-carry-make.md#12-what-a-tool-is) meaningful. A faster head can save work. There is no universal progression from inferior stone to superior stone, and the [attachment rules](../../game-design/mechanics/blocks-that-do-things.md#d10-support-means-attachment) still govern a build.

**Agreed.** The first 30 rocks give a mason 88 ordinary varieties. The [33 igneous varieties](igneous.md#a-quarry-worth-returning-to) include five granites, the [31 sedimentary varieties](sedimentary.md) include five sandstones and the [24 metamorphic varieties](metamorphic.md) include white, green, black, pink and gold-veined marble. Geographical extent and finishes remain open.

## The marble contact

![Section from a sea cliff through limestone to granite. A marble band lies on both sides of the intrusion. A younger rib rests above the bed and a hall exposes the far contact.](plates/marble-contact.svg)

*I.11 · Regional study, vertically exaggerated. The second exposure is in the wall of a hall. The hollow is drawn close to the surface to make the contact legible.*

1. A shallow sea leaves carbonate sediment. The sediment becomes limestone.
2. Magma pushes through the bed. Heat changes some of the surrounding limestone into marble. The magma cools into granite.
3. Erosion uncovers the limestone at the coast. A younger gully fills with debris and buries part of a rib. Its gravel cuts across the old beds.
4. The mason walks inland, following the pale bed until the shells disappear and a white crystalline face opens beside the granite. The party can quarry here. To find a second face, look for the continuation of the bed beyond the intrusion.

Try a second valley. If the magma cut quartz-rich sandstone there, search for quartzite. If a later fault brought cold granite alongside limestone, there may be no marble at all. A contact is a clue. The history of the contact determines what survives.

## Where the stone continues

**Agreed foundations.** [Formations cross biome boundaries](../../adr/0011-rock-and-sediment-cross-biome-boundaries.md). Collected and worked materials [keep their identity](../../adr/0010-natural-materials-keep-their-identity.md). [Magical metamorphism](geology.md#magical-metamorphism) can affect all four realms in varying degrees. [Quarrying an island](../../adr/0017-quarrying-an-island-leaves-it-aloft.md) leaves it aloft.

**In the game.** The [Surface catalog](../../../plugins/wyram/lib/biomes/surface.ex) already offers several named rocks. The [Ocean](../../../plugins/wyram/lib/biomes/ocean.ex) and [Skies](../../../plugins/wyram/lib/biomes/skies.ex) use generic Stone as their base rock. The [Underworld](../../../plugins/wyram/lib/biomes/underworld.ex) uses Dark Rock. These biome defaults remain as a base. New worlds lay down [regional beds, intrusions, soil and altered stone](../../world-generation.md#crust-and-continental-margins) using the [shared rock collection](../../../plugins/wyram/lib/blocks/crust.ex).

**Agreed.** The Underworld shares the Surface’s formations. Its distinctive formations, minerals and magical materials grow more prevalent with depth. A realm boundary alone never ends a bed. The following examples illustrate how to read the shared history in each realm.

- **Surface.** A granite core can lie under several countries. Uplift, erosion and burial decide which patches show through the younger cover. In another country a volcanic flow can hide the whole sequence.
- **Ocean.** Carry continental beds offshore across the shelf. Farther out, let sediment cover basalt with coarse gabbro beneath. An old slice of ocean floor caught in a mountain belt lets a dwarf visit that material on foot.
- **Underworld.** A hall exposes whatever it cuts through, including the roots of surface formations. Keep distinctive deep formations, crystal growth and altered zones. Where a hall opens around remains, ask what buried them and what later exposed them.
- **Skies.** Trace an island back to its parent formation where the evidence survives. A transformed core may carry ordinary layers, soil and remains. Compare one seam above and below the break.

### What lies within a formation

The twelve specimens are a starting collection. Keep the local character already present in the [material studies](../../game-design/surface-materials.md).

| Scale | Examples | What to follow |
| --- | --- | --- |
| Regional bodies and beds | Granite, limestone, folded gneiss, a basalt sheet | A ridge, a cliff line or the rock in a deep hall |
| Distinctive local beds and rock varieties | Chalk, pale siltstone, red sandstone, ridge slate, ironstone, pumice deposits | A headland, a seam, a bluff or a single eruption |
| Mineral growth, veins and surface deposits | Salt crust, rose salt, quartz veins, flowstone, iron-rich ochre | A basin margin, a fracture, a cave or a spring |
| Transported material | Black sand, limestone gravel, red clay, mixed river gravel | A trail back to a source, sometimes far from the bedrock underfoot |
| Remains | Petrified wood, exposed bone and fragments in younger gravel | An old land surface and the events that disturbed it |

Keep ordinary grains visible in a hand sample. Give a mineral a separate collectible identity when a dwarf can recognize, gather and use it. A single block of granite should fit in the pack as granite. A vein crossing it might justify a separate trip for quartz. See the [agreed collection and mining studies](minerals.md). Extraction yields and recipes remain open.

### Natural references

The [USGS description of crust](https://pubs.usgs.gov/gip/dynamic/tectonic.html) and [oceanic section in Geodynamics](https://sseh.uchicago.edu/doc/Geodynamics_Turcotte_Schubert.pdf#page=28) inform the contrast between continental and oceanic rock. The National Park Service describes [rock transformations](https://home.nps.gov/teachers/classrooms/earth-cookies.htm), [gneiss from granite](https://www.nps.gov/wica/learn/education/learning-about-rocks.htm) and [the effect of an intrusion on adjacent limestone and sandstone](https://irma.nps.gov/DataStore/FileSource/Get/2124944?filename=acad_gri_rpt_body_print.pdf#page=10). The sites, visual choices and uses in this chapter are Wyram studies.

[Return to geology](geology.md#the-composition-of-the-crust) · [List of plates](../README.md#list-of-plates)
