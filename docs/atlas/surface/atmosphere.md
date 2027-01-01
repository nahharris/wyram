[The Atlas of Wyram](../README.md) / Volume I · The Surface / [Geology](geology.md)

# II. Atmosphere and climate

*1 January 2027 · [Design review #411](https://github.com/nahharris/wyram/issues/411) · Opening study for discussion*

From the marble face of the High Ranges, you can see the western ridge disappear while the Winter Gardens are still in sunlight. You have time to come down from the ridge. Which way would you go?

## One ridge, three skies

**Field section.** The land and floating islands in all three plates come from the same 2,049 columns in Wyram. Balanced, seed 2026, Z −96, west to east from X −10000 to −5904, every two blocks. The [geology build](https://github.com/nahharris/wyram/tree/ca9dfccb5d7f655a17136e8e922c7bc15d548420) supplied ground heights and island intervals through `Native.sample_world`. The drawing simplifies the profile for print and exaggerates heights by 1.47. The fine slivers overhead are real island sections. Rock bands, surface colours, lighting, clouds and wind are illustrations. The three plates study one proposed storm. They are not game captures or a measured forecast.

![Cloud streaks run ahead of dark rain over the western sea.](plates/front-before.svg)

*II.1 · Before · A line over the water*

The first warning is a change in the outline of the far ridge. A pale streamer runs across the sky. A dark bank follows it in from the western sea. The path below the crest is still easy to find.

![Rain reaches the western slope and snow blows across the divide. The eastern foothills are still bright.](plates/front-during.svg)

*II.2 · During · The ridge disappears*

The western shoulder at X −9074 rises to Y 526. In this study the incoming air rises, cools and sheds water. A traveller on the lower climb gets rain. A traveller above the freezing level sees snow blow over the rock. At the [marble stop](../../world-generation.md#a-walk-through-the-realms), X −7776, the west is disappearing behind cloud. Leave the skyline and look for a recess in the eastern rock. The saddle can funnel strong gusts even when the slope below it stays dry.

![The air clears over the summit. Low mist fills the hollow and the front continues east.](plates/front-after.svg)

*II.3 · After · The hollow stays white*

The tallest point sampled in this section is Y 540 at X −7814. Its outline returns while fog still fills the hollow at X −8872. East of the mountains the Winter Gardens have a second source of moisture. The other shore is only a few hundred blocks away. A dry afternoon in the lee of one storm tells us little about the whole year.

## What shapes the air

**Agreed.** [Weather travels across biomes](../../adr/0009-weather-travels-across-biomes.md). The local ground and air shape what a passing front brings. [Magic has geography of its own](../../adr/0008-magic-varies-independently-of-climate.md).

**In the game.** The [weather model](../../../apps/wyram_engine/lib/wyram/engine/weather.ex) makes one set of draws per seed and four-minute spell, blending into the next spell over the last minute. The [sky](../../../apps/wyram_engine/lib/wyram/engine/sky.ex) mixes local responses and carries the lower rain layer into views from above. Two distant valleys with identical climate weights still receive the same draw at the same time. The travelling front in these plates remains a design study.

**Study · Heat and circulation.** On Wyram’s finite plane, broad warm and cold regions could recur at irregular intervals. Let a traveller learn a regional pattern over several journeys. Crossing a continent need not mean crossing every climate. Elevation cools a summit, and a nearby ocean tempers the swing between day and night. Wind decides which slopes actually receive moisture. A coastal valley behind a ridge can live on fog while the seaward slope takes the rain.

Give each region a prevailing wind that persists long enough to leave a record in the [Glass Reefs](../../game-design/glass-reefs.md), dunes and snow. Individual fronts can approach from other directions. The same pass can shelter a camp one evening and expose it the next. A low island may cast a moving shadow as the sun crosses the sky. We still need to decide how much it redirects the air below.

## The older landscape

**Study.** Reconstruct a windward slope using the coastline and elevation of its own [age](geology.md#six-ages-of-the-world). Imagine a wet forest from the first generation, a new divide that sheltered its petrified trunks in the second, and a third generation of colossi using the pass. Today a row of buried trunks could lead out of a dry valley towards a vanished shore. An exposed rib might catch windblown snow on one side while the far end remains buried. These are clues to former habitats. They leave the cause of extinction open.

## What the next chapters need

For [hydrology](https://github.com/nahharris/wyram/issues/412), distinguish rain reaching the ground, water held as snow, moisture collected from fog and water returned to the air. Follow the west slope and the sheltered hollow separately. For ecology, keep the long pattern of heat and available moisture distinct from a single hard winter.

**Still open.** Review the geography of heat and the scale of prevailing winds first. Then settle front timing, cloud layers and visibility, seasonal swings, extremes, the influence of the Skies and magical weather. Return to this section for a map, dwarf-eye studies and in-game views. The exact shelter and sight lines need a field visit.
