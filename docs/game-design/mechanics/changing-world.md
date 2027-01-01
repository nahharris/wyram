# The changing world

Status: Closed for this meeting. The Agreed section holds what Hannah decided. What is still open is listed at the end, each with a default, and is asked when the feature is about to be built.

This page covers what the world does on its own while someone plays: the clock, what runs near a character, growth, weather and what it writes, wind and moving air, shelter, a possible year, sound, and the look of water. Words follow the [glossary](../../../GLOSSARY.md). "Surface docs" means the unmerged Surface design docs and ADRs 0008 to 0012. Answers are quoted by their names in the record of decisions: Q1 to Q29, the rounds of 2026-12-26 (W1 to W13 are this team's), and X1 to X4. Decisions of other studies are quoted by their numbers as of the morning of 2026-12-26, with their titles, because those studies are being closed at the same time.

## What exists

- **Clock.** `apps/wyram_engine/lib/wyram/engine/sky.ex` holds the world's time in seconds. One hour lasts a minute, so a day lasts 24 minutes. The time is the only thing saved, in `time.json` beside a world that has edits. It moves only while the game runs. Nothing in `sky.ex` stops it while the pause menu is open. There is no count of days and no year. Nothing skips a night.
- **Near.** `apps/wyram_engine/lib/wyram/engine/chunk_stream.ex` loads a ball of 11 chunks, 176 blocks, around the player and keeps chunks up to 13 chunks away. `region.ex`: a region owns 4 by 4 chunk columns and unloads itself when it has no recent use, no unsaved edits and no pending liquids.
- **Work that is scheduled.** Only liquids. A region keeps places with a due time. `liquid_simulation.ex` ticks every 100 ms and handles at most 8 regions and 64 places per region. A region stays loaded until its liquids have settled, also after the player has left (`region.ex`, lines 9 and 183 to 186). There are no random ticks.
- **Growth.** None. Nothing grows, regrows, spreads or refills.
- **Fire.** None. Lava is a liquid and lights nothing.
- **Loose things.** None. Breaking a block yields nothing, and the engine has no item that lies in the world.
- **Water in the world.** The sea is the only liquid water the generator makes. The underworld is kept dry. The ponds, brooks and falls of islands are `Blocks.Brook` and `Blocks.Mist`, which are no liquids: `docs/world-generation.md` ("Islands") refuses a waterfall made of a liquid, because it would flood the land below. Nobody can swim in them. No source of a liquid is ever created by the world.
- **Weather.** `apps/wyram_engine/lib/wyram/engine/weather.ex` is a function of seed and time. Time is cut into spells of 240 seconds, and each takes 60 seconds to become the next. The draw of a spell takes the seed, the spell and a name, never a place. So the whole world shares one draw, and a biome only decides what that draw means there. `verification/lean/Weather.lean` proves the blend.
- **What a plugin writes.** `apps/wyram_plugin_api/lib/wyram/world_gen/weather.ex` has four shares from 0 to 1: `clouds`, `rain`, `storms`, `fog`. Its text says "Weather never changes the terrain". `air.ex` has `haze` and `color`. `clouds.ex` has the three cloud heights. A biome also has `temperature` and `humidity` in `climate` (`biome.ex`), used only to choose where the biome lies.
- **Delivery.** `apps/wyram_engine/lib/wyram/engine/client_port.ex` asks `Sky.at/1` once a second for the place of the player and sends one `sky` packet. The whole view therefore has one weather.
- **Picture.** `native/crates/wyram_client/src/sky.rs` turns hour and weather into the colors of light and sky. `clouds.rs` draws three cloud heights. `rain.wgsl` moves 6,000 drops and 1,500 splashes in a box of 36 blocks, and uses the map from above so that rain stays out of caves and houses. Wet ground is darker. In a storm a bolt may flash every 8 seconds. The client alone decides it, and it strikes nothing.
- **Look of water.** `fog.wgsl` has `WATER_RANGE = 24.0` for every water. The color comes from the average color of the liquid's texture. `docs/lighting.md` says the water map "holds a color for every place, so water may look different from place to place". No biome feeds it yet.
- **Wind.** None. No value, no bending plant, no push.
- **Shelter.** Only the client's map from above knows what is under a roof, and only for rain and light. The engine has no such answer.
- **Sound.** None. No crate in `native/` plays audio, no sound file ships, and the plugin API has no sound declaration. Textures are declared in code (`block/texture.ex`, `block/drawing.ex`), and no image file ships either. The client also runs in a browser, so audio must work there too.
- **Controls.** The pause menu lets three hours pass or pins one weather. The control socket does the same.

## Settled before this study

Hannah's answers to this team's own questions are in the Agreed section.

| Constraint | Source |
| --- | --- |
| Everything that depends on ticks happens only where the world runs. Nothing catches up for a place that was away, and a sleep moves none of it. | Hannah, X1 |
| A sleep moves the clock and the weather and nothing else. Hunger, thirst and health stay as they were. | Hannah, X4 |
| A dwarf may sleep at any time, at a bed or a hearth, wherever it stands. A sleep by day jumps to the next morning. | Hannah, B4, H1, H9 |
| Hunger and thirst exist. Warmth is not a need for now. This team designs how food grows back. | Hannah, Round 0 |
| One human player per world. A glider and mounts will exist, flying creatures among them. | Hannah, Round 0 |
| Rock, sediment and bone never come back once taken. Living things regrow only from a living part that was left or planted. No deposit refills on a timer. This holds for the ground, and not for what the sky lays (W8) or for stone made where lava meets water (K7). | Hannah, Meeting 1, C5, K7 |
| Nothing made wears out. Creative play waives every cost, and also harm, hunger and thirst. | Hannah, Meeting 1 |
| When Hannah chooses the Minecraft behaviour, it is taken whole. Only a project rule can force a difference, and then it is said plainly. | Hannah, Correction: dropped items |
| A hungry or thirsty dwarf is tired and cannot run. Only dwarves have needs at first. | Hannah, Meeting 2 |
| Every hazard gives a clue before contact, a moment to retreat and a way out that needs no tool. For a creature that chases, the way out may be a gadget. Hazards of the land and the weather keep the whole rule. | Hannah, Meeting 2, round 2; point 31 |
| Slices of the body: health first, thirst second, hunger third with the first food, breath fourth. | Hannah, Meeting 2 |
| Nothing kept gets worse. Nothing spoils or withers. The one exception: a hearth or furnace burns fuel. | Hannah, Q2 |
| A dwarf never carries a water source. Water at home comes from building beside water, a channel, a rain catcher, a pump, or a vessel filled by hand. A pump moves counted water through pipes into tanks. | Hannah, Q3, E10 |
| Any water quenches thirst, the sea too. | Hannah, Q4 |
| Effort costs per action, as in Minecraft. Gliding and a slow fall in rising air are free. | Hannah, Q8 and Q9 |
| Time empties both needs: thirst in about 24 minutes, hunger in about 48. Actions cost on top, a fifth of Minecraft's, so a full hunger carries a running dwarf about 4,000 blocks. | Hannah, B1 to B3 |
| A dropped item is a pile that its region holds as data. It vanishes after five minutes, counted only where the world runs, as in Minecraft. | Hannah, Q14 and Q15 |
| Every shaped block is declared as its own block. A piece holds a whole number of parts, eight to a full block. A thin cover is a layer one part thick, and layers of one block stack by parts. | Hannah, Q22, Q23; Meeting 1, round 2 |
| A block that loses its support breaks and drops its item. A drop may be by chance. | Hannah, Q25, C4 |
| A soft bed is its own capability: how deep a body sinks, how thick it is, how fast it yields. | Hannah, Q26 |
| Use, breaking and placing are abilities that any creature can have. In the Wyram game only dwarves break and place at first. Machine components break and place too. | Hannah, Q27, H7, E3 |
| Each effect a block gives a body (harm, drink, air) is its own block capability. | Hannah, Q28 |
| Fire spreads and burns blocks, as in Minecraft. Lava lights what burns beside it. A fire waits with its place. | Hannah, Q29, K2, K1 |
| A body that touched fire burns on for 8 seconds unless water or rain puts it out. | Hannah, B5 |
| The right button drinks from aimed water when the selected shortcut is empty or greyed. | Hannah, H4 |
| Stairs and slabs are walked up without a jump. | Hannah, K4 |
| Each kind of creature names the hours its members are out. Every realm has at least one food that needs no kill. | Hannah, L11, L3 |
| The windward side of any floating island makes rising air, so nothing in the skies is beyond a glider. A flying mount soars and climbs slowly anywhere. | Hannah, R2, R3 |
| No drinkable water is promised anywhere. It lies only where the landscape calls for it. The start is wherever it falls, also far from water. Some halls of the underworld hold a lake or a seep, as rare as an oasis. | Hannah, R6, R13, R14 |
| The screen has a compass bar at the top that points to the camp, and a map at the bottom right with the biome's name. reaching-the-realms writes the one section for the whole screen. | Hannah, R11, X2, X3 |
| The first machine is the mill: a water wheel and a millstone. | Hannah, E12 |
| Magic finds water and food and holds water in place. A lift block carries tens of blocks. | Hannah, M6, M8 |
| The decline does not go on during play and is never simulated. Nothing shrinks or dies while the player watches. Ash belongs to a volcanic biome. | Glossary "Decline"; `world-vision.md`; Round 0 |
| No rule depends on light. | `docs/lighting.md`; restated with W5 |
| Weather travels through a region. Local temperature, moisture, exposure and available material decide what a front brings. A player can see it coming, follow it and find shelter behind a ridge. | ADR 0009 (Surface docs) |
| Weather is composed from wind, precipitation, airborne material, visibility, cloud cover and electrical activity. Magic storms wait. | `surface-biomes.md` "Weather in motion" |
| Prevailing winds, exposure and rain shadows shape both the lasting vegetation and today's weather. | Same |
| Seasonal simulation waits. | Same; `surface-atlas.md` "Traces of seasons" |
| A gust is read first in exposed tips, then grass, then the sheltered bank. Drips have no liquid volume. A wet mark dries with the weather. | `woodland-details.md` "Motion, weather and magic" |
| Ground is told apart by ear: gravel crunches, moss muffles, leaf litter rustles. | `surface-palettes.md`; `woodland.md` |
| Sound is one of the means of atmosphere. | `world-vision.md`; `roadmap.md` |
| Ordinary water is one material everywhere. Water color and turbidity by biome are planned. | `surface-palettes.md` "Water"; glossary "Turbidity" |
| Shapes and collectables are the same at every graphics setting. | ADR 0012 |
| Danger must be something a player can notice and prepare for. | `world-vision.md` |

Taken back by X1 and X4, and removed from this study: catch-up by arithmetic (Q24), the draw by chance for a place that was away (point 30), and a sleep that jumps growth, stations, hunger and thirst (Q6).

## Agreed

These decisions of this study are closed by Hannah's answers. Each is written out under its id below. "Against" marks an answer that went against this team's recommendation.

| Id | What is decided | Answer |
| --- | --- | --- |
| H1 | How far the world runs is a setting apart from how far it is shown, as in Minecraft. Far things can stand still in sight. | W1, against |
| H2 | One rule for everything that depends on ticks: it happens only where the world runs, it waits with its place, and a sleep does not move it. What follows the clock still follows the clock. | X1 |
| H3 | The clock stops while the pause menu is open. A sleep jumps to the next morning, at any time of day, and moves the clock and the weather only. | Q6, B4, X4 |
| I1 | Plants grow by random ticks, as in Minecraft, only where the world runs. | Point 30 in part, X1 |
| I2 | Nothing planted withers. | Q2 |
| I3 | Surface food plants grow only with nothing overhead. Food underground must be plants of its own. Only solid blocks count as overhead: leaves and glass let the sky through. | W5, against; W10 |
| I5 | Grass creeps onto bare earth beside it, as in Minecraft. Trees still need planting. | W4, against |
| I6 | No dwarf carries a source of water. | Q3 |
| I8 | No water is promised. Rain leaves puddles in hollows open to the sky that quench thirst and dry up after. | R6, W9 |
| A1 | Weather lays real layers of snow, ash or sand and takes them away again. Such a layer is a block like any other and gives its material, so snow, ash and sand never run out where weather lays them. A rain catcher is one of the ways to have water at home. | W3, against; W8, against; Q3 |
| B2 | Each front brings its own wind direction. Most fronts come from within a quarter turn of the region's usual side. Some wind always blows. | W6, against; W11; W12 |
| B7 | A lightning bolt lights what burns where it lands, as in Minecraft. Rain puts most such fires out. | W2 |
| C2, C3 | Rising air is one thing. Slopes that face the wind, the windward side of any floating island, a vent block and a magic lift feed it. A glider or wing rides weak air, and any body rises in strong air. Slope lift has no ceiling. | Q5, R2 |
| D1 | "Sheltered" means two plain tests for any place: something overhead, and something solid upwind within a few blocks. One meaning for every team. | W7 |
| F3 | The first sounds are made in code: a plugin declares small recipes of shaped noise and the client plays them. | W13 |
| G1 | The look of water never decides whether it can be drunk. The sea can be drunk. | Q4 |

## Decisions

Each decision has an id. A decision is marked "Decided" with its answer, or it is a proposal. What is still open is gathered in "Open questions (not asked)" at the end.

### H. What runs, and where

**H1. How far the world runs.** Decided (W1): it is a setting of its own, as in Minecraft, apart from how far land is shown. "Loaded terrain" in X1 is read as this distance.

- Inside it, everything that depends on ticks moves: growth, grass, fire, weather's cover and puddles, bolts, stations, machines, signals, the five minutes of a lying item.
- Beyond it, nothing of that moves, in sight or out of it. Land stays as it was. A home works only while a dwarf is within this distance of it.
- The distance is measured from the dwarf. Land that still sits in memory after the dwarf has left does not count.
- Today the engine keeps a region loaded until its liquids have settled. blocks-that-do-things D7 keeps that. Such a region does not count as running: only flow and falling go on there.
- A home and its garden run while their dwarf is within this distance, so at the proposed start of 176 blocks a dwarf at home keeps all of it running.
- This setting changes what happens, as it does in Minecraft. It is no graphics setting, so ADR 0012 does not speak about it.
- A team may name a tighter distance inside it, as life does for awake creatures.
- Proposal, not asked: the setting starts equal to what is shown, 176 blocks, so nothing in sight stands still until a player lowers it.

**H2. Two kinds of change.** Decided (X1).

| Kind | Members | Beyond the run distance | Over a sleep |
| --- | --- | --- | --- |
| Follows the clock | The hour, the sky, which weather and which wind a place has, the marks the client draws | Never runs. It is asked, for any place and any time. | Moves with the clock (X4) |
| Depends on ticks | Growth, creeping grass, fire, weather's cover, puddles, a rain catcher, bolts, stations, machines, signals, lying items, creatures | Waits as it was | Does not move |

What follows in this study:

- A plant grows only while a dwarf is within the run distance of it (I1).
- Cover and puddles stay as they were left. When a dwarf comes back, they move toward the weather of that moment, by ticks (A1).
- A rain catcher fills only while its place runs.
- No bolt lands in a place that does not run, and none lands during a sleep.
- So the weather a place has and the cover it shows can disagree for some minutes after a return or a sleep. X1 accepts that, and ticks set it right.

**H3. Which clock.** Decided (Q6, B4, X4).

- The clock is the world's own time. It moves only while the game runs and stops while the pause menu is open.
- A sleep jumps it to the next morning. A dwarf may sleep at any time, at a bed or a hearth, so a jump can be as long as a whole day.
- A sleep moves the clock and the weather and nothing else. Needs, health, plants, cover and fires are in the morning as they were.
- Work that follows: `sky.ex` does not stop in the pause menu today.

**H4. The menu's time and weather controls.** Proposal: both belong to creative play. In progression play the way to pass time is to sleep.

### I. Growth

collect-carry-make 20, life L23 and building-and-habitation D11 hand growing back to this team. blocks-that-do-things owns the mechanism of random ticks. This team owns what grows and how fast.

**I1. How a plant grows.** Decided (point 30 in part, X1): by random ticks, as in Minecraft, and only where the world runs. A plant that is away waits, and a sleep does not move it.

What this team asks of a growing block:

- Its stages are block states in a fixed order.
- Each step names the expected time to the next stage. The engine turns it into a chance per visit: the time between two visits divided by the expected time. A plugin writes hours and days, not chances, so plants keep their pace if the rate of visits changes.
- It names its ground by tag and its test of the sky (I3).

```elixir
%Grows{to: :ripe, about: {32, :hours}, on: [:soil], sky: :open}
```

- A plant at its last stage does nothing when visited.
- The rate is three picks in each cube of 16 for each of Minecraft's ticks, a world setting that blocks-that-do-things D6 names. A block is then visited about once every 68 seconds, which is about 21 visits in a day of 24 minutes.

**I2. Growth only goes forward.** Decided (Q2): nothing planted withers, and nothing spoils. A visit that finds a plant's needs unmet does nothing, and the plant waits. A food plant that a dwarf roofs over stops and loses nothing.

**I3. What growth asks for.** Decided (W5, W10): surface food plants grow only with nothing overhead, and food underground must be plants of its own. Only solid blocks count as overhead. Leaves and glass let the sky through, so a berry under a tree bears again and a glasshouse grows food. The rule that no rule depends on light stands.

- A block closes the sky unless it declares that it lets the sky through. Leaves, glass and lattices declare it.
- A growing block declares its test of the sky: `sky: :open` for nothing overhead that closes the sky, `sky: :covered` for something overhead that does, or no test.
- In the Wyram game every food plant of the surface declares `:open`. life names the plants (L23, L3).
- Weather's cover never lies in a place where a plant stands (A1), so it is never overhead.
- Later a step may read a fact to grow faster, never to grow at all: water within a few blocks, as Minecraft's watered farmland does, or rain that falls.

**I4. Pace.** A pace is a chance per visit. What a player meets is its expected time and its spread. Only time that a dwarf spends within the run distance of a plant counts (X1), as in Minecraft.

Starting numbers, at about 21 visits a day. They are the numbers this study had before X1, kept so that the sums of other studies still hold. Under X1 all of this time is time spent near the plant, so they are the first numbers to try shorter (open question 2).

| What grows | Steps | Chance per visit | Expected time near it | Four in five fall within |
| --- | --- | --- | --- | --- |
| A picked food plant bears again | 3 | 1 in 28 | about 4 days, 96 minutes | 1.5 to 7 days |
| A cut stool sends up rods | 3 | 1 in 28 | about 4 days | 1.5 to 7 days |
| A planted seedling becomes a tree | 5 | 1 in 42 | about 10 days, 4 hours | 5 to 16 days |
| Grass takes a bare place beside it (I5) | 1 | 1 in 10 | about half a day | |

- More steps make a time more even. One step with the same expected time would spread far wider.
- In Minecraft a watered crop ripens in about one to two and a half days of its clock, which is 24 to 48 minutes near it.
- How large a garden must be: plants = (hungers a dwarf uses in a day) x (expected days to bear again) / (pieces in one harvest x the share of a hunger that one piece fills).
- The numbers of the need are body-danger-failure's. In a day awake a dwarf uses half a hunger at rest or building, about one and two thirds in active play, and about four in constant running. A raw piece fills a quarter of a hunger and a cooked one half.
- If a harvest gives two pieces, a dwarf at rest needs four plants raw or two cooked. An active dwarf needs about thirteen raw or seven cooked. body-danger-failure works the same sum.
- A garden grows only while its dwarf is near, and the needs run wherever the dwarf is awake. A dwarf that spends half its time away needs twice the garden, and carries or stores what it picked. Nothing spoils (Q2).
- The answer to a harder need is a larger garden, never a shorter wait.
- Chance evens out with numbers. One plant may take a week. Eight plants give a harvest about every half day.
- A sleep grows nothing and costs nothing (X1, X4).
- A tired dwarf cannot run. What feeds a journey is how often the country offers food, which life and the generator set.

**I5. Grass spreads.** Decided (W4): as in Minecraft, grass creeps onto bare earth beside it. Trees and bushes still need planting.

- Taken from Minecraft: a block that creeps takes fitting bare ground next to it, also one place up and up to three down, by random ticks, only where the world runs.
- Any plugin block can declare it, with the ground it takes and its expected time:

```elixir
%Spreads{onto: [:earth], about: {12, :hours}, sky: :open}
```

- Two differences from Minecraft, each forced by a rule of the project. Minecraft tests light. Here the bare place must have open sky, the same test as I3, because no rule depends on light. So an earth floor under a roof stays earth, and a cave stays bare. In Minecraft grass under a block dies back to earth. Here it never turns back by itself, because nothing withers (Q2) and nothing dies while the player watches.
- A scar turns green only where a dwarf spends time (X1).
- Burned ground and dug ground turn green again from the grass beside them. A burned tree is gone until one is planted.

**I6. Springs.** Decided in part (Q3): no dwarf carries a source. Proposal: no spring block. A spring is a place: a source of ordinary water that the generator put where the landscape calls for water (R6). A source never runs out, and drinking or filling a vessel never takes one. A source that a dwarf builds over is gone. Rain never refills a pond.

**I7. Who changes blocks.** Creatures do it through the abilities of Q27, and in the Wyram game only dwarves at first (H7). Machine components do it too (E3). The world itself writes blocks in four ways: growth (I1), creeping grass (I5), fire, and weather (A1).

**I8. What counts as water.** Decided beside it: no water is promised (R6), the start may be far from water (R13), and rain leaves puddles that can be drunk (W9).

- For thirst, water is any block that carries the drink capability (Q28). The liquid water carries it, the sea included (Q4). A puddle carries it. The right button drinks from it when aimed (H4).
- Proposal: the picture blocks of an island's pond and brook carry the drink capability too. reaching-the-realms F5 holds the same position. The goal is that water that is shown is water.
- Only the liquid can be swum in, led into a channel, pumped or used by a wheel.
- Inland on the surface there is no standing water today. Rivers, lakes and oases come with the Surface work. Some halls of the underworld get a lake or a seep (R14).
- What the changing world adds in a dry place: puddles after rain, and a rain catcher. Both need rain to fall while a dwarf is near (X1).

### A. What weather writes

**A1. Weather and blocks.** Which weather a place has follows the clock: it is a function that any rule can ask, for any place and any time. What weather writes into blocks depends on ticks: it happens only where the world runs, and it stays as it was while a place is away or a dwarf sleeps (X1).

| What weather writes | Decided | What it is |
| --- | --- | --- |
| Fire, where a bolt lands on something that burns | W2 | B7 |
| Cover: layers of snow, ash or sand, laid and taken away | W3, W8 | A block like any other: saved, collected, and it gives its material |
| Puddles that can be drunk | W9 | A block of its own with the drink capability, saved |

What other rules do by reading the weather:

- A rain catcher fills while rain falls on it (Q3). It is a vessel with a counted amount.
- Rain puts out fire where it falls, as in Minecraft, and puts out a burning body (B5). blocks-that-do-things and body-danger-failure own those rules. This team supplies the fact: rain falls on this place now.
- A plant may grow faster while rain falls (I3, later).

What weather never writes:

- Rain floods nothing and refills nothing. The [Surface temperature decision](../../adr/0018-temperature-belongs-to-the-world.md) reopens freezing for exposed water. Which waters freeze and how they thaw remain open.
- Generated ground. Nothing erodes (A4).
- A tree. Weather fells none (A4).
- Anything a creature placed (Q2).

**How cover works.** Reworked for X1 and W8. The earlier proposal, a cover that is never saved and is set straight when a place loads, rested on catch-up and is withdrawn.

1. **An ordinary block.** A layer of cover is a thin cover of its material: snow, ash or sand, one part thick. Layers stack by parts, as blocks-that-do-things D21 has it. It is saved with its region like any block.
2. **Written by ticks.** Proposal: weather has a tick of its own. In each step it picks a few columns at random in the regions that run and looks at the highest block that stops what falls (D2). If the weather at that place and moment lays cover and the place above is free, it adds one part. If the weather has passed, it takes one part away. Minecraft lays snow the same way. blocks-that-do-things owns the mechanism.
3. **Away, nothing changes.** A field left under snow is under snow when the dwarf comes back, however long that took, and then goes by ticks. Land that missed a fall is bare, and fills by ticks if it still falls.
4. **Where it lies.** In an empty place above a full top, with nothing overhead that stops what falls (D1). It never replaces a block, so a plant, a torch or a bone of a trail keeps its place. Never where a body stands. Never on a liquid. Never where air rises strongly, so a vent or a lift is not stopped by it.
5. **Thin.** Weather lays at most three parts. A dwarf walks up it without a jump (K4). It never closes a door and never buries a plant.
6. **Pace.** Starting numbers: one part about every two to three minutes of steady fall, and the same to go once the weather has passed.
7. **Collected.** Decided (W8, asked with C5): a layer that weather laid gives its material, one thin cover for each part. Snow, ash and sand never run out where weather lays them. "Sediment never comes back" holds for the ground and not for what the sky lays.
8. **What weather takes away.** Only what weather laid. Proposal: a layer carries a state that says so. A thin cover that a dwarf placed carries none, and weather leaves it (Q2). A layer is saved, so leaving and coming back never brings a collected layer back.
9. **Which cover falls where.** B4: the temperature of the place turns rain into snow, and the biome names what its air carries. Ash falls only where a biome's air carries ash, which keeps it in volcanic country.
10. **Cost.** Each written part rebuilds part of a chunk's mesh and marks its region as changed, so the region is saved. Walking through a snowfall therefore adds to the save. The budget of the weather tick bounds both.

**How a puddle works.** Decided (W9): rain leaves thin puddles in hollows open to the sky that quench thirst and dry up after.

- A puddle is a block of its own, one part thick, with the drink capability. It is no liquid: it does not flow, nobody swims in it, and no channel or pump takes it.
- The weather tick lays it while rain falls into a hollow, and takes it away after the rain. A puddle that is left stays until a dwarf is near again.
- Proposal: a hollow is an empty place above a full top that the ground closes in on all four sides. The Surface work can shape such dips where puddles should stand.
- Proposal: whatever a dwarf may do at water for thirst, it may do at a puddle. So a vessel that fills by hand at water fills at a puddle too, and nothing is taken from the puddle. The vessel is collect-carry-make's (26).

**A2. Marks.** A mark is a picture that the client draws. Wet stone exists. Add, in this order: bent plants in gusts, drips after a shower, and flowers that open on plains after rain. The bloom matters most for tone. It is a mark of weather that shows life, not wear. Cover and puddles are blocks now and no marks.

**A3. How a mark remembers.** A mark is a function of the weather of the last minutes at that place. No saved state for marks.

**A4. Floods, erosion, falling trees.** Proposal: they stay history that the generator authors: old flood marks, windfalls, landslides. Weather never fells a tree and never wears land down. What happens to the rest of a tree when a dwarf cuts it follows Q25.

### B. Travelling weather

**B1. The model.** Proposal: weather is a function of seed, time and place. A field of weather drifts with the wind, and a front is a band in it. Only the time is saved, and nothing is simulated far from the dwarf. ADR 0009 decides that weather travels, and X1 says that which weather a place has follows the clock.

**B2. The wind.** Decided (W6, W11, W12).

- Each front brings its own wind direction, so different slopes lift on different days and a flier reads the sky before setting out.
- Most fronts come from within a quarter turn of the region's usual side. The seed fixes that side. Bent crowns, dunes and dry sides that the generator made follow it, so they point to the slopes that lift most often.
- Some wind always blows. A front only strengthens and turns it, so a flier always finds a slope that lifts and is never stranded.
- The wind is part of the weather function: a direction and a strength for every place, height and time. It changes smoothly, and across a front it turns.
- What follows: lift moves with the wind (C2). The calm side of a wall changes (D1). Rain falls on the side a front comes from (B5). A sail or a mill must turn to the wind or lose strength (engineering E15).
- How a flier reads it: clouds drift, rain slants, grass and crowns lean, snow blows off edges.

**B3. Speed and size.** Proposal: fronts move at about 6 blocks a second, between walking (5) and running (10). A dwarf can outrun rain or keep up with it. A front then crosses a Balanced family of 1,200 to 1,800 blocks in three to five minutes.

**B4. What the place supplies.** The biome already has `temperature` and `humidity`. Proposal: weather reads them at the place, so the same front brings rain to the forest and snow to the pass. A biome adds what the air can carry there (sand, ash, pollen) as a named ingredient with a look, and with the material of its cover if it settles (A1). These replace the four shares of `Weather`.

**B5. Exposure against shelter.** Two different things. Exposure is the scale of landscapes: a ridge takes the rain on the side a front comes from. The lasting dry sides that the generator made follow the usual side of the wind (B2), so builds never change the climate. Shelter is the scale of a dwarf (D1) and does count builds.

**B6. Seeing it come.** Today the view has one weather. Proposal: the once-a-second `sky` packet carries a coarse grid of weather around the eye, so clouds, rain curtains and fog differ across a valley. The wind and the places of bolts ride in it. No new message kind.

**B7. Lightning.** Decided (W2): a bolt lights what burns where it lands, as in Minecraft, and rain puts most such fires out.

- A bolt belongs to a storm cell, so the flash has a direction and thunder follows by distance.
- The engine decides where a bolt lands, not the client: on the highest block open to the sky, picked by the weather tick. The place rides in the `sky` packet, so the flash and the fire agree.
- A strike is a hit, one of the events a block reacts to. A block that burns reacts to it.
- Bolts land only where the world runs, and none lands during a sleep (X1).
- The hazard rule holds: a storm is seen and heard coming (B6), a bolt lands in the open, and rain puts out what burns in the open. A fire under a roof can live.
- A bolt lands on the highest block that stops what falls. So a body with something overhead is never struck.
- A made block that draws bolts to itself is for engineering to propose. Minecraft has one.
- Whether a bolt harms a creature it strikes is for body-danger-failure. In Minecraft it does.

**B8. Other realms.** Proposal: fronts belong to the surface and the ocean. The skies see them from above, as today, and feel their wind. The underworld has no fronts, no cover and no puddles. Its air is a matter of place: drafts, drips and mist.

### C. Weather and a body in motion

**C1. Grip, drift and cover.** Open. Proposal: weather never changes how a body moves, as in Minecraft. It may shorten sight. Cover is a firm thin layer underfoot. Slipperiness stays something a block has, never something the sky adds. Rising air is the one way weather moves a body.

**C2. Rising air.** Decided (Q5, R2): one air. Slopes that face the wind, the windward side of any floating island, a vent block and a magic lift feed it. A glider or wing rides weak air. Any body rises in strong air. Slope lift carries as high as the wind does.

What this team adds as the owner of the value:

- **No ceiling.** The wind blows at every height, from the ground to above the highest islands. So the air over a face that meets the wind rises all the way.
- **Slope lift is weak air.** Only an ability that rides it gains height: a glider, a wing, a flying mount. A walking or falling body feels nothing.
- **Where.** Over land that rises toward today's wind, and at the side of an island that today's wind meets. Both are read from the coarse shape of the generated terrain.
- **When.** It moves with every front and never stops, because some wind always blows (B2). The slopes that face the usual side lift most often.
- **How it shows.** Grass and crowns lean uphill, and mist, leaves and birds stream upward. The sound of the wind rises. A flier reads it before trusting it.

reaching-the-realms says where the generator shows lift most plainly and what the journeys through the skies are now (its B9).

**C3. One value for moving air.** This team owns the value. Air movement at a place is one value, a speed with a direction. Sources add into it:

- the wind of the weather (B2);
- lift where land or an island meets the wind (C2);
- a block that declares a feed in its own place, such as a vent (blocks-that-do-things D18, engineering E22);
- a working that lifts a column, tens of blocks high (M8).

The engine hands the value to every ability with the turn, as it hands the liquid. Below a strength that a body declares, only an ability that rides air uses it. Above it, air moves any body, as buoyancy does. engineering's sail reads the same value (E15).

Proposal for what a feeding block declares: a direction, a strength and how far the feed reaches. A vent, hot ground and a lift of magic use the same capability, and a working sets its numbers from the magic of its place. The names are placeholders.

```elixir
%Wyram.Capability.AirFeed{toward: :up, strength: 6.0, reach: 12}
```

Proposal for a column of strong air: nothing searches for bodies. A vent or a lift is one sparse record in its region (Q27). Each turn the value is asked at each body's place, in one batch per region: the wind function plus the records whose column covers the place.

Whether strong air moves a lying item is collect-carry-make 42.

Build the value with the glider. The wind itself is needed sooner, for cover and for shelter.

**C4. Sight.** Fog, whiteout and blowing sand shorten sight as a picture. Whether creatures see less in them is for life.

### D. Shelter

**D1. What shelter means.** Decided (W7): two plain tests for any place. Something overhead, and something solid upwind within a few blocks. One meaning for every team. No rooms are detected.

- **Overhead**, for shelter, means a block above that stops what falls. Rain, cover, puddles, bolts and the sound of rain read it.
- **Upwind** follows today's wind (B2). A place that was calm yesterday can be windy today. Bent plants and sounds read it.
- Growth and creeping grass ask a different thing of the sky: whether a block above closes it (I3, W10). The two tests differ only for see-through blocks.

**D2. How the engine answers it.** Proposal: each region keeps, for every column, the height of the highest block that stops what falls, and the height of the highest block that closes the sky. Both are derived from the blocks, kept current on every change and never saved. The client already has a map of the first. The test upwind is worked out when something asks, in one batch.

### E. A year

**E1. Does a year exist?** Open. The Surface docs settle that seasonal simulation waits. Proposal: no year, as in Minecraft. The day is the only cycle, and seasons are read in space: north and uphill are colder. Growth needs a clock, not a calendar. Yearly leaf fall and die-back are the nearest thing to the decline going on. Cover follows the weather of a place, never a time of year.

**E2. Where seasonal traits are recorded.** Proposal: in the design docs, as the atlas does. No field in the plugin API until something reads it.

### F. Sound

No other team owns sound. This team takes it.

**F1. Who decides that a sound plays.** Proposal: the client, from what it already has: snapshots of every creature, blocks and weather. There is no traffic, steps are never late, and every creature gets steps for free. It is the same split as light, and Minecraft does the same. Later events that the client cannot see for itself, such as a creature's call or a warning of harm, ride in the existing snapshot batch.

**F2. What a plugin writes.** Proposal: a plugin declares sound sets, and a block names one:

```elixir
sound_set :gravel, step: ..., land: ..., break: ..., place: ...
%Wyram.Capability.Sound{set: :gravel}
```

A block without one gets a plain default. Cover names a set, so fresh snow is heard underfoot. A creature's body, a turning shaft, a fire, a dropped item when it is picked up, what falls from the sky and what the wind carries name their own sets in the same way. It is a new capability, not a field of `Surface`, because break and place are not about touch.

**F3. Where a sound comes from.** Decided (W13): made in code. A plugin declares small recipes of shaped noise and the client plays them, so there are no files, licences or asset pipeline. Steps, rain, wind and thunder are all shaped noise, which recipes do well.

Proposal for a recipe: a source (noise or a tone), the band it is filtered to, how fast it rises and fades, and how much each playing may vary. A sound set names one recipe for each event, and a kind of creature names its sounds the same way. The names are placeholders.

```elixir
sound :crunch, source: :noise, band: {800, 4000}, rise_ms: 2, fade_ms: 90, vary: 0.2
sound_set :gravel, step: :crunch, land: :thud, break: :crack, place: :clack
```

**F4. The first sounds.** Steps and landings by the block underfoot, rain in the open and under a roof, wind on exposed and sheltered ground, thunder after the flash. One volume setting. Judged by a walk with closed eyes.

**F5. The sound of a place.** Muffling under water, an echo in caves and halls, rain heard from inside. Proposal: derive them from the same roof and depth facts that fog already uses.

**F6. Noise.** Whether creatures hear a dwarf is a rule, not a sound. Proposal: call it noise, leave it to life, and let it read the same sound set of a block.

**F7. Music.** Not in the inventory. Not designed here.

### G. Water

**G1. Where water gets its look.** Open. Proposal: on the biome, like air: a color and a turbidity that blend at borders, with one water block. The liquid keeps its base color and the biome tints it. Decided beside it (Q4): any water quenches thirst, so the look of water never decides whether it can be drunk.

**G2. Weather on water.** Rain could cloud a brook for a while, as a picture. Later, once G1 has been walked.

### Suggested first steps

1. Sound made in code: steps, landings, rain, wind and thunder on today's blocks and today's weather. It waits for nobody.
2. Water for the thirst slice: the drink capability on the liquid and on island ponds and brooks.
3. Growth with the hunger slice: one surface food plant that bears again by random ticks under open sky, and creeping grass. It needs block states and random ticks from blocks-that-do-things.
4. Wind as part of the weather function, bent plants, and the engine's answer for shelter.
5. Travelling fronts with a weather grid. Then the weather tick: snow by temperature, puddles in rain, and one airborne material.
6. Bolts with a place, and their fire, once fire exists.
7. Drips and bloom.
8. Moving air for the glider, when the glider exists.

## Needs from other teams

What this team waits for:

- **blocks-that-do-things:** block states and random ticks with their rate and budget (D1, D6). The layer that stacks by parts (D21), which cover uses. A tick for weather that picks columns, or its word that cover and puddles ride on random ticks. Fire, which a bolt lights.
- **body-danger-failure:** the drink capability, which puddles and island water carry (I8). Its numbers for the garden are in I4, and it says that a bolt can hurt a body.
- **life:** which food plants each realm has, with their test of the sky (L23, I3). Whether creatures hear (F6) and see less in fog (C4).
- **reaching-the-realms:** the journeys through the skies now that lift moves with each front and never stops (B9). Whether the screen shows the wind.
- **collect-carry-make:** what a picked plant leaves standing and how many pieces a harvest gives (20). The pieces that cover gives (its 46). The vessel that fills at water (26). Whether strong air moves a lying item (42).
- **engineering:** how a sail or a mill meets a wind that turns (E15).
- **Nobody yet:** the generator work for rivers, lakes and oases inland (I8).
- **building-and-habitation, magic, combat:** nothing to wait for.

What other teams asked of this one, with the answer:

| Asked by | Question | Answer |
| --- | --- | --- |
| collect-carry-make | The clock for growth and for station time | Ticks, only where the world runs (X1). The world's own time only names the hour (H3). |
| collect-carry-make | Whether anything collectable comes from the sky | Yes: snow, ash and sand, as cover (W8, A1). |
| blocks-that-do-things | How far the world runs | Its own setting (H1). |
| blocks-that-do-things | Whether the world sends signals such as a season | No (E1). Weather is read. What it writes is listed in A1. |
| blocks-that-do-things | When weather lays cover, how thick, and what a laid layer gives | A1: by ticks while it falls, at most three parts, one thin cover of its material for each part. |
| blocks-that-do-things | The rule of grass | As in Minecraft, under open sky, never dying back, only where the world runs (I5). |
| blocks-that-do-things, body-danger-failure | Whether rain falls at a place, for a fire or a burning body | Rain at the place now, and nothing overhead that stops it (D1). |
| life | How food plants grow back | By random ticks, in place, forward only, under the sky their kind asks for, only near a dwarf (I1 to I3). |
| life | Clock and weather as facts a territory can read | Yes, for any place and time (B1). |
| body-danger-failure | How fast food grows back | About four days near the plant, by chance. The garden's size answers the need (I4). |
| body-danger-failure | Where bolts land and whether a roof keeps them off | On the highest block that stops what falls, so a body under a roof is never struck (B7). |
| collect-carry-make | Whether a puddle fills a vessel | Default: yes, as any water does (A1). |
| blocks-that-do-things | Whether a puddle is a block or a liquid | A block with the drink capability, no liquid (A1). |
| blocks-that-do-things, building-and-habitation | Whether leaves and glass stop rain, cover and bolts | Default: yes, as in Minecraft, though they let the sky through to a plant (open question 11). |
| blocks-that-do-things | The capability of a vent | A direction, a strength and a reach (C3). |
| building-and-habitation | What cover lands on, and its greatest depth | An empty place above a full top that is open to what falls. Three parts (A1). |
| building-and-habitation | Whether the run distance covers a home with its garden | Yes, while the dwarf is at home (H1). |
| building-and-habitation | A piece that draws bolts | For engineering to propose (B7). |
| reaching-the-realms | Cover that never replaces a generated block | It lies only in an empty place (A1). |
| magic | Whether cover on a lift stops its column | No. Cover never lies where air rises strongly (A1). |
| life | How a plugin writes a sound recipe | The sketch in F3. |
| engineering | Wind as a readable value | Yes: a direction and a strength that turn with fronts and never fall still (B2, C3). |
| engineering | Whether water ever freezes or dries | A1 and E1 assumed continuous wheel operation. Review the effect of [exposed water freezing](../../adr/0018-temperature-belongs-to-the-world.md) on a working channel with hydrology. Drying remains excluded. |
| reaching-the-realms | Whether wind ever pushes a body or a glider | Level wind: open, default no (C1). Rising air: decided (C2). |
| reaching-the-realms | The value of rising air, and island water | C3, and I8. |
| building-and-habitation | The one definition of shelter | Decided: a roof overhead, and something solid upwind (D1). |
| building-and-habitation | Whether a garden can stand in a hall | Under glass, yes. Under a solid roof, only plants of the underworld (I3). |
| magic | How the engine finds bodies in a lift | It does not search. The value is asked at each body's place (C3). |
| magic | Dusk, rain and season as conditions a working can need | Dusk and rain are facts to read. A season does not exist under E1. |

## Prior art

Recalled from the published rules of these games and not looked up again. Check a number before using it for tuning.

- **Minecraft.** One weather for the whole world, so distant places change together. That is the problem ADR 0009 names. Crops, grass, fire and snow change by ticks only near a player, and a sleep moves only the clock and clears the rain. X1 takes the same single rule. A crop needs light, which passes through leaves and glass, and grows faster on watered ground (I3). How far the world runs is a setting apart from how far it is drawn (H1). Grass spreads to earth beside it where there is light, and dies back under a block (I5). Snow piles as real layers in cold biomes, laid by a pick of columns, and a shovel collects it (A1). Rain fills a cauldron and makes no puddle. Lightning starts fires and rain puts them out. Burned builds made many players switch fire spread off until lightning rods arrived (B7). Wings carry no wind and need rockets. Each block names a sound group (break, step, place, hit, fall) and the client picks the sound. Luanti does the same with a sound table per block. That pattern is F1 and F2.
- **Vintage Story.** Weather moves by region and a year changes temperature, growth and snow cover. It is the richest example and also the warning: the first winter is a known wall because food stops while hunger goes on, snow piling is a setting many turn off for speed, calm weather leaves windmill owners waiting, and cellars and greenhouses depend on room detection that fails without telling why. The warnings to carry: keep cover thin and its tick cheap (A1), and never let the wind fall still (B2).
- **Valheim.** Weather comes per biome, with a shared random wind that drives sailing. Headwind makes players wait or sail in zigzags, and it is a standing complaint. That speaks against a wind that carries a flier (C1). Shelter is a roof plus cover measured by rays, a simple test that works because the game shows it (D1).
- **Breath of the Wild.** Rain makes climbing slip. The player can only wait, and it is the game's best-known complaint. The sequel added gear against it. That speaks against rain that changes grip (C1). Its glider is loved because rising air comes from places that can be seen, and rain never touches gliding.

## Round 1 (answered)

Asked on 2026-12-26. Five of seven answers went against the recommendation.

| Question | Answer |
| --- | --- |
| W1, how far the world runs | Its own setting, as in Minecraft. Against. |
| W2, bolts | Bolts light fires, as in Minecraft. |
| W3, weather and real blocks | Cover comes and goes: real layers of snow, ash or sand. Against. |
| W4, plants taking new ground | Grass spreads, as in Minecraft. Against. |
| W5, where food plants grow | Open sky above. Against. |
| W6, how steady the wind is | It turns with fronts. Against. |
| W7, what "sheltered" means | Roof and windbreak. |

## Round 2 (answered)

Asked on 2026-12-26. One of six answers went against the recommendation.

| Question | Answer |
| --- | --- |
| W8, what digging cover gives (asked with C5) | Each layer gives its material. Against. |
| W9, puddles | Puddles to drink. |
| W10, what counts as overhead | Only solid blocks. Leaves and glass let the sky through. |
| W11, where fronts come from | Mostly one side. |
| W12, calm | Never still. |
| W13, where sounds come from | Made in code. |

## Open questions (not asked)

Each has a default that stands until Hannah is asked, and what it waits for.

| # | Question | Default | Waits for |
| --- | --- | --- | --- |
| 1 | Does weather change how a body moves: wind that carries a flier, cover that slows walking, rain that makes ground slick (C1)? | None of them, as in Minecraft. | Cover and the glider can be walked and flown. |
| 2 | How long does a food plant take to bear again, now that only time near it counts (I4)? | About four days near the plant, 96 minutes. A stool the same, a tree about ten. Minecraft's crop takes 24 to 48 minutes. | A first garden to play. |
| 3 | Do an island's pond and brook give drink as picture blocks, and do they become the liquid later (I8)? | Yes to both. The falls stay pictures until they get a new answer. | The thirst slice, then the Surface water work. |
| 4 | Where does water get its look (G1)? | From the biome, with one water block. | Water inland. |
| 5 | What does a place give a front (B4)? | Temperature, humidity and one named thing in the air, in place of today's four shares. | The step with travelling fronts. |
| 6 | Does a year exist (E1)? | No. | Someone proposing seasons. |
| 7 | Does weather take away a layer that a dwarf placed (A1)? | No. Only layers that weather laid, told apart by a state. This is this team's reading of Q2. | Cover is built. |
| 8 | How thick does weather lay cover, and how fast (A1)? | At most three parts. One part every two to three minutes. | Cover is built. |
| 9 | Must a region be saved when only weather wrote in it (A1)? | Yes, cover is a block like any other. It makes saves grow where a dwarf walks in weather. | Cover is built. |
| 10 | What is a hollow for a puddle, and does a vessel fill at one (A1)? | A place the ground closes in on four sides. A vessel fills there as at any water. | The thirst slice. |
| 11 | Do leaves and glass stop rain, cover and bolts, though they let the sky through for growth (D1)? | Yes, as in Minecraft. A dwarf stays dry under a tree. | The engine's answer for shelter. |
| 12 | Does a sleep clear the weather, as in Minecraft (H3)? | No. Weather follows the clock, so the dwarf wakes into the weather of that morning. This is this team's reading of X4. | Sleep is built. |
| 13 | Where does the run distance start, and how far can it be set (H1)? | It starts equal to what is shown, 176 blocks, and goes down to 64. | A settings screen. |
| 14 | Does grass need open sky to spread, and does it ever die back (I5)? | Open sky, and never. Both are this team's readings of rules of the project. | Grass is built. |
| 15 | Do food plants of the underworld ask for something overhead (I3)? | Yes, so they do not grow in a field. This is this team's reading of W5. | life names the plants. |
| 16 | How often does a bolt land near a dwarf (B7)? | Rarely: a few in a storm, within the run distance. | Fire exists. |
| 17 | How is a flier told the wind (B2)? | By the world only: clouds, rain, grass. Nothing on the screen. | The glider, and the screen section of reaching-the-realms. |
| 18 | How fast does slope lift carry a glider up (C2)? | A number to tune with the glider. It sets how many minutes a higher island costs. | The glider. |
| 19 | Do builds make slope lift (C2)? | No. Only generated terrain does. Vents and lifts are the made ways. | The glider. |
| 20 | Does hot ground feed rising air, and what does a feeding block declare (C3)? | Yes, weakly. A direction, a strength and a reach. | The glider. |
| 21 | Who decides that a sound plays, and what does a plugin declare (F1 to F3)? | The client decides. A block names a sound set through a new capability, and a set names recipes of a source, a band, a rise and a fade. | The first step of sound. |
| 22 | Are the menu's time and weather controls for creative play only (H4)? | Yes. | Sleep is built. |
