[The Atlas of Wyram](../README.md) / Volume I · The Surface / [Geology](geology.md)

# II. Atmosphere and climate

*1 January 2027 · [Design review #411](https://github.com/nahharris/wyram/issues/411) · [Surface atmosphere specification](../../superpowers/specs/2027-01-01-surface-atmosphere.md)*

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

A place keeps its regional climate through play. Days, nights and passing weather change the view. A grove may keep copper leaves throughout its life if that suits the family. This chapter has no seasonal calendar, long-term climate simulation or separate systems for extreme or magical weather.

**In the game.** The [weather model](../../../apps/wyram_engine/lib/wyram/engine/weather.ex) makes one set of draws per seed and four-minute spell, blending into the next spell over the last minute. The [sky](../../../apps/wyram_engine/lib/wyram/engine/sky.ex) mixes local responses and carries the lower rain layer into views from above. Two distant valleys with identical climate weights still receive the same draw at the same time. The travelling front in these plates remains a design study.

## Temperature in the landscape

**Agreed · [Temperature belongs to the world](../../adr/0018-temperature-belongs-to-the-world.md).** Broad warm and cold belts recur at irregular intervals. Their general direction can be learned over several continents. Elevation cools summits. A nearby ocean moderates the difference between day and night. Sunlit slopes, shade under a low island and the heat of springs, volcanic ground, exposed magma or a large Underworld opening can all change local conditions.

Temperature varies continuously during play and uses degrees Celsius internally. The dwarf has no warmth need. Look for the effects in the world. Snow can fall on desert rock on a rare cold, wet morning. It can melt first on sunny ledges and linger in the shade. [Weather snow settles and thaws](../../superpowers/plans/2027-01-01-surface-atmosphere.md). Freezing exposed water is [under review in Chapter III](hydrology.md#where-the-ice-ended).

**Falling and settling.** Let the air decide what falls and the ground decide what stays. The first flakes could vanish on warm sandstone. A shaded ledge cold enough to hold snow could turn white during the same shower. Let warmth remove weather-laid snow gradually. Preserve snow placed by a dwarf and the enduring ice of the Icefields.

**Study · Ice.** Start with the exposed surface of still fresh water after sustained cold. Leave deeper water liquid and flowing channels open. A pool beside a mill could freeze while the wheel turns. The earlier [changing world study](../../game-design/mechanics/changing-world.md) assumed that water never freezes. Review flowing water, salinity, ice strength and machinery with Chapter III.

## When the wind turns

**Agreed in the [wind and flight decisions](../../game-design/mechanics/changing-world.md).** The seed gives each region a prevailing wind. Most fronts arrive within a quarter turn of it. A front brings its own direction and strength. Wind always blows somewhere in the open air, even when a wall shelters the dwarf. Windward slopes and the facing edges of floating islands give lift.

![A western front exposes the western slope and shelters the eastern flank.](plates/wind-west.svg)

*II.4 · Study · A front from the west.* The first slope takes the rain. Follow the rising air towards the island above the range. The far slope is a better place to look for shelter. The rings mark the two slopes to compare.

![An eastern front brings rain across the Winter Gardens. The same western slope now lies in the lee.](plates/wind-east.svg)

*II.5 · Study · A front from the east.* The trees still lean the way they grew. This time the grass bends the other way. A flier should look for lift on the eastern face. Follow that same air across the ridge to find the new lee.

Both illustrations reuse the [sampled section](#one-ridge-three-skies) from plates II.1–3. West is the assumed prevailing direction for this comparison. The arrows, rain and shelter are illustrative. Neither plate records an in-game wind simulation.

**Agreed · [Circulation and prevailing winds](../../adr/0009-weather-travels-across-biomes.md)**

| Scale | Behaviour | How a dwarf reads it |
| --- | --- | --- |
| Continental | Broad eastward and westward air currents alternate loosely along the heat belts. | Recognise a familiar direction of travel in cloud banks over several continents. |
| Regional | Coasts and mountain chains bend the prevailing wind across neighbouring families. A front can bring a sustained reversal. | Compare bent crowns, dune ridges and the frosted faces of the [Glass Reefs](../../game-design/glass-reefs.md) with the direction of today's rain. |
| Local | Air rises along sunlit slopes and drains downhill after dusk. Sea breezes reverse at night. Passes funnel wind and ridges leave turbulent wakes. | Watch snow leaving a cornice or grass stirring at the mouth of a pass while the hollow stays quiet. |
| Immediate | Gusts reach exposed plants first. A boulder or a built wall can shelter a traveller. | Step behind a wall and listen for the change. |

**Agreed · The Skies.** A floating island can cast a persistent shadow, lift air along one rim, shelter the opposite side and gather cloud or precipitation. A whole Surface habitat may depend on it. Reserve a few places for extraordinary winds, including permanent updrafts into the Skies, passes that never fall quiet and valleys where opposing currents hold a bank of cloud.

**Agreed · Travel.** Ordinary winds guide a glider, fill a sail or turn a mill. Exceptional winds can carry loose material and impede walking. A traveller should see grit streaming across the open path before stepping out of shelter.

## Two shores, two sources of water

**Study · Humidity and the Ocean.** The western storm passes. By morning, a dwarf crossing the eastern plain finds wet grass and fog, although no rain reached the camp. Where did the water come from?

![Relief map of the High Ranges between two shores. Gold arrows follow a western storm and blue arrows trace a separate sea breeze into the Winter Gardens.](plates/two-shores.svg)

*II.6 · Field map and proposed weather.* North is up. The [geology build](https://github.com/nahharris/wyram/tree/ca9dfccb5d7f655a17136e8e922c7bc15d548420) supplied 37,265 ground heights on a 16-block grid, Balanced, seed 2026, X −10000 to −5904 and Z −1248 to 1056. Colours show ground elevation in blocks. The dotted line is Z −96. The points mark the marble stop and the Winter Gardens at X −6864, Z −288. The arrows and weather are illustrations of separate events.

**From the west.** Follow the air over open water, then up the first wall of the High Ranges. Some moisture falls as rain or snow. The air that crosses the divide carries less water and warms as it descends. Repeated storms from this direction can leave a lasting rain shadow. A particularly deep storm might still wet both slopes.

**From the east.** On the dotted line at X −6864 the Winter Gardens stand at Y 70. Just 448 blocks east, X −6416 is already over the kelp forest. On a different morning, let moist air cool over a cold stretch of sea and a breeze carry the resulting fog inland. Droplets collect on low branches and drip onto the moss. The rain shadow survives.

### What the air carries

**In the game.** The [terrain generator](../../../native/crates/wyram_core/src/worldgen/mod.rs) derives a humidity value from a seeded field with a coastal adjustment. The weather system draws from biome settings. The map proposes how moisture could travel between those places.

**Agreed.** Distinguish how much water vapour the air carries from how close it is to saturation at its current temperature. Air can cool into fog without gaining any water. A warm afternoon can clear the fog without a change of wind.

- Let the wind's path over open water and the temperature of that water matter. A warm offshore current can supply a wet onshore flow. A cold current can favour fog along a coast that rarely sees rain. Use broad, persistent sea temperatures for the first study.
- Let air shed some of its water on the climb. Repeated crossings leave a rain shadow. Follow the prevailing winds to place enduring wet and dry country. Follow today's winds to decide where the next shower falls.
- Allow lakes, marshes, wet ground and forests to return moisture locally. Fog, dew and the water they leave on leaves and stone can sustain a habitat through long spells without rain.
- Let [Cloud Forests](../../game-design/cloud-forests.md) collect fog on foliage. A low island might intercept cloud too, leaving a drip line below one rim and a dry recess beneath its centre. Count intercepted water only once.
- Keep salt spray close to breaking water and exposed headlands. A fresh shower carried inland from the sea should leave no salt crust. This distinction needs no second seawater block.

### How far back must we follow the wind?

**Agreed.** [Weather travels across biomes](../../adr/0009-weather-travels-across-biomes.md) without simulating air masses in real time. The cost of looking west from the marble stop must stay bounded even if the nearest sea is thousands of blocks away.

**Proposed method.** At generation, sample the broad geography on a coarse grid. For a small set of wind directions, record the influence of open water, warm or cold currents and intervening ridges. Use a fixed number of samples at increasing distances from each point. Read terrain fields directly, without generating distant chunks. Blend across grid points and directions so a turning wind carries moisture smoothly over a regional boundary.

At play time, locate a front from its seed, path and the world clock. Combine it with the stored exposure, elevation and local temperature. Add moisture from a lake or forest once those features exist. Keep the initial climate independent of the forest it will help place. A coarse grid around the viewer can update at a low rate while the client blends between samples. The method approximates moisture transport. Hydrology still needs a separate account of the water that reaches the ground.

**Field test.** Watch the western bank from the ridge. Approach it, return after an absence and compare with a second observer at the same time. Its position should agree from either side, even across a chunk seam. Measure the work for a coastal and a deep inland query. Neither should grow with elapsed time away. Changes to snow or ice in active terrain follow their own rules.

## Looking through the pass

In the [four game views and visibility decisions](visibility.md), watch the green ridge, the snow line and the island overhead. A dwarf should be able to see a clear summit across a valley full of fog.

## A western squall

**Study · [II.11 · Follow the gust across the High Ranges](plates/western-squall.html).** Open the HTML plate locally and move the time slider. It reuses the simplified ground profile of II.3, Balanced, seed 2026, Z −96. The distance scale is horizontal. The gold line marks the leading gust. The storm, melting level and dry air are illustrations. Islands are omitted for clarity. These times are a proposal for play.

| Station | X | Gust arrives | What follows in this example |
| --- | ---: | ---: | --- |
| First crest | −9074 | 00:00 | Snow at 00:30. Rain reaches the lower hollow. |
| Marble stop | −7776 | 03:36 | Snow at 04:06. The first crest is already clear. |
| Winter Gardens | −6864 | 06:08 | Streaks pass overhead from 06:38. The rain catcher stays empty. |

The gust travels east at six blocks per second. A gap of 180 blocks gives half a minute between gust and precipitation. The band is 720 blocks deep along its path, enough for two minutes of precipitation at a fixed station if it holds together. The [dwarf](../../../plugins/wyram/lib/characters.ex) walks at five blocks per second and runs at ten. A runner on level ground can gain on this front. A steep climb changes the choice. These are real seconds of play. The [world clock](../../../apps/wyram_engine/lib/wyram/engine/sky.ex) takes 24 minutes for a full day.

### Agreed behaviour and initial timing

**1 · Give precipitation a vertical path.** Let the air decide what reaches the ground. Snow can melt into rain, with wet snow and mixed rain and snow near the transition. Allow drizzle under shallow cloud, ice pellets after refreezing and hail in strong storm towers even on warm days. Reserve freezing rain for liquid drops that freeze on contact with cold surfaces. Test its appearance and sound first. A persistent glaze needs a later decision about ice. Let dry air evaporate part or all of a fall. A streak that ends in midair is called virga.

**2 · Distinguish fronts from individual showers.** A front is a travelling change of air. A storm cell is a local concentration of rising air and precipitation. One front might carry a broken line of cells with clear gaps. A hot afternoon can also raise a lone tower over a wet hillside, while a dry front changes the wind and clears the haze without producing a shower.

**3 · Give fronts different characters.** Try a steep cold front with a sudden gust and a narrow squall, a broad warm front with high streaks followed by steady precipitation, and a front that stalls over a divide. Let successive showers run along a stalled boundary while the far plain stays dry. The same pass can close twice in one journey.

**4 · Make a storm develop.** Watch a tower build, a dark base spread, the first streaks descend, a gust run ahead of the heavy fall and the tower lose its shape. Some cells die before rain reaches the ground. A mature cell can seed a younger neighbour along its gust. Over the Ocean a line can strengthen. A high divide can wring it dry or force a fresh burst on the climb. A low floating island can intercept part of the fall, shelter a patch below and shed water from its rim.

**5 · Test the pace by walking the route.** Start with the six-block pace from the [changing world study, B3](../../game-design/mechanics/changing-world.md). Let ordinary showers last roughly 30 seconds to two minutes, broad bands several minutes and stalled weather much longer. Try a full day of intermittent rain on an exceptional wet coast. Give dangerous arrivals a usable local warning even when the horizon is hidden. The half-minute lead in II.11 is one test case.

**6 · Keep the consequences local.** Follow one burst from cloud to ground. Only the portion arriving at an exposed surface can fill a catcher, leave a puddle or lay snow. On a warm slab snow can melt immediately. Snow can remain on a cold ledge beside it. Account for interception and evaporation once. Take runoff, storage and refreezing to [hydrology](https://github.com/nahharris/wyram/issues/412). Keep blown sand, ash and pollen tied to local sources. A pale curtain in a dry valley may be dust lifted by the gust.

**7 · Read the lightning.** A flash between clouds lights a tower. A bolt to ground can ignite exposed material. Distant flashes can light the horizon. Follow the direction of a flash and the delay before thunder to judge a storm's approach. Stone muffles the sound. Where rain evaporates, a dry thunderstorm can leave a fire behind.

**Earlier decisions · [Changing world, A1 and B7](../../game-design/mechanics/changing-world.md).** Only active world ticks write cover, puddles or lightning strikes. Rain puts out most exposed fires. The [current weather implementation](../../../apps/wyram_plugin_api/lib/wyram/world_gen/weather.ex) leaves the terrain unchanged.

**Proposed cost limit.** Derive the path, age and strength of a bounded set of nearby fronts and cells from seed, place and time. A second burst can share the first one's path and start later. Bound the neighbourhood and the age window so locating it never requires following a chain of prior storms. Sample a few heights for melting, refreezing and evaporation. The renderer can draw many drops from one sample. No individual drop needs a world tick.

**Return visit.** Compare the same storm from the crest, beneath shelter and at the catcher. Check the warning time on foot. Repeat after travelling away. The storm should have moved on and inactive terrain should have skipped any missed deposits. Check the cost on the wet coast as well as the dry side.

## The older landscape

**Agreed.** Earlier ages have their own climates. Read glacial advances and retreats, long droughts and humid periods in the surviving deposits and habitats. A present wind cannot explain every ancient dune.

![A western rain reaches the roots of a great grove. After uplift, snow falls on the divide while a cut in the dry valley exposes the same root.](plates/grove-in-the-lee.svg)

*II.12 · The grove behind the divide.* Illustrative sections of one basin in [ages II and VI](geology.md#six-ages-of-the-world). The gold lines trace the same root. The present western storm and the eastern sea fog illustrate different days. This is an imagined history, separate from the measured High Ranges section.

**Field reading.** At first the wind crossed a low saddle. Water reached the soil beneath the great trees. When the land split, sediment covered the roots. Later a collision raised the western range. The rain that once reached the grove began falling on the far slope. A younger stream cut through the fill and uncovered the tip of a stone root. Follow the bed into the bank to look for the rest of the grove.

Today a traveller can wake to wet moss along the eastern shore after a dry night inland. Higher up, an exposed rib catches windblown snow while its buried end stays out of the weather. Compare the wet face, the sheltered recess and the enclosing sediment. The first two tell us about today's wind. The third may tell us where the animal came to rest. Its cause of death remains open.

## What the next chapters need

Follow one fall of water into [Chapter III · Hydrology](https://github.com/nahharris/wyram/issues/412). At the western foot it lands as rain. On the crest it waits as snow. Behind the divide a streak can disappear in the air. The same mountain gives three different answers to a dwarf setting out a rain catcher.

![Of ten units leaving a cloud, two evaporate, three reach an island, one lands as snow and four arrive as rain. Fog adds a separate unit.](plates/first-contact.svg)

*II.13 · Water at first contact.* Count rain when it lands on the island. A later drip feeds the ground below from that same store. Likewise snow on the pass may feed a stream long after the cloud clears. The numbers illustrate the [handoff to hydrology](../../superpowers/specs/2027-01-01-surface-atmosphere.md#9-ancient-climate-and-the-handoff-to-hydrology) in equal units of water. They are independent of the proportions in any game build.

| Place | What the air delivers | What hydrology follows |
| --- | --- | --- |
| Western slope | Rain on rock and soil, less where cover intercepts it | Runoff, infiltration and the receiving brook |
| High saddle | Snow with a water equivalent and local thaw conditions | Storage, later melt and the route downhill |
| Island rim | Water intercepted above, then released at the edge | The drip line and the sheltered patch beneath |
| Dry hollow | Virga gives no surface input. Trace any incoming water uphill | A possible spring, dry channel or closed basin |
| Eastern grove | Fog caught on leaves and dew on cold surfaces | Drips, retention and evaporation between showers |

Ecology inherits both the enduring supply of moisture and its route. A fog-fed grove and a wet riverbank may look equally green for very different reasons.

## Snow on the dark ledge

**In the game · Plates II.14–17.** Watch the dark steps at the lower left. You can use the green ridge across the valley as a bearing until the snow arrives. In fog even the near wall starts to disappear. When the valley opens again, the green ridge returns and little patches of white remain on the steps.

| II.14 · Clear | II.15 · Snow |
| --- | --- |
| [![A forested ridge between the two white walls of the pass.](plates/clear-saddle.png)](plates/clear-saddle.png) | [![Flakes cross the gap and the ridge fades to a silhouette.](plates/snow-saddle.png)](plates/snow-saddle.png) |
| **II.16 · Inside the bank** | **II.17 · After clearing** |
| [![Fog hides the slope ahead and softens the nearer rock.](plates/fog-saddle.png)](plates/fog-saddle.png) | [![The forest appears again. Snow rests on the dark ledge at left.](plates/saddle-after.png)](plates/saddle-after.png) |

[Windows performance build c4f96f56](https://github.com/nahharris/wyram/tree/c4f96f5694201a94b81a46358c06cf3e4ab69dc4), Balanced seed 2026, eye at (−7776.5, 468.94, −95.5), yaw 2.30, pitch −0.28 radians. Each frame is a full 2240 × 1260 capture. The morning clock ran between frames. We selected clear, rain, fog and clear in sequence. The rain control supplied precipitation and the air column determined its phase. The engine reported snow and an air temperature near −17.5 °C during II.15.

### Above the pass

**II.18 · Above the bank.** Climb 126 blocks and turn west. The highest teeth stand out against the fog. A small island casts its shadow into the valley.

![Bright ridges rise out of the bank below a group of floating islands.](plates/above-saddle.png)

**II.19 · Last light over the divide.** Looking almost into the setting sun, the rim of the bank takes the colour of the sky. The long dark streak points back to an island beyond the frame.

![A halo around the setting sun and long shadows on rose-coloured fog.](plates/saddle-evening.png)

**II.20 · The deck at dawn.** Turn back east. A low broken deck hides most of the ground. Gaps give a flier a view below.

![The sun shines across low cloud tops with higher veils overhead.](plates/saddle-dawn.png)

Same build, seed and horizontal position, eye height 594.94. II.18 uses fog, yaw 4.50 and pitch −0.17. II.19 keeps fog and sets the clock to 17.90, yaw 4.90 and pitch −0.25. II.20 returns to changing weather at 07.25, yaw 1.55 and pitch −0.22. These are controlled visits. The [field notes](../../superpowers/plans/2027-01-01-surface-atmosphere.md) distinguish the measured crossing from the earlier studies and record the limits of this survey.
