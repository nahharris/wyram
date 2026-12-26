# Reaching the realms

Proposals for review. Nothing here is agreed until the Agreed section says so.

This study covers how a dwarf gets into each realm, stays there and finds things. Words follow the [glossary](../../../GLOSSARY.md). Breath, hunger and thirst as body rules belong to body-danger-failure. Mounts as creatures belong to life. The glider, a lamp, a waterskin and a saddle as made things belong to collect-carry-make and engineering. This page designs the journeys and says what they need from those teams. It also owns where drinkable water lies in each realm, where rising air is, and the one section for the whole screen (section H).

Both rounds of this study are answered. Each point of the design below is marked Agreed, Decided or Default. A default is what this study would build if nobody asked, and every default is listed again under "Open questions (not asked)" at the end.

## What exists

Facts from the code at commit e3cf0d69 and the docs beside it.

**One connected world.** Four realms above each other: skies 500 to 1,000, surface 0 to 500, ocean 0 to -300, underworld -100 to -1,000 (`apps/wyram_plugin_api/lib/wyram/world_gen/realms.ex`, [world generation](../../world-generation.md#realms)).

**The body.** Every way of moving is an ability in `apps/wyram_plugin_api/lib/wyram/ability/`. The player character lists all of them in `plugins/wyram/lib/characters.ex`, free flight and the hook included. The hook is there by default only because the game is being tested.

| Ability | What it reaches | File |
| --- | --- | --- |
| Walk, run | 5 and 10 blocks per second, with no limit on running today | `walk.ex` |
| Full jump | 1.6 blocks up, about 6 across at a run | `jump.ex` |
| Hang, scramble | an edge 3 blocks up, 4 with a scramble, never 5 | `hang.ex`, `scramble.ex` |
| Hook | an anchor within 32 blocks, reel at 14 blocks per second, swing from surface to surface | `hook.ex`, `rope.ex` |
| Swim, dive | 3.5 blocks per second, 5.5 running, floats up at 0.5 with no input, no breath | `swim.ex` |
| Flight on V | 12 blocks per second in any direction, no cost | `fly.ex` |

Speed ends at 30 blocks per second sideways and 40 falling. The world loads fast enough at those limits ([flight performance](../../flight-performance.md#world-loading-at-the-speed-caps)). A fall costs sideways speed only. A fall into water is safe when the water is deep enough: about 6 blocks for the fastest fall.

**No glider, no mount.** No ability glides. No creature carries another. Nothing about a creature is saved.

**No needs.** A dwarf has no hunger, thirst, breath or health. Nothing in the world can be eaten or drunk.

**Down to the underworld.** Chasms open to the sky for 30 to 70 blocks and go on as caves. They rise half a block per block, so nobody jumps or digs. A room grid of 192 by 100 blocks holds rooms, passages and ramps. Groups of rooms have rock between them, and 35% of levels in a group are closed to each other (`native/crates/wyram_core/src/worldgen/caverns.rs`). The docs warn never to count on one certain way to a place.

**Sealed caverns and their trail.** About 160 blocks apart. Veins of a trail block start up to 60 blocks away, grow more frequent and thicker toward the cavern, and each ends inside (`apps/wyram_plugin_api/lib/wyram/world_gen/sealed.ex`).

**Into the ocean.** The sea is water sources down to -300. The kelp forest lies on a shelf lifted by up to 32 blocks. A dive from the surface to the deepest floor takes about 55 seconds at running speed and 86 at the easy stroke.

**Up to the skies.** Islands lie in four layers: 500 to 585, 615 to 735, 765 to 935 and 965 to 1,000. At most one island lies in a column. The largest islands are about 384 blocks apart, with smaller ones in groups between them. The generator sets no spacing inside a group. `highest_land` is 500, so no ground reaches an island today. Flight on V is the only way up (`apps/wyram_plugin_api/lib/wyram/world_gen/islands.ex`).

**Water to drink.** The sea is the only liquid the generator makes. There are no rivers, lakes or springs yet. The Surface docs plan them. The generator keeps the sea out of every cave, so the underworld is dry. The ponds, brooks and falls of islands are not liquids: they are pictures of water.

**Rising air.** None. Weather is only seen.

**Seeing.** Light is a picture only ([lighting](../../lighting.md)). Sky light fades out between 64 and 96 blocks below the ground. Emissive blocks light what is within 15 blocks (`native/crates/wyram_client/src/glow.rs`). Underground, darkness begins at 70% of the near distance and is complete half a chunk before its end, so about 120 to 170 blocks at the default radius (`native/crates/wyram_client/src/underground.wgsl`). In water about 5% of the light from 24 blocks away reaches the eye.

**The start.** `Generator::spawn` in `native/crates/wyram_core/src/worldgen/mod.rs` walks outward from the origin in rings of 32 blocks, up to 2,048 blocks. It takes the first column that is more than 4 blocks above the sea, not opened by a chasm and free of structures. It does not look at the biome or at the land around it.

**The screen.** The coordinates stand in a corner as "XYZ", behind a setting named "Show coordinates" (`native/crates/wyram_client/src/hud.rs`). Nine shortcuts are chosen by 1 to 9 or the wheel (`hotbar.rs`). There is no map, no compass, no bar for a need, no debug screen and no sound. The client already draws a map from above for rain, shadows and light. It reaches from 96 blocks over the eye to about 1,200 below it (`rain.wgsl`, `shadow.wgsl`, `underground.wgsl`). Nothing keeps it or shows it.

**Leads.** Distant terrain shows silhouettes. Islands hang in view from the ground. Crystals glow in halls. Violet veins lead to sealed caverns.

**Buried remains.** On land and on the sea floor 72%, 66% and 60% of the finds of the three generations are buried whole, under 14, 7 and 3 blocks. Nothing on the ground tells where they are.

**Distances.** On the Balanced scale of the Surface docs a biome family is 1,200 to 1,800 blocks across. A climatic region is 4,000 to 10,000 blocks. An hour of the game lasts a minute, so a day lasts 24 minutes.

## Settled before this study

Decided by Hannah in other rounds, or fixed by the project. The answers to this study's own rounds are under Agreed.

| Constraint | Source |
| --- | --- |
| Hunger and thirst exist. Warmth is not a need for now. | Decisions, Round 0 |
| There will be a glider and mounts. Mounts include horses and flying creatures. | Decisions, Round 0 |
| One human player per world. Rules are written per character. | Decisions, Round 0 |
| Everything that depends on ticks happens only where the world runs. Nothing catches up, and a sleep catches nothing up. How far the world runs is a setting apart from how far it is shown. The sky, the hour and the weather of a place follow the clock. | Decisions, X1, W1 |
| Creative and progression are two ways to play the same world. Creative waives every cost, harm, hunger and thirst. Free flight stays in creative play. | Decisions, Meeting 1 (the last sentence is the coordinator's reading) |
| Items lie in the world as in Minecraft. A dropped item is a pile that rests. It vanishes after five minutes, waits where the world is not running, and rests at the surface of water. | Decisions, Correction and Q14 |
| A dwarf that fails drops everything it carries and wears where it failed, and comes back with full health at its camp. A bed and a hearth can both be slept at, wherever they stand, and the one slept at last holds the camp. Everything stored stays. | Decisions, Meeting 2, Correction, H1, H9 |
| A dwarf may sleep at any time. A sleep moves the clock and the weather and nothing else: hunger, thirst and health stay as they were. | Decisions, B4, X4 |
| "Like Minecraft" means the Minecraft behaviour taken whole. | Decisions, Correction |
| There are three gadget slots that take any gadget. The kit is a choice. The shield takes one of them. | Decisions, Q18, F12 |
| The hook is just a gadget. A new dwarf has none, and no cheap recipe is promised. Its feel and numbers stand. It holds a creature as an anchor that moves, and a kind of creature can refuse it. | Decisions, Q19, L7 |
| The first creature that attacks chases a dwarf it has noticed. The way out from a creature that chases may be a gadget. | Decisions, L8, point 31 |
| The pack holds about 4,000 blocks. A mount's bags are a holder of their own. Nothing made wears out. Bone never comes back once taken. | Decisions, Meeting 1 and its round 2 |
| Time empties both needs: thirst in about 24 minutes and hunger in about 48. Actions cost on top, a fifth of what they cost in Minecraft. Actions empty thirst twice as fast as hunger. | Decisions, B1, B2, B3 |
| Sprinting, jumping, swimming, breaking, attacking, climbing, rolling and working a crank cost. Walking, riding, placing, the hook, gliding and a slow fall in rising air are free. | Decisions, Q8, Q9 |
| A dwarf is tired when either need is below a third. It cannot run or swim fast, and it is weaker. Jump, scramble, pulling up, walking, the hook, the glider and mounts do not change. | Decisions, Meeting 2 round 2, Q7 |
| An empty need lowers health to about a quarter and never kills. Only dwarves have needs at first. Mounts never starve. | Decisions, Meeting 2 |
| Any water quenches thirst, the sea included. A dwarf never picks up and places a water source. A full and an empty waterskin are two kinds. The right button drinks from aimed water only when the selected shortcut is empty or greyed. | Decisions, Q3, Q4, C3, H4 |
| Rain leaves thin puddles in hollows open to the sky. They quench thirst and dry up after. A pump moves counted water through pipes into tanks. | Decisions, W9, E10 |
| Rising air is one thing that slopes facing the wind, a vent block and a magic lift all feed. A glider or wing rides weak air, and any body rises in strong air. Slope lift has no ceiling. | Decisions, Q5 |
| Each front brings its own wind direction. Most fronts come from within a quarter turn of the region's usual side. Some wind always blows. | Decisions, W6, W11, W12 |
| A mount must be tamed and wear a saddle before it can be steered. It waits where its dwarf got off or failed. A rider breaks, places and uses blocks and gadgets from the seat. A mount whose health runs out dies for good and drops its saddle. | Decisions, L5, L6, L12, F13 |
| A glider keeps the material of its frame, and the frame changes how it flies. | Decisions, E6 |
| A magical gadget never moves its wearer through the air. One lift block carries about 4 blocks at home and about 32 in the strongest magic. A pass working never hands on a body. The first seeker points to the nearest buried remains. | Decisions, M7, M8, M14, M9 |
| An empty breath harms per second, with about ten seconds to reach air. Swimming hard uses breath up faster. A flowing liquid carries a swimmer along. | Decisions, Q13, K6 |
| Flowing lava that water touches becomes stone, as in Minecraft. | Decisions, K7 |
| Harm from a fall begins at 27 blocks a second (10 blocks) and rises to all health at 40 (22 blocks). A rolling landing counts as 8 slower. Walls never hurt. | Decisions, Meeting 2 round 2 |
| Every hazard of the land has a clue, a moment to retreat and a way out that always works without a tool. | Decisions, Meeting 2 round 2, point 31 |
| Every realm has at least one food that needs no kill. Surface food plants grow only with no solid block overhead. | Decisions, L3, W5, W10 |
| Weather lays real layers of snow, ash or sand. Each is a block like any other and gives its material. Stairs and slabs are walked without a jump. The top edge of any solid box at least a quarter block thick holds a dwarf. | Decisions, W3, C5, K4, K8 |
| Each effect a block gives a body, such as drink or air, is its own block capability. | Decisions, Q28 |
| Sounds are made in code: a plugin declares small recipes of shaped noise. | Decisions, W13 |
| Four realms of equal life and importance in one connected world. None may feel like a side trip. A realm must support more than a short visit. | Living-world spec; world vision |
| K1 needs a dependable way to travel to the skies and back. Underwater access must work before deep-ocean settlement is promised. U1 selects the lighting behavior that makes routes readable. | Roadmap K1, O1, U1 |
| Light is only presentation. No rule depends on light. | Lighting doc, brief rule 5 |
| Step 3 of the living world plans mountains that reach the islands, and far caverns. | Living-world spec |
| Exceptional mountains offer a natural route onto an island. Three crossings: Wind Tables, the Upfall and Rime Stairs. Only Rime Stairs is a continuous crossing on foot. | Surface biomes and atlas (unmerged) |
| Never require an exposed find in every valley. It is a failure if the past becomes ordinary. | Surface biomes; living-world spec |
| No mandatory story or prescribed route. No wall jumps. | World vision, brief rules 1 and 6 |

## Agreed

Answered by Hannah on 2026-12-26.

| Question | Answer |
| --- | --- |
| R1, reach with nothing | The near part of each realm is open on foot or by swimming: the first caves, the shallow shelf and the lowest islands. The deep sea, the upper islands and sealed caverns ask for gadgets, a mount, provisions or building. |
| R2, rising air at islands | The windward side of any floating island makes rising air. A glider goes from island to island up to the highest. Nothing in the skies is beyond a glider. |
| R3, how a flying mount flies | It soars. It must keep moving and cannot stop in the air, and it climbs slowly anywhere. |
| R4, the length of a breath | About a minute at an easy stroke. |
| R5, seeing in the dark | A lamp gadget glows around its bearer as it moves and takes one of the three slots. |
| R6, the promise of water | Nothing is promised. Water lies only in the rivers, lakes and oases the landscape calls for. The underworld and the deserts can be truly dry. |
| R7, the trail of bones | The youngest remains get a few bones on the surface nearby. The older ones are found by their exposed edges or by digging. |
| R8, finding the way | "I actually wanna start with HUD coords, map and compass with no gadget required". A map and a compass are there from the start, with nothing made or equipped. R11 changed one part: coordinates are on the F3 debug screen. |
| R9, what the map shows | A sheet per realm: the land from above, the islands, the sea floor, or the caves the dwarf has walked at its own depth. |
| R10, marks on the map | The camp, and marks a dwarf sets and names where it stands, with nothing made. No mark for places it has found. |
| R11, the compass and the whole screen | The compass points to the camp and is a horizontal bar at the top. Her words on the whole screen are quoted in H1. |
| R12, where the map is seen | At the bottom right, with the biome's name above it. |
| R13, the start and water | Wherever it falls: as today, the first dry and clear spot near the origin, also far from the first drink. |
| R14, water in the underworld | Lakes in some halls: a lake or a seep, as rare as an oasis and never promised. |
| X2, the screen at first | Every component shows all the time at first. Dynamic is something a player turns on. |
| X3, a large map | The corner shows a small map, and the whole map opens on a key as a screen of its own, where marks are set and read and the sheets are turned. |

## The design

### A. The rule of reach

**A1. What "reachable" means.** Agreed (R1). Default for where each near part ends: the first halls below a way down, the shelf to about -50, and the lowest island layer.

**A2. First routes and tools.** Default.
A new dwarf has no hook. A dwarf that fails comes back with nothing. A tired dwarf cannot run.
No route into the near part of a realm, no way back and no way down may need a gadget, a mount or a run. Such a route has no gap that needs a run-up and crosses no lava. A route that only a hook or a glider opens is extra. It is never the only way to a kind of place.

**A3. Free flight.** Settled for creative play.

**A4. Fast travel.** Decided (M14): none. A pass working never hands on a body, so every journey crosses the land, the sea or the air. Failing is no way home: it leaves everything behind. A sleep moves the clock and no body.

**A5. The kit.** Decided: three slots that take any gadget.
The gadgets known so far are six: hook, glider, lamp, air supply, magic's seeker and combat's shield. So no dwarf carries half of them. The kit is three choices at once.

- **Where it can go.** Air and lamp for the deep. Glider and hook for the skies. Lamp and hook below ground. The seeker where remains lie buried.
- **How it gets away.** Hannah on a creature that chases: "That's where gadgets join the party". A tired dwarf cannot run, and the hook and the glider do not change when it is tired. A reel moves at 14 blocks per second against a walk of 5, and a glide starts from any drop. So a dwarf that fills its slots for seeing and breathing has left its ways out at home.
- **What it loses.** A dwarf that fails drops all three.

A mount's bags hold the gadgets that had no slot. A mount takes no slot and is a way out of its own.

### B. Ways of travel

**B1. One job each.** Default: each way has one job and limits that leave the others their jobs.

| Way | Up | Across | Down | Needs | Effort | Cannot |
| --- | --- | --- | --- | --- | --- | --- |
| Feet | 4 blocks at an edge | any ground | a slope | ground | a run, a jump and a scramble cost | cross open air |
| Hook | 32 blocks per anchor | gaps of 32, swings | lowers on the rope | the gadget and an anchor | free | cross wider air |
| Glider | wherever air rises, with no ceiling | 3 to 5 blocks per block dropped | safely, where it is open | the gadget, open air, and height or the day's wind | free | climb where no air rises, fit in tight places |
| Horse | steps of one block | at speed on open ground | a slope | a bond, a saddle and gentle ground | free for the rider | climb, dive, pass low caves |
| Flying mount | slowly, anywhere open | fast through open air | safely | a bond, a saddle and open air | free for the rider | stop in the air |

**B2. The glider.**
Agreed and decided: it rides weak rising air with no ceiling, and the windward side of any island makes such air. Nothing in the skies is beyond a glider.

What bounds it:

- **The wind of the day.** It climbs on the side that faces the wind, and each front brings its own direction. Most fronts come from near the region's usual side, so a way up works on most days and lies elsewhere on some. Some wind always blows, so a flier always finds a slope that lifts. A glide down works on any day.
- **Its glide.** Default: 3 to 5 blocks forward per block dropped, 14 to 18 blocks per second. Start the walk at 4. The frame's material moves these numbers inside the range.
- **Its climb.** Default: about 2 blocks per second in weak air. From the lowest islands to the highest is about four minutes of climbing. Height costs time, never effort.
- **Room.** Default: a clear span of about 5 blocks. It does not open in passages or under a canopy, and it needs a moment to catch the air. A short fall in a tight place still hurts.
- **A slot.** It is one of three gadgets, and a dwarf that fails drops it.

What it reaches: from a climb to 1,000 an island at 800 lies within 600 to 1,000 blocks, and the ground within 2,700 to 4,500. So a glider crosses a climatic region from a high climb.
A sleep moves the clock and the weather and costs the body nothing. So a bed is how a flier waits for another wind.
Walls never hurt, so a glide that ends against a cliff costs only the fall below it. Being tired does not change the glider.

**B3. The horse.**
What it is for: the horse does the running. The numbers are body-danger-failure's (their D2.4).

- **A ride is free.** A dwarf that runs is tired after about 1,230 blocks without a drink. A rider is tired after about 17 minutes whatever the distance. At a default of 18 blocks per second that is about 18,000 blocks.
- **Dry country is horse country.** No water is promised, and the deserts can be truly dry. A horse crosses a dry region on a small part of one thirst. A dwarf on foot walks it, or carries skins.
- **A tired dwarf still rides.** A dwarf that ran dry rides at 18 instead of walking at 5. A ride is also a way out from a creature that chases.
- **Its bags stay.** A dwarf that fails drops what it carries and wears. The bags keep the spare gadgets, the skins and the food.
- **It can be lost for good.** A mount whose health runs out dies and drops its saddle. So a dwarf leaves a good mount at home when it matters, and a mount is no safe store in dangerous country.

A horse must be tamed and saddled before it can be steered. It waits where its dwarf got off or failed. A rider drinks, breaks and places from the seat.
Default for its limits: steps of one block taken in stride, and shallow water forded at speed. It cannot scramble, hang, dive or pass under three blocks. In broken country a dwarf on foot stays faster. So the horse belongs to grasslands, desert, salt and tundra, and waits at the foot of a range, the mouth of a chasm and the shore.

**B4. The flying mount.**
Agreed: it soars, cannot stop in the air and climbs slowly anywhere. Default: about 20 blocks per second forward and 3 upward.
What it is for, now that a glider reaches every island:

- **Any day, any way.** It does not wait for a front or look for the windward side. It climbs where it is, against the wind and over open sea.
- **Carrying.** Its bags hold the water and the food that no island promises, and the gadgets that had no slot.
- **A free slot.** The mount is no gadget. Its rider keeps three slots.
- **What a failure leaves.** The glider lies where the dwarf failed and vanishes like any dropped item. The mount waits with its bags.

It is also the dearer thing to lose: a glider is made again, and a mount that dies has to be found and tamed again. So the glider is the first and cheaper way to every island, and the mount is how a dwarf lives there.
Defaults, not asked: it takes off only from a height, and it is met only in the skies.

**B5. Other mounts.** Hannah said "etc". A swimmer for the deep fits D3. A rider rests, so its breath goes at the easy pace while the mount swims fast. Life's call, later.

**B6. Where each enters the journey.** Default: the glider can be made from Surface materials, and again from what grows on islands. The horse lives in open families. No recipe is promised near a start, so nothing here is a route into a near part.

**B7. Finding a mount again.** Decided (L6): it waits where it was left. Nothing moves there while the dwarf is away. The compass does not point to it, and the map shows it only where the dwarf set a mark of its own (H4, H6).

**B8. The hook and creatures.** Decided (L7): a hook holds a creature as an anchor that moves. A wild flier is then a fourth way across open air for a dwarf that carries a hook.

**B9. Where rising air is.**
Decided: one rising air with no ceiling on slope lift, the windward side of islands included. The wind turns with each front, comes mostly from one side and never stops. changing-world owns the value. This study says where.

| Where | Strength | When |
| --- | --- | --- |
| Any slope of the land that faces the wind | weak: a glider or wing climbs | on days the wind meets it. Slopes that face the usual side lift on most days. |
| The windward side of any island | weak | every day, on a different side |
| Table mountains and lone peaks | weak | every day, on a different side: some flank always faces the wind |
| Long ridges | weak | on days the wind crosses them, which is most days for a ridge that lies across the usual wind |
| Hot ground | weak | changing-world's proposal |
| The Upfall | strong: lifts any body and slows any fall | always. It is a lift built into the world. |

Two things follow. Round landforms are the dependable places to climb, which is what makes the Wind Tables a crossing. And bent trees point to the slopes that lift most often, so the usual wind reads from the land. The wind of the day still has to read from the ground.

### C. The skies

**C1. Three crossings.** Default: each has its own way, and each is its own way back.
**Rime Stairs**: a ridge to the rim of a low island, on foot, with nothing. R1 opens the lowest islands to a dwarf with nothing, so a stair has to exist. Build it first: it needs no gadget, no wind and no new ability. Walking up stairs and half blocks costs nothing but time.
**Wind Tables**: a table mountain. Some flank lifts on every day, so a glider always finds its climb there.
**The Upfall**: strong rising air that lifts a body with nothing to the rim of its island. It is the world's own lift and waits for magic.

**C2. How land and island meet.** Default: exceptional ridges rise to about 600 and touch islands of the lowest layer (500 to 585) only. No land touches the upper three layers. The wind reaches them.

**C3. How often a stair exists.** Default: a population with a typical distance of about 3,000 blocks, like remains, rare enough to be exceptional. Dependable means that a dwarf who looks for one finds one.

**C4. From island to island.**
With nothing: on foot where islands touch, and by building. With a glider: anywhere, by climbing on the windward side of one island and gliding to the next. With a flying mount: anywhere open.
With a hook, as a default: the small islands of a group stand 20 to 28 blocks apart. It is extra for a dwarf that carries a hook, and no route counts on it.

**C5. The way down.** Default: no island strands a dwarf.
A fall of 22 blocks or more takes all health, and the lowest island is 400 blocks up. A dwarf that failed up there comes back at its camp with nothing.

| Way down | Needs | Costs |
| --- | --- | --- |
| The stair | nothing | the walk |
| The glider | the gadget | nothing |
| A leap into deep water | 6 blocks of water below | nothing. It is the direct way from the skies into the ocean. |
| The Upfall | nothing: strong air slows a fall | nothing |
| A leap with a rolling landing | nothing but the timing | about 40% of health |

The last row follows from the agreed numbers. A roll counts as 8 blocks a second slower, so the fastest fall lands as 32. A dwarf that comes back at a camp on an island has full health and survives it once. A bed or a hearth is slept at wherever it stands, so a camp on an island is allowed.

### D. The ocean

**D1. Breath or breathing.** Decided so far: a dwarf has a breath, and an empty breath harms. Default for the rest: water is never breathed. Air comes from places and things, so a dry room is a home because it holds air.

**D2. Where air comes from below the surface.** Default, in order of work: dry rooms the dwarf builds; an air supply, which is a gadget; natural pockets such as domes in sea caves and vents on the floor. The natural ones lie where the landscape calls for them and are never promised, as with water. A block gives air through its own capability (Q28).

**D3. The length of a breath.** Agreed (R4): about a minute at an easy stroke. body-danger-failure gives half a minute at the hard stroke (their D15).

| Stroke | Speed | A breath lasts | Reach on one breath, there and back |
| --- | --- | --- | --- |
| Easy | 3.5 blocks per second | about 60 seconds | about 105 blocks down |
| Hard | 5.5 blocks per second | about 30 seconds | about 80 blocks down |

The shelf at -50 is 14 seconds away at the easy stroke, which leaves half a minute to look around. The floor at -300 is out of reach of both. The easy stroke reaches deeper, and the hard stroke only gets there sooner. A tired dwarf swims only at the easy stroke. Swimming costs next to nothing in thirst and hunger.
The still sea has no current. Where water flows it carries a swimmer along (K6).

**D4. Seeing in the deep.** The same answer as underground (E1).

### E. Underground

**E1. What sight is made of.** Agreed (R5): the glow of the place, glowing blocks a dwarf places, and a lamp gadget that glows around its bearer. The dark never hurts and never decides what lives there.

**E2. The lamp.** Default: a gadget declares a glow, a color and a reach of up to 15 blocks. The client adds it as a moving source to the glow it already computes. Elixir never reads it. It burns no fuel, since only a hearth or furnace does. A dwarf that fails drops it, and the glowing blocks it placed are the way back.

**E3. Routes that read.** Default: denser glow at the mouths of passages, ramps and ways up, as a setting of rooms.

**E4. Far caverns.** The view ends 120 to 170 blocks away until step 3 keeps large caverns in distant tiles.

**E5. Lava on the way.** Decided (K7): flowing lava that water touches becomes stone, so lava can be crossed. A dwarf carries no water source, so the water comes by a channel from a lake in a hall, by pipes, or not at all, and then the dwarf bridges with blocks it places. No route into a near part crosses lava (A2).

### F. Food and water on the way

**F1. What a journey costs.** Decided, with body-danger-failure's numbers (their D2.4). A need holds 20 points and a dwarf is tired at 6. Each row starts from a full thirst with no drink on the way.

| Way of going | Until thirst makes a dwarf tired |
| --- | --- |
| Walk | 17 minutes, about 5,000 blocks |
| Run | 2 minutes, about 1,230 blocks |
| Ride | 17 minutes, about 18,000 blocks at 18 blocks per second |
| Glide, reel, a slow fall | 17 minutes |
| A scramble of 100 blocks of height | 2 points of thirst, besides its time |
| Stairs and half blocks, walked | nothing but time |

Hunger makes a running dwarf tired after about 2,460 blocks without food, so thirst always bites first.
What follows:

- **A walk carries four times as far as a run on the same thirst.** A biome family is 1,200 to 1,800 blocks across. A dwarf that runs across one without a drink arrives tired.
- **Run from water to water, walk where there is none, ride across dry country.**
- **The free ways are the ways home**: a glide, a ride, a reel, a slow fall. None of them changes when a dwarf is tired.
- **A full skin is a leg.** Each skin drunk on the way gives the same again: another 1,230 blocks of running or 17 minutes of anything else. The pack is large, so the limit is the making of skins and not the room.
- **A sleep costs the body nothing.** A night slept through leaves hunger and thirst as they were.

**F2. Food in every realm.** Decided (L3): every realm has a food that needs no kill. Below ground it comes from plants of the underworld's own (W5).

**F3. Thirst is the rule of dry country.**
As air is the rule of the ocean, thirst is the rule of the Red Desert, the Salt Basins and the deep rock. Nothing promises a drink there, so an oasis or a lake in a hall is a place worth finding and worth marking. The desert holds the most remains, so the richest country is the one to prepare for. Thirst never kills. It leaves a dwarf tired and at a quarter of its health, in country where one fall or one creature then ends the journey.

**F4. Drinking the sea.** Decided: any water quenches thirst.

**F5. Where drinkable water lies.** Agreed (R6, R14): nothing is promised.

| Place | Where water lies | What it takes |
| --- | --- | --- |
| Surface, wet country | In rivers, lakes and ponds. | The Surface work |
| Surface, dry country | In oases, each shown from afar by its green. In puddles after rain, until they dry. Long stretches have none. | The Surface work; changing-world's puddles |
| Underworld | In a lake or a seep in some halls, as rare as an oasis. | Generator work that lets water into chosen halls. The sea stays out. |
| Ocean | Everywhere. | Nothing |
| Skies | On islands that show water. | changing-world: shown water becomes the liquid, with the drink capability on pond and brook as the first step |

What the answers do to the journeys:

- No route has water by promise, not even a route into a near part. A visit is as long as the dwarf's thirst and its skins.
- A home far from water gets it by a channel, a rain catcher, or a pump with pipes and tanks.
- Water is the most useful thing the map remembers: it shows as its own color on every sheet.
- The thirst slice needs inland water on the Surface to be playable anywhere but on the coast. That generator work still has no owner.

### G. The start

**G1. Where a world starts.** Agreed (R13): wherever it falls. As today, the first dry and clear spot near the origin is taken. Nothing looks at the biome or at water.
What that means for a new dwarf: it may stand in a desert far from the first drink. It has 17 minutes at a walk, about 5,000 blocks, before thirst makes it tired, and a run cuts that to 1,230. The sea is drinkable, rain leaves puddles, and thirst never kills. The map is there from the first step, and water shows on it once the dwarf has been near.
The earlier rules of this study are withdrawn: water near the start, a second biome family near it, a rise with a view, and a `start` preference on a biome.

**G2. Starts in other games.** Default: a small `Start` declaration that names a realm lets another game start in the underworld. The Wyram game keeps today's rule.

### H. The screen

This is the one section for the whole screen while a dwarf plays. body-danger-failure owns what the bars mean, and collect-carry-make owns the hot bar. Both point here for where a component stands and when it shows. The pack screen and the menus stay with their owners.

**H1. Hannah's words.** Typed under R11 on 2026-12-26:

> The camp, but shown as a horizontal bar on the top
>
> I want a clean hud like in GTA VI that is dynamic:
>
> - held item on the bottom left, hot bar above. In the configs the player might make it (independently the hot bar and the selected item) dynamic: ie just shows when the item changes
> - Map on the bottom right with the biome name above. The dynamic version is showing only when the biome changes
> - Compass on the top of the screen. Dynamic version is showing when the map shows
> - Health, thirst and hunger bars: top left. Dynamic shows each when low
>
> `Dynamic` is a presentation setting per hud component
>
> Cordinates, FPS and such will be reserved for a F3 debug screen (the information there must be configurable too)

**H2. The layout.** Decided.

| Component | Where | With Dynamic on, it shows | Its content belongs to |
| --- | --- | --- | --- |
| Compass | a horizontal bar at the top | when the map shows | this study (H4) |
| Health, thirst and hunger | bars at the top left | each one when it is low | body-danger-failure |
| Hot bar | vertical, centered along the left edge | when the item changes | collect-carry-make |
| Map | bottom right | when the biome changes | this study (H5, H7) |
| Biome's name | above the map | with the map | this study (H5) |

Called by a key, and never part of the layout:

| Screen | Key | What it is |
| --- | --- | --- |
| Large map | its own key | The whole map, where marks are set and read and the sheets are turned (H6). |
| Debug screen | F3 | Coordinates, the frame rate and the like, with content the player configures (H8). |

The survival first pass revises R11. The hot bar is a vertical carousel. The selected shortcut sits at the center of the left edge with four shortcuts above and four below. In Dynamic mode the selected shortcut fades in first. The others expand in pairs from nearest to farthest. They collapse back toward the selection before it fades out. A change of selection during the animation immediately updates the center and its neighbors. The selected item appears in the dwarf's main hand, left or right as the player chooses. It has no HUD component or Dynamic setting. In first person an empty hand is invisible.

**H3. Dynamic.** Decided: "a presentation setting per hud component". Decided (X2): every component shows all the time at first, and Dynamic is something a player turns on.

- Always shows the component whenever it applies. Hidden suppresses it. Creative hides survival bars in every setting. With Dynamic selected, the trigger in the table makes it fade in, then expand. To leave, it collapses first, then fades out.
- The setting is kept on the client with the player's other settings, as "Show coordinates" is today. No rule reads it, and Elixir never knows it.
- A hidden bar that appears when it is low is the clue that the hazard rule asks for. Nothing else has to warn.
- Earlier answers it replaces: "health shows only when it matters" is now the Dynamic setting of the health bar, off at first.

Defaults, not asked: one setting for each bar; about three seconds on the screen after a trigger; the gadget slots get a setting of their own.

**H4. The compass.** Decided (R11): a horizontal bar at the top of the screen that points to the camp. It needs no gadget (R8).
Default for the bar: the four directions slide along it as the dwarf turns. The camp is one mark on it. When the camp lies behind the dwarf, the mark rests at the nearer end of the bar. Until a camp is set, the mark stands for the place where the world started.
What the bar does not show: a dwarf's own marks, a mount that waits, the place of a failure. Those are on the map, and only where the dwarf marked them (R10). This answers life and body-danger-failure, which left both to this study.
magic proposes that a worn seeker adds its direction as a second mark. Default: yes, a worn gadget may add one mark while it is worn.

**H5. The small map.** Decided (R11, R12): at the bottom right, with the biome's name above it.
It shows the sheet of the realm the dwarf is in (H7), around the dwarf, with the dwarf's place and facing. The camp and the dwarf's own marks show where they fall inside it.
Defaults, not asked: it turns with the dwarf, as in GTA, and shows about 64 blocks around.
The biome's name is the name its declaration gives, for the biome of the realm the dwarf is in. So it names a cavern biome below ground and an island biome in the skies. With Dynamic on, the map and the name appear when that biome changes. Default: a change counts once the dwarf is 8 blocks inside the new biome, so a border does not flicker.

**H6. The large map.** Decided (X3): it opens on a key as a screen of its own. Marks are set and read there, and the sheets of the realms are turned there.

- It opens on the sheet of the realm the dwarf is in.
- The camp shows by itself. A dwarf sets a named mark at the place where it stands, with nothing made, and removes it there too (R10).
- No place gets a mark by itself, whatever was found there.
- Defaults, not asked: north is up, the world goes on behind it, and the key is M.

**H7. What a map draws.** Agreed (R9): a sheet per realm.

| Sheet | What it draws |
| --- | --- |
| Surface | The land and the top of the sea, without the islands over them. |
| Skies | The islands from above. Open air stays blank. |
| Ocean | The sea floor, shaded by depth. |
| Underworld | The floors of the halls and passages the dwarf has walked, at its own depth. |

Taken from Minecraft whole: each block has a color, and height shades it. The map fills in around the dwarf as it moves. It never shows creatures. A place stays on the map as it was when the dwarf was last near. Nothing changes while a place is away (X1), so the map stays true.
Defaults, not asked, where this world forces a difference:

- **Rock hides things.** Below ground the map draws only open space that connects to the dwarf through open space. A sealed cavern never shows until it is opened.
- **Thin things stay off.** A block declares its map color or none. With none, the block under it shows. The bones of a trail declare none, so a trail is found by the eye and not read off the map.
- **How far it fills.** The near distance, the land the client already holds around the dwarf. The eye sees farther than the map knows, so the silhouette stays the far lead and the map is memory.

**H8. The debug screen.** Decided: coordinates, the frame rate and the like are on a debug screen on F3, and what it shows can be configured. This changes R8: coordinates are no longer on the screen from the start. Today's "Show coordinates" setting moves there.
Default: the screen is a list of lines, and the player chooses which lines show. The first lines are coordinates, facing, realm and biome, frame rate, and hour and weather. A plugin can declare a line of its own. It opens in both ways to play, as collect-carry-make also reads it.

**H9. Not placed yet.** Hannah did not place breath, the gadget slots, armor, notices or a mount's health. Each has a default under "Open questions (not asked)".

**H10. How it is built.**
The client draws every component. It works out the direction to the camp, the biome and the picture of the map from what it already holds: it draws a map from above for rain and light today, and a sheet's picture comes from the same packed columns, in batches of tiles. Elixir sends only what changes: the camp, the marks, the values of the bars and the selected piece. Those go with the other messages, in batches, and the renderer never waits for them. Elixir keeps, for each character, which tiles are known and which marks are set, and saves them. No tile and no mark has a process.
As pieces of a game: a game plugin declares which components its screen has, and another game leaves some out or adds its own in the same places. The parts are generic: a bar is a value with a line for "low", a compass mark is a place or a direction, a sheet is a name with a band of heights and a way to read a column, and a debug line is a name with a value.

### I. After a failure

Decided, as in Minecraft: a dwarf that fails comes back with full health at its camp, the bed or hearth it slept at last. Everything it carried and wore lies where it failed. A pile rests, floats to the surface in water, vanishes after five minutes, and waits while its place is not running. The map, its marks and the compass are not things and stay.

**I1. What the world owes a dwarf that failed.** Default: the dwarf is never stranded and can always walk a route into a near part again. Its things may be out of reach. A ledge that needed the hook may keep the hook.

**I2. Each journey and its way back.**

| Journey | Where the things lie after a failure | The way back to them with nothing |
| --- | --- | --- |
| Rime Stairs | on the ridge, or at the foot of a fall from it | walk the stair again |
| A climb by glider | on the Surface, below the fall | on foot from a camp below. From a camp on the island: a way down from C5. |
| The Upfall | by its pool, below the island | the rising air lifts and lowers a body with nothing |
| Island to island | on the Surface, below the gap | on foot below |
| Flying mount | on the Surface, where the fall ended | on foot. Where the mount waits is life's to say. |
| The deep sea | afloat at the surface, above the place | a swim |
| The underworld | in the hall where the dwarf failed | along the glowing blocks placed on the way in |
| Dry country | where the dwarf fell | on the horse, or at a walk: the skins lie with the rest, and a run tires within about 1,230 blocks |

Four things follow.

- **Things fall or rise with the dwarf.** A failure in the skies ends on the Surface, and one in the deep ends at the surface of the sea. In both the things lie where a dwarf with nothing can go. The underworld is the realm that keeps them.
- **The camp decides the way back.** A camp at the foot of a crossing puts the dwarf beside what a fall leaves. A camp at the top puts it above its things.
- **Stored things are the spares.** A store at the foot of a crossing, or a mount's bags, holds a second glider, a second lamp, full skins and the gadgets that had no slot.
- **A dwarf's own mark is its memory.** Nothing on the screen shows where it failed. A mark set before a risky step does.

**I3. Things made again where they were lost.** Default: a glider can be made from what grows on islands and a lamp from what glows below ground. Otherwise one failure ends an expedition until the dwarf has gone home.

### J. Leads

**J1. The ladder of leads.**
Three ranges. Far: a silhouette or a sign in the sky, such as islands overhead or mist over a chasm. Middle: a trail that grows more frequent. Near: a diagnostic edge. Each way into a realm and each kind of find should have one at every range.
Water is a lead: green in dry country points to an oasis. Wind is a lead: bent trees point to the slopes that lift most often, and clouds, rain, grass and dust show the wind of the day.

**J2. One trail declaration.** Default: generalize the trail of sealed caverns: a block, a reach, where it shows (in rock, on the ground, on the sea floor) and the share of sites that get one.

**J3. The trail of bones.** Agreed (R7): the youngest remains only.
Default for its numbers: single bones stand on the ground within about 40 blocks of a buried find of the third generation, more frequent toward it, never in a line. Half of those finds get a trail.
Each bone is a generated block in a thin bone shape, not a dropped item. A hand can break it and collect what it drops. Bone never comes back, so a collected trail is gone.
Weather lays real layers of snow and sand. A layer may hide a low bone until the weather takes it away. It must never replace one.

**J4. Three ways to buried remains.**

| Way | What it finds | What it asks |
| --- | --- | --- |
| An exposed edge | remains of any generation that break the ground | the eye |
| The trail of bones | the youngest remains | the eye |
| The seeker (M9) | the nearest buried remains | a gadget slot, and magic in the place |

The seeker is magic's. It finds what the trail does not, at the price of a slot. How far it reaches decides how ordinary the past becomes, and that is magic's number.

**J5. Sound and an active sense.** Default: later. Sounds are made in code, so a lead by sound needs no file. Knocking on rock to hear a hollow is an ability for a later slice.

## Needs from other teams

| Team | What this study needs |
| --- | --- |
| body-danger-failure | What "low" is for each bar (H3). A bar for breath. Their numbers are taken as they stand (F1, D3). |
| collect-carry-make | What counts as "the item changes" for the hot bar (H3). A waterskin that is filled at water and is one drink. A glider that can be made from Surface materials and again on islands. A lamp and an air supply as gadgets. A saddle. Where notices show. |
| life | Where a horse and a flying mount live and how one is tamed. Where a flying mount waits when its rider fails in the air, since it cannot stop there. What a dead mount drops besides its saddle. A food in the near part of every realm. No creature rule may depend on light. |
| changing-world | The value of rising air, with island flanks feeding it. A wind of the day that reads from the ground. Shown water as the liquid on islands. Weather cover that never replaces a generated block such as a trail bone. |
| blocks-that-do-things | The drink and air capabilities. A vent block that feeds rising air. A map color on a block, or none. How water reaches lava when no source is carried. |
| engineering | The glider's frame materials, inside the range of B2. A built lift. Pipes that bring water to a home far from it. |
| building-and-habitation | Whether placed blocks need support, which decides towers and bridges to islands. Dry rooms under water as homes and camps. A store at the foot of a crossing. Where a mount is kept. |
| combat | What a fight does to a rider and to a dwarf on a glider. |
| magic | The Upfall, as a lift that is built into the world and feeds strong rising air. How far a seeker reaches. |

Not a team: step 3 of the living world supplies the mountains and the far caverns. Rivers, lakes and oases belong to the Surface work. The generator work for inland water and for lakes in halls has no owner.

## Prior art

**Minecraft.** Wings with rockets give free flight late and make roads, rails, horses and mountains pointless: the rocket is what breaks it, because a wing alone only loses height. Its one flying mount floats and hovers, but slowly. Light is a rule, so players carpet caves with torches, and a held torch gives no light. A breath lasts fifteen seconds, and a conduit gives water breathing for good, after which nobody builds for air. Things dropped at a death vanish after five minutes, but only where the world is loaded, and they float up in water. A map is a made thing that fills in as its holder walks, shows the highest block of each column, and is of no use under a roof of rock. A named banner puts a mark on it. A compass points to the place where the world began. Coordinates show on a debug screen on F3. These back B2, B4, E1, D3, I2 and H4 to H8.

**Grand Theft Auto.** Hannah names GTA VI as the look of the screen. What is written here is known from the earlier games: a small map in a corner that turns with the player, the whole map on a screen of its own, and parts of the screen that appear only when their value changes. These back H3, H5 and H6.

**The Legend of Zelda: Breath of the Wild and Tears of the Kingdom.** The glider turns every summit into a launch place. Its limit is stamina. Here the limits are the wind of the day, room and a slot. Rising air comes from fixed places that can be seen. Horses cannot climb, and many players stop using them because climbing and gliding do everything. The sky islands were judged thin: too far apart to move between without a built machine. The map lets a player add pins and stamps, and the later game has a sheet each for sky, surface and depths. These back B2, B9, B3, C4, H6 and H7.

**World of Warcraft.** Flying mounts that hover made the ground world something to skip. Its makers kept new lands closed to flying for long periods. A later form of flying, where height turns into speed and nothing stays still in the air, was received much better. This backs B4.

**Subnautica.** Air is the one resource of the sea, and bases and vehicles matter because they hold it. Food and water run down at a steady pace and can be switched off. There is no map, only beacons the player places, and the common complaint is getting lost in deep caves. These back D1, F1 and H6.

## Rounds

**Round 1 (R1 to R8): answered** on 2026-12-26.
**Round 2 (R9 to R14): answered** on 2026-12-26, with X2 and X3 from the coordinator's questions.
The answers are under Agreed. No round is open, and this study asks nothing more in this meeting.

## Open questions (not asked)

Each has a default that this study builds on until someone asks. It is asked when the feature is about to be built.

### The screen

| Question | Default | Waits for |
| --- | --- | --- |
| Does the small map turn with the dwarf? | It turns, as in GTA. The large map keeps north up. | the first build of the map (H5) |
| How much land does the small map show? | About 64 blocks around the dwarf. | the first build of the map |
| What does the compass point to before a camp is set? | The place where the world started. | the compass (H4) |
| May a worn gadget add a mark to the compass bar, as magic proposes for the seeker? | Yes, one mark, only while it is worn. | magic's first slice |
| Does the bar say that the camp lies above or below? | No. | a camp in another realm |
| Is Dynamic one setting for the three bars, or one each? | One each. | the bars |
| How long does a Dynamic component stay? | About three seconds after its trigger. | the first build of Dynamic |
| What is "low" for a bar? | From half, as body-danger-failure has it. | body-danger-failure |
| What counts as "the item changes"? | A new selection, or a new kind in the selected shortcut. A change of amount does not count. | collect-carry-make |
| When has the biome changed? | Once the dwarf is 8 blocks inside the new one. | the first build of the map |
| Where does breath show? | A fourth bar at the top left, only under water. | the breath slice |
| Where do the gadget slots show? | Beside the hot bar on the left, with a Dynamic setting of their own. | the first gadget |
| Where does armor show? | Only on the pack screen. | armor |
| Where do notices show, such as "room left"? | One line at the bottom middle that fades. | collect-carry-make's notices |
| Where does a mount's health show? | With the bars at the top left, while riding. | the first mount |
| Does the world go on behind the large map, and which key opens it? | It goes on. The key is M. | the large map (H6) |
| What does the F3 screen list at first, and is it open in progression play? | Coordinates, facing, realm and biome, frame rate, hour and weather, each line on or off. It opens in both ways to play. | the first build of F3 (H8) |
| How far does the map fill around the dwarf? | The near distance. | the map (H7) |
| Below ground, does the map draw only open space that connects to the dwarf? | Yes, so a sealed cavern stays hidden. | the underworld sheet |
| Does a block declare its map color, or none? | Yes. Thin things such as trail bones declare none. | blocks-that-do-things |
| Is there a limit to a dwarf's own marks? | No. | marks (H6) |

### Reach and travel

| Question | Default | Waits for |
| --- | --- | --- |
| Where does each near part end? | The first halls below a way down, the shelf to about -50, the lowest island layer. | life's first creatures; the first generated crossing |
| May a route into a near part need a gadget, a mount or a run? | Never (A2). | the first generated crossing |
| Does each way of travel keep one job (B1)? | Yes. | the glider and the first mount |
| What are the glider's numbers? | A glide of 3 to 5, starting at 4; 14 to 18 blocks per second; a climb of 2; a span of 5. | the glider slice, with engineering's frame |
| Where can a horse go, and how fast? | Open ground only, at about 18 blocks per second. | life's horse |
| What are the flying mount's numbers? | About 20 forward and 3 upward. | life's flying mount |
| How does a flying mount leave the ground? | Only from a height, so the horse keeps the plains. | life's flying mount |
| Where is a flying mount met? | Only in the skies. | life |
| Where does a flying mount wait when its rider fails in the air? | It lands on the nearest ground below. | life |
| What does a dead mount drop besides its saddle? | As in Minecraft, what its bags held. | life |
| Does level wind push a body or a glider? | No. | changing-world |
| Are climbable blocks and currents routes between realms? | Only where a dwarf builds them. No generated route counts on one. | blocks-that-do-things |

### The skies

| Question | Default | Waits for |
| --- | --- | --- |
| How high does the land rise, and what does it touch? | Ridges to about 600, the lowest island layer only (C2). | step 3 of the living world |
| How far apart do stairs lie? | About 3,000 blocks, as a population (C3). | step 3 of the living world |
| Do the small islands of a group stand within a hook's reach? | Yes, 20 to 28 blocks apart, as an extra (C4). | island generation |
| How far does the Upfall carry? | To the rim of its island. | magic's lift |
| Which ways lead down from an island? | The stair, the glider, deep water and the rolling landing. No slow fall near every island (C5). | the skies slice |

### Ocean and underground

| Question | Default | Waits for |
| --- | --- | --- |
| Is water ever breathed? | Never. Air comes from places and things (D1). | the breath slice |
| Is there natural air in the sea? | Vents and domes where the landscape calls for them, never promised (D2). | the breath slice |
| What are the lamp's numbers? | A reach of up to 15 blocks, and no fuel (E2). | the lamp |
| Is the glow denser at the mouths of passages? | Yes, as a setting of rooms (E3). | U1 |
| How rare is a lake in a hall? | About one group of rooms in four. | the generator work for underworld water |
| How does water reach lava when no source is carried? | By a channel or by pipes. A poured vessel, if blocks-that-do-things allows it. | blocks-that-do-things |

### Water and the start

| Question | Default | Waits for |
| --- | --- | --- |
| Who does the generator work for inland water and for lakes in halls? | The Surface work, before the thirst slice. | the coordinator |
| How is island water drunk? | Pond and brook carry the drink capability first. The liquid and the falls come later. | changing-world |
| Is there a `Start` declaration for other games? | One declaration that names a realm. The Wyram game keeps today's rule (G2). | a second plugin that needs it |

### Leads and failure

| Question | Default | Waits for |
| --- | --- | --- |
| Is there one trail declaration? | Yes: a block, a reach, where it shows and the share of sites (J2). | the trail of bones |
| What are the reach and the share of the trail of bones? | Within about 40 blocks; half of the buried youngest finds (J3). | the tuning of how rare remains are |
| Are there leads by sound, and knocking to hear a hollow? | Later (J5). | sound |
| Does anything point to the place of the last failure? | No, as in Minecraft. A dwarf's own mark does. | body-danger-failure's later content |
| May things be made again where they were lost? | Yes: a glider from what grows on islands, a lamp from what glows below ground (I3). | collect-carry-make's recipes |
