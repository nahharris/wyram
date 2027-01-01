# Surface atmosphere, climate and travelling weather

1 January 2027 · [Atlas chapter II](../../atlas/surface/atmosphere.md) · [Design review #411](https://github.com/nahharris/wyram/issues/411) · [Next chapter · Hydrology](https://github.com/nahharris/wyram/issues/412)

This is the design specification for Chapter II. The [four original photographs](../../atlas/surface/visibility.md) record the geology build. The owner approved the weather families and initial timing below and extended #411 to implementation in the same PR. See [field notes and verification](../plans/2027-01-01-surface-atmosphere.md) and [the new photographs](../../atlas/surface/atmosphere.md#snow-on-the-dark-ledge). The worked examples are illustrative.

## Problem statement

From the marble stop a dwarf should be able to judge whether to cross the pass, wait under cover or descend into the lee. Today's weather blends local biome settings around a shared draw. Two distant valleys with the same settings change together. A traveller cannot reliably follow a squall across the landscape, and the weather leaves the ground unchanged. Today's climate alone also tells us too little about an ancient grove buried in dry country.

## Solution

Give each place a durable climate and weather that travels through it. A dwarf can watch a gust reach the trees, see rain turn to snow on the ascent and find dry ground behind a ridge. During world creation, read earlier climates against the land of each geological age. During play, answer weather queries from geography, seed and world time. Only active terrain receives lasting changes.

## User stories

1. As a traveller, I want to read clouds and wind from a distance so I can choose a crossing.
2. As a climber, I want to see the same fog bank from below, inside and above so I can find my way out.
3. As a sailor, I want the approach of a front to turn the wind so I can choose when to make land.
4. As a glider pilot, I want rising air and shelter to change sides with the wind so I can reach the Skies.
5. As a builder, I want a roof to keep the room dry while rain reaches the courtyard.
6. As a collector, I want to distinguish falling streaks from water reaching my catcher.
7. As a walker, I want a warning I can hear when a slope hides the approaching storm.
8. As a dwarf returning home, I want the weather to have moved on while my unattended workshop and its surroundings retain their saved state.
9. As an explorer, I want a rare snowfall in the desert to leave different traces on sunlit and shaded stone.
10. As a naturalist, I want to recognise a grove that depends on sea fog even in a rain shadow.
11. As a digger, I want the age and position of a buried root to tell me about the rain that once fell there.
12. As a surveyor, I want to distinguish an old glacial deposit from snow left by the last squall.
13. As a player using simpler graphics, I want the same warning, shelter and strike locations as another player in the same world.

## Implementation decisions

### 1. Climate and temperature

Repeat broad irregular warm and cold belts across the finite plane. Keep regional climate stable throughout play. A biome may keep a particular seasonal appearance as an artistic choice. The daily cycle, passing fronts and local exposure still vary continuously.

Use Celsius internally. Account for elevation, maritime moderation, daylight, cloud cover, slope, shade from islands, volcanic ground, hot springs, magma and large Underworld openings. Distinguish air temperature along the fall from the receiving surface's temperature. Snow can reach desert ground on a rare cold, wet day and disappear first on warm stone. Allow gradual thaw of weather-laid snow. Protect placed snow and permanent ice. Ambient temperature adds no bodily need, meter or damage.

### 2. Wind and exposure

Alternate broad eastward and westward currents along the heat belts. Coasts and ranges bend them. Most fronts arrive within a quarter turn of the prevailing direction. Occasional reversals change the windward side without rewriting the landscape. There is always some wind in open country. Vary coastal and slope breezes with daylight. Funnel wind through passes, give exposed slopes and island rims lift and leave wakes in the lee.

Make ordinary wind legible in vegetation, slanted rain, drifting cloud and blowing snow. It guides gliding, sailing and machinery. Only exceptional winds can interfere with walking, with a visible or audible warning. Distinguish regional exposure from shelter behind a wall or under a roof. A new building affects its immediate surroundings without redrawing the rain shadow.

Preserve local exceptions already agreed for travel, including persistent updrafts into the Skies, passes that never fall quiet and cloud banks held between opposing currents. Underworld openings can exchange heat, mist and drafts with the Surface. Regional fronts do not travel through underground passages.

### 3. Moisture and the Ocean

Track vapour supply separately from relative humidity. Cooling can cause condensation without adding water. Account for the path over open water, warm and cold currents, partial loss of moisture over successive divides and replenishment from lakes, marshes, wet ground and forests. Prevailing winds shape enduring rain shadows. Today's wind can wet the sheltered side. Evaluate initial climate before placing dependent vegetation.

Fog and dew can sustain life between showers. Floating islands intercept and redistribute moisture. Limit salt spray to exposed breaking water and headlands. Inland rain from ocean vapour is fresh. No new seawater material is required.

### 4. Clouds, fog, light and sight

Keep the usual cloud layers as reference heights. Vary bases and thickness locally. Support high veils, fair-weather heaps, low blankets, mountain caps, cloud waterfalls, storm towers and island wakes. Towers can reach into the Skies. Above a low rain deck a flier can be dry while another bank still rises ahead.

Support valley, sea, forest and mountain fog, geothermal and spray mist and ice fog. Looking down, walking through and emerging above a bank must agree on its position. Attenuate detail, colour, contrast and finally silhouettes along the actual sight line. The far summit can stay visible above an opaque hollow. Lanterns reveal nearby droplets. Warn before near-total loss of visibility.

Move shadows with clouds and islands. Allow diffuse overcast, lit gaps, sun beneath the deck, moonlit edges, rainbows, halos, luminous mist and light shafts under suitable viewing conditions. Keep useful weather clues across graphics settings. Rendered brightness never decides a world rule.

### 5. Precipitation

Support drizzle, rain, downpour, snow, wet snow, ice pellets, freezing rain, hail and virga. These describe intensity, phase and outcome. Allow simultaneous and successive transitions. A flake can melt, refreeze in a colder layer or evaporate before landing. Hail can reach warm ground under a strong tower. Freezing rain arrives liquid and freezes on cold contact. Defer lasting glaze and its mechanical properties to hydrology.

Track what reaches an exposed surface, including a roof or island above the ground. Leave water for puddles and catchers, and allow snow to settle where cold enough. Windblown sand, ash and pollen need a local source and contribute no precipitation water.

### 6. Fronts and storm cells

A front is a moving or stalled boundary between bodies of air. A cell is a local system that can form independently, die early or give rise to a neighbour. A front may carry several cells separated by clear gaps.

| Front | Approach and passage |
| --- | --- |
| Cold | Growing towers, a leading gust, a narrow squall, then a cooler clearing |
| Warm | High veils, lowering cloud and broad steady precipitation |
| Stationary | A boundary lingers while several showers follow it over the same ground |
| Dry | Wind shifts and lifts available dust with little or no precipitation |

Shape the path and strength using coasts, divides, passes and islands. Allow strengthening, slowing, splitting and drying. A tower builds, darkens, sends a gust ahead of the fall, matures and dissipates. The ground can stay wet after the sky clears. Preserve uncertainty in the outcome while giving a traveller a chance to seek shelter.

**Initial playtest targets.** Use six blocks per real second for a typical moving front. The dwarf walks at five and runs at ten. A day lasts 24 real minutes. Measure duration at a fixed place.

| Event | Target |
| --- | --- |
| Shower | 30 seconds to 2 minutes |
| Local thunderstorm | 2–5 minutes |
| Regional rain band | 4–10 minutes |
| Persistent snowfall | 6–15 minutes |
| Stationary front | 12–36 minutes, occasionally several game days |

Plate II.11 uses an illustrative 180-block lead and a 720-block band. At the target speed this gives 30 seconds of warning and two minutes of precipitation. The lead is a tuning example. A stationary front needs its own timing.

### 7. Lightning and the active world

Light towers with cloud-to-cloud flashes. Place cloud-to-ground strikes in the engine on the highest exposed surface that stops the fall in the selected column. The flash, impact and possible ignition share one location. Delay thunder by distance, give it direction and muffle it behind rock. Distant flashes can light the horizon. Rain extinguishes most exposed fires. A dry thunderstorm can leave fire behind.

The clock advances weather. Only active ticks write snow, ash, sand, puddles, catcher contents or ground strikes. During sleep and absence skip those writes. Resume from saved terrain and current weather without replaying the interval. Keep deposited cover collectible under the existing block rules.

### 8. Query cost and ownership

Use the existing world, sky and weather boundaries. Equal seed, geography, local state, position and world time give equal results independent of observer, query order, loading history or graphics quality. Preserve continuity across chunk and biome boundaries. Keep simulation authority and public plugin contracts in Elixir. Batch native terrain queries and renderer updates. The renderer never waits on a region or sky process.

Bound work by the sampled area and the configured local query budget. A request may never walk to a distant ocean, load intervening chunks, advance distant air masses, chase an unbounded chain of cells or replay elapsed time. Avoid per-drop processes and world ticks. Keep world coordinates stable near the finite edges.

One candidate caches coarse directional supply and relief during generation. Interpolate directions and positions, sample a bounded set of seeded paths and ages, and use several heights to estimate phase changes. Send a coarse grid near each observer at low frequency and interpolate between samples. Grid size, cadence, sample count and frame cost need measurements. The guarantees above apply regardless of the method.

### 9. Ancient climate and the handoff to hydrology

**During generation**, use the same six ages and regional history as geology. For a given age, read the coastline, relief, island presence, elevation and prevailing exposure of that age. Retain enough evidence to distinguish heat, moisture supply, windward exposure, persistent ice and the direction of change from the preceding age. Keep a deposit tied to its source age and location through transport, burial and later uplift. A gap in the record can remain unknown. Never fill it from today's biome.

| Age | What climate contributes | Evidence the next chapters can use |
| --- | --- | --- |
| I · Formation | Early land and sea, volcanic heat, broad wet and dry regions | Initial catchments and sediment sources |
| II · The First World | Moisture routes across the old continents | Habitats of the first giants, rooted soils and wet basins |
| III · Fragmentation | New coasts, marine influence and altered drainage | Drowned soils, burial, separated pieces of an older habitat |
| IV · The Second World | New divides, inland seas and rain shadows | Former shores, closed basins, humid refuges and dry beds |
| V · The Third World | Persistent snow, ice advance and retreat where conditions support them | Glacial deposits, meltwater routes and exposed terraces |
| VI · The Present | Current climate over inherited relief | Modern habitats, fog-fed pockets and newly exposed remains |

These are possible regional histories. No age forces a worldwide ice sheet or drought. The age of a tree's growth, its burial and its exposure can differ. Ancient climate informs habitat and preservation without deciding anatomy, extinction or the placement of a particular colossus. Today's wind can leave snow against an exposed rib. The enclosing sediment still records earlier conditions.

**For Chapter III**, distinguish the enduring spatial supply used to shape drainage from the water delivered during one active interval. Supply place, interval, receiving surface, liquid and frozen delivery in comparable water-equivalent amounts, captured fog or dew, interception, losses back to air and local thermal conditions. Give each age its own broad wetness and ice evidence. A catchment can receive imported water even when its local atmospheric input is zero.

| Boundary | Atmosphere supplies | Hydrology owns |
| --- | --- | --- |
| Cloud to first contact | Phase, amount surviving the fall and loss in air | Routing at the receiving surface |
| Canopy, island or roof | Site and amount intercepted, including captured fog | Retention, dripping, overflow and evaporation from storage |
| Snow or ice | Frozen water equivalent, heat and thaw conditions | Persistent storage, melt, refreezing and effects on flowing water |
| Ground and basin | Direct liquid input, condensation and drying conditions | Infiltration, aquifers, springs, runoff, channels, lakes and outlet or closed basin |

Count each transfer once. For example, of ten units leaving a cloud, two evaporate before contact, three hit an island, four reach soil as rain and one reaches a ledge as snow. Eight units arrived. Later drip of the three and melt of the one move stored water. They add zero new atmospheric input. A separate unit of captured fog brings the total to nine. A dry virga event delivers zero. These examples constrain the handoff, without requiring world-scale water conservation or a simulation of every droplet.

Use the same delivery for a visible deposit and its water account. A puddle, catcher or snow layer cannot receive a second copy from hydrology. A wetness estimate used to generate a river never credits that river with missed rain during play. Dynamic flooding, refilling and erosion remain outside this chapter.

## Testing decisions

Use player-observable outcomes and the public world and sky samples. Extend the existing weather blend, sky clock, realm crossing, save and terrain survey tests. Use controlled weather for comparisons and a freely evolving front for acceptance.

- **Reproducibility.** Compare two observers at the same time, reverse sampling order, cross a chunk boundary, skip time and reopen a fresh save. Weather agrees at equal inputs. Missed deposits, strikes and fires never appear retrospectively.
- **Journey.** Revisit Balanced seed 2026 along Z −96. Verify the gust order at X −9074, −7776 and −6864 in the controlled western example. Reverse the wind and compare lift and exposure. Follow on foot and by flight. Record warning time, route and shelter. Exact illustrated weather is not a seed guarantee.
- **Sight and sound.** Observe a single bank from below, inside and above. Compare an unobstructed summit and a nearer hidden trail at two graphics settings. Check distant thunder against a nearer strike, shelter under a roof and a dry ignition against a rain-soaked one.
- **Water.** Exercise all nine precipitation outcomes, a warm slab beside a shaded ledge, a sheltered catcher, virga above dry ground, island interception, fog drip and delayed melt. Reconcile the example above including a save between interception and release.
- **History.** With an old low pass and a younger divide, verify the old grove can be wet in its own age and dry today. Move the present shoreline while holding earlier geography fixed. Earlier habitat evidence must stay unchanged. Compare a through-draining basin with a closed one.
- **Cost.** Hold the sample area fixed. Compare coast, deep interior, a world edge and a long absence. Record work counts, loaded regions, packet size, frame time and query latency. Reject work proportional to distance from the sea or time away. Establish numeric budgets from matched runs.
- **Evidence.** During implementation, state and challenge the bounded-query, water accounting, observer agreement and active-write obligations. Use hosted verification for formal checks. Field captures and performance measurements remain separate evidence. No runtime guarantee is established by this design document.

## Out of scope

Seasons, annual cycles and long-term climate drift during play, dedicated extreme or magical weather systems, bodily heat management, full fluid simulation, permanent ice mechanics, damage from hail or lightning, lineage redesign and causes of extinction. The agreed hazards of ordinary weather, occasional long fronts and rare local conditions remain. Chapter III resolves water storage and flow.

## Further notes

[Weather travels across biomes](../../adr/0009-weather-travels-across-biomes.md) and [Temperature belongs to the world](../../adr/0018-temperature-belongs-to-the-world.md) record the durable decisions. [The changing world](../../game-design/mechanics/changing-world.md) supplies active-world and shelter rules. See the [geological history](../../atlas/surface/geology.md#six-ages-of-the-world), [storm timing study](../../atlas/surface/atmosphere.md#a-western-squall) and [grove section](../../atlas/surface/atmosphere.md#the-older-landscape) for field comparisons.
