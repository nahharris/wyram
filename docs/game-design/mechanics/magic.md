# Magic

Status: Design study after two answered rounds. The Agreed section holds Hannah's decisions. Everything else is this study's reading or default, and the last section lists what is still open.

**Changed since, by the [combat session](decisions.md#combat-design-session-2026-12-26):** gear wears out (G10), and a piece can carry data and stacks with pieces whose data is equal (G11). Text below that says a piece carries no data is older, and the choices that rest on it can be looked at again.

This study covers magic as something a dwarf practises: spells, enchantment and persistent workings. Words follow the [glossary](../../../GLOSSARY.md). Items, health, needs and machines belong to other studies and are only named here.

## What exists

Nothing magical exists in code.

- **No magic map.** A biome reads six climate axes: temperature, humidity, continentalness, erosion, elevation and tectonics (`apps/wyram_plugin_api/lib/wyram/world_gen/biome.ex`, line 41). None of them is magic.
- **No spell, effect or enchantment.** The plugin API has no declaration for any of them (`docs/plugins.md`, `docs/plugin-framework-plan.md`).
- **The word "spell" is taken in code.** `apps/wyram_engine/lib/wyram/engine/weather.ex` calls a stretch of weather a spell. A code name for magic has to avoid the clash.
- **An ability only moves its creature.** The six callbacks of `apps/wyram_plugin_api/lib/wyram/ability.ex` ask about terrain and propose a motion. None of them changes a block, a liquid or another creature.
- **One thing already acts on every body in a space: a liquid.** The engine starts each step with the body's gravity, less what a liquid carries (`apps/wyram_plugin_api/lib/wyram/character/motion.ex`, `immersion.ex`, `apps/wyram_plugin_api/lib/wyram/capability/liquid.ex`). This is the closest existing shape to a magical effect.
- **Glow is a picture.** `:emissive` is a drawing mode in the `Material` capability (`apps/wyram_plugin_api/lib/wyram/capability/material.ex`), which is to be renamed `Look`. No rule reads it.
- **Blocks have six capabilities:** Material, Geometry, Collision, Liquid, Surface and Tags (`apps/wyram_plugin_api/lib/wyram/capability/`). None lets a block do something over time or to its surroundings.

In the unmerged Surface docs (`wyram-surface-biomes` checkout):

- The glossary defines **Magic** and **Lantern bark**.
- ADR 0008 gives magic its own geography.
- `surface-atlas.md` names one high-magic variant for each of the 20 families.
- `woodland.md` and `woodland-details.md` describe Lantern Bark, the one magical material studied so far.

## Settled before this study

| Constraint | Source |
| --- | --- |
| Magic is "the tendency of a place to sustain extraordinary things". Two valleys with the same climate can differ in it. | Surface glossary |
| Magic has its own geography, independent of climate. The land decides how it shows itself. Later mechanics can refer to the magic of a place even when its weather changes. | ADR 0008 (unmerged) |
| "Future uses of magic in play remain open." | `surface-biomes.md` |
| A magical material can keep its property when carried away. Lantern bark works on a distant low-magic porch. Planing it into boards spends it. Each such material must name what travels with a piece and what it needs in its new home. | `woodland.md`, `surface-palettes.md` |
| Lantern bark must not need a light source or a timer for each fissure. | `woodland-details.md` |
| Magic is one of four creation domains. It should grow in "new effects, affinities, control and persistent workings". It crosses into "enchanted structures, material processing, effects incorporated into machines". | `resources-and-creation.md` |
| Veilborn bone "holds or transforms magical influence". Petalhorn bone suits "magical lattices". These are tendencies. | `resources-and-creation.md` |
| The player can "develop a spell" and "cast new spells". Player projects drive progression. | `world-vision.md`, `resources-and-creation.md` |
| Each first slice of a domain shows one useful alternative or combination to its example. No framework is built in anticipation. | `resources-and-creation.md`, `roadmap.md` |
| A creature is a body plus abilities. Magic may give one creature fire breath and leave its cousin mundane. | ADR 0001, living-world design |
| Magic storms are parked. | Shared brief |
| Light is only presentation. No rule may depend on a light level. | Shared brief |
| Nothing decays, shrinks or dies as a process during play. | Glossary (Decline), `world-vision.md` |
| Cities and dwarf inhabitants are deferred. "Dark-magic practitioners living in the abyssal ocean" is a settlement direction to keep possible. | `world-vision.md`, living-world design |

Decided by Hannah in the meetings ([decisions](decisions.md)). Q numbers are those of the first question dialog. Letters with numbers are the teams' rounds. X1 to X4 are the coordinator's questions.

| Decision | What it means here |
| --- | --- |
| Hunger and thirst exist. Only dwarves have them at first. A hungry or thirsty dwarf is tired. (Round 0, Meeting 2) | Magic never eases them (M6). |
| One human player per world. Rules are written per character. (Round 0) | A working acts on every body in its space. No rule names the player. |
| Everything that depends on ticks happens only in loaded terrain, which is where the world runs. Nothing catches up. A sleep moves the clock and the weather and nothing else. What follows the clock still follows it: the sky, the hour, the weather of a place. (X1, X4, W1) | A working stores nothing and needs no tick. What a working fills, it fills only where the world runs. A magical plant regrows only there. A working that needs dusk still gets dusk by the clock. |
| A piece is a material in a form. Every shaped block is declared by hand as its own block. (Meeting 1, Q22) | A working is made of blocks that are each declared by hand. |
| A material states a few small numbers once, and each thing declared with that material reads them. (C2) | How much magic a material keeps is one of those numbers (D11). |
| Two equal pieces are always one kind with one count. A piece carries no data of its own. (C3) | No piece is marked or attuned. Each seeker is its own kind (D7). Enchantment is a kind, never a mark (D13). |
| A recipe appears when the dwarf first holds one of its ingredients. (C6) | A working's recipe appears when a dwarf first holds its magical material. |
| Every change of substance happens at a station. Each kind of station declares how it is worked, and a station may name plain tests of its place. Bone never comes back. Living things regrow on the living plant. Stone forms where lava meets water, and the cover that weather lays gives its material. (Meeting 1, C1, H10, K7, C5) | Magical processing is a station (D19). Bone for workings is finite. Magic makes no material. |
| Items lie in the world as in Minecraft. A dropped item is a pile that rests and vanishes after five minutes. A dwarf that fails drops everything. A hopper takes in items lying on it. (Correction, Q14, E4) | D23 says what a working does to a pile. A worn working drops with the rest. |
| Three gadget slots that take any gadget. The hook, a lamp and the shield are gadgets. A rider uses gadgets from the seat. (Q18, Q19, R5, F12, L12) | A worn working takes one of the three slots and competes with hook, glider, lamp, shield and air supply. It works from a mount. |
| Effort costs per action. Running a working of magic is free. Nothing kept gets worse except fuel, and a working holds no charge. (Q8, Q9, Q2) | D4. |
| An ability is "one thing a creature does or undergoes". A plugin names an action with a suggested key. (Q1, L4) | A cast is an ability, and its key is an action a plugin names. |
| No carried water source. No drinkable water is promised anywhere. Rain leaves puddles to drink. A pump moves counted water through pipes into tanks. (Q3, R6, W9, E10) | Finding and keeping water is what magic may do for thirst (D9). |
| Rising air is one thing that slopes, island flanks, a vent block and a magic lift all feed. A glider rides weak air and any body rises in strong air. No ceiling. Fronts turn the wind, and it is never still. (Q5, R2, W6, W12) | The skies do not need a lift. A lift is the air that never turns with the wind (D22). |
| Each effect a block gives a body has its own block capability, designed by its team. Every harm goes one path. (Q28, Q10) | There is no one effect contract (D5). Protection by magic is an ability on that path (D16). |
| Fire spreads and burns blocks. A fire waits with its place. Lava and lightning light fires, and rain puts most of them out. (Q29, K1, K2, W2) | D24. |
| "Sheltered" is two tests: something overhead, and something solid upwind. Only solid blocks count as overhead. Surface food plants grow only with nothing overhead. (W7, W10, W5) | A working may read the two tests. No working stands in for open sky (D9). |
| The compass is a bar at the top of the screen and points to the camp. The map is at the bottom right and shows a sheet per realm. A dwarf sets its own marks, and places it has found get none. Coordinates are on the F3 debug screen. (R8, R9, R10, R11, X3) | A seeker points at what the compass and the map do not show (D7). |
| Each biome lists its creatures and the seed places their home areas. Creatures always come back over time. Some materials come only from fighting a creature. A drop may be by chance. (L1, L2, F6, C4) | D25. |
| The way out from a creature that chases may be a gadget. Hazards of the land keep a way out without a tool. (point 31) | A lift is a hazard of the land (D16). |
| Machines run on a summed budget, as in the Create mod. Redstone wire is the signal: a strength of 0 to 15 that fades by one per block. Machines break and place blocks. A structure of blocks moves one whole place per step. (E1, E7, E3, E8) | D15. |
| Later, special carriers lead magic along a line of blocks. The map of magic stays fixed. (E5) | D12. |
| "Like Minecraft" means the Minecraft behaviour whole. | Hannah has not said that magic is like Minecraft's. |

## Agreed

From Hannah's answers.

This study's Round 1 (2026-12-25):

- **M1.** A working draws only on where it stands and what it is made of. The dwarf has no magic meter.
- **M2.** The magic of a place follows from the seed and the position. Nothing drains it, refills it or moves it.
- **M3.** A working does more where magic is higher, and never less than its material carries by itself.
- **M4.** The first slice ships one built working and one worn gadget. Against the recommendation of a built working first.
- **M5.** The kinds of magic are the land's four: keep, turn, seek and pass. A dwarf works only what a place shows first.
- **M6.** Magic finds water and food and holds water in place. It never makes food and never eases hunger, thirst or tiredness.
- **M7.** A magical gadget never moves its wearer through the air. Magic raises a body only where it is built into the world.
- **M8.** One lift block carries about 4 blocks at home and about 32 in the strongest magic. A tall rise is a shaft of several blocks.

This study's Round 2 (2026-12-26):

- **M9.** The first seeker points at the nearest buried remains, so bone is found without digging blind. Against the recommendation of water. The plan of a lift block and a worn seeker was stated in the question and not objected to.
- **M10.** A new spell is made from parts that combine. Blocks placed together each add one part, a kind, a reach or a trigger, so the same turning root can lift a column, a ring or only when switched.
- **M11.** Magical land looks magical, and a lift or a seeker shows the amount by how far it reaches. The screen adds nothing.
- **M12.** The materials that keep the most magic far from magical land come only from creatures of magical land. Against the recommendation of worn gadgets.
- **M13.** A line of carriers fades with length, as redstone does in Minecraft. About 250 blocks from the strongest place nothing is left.
- **M14.** A pass working never hands on a body. Every journey crosses the land, the sea or the air.

From other rounds:

- Running a working costs no hunger and no thirst (Q9), and a working holds no charge (Q2).
- A magic lift is one source of the one rising air (Q5).
- A cast is an ability (Q1).
- A rain catcher exists (Q3).
- Later, carriers lead magic along a line of blocks, and the map stays fixed (E5). Against this study's position.
- Redstone wire is the signal a working may read (E7).
- A material's numbers sit on the material (C2), and no piece carries data of its own (C3).
- Nothing that depends on ticks moves while its place is away (X1).

## Decisions

Decision numbers are kept, because other studies name them. Each says whether Hannah decided it or whether it is this study's default. Defaults are gathered in the last section.

### D1. Where the power of a working comes from

Decided (M1): the place and the material. The dwarf has no meter, learns no spell list and gains no levels. What a player has learned lives in their head and in what they built.

A worn working follows the same rule. Its place is where its wearer stands.

### D2. Whether the magic of a place can change

Decided (M2): it is fixed. Nothing is stored and nothing can get out of date. A carrier (D12) lets a working elsewhere draw on a place and leaves that place as it was. A parked magic storm could later add to the fixed value for a while without changing it.

### D3. What the place does to a working

Decided (M3): stronger with magic, and never less than the material carries.

The rule, in one line: the amount of a working is the largest of the magic of its place, the magic number of its material (D11), and the value of a line of carriers it touches (D12).

**A scale to compute with.** A placeholder, to be tuned by walking. The magic of a place runs from 0 to 8. A material's magic number runs from 0 to 3. The first lift carries 4 blocks for each unit, which gives the 4 and the 32 of M8.

### D4. What a working costs and what it stores

Settled by Q2 and Q9. A working runs for as long as it stands. It costs no hunger and no thirst, burns no fuel and holds no charge. It is a pure function of where it stands, what it is made of and the world's clock. It needs no bar on screen and no data on a piece.

A working can need a condition of the world. Such a condition is a test of the sky, the clock and the weather, and never of light: "open to the west at dusk after a clear day", not "lit". The two shelter tests (W7, W10) are such tests. They come from the same list of tests of a place that a station uses (H10), which building-and-habitation keeps.

### D5. Built and worn workings

Decided (M4): the first slice ships one of each. D7 says which two.

**A built working** is made of blocks that carry capabilities. After Q28 there is no one effect contract:

- Each effect a block gives a body is a capability of its own, designed by its team. The first is rising air, which changing-world owns and which a vent also feeds.
- What magic adds to a capability is one thing: its amount may be **fed by the magic of the place**, with the material's magic number as the floor. A capability that does not ask for this ignores magic.
- Magic designs a capability of its own only where no other team's covers the spell. The carrier of D12 is one.
- A plugin makes a new working by declaring blocks with these capabilities.

**A worn working** is a gadget. It takes one of the three gadget slots, so it competes with the hook, the glider, a lamp, the shield and an air supply. It grants its wearer an ability and works from a mount's seat. It reads the magic of the place where its wearer stands, with its material's number as the floor. It takes no room in the pack and drops when a dwarf fails. A tool made with a magical material is not a gadget. It sits in the hotbar (D13).

### D6. The affinities

Decided (M5): keep, turn, seek and pass, read off the 20 high-magic variants of the Surface atlas. This reading of the variants is mine:

| Verb | What the land does | Variants |
| --- | --- | --- |
| Keep | Holds something past its moment | Lantern Bark, Rainkeepers, Bell Cones, Sun Pockets, Mirror Marsh, Remembered Rivers, Moon Tides, the Deep Noon, the Second Sunset, Yesterday's Shade, Cloud Looms, the Night Wells |
| Turn | Reverses which way something falls or grows | The Upfall, the Returning Mist, the Inverted Orchard |
| Seek | Points at something hidden | Compass Briars, Ember Orchards |
| Pass | Hands something on to another place | The Borrowed Sky, the Late Light |

Flowers in Ice fits none of them cleanly. No variant makes something out of nothing.

"A dwarf works only what a place shows first" needs no lock and no quest. The material of an affinity grows or lies only where the land shows that affinity, so a dwarf who has not found an Upfall has no turning material. The recipe of a working appears when the dwarf first holds its material (C6). The four verbs are a starting set and can grow with the other realms.

### D7. The first two workings

Decided (M4, M9): one built and one worn, and the seeker points at buried remains. The pair of a lift and a seeker was stated in M9 and not objected to.

**The lift.** A block of a turning material from an Upfall place. It feeds strong rising air in the column above it: about 4 blocks on its material alone and about 32 in the strongest magic (M8). It proves that a working is built from blocks, that the place feeds it, that it acts on any creature and that it costs nothing. Its alternative ships with it: the same block in a mundane place, where it lifts far less.

**The seeker.** A gadget of a seeking material, such as compass briar. While it sits in a gadget slot it gives its wearer one ability: it points at the nearest buried remains within its reach.

- It is always on and costs nothing. It needs no key.
- Its reach follows D3, read where the wearer stands. To start walking with: about 64 blocks on its material alone and about 500 in the strongest magic. So it finds more in magical land, which is how it shows the magic of a place (M11).
- What it seeks is fixed by its kind, because a piece carries no data (C3). A later seeker of water is another kind.
- It never moves its wearer (M7) and never eases a need (M6).
- It needs no kill. Compass briar is a plant. A seeker that reaches far in mundane land wants a creature's material (D25).
- The youngest remains show a few bones on the surface, and the older ones are found by an exposed edge or by digging (R7). The seeker is for the older ones.
- Places a dwarf has found get no mark by themselves (R10). A dwarf that follows a seeker to remains sets its own mark there.
- The engine does not search blocks for it. The ability asks about once a second, in a batch, and gets a direction back. The answer comes from where the generator placed remains.

Not decided: how the seeker shows its direction, and which remains count once a dwarf has collected from them. Both are in the last section.

Why a seeker and not another gadget: of the four kinds, seek is the one that works on a moving body without moving it.

Later: a seeker of water, since no water is promised anywhere (R6). A built seeker, a sprig in a block that bends toward the same thing. Held water (D19). A lantern porch, which is a picture only.

### D8. Magic and the air

Decided (M7): a magical gadget never moves its wearer through the air. That rules out rising, hovering and a slow fall. Magic raises a body only where a working stands.

| Way | What it gives | What it needs |
| --- | --- | --- |
| Hook | A swing or a pull toward an anchor | A hook in a gadget slot and a block within 32 blocks |
| Glider | Distance, and height where air rises | A glider in a gadget slot |
| Flying mount | Open sky, climbing slowly anywhere (R3) | A tamed creature with a saddle (L5) |
| Lift | Height, in one place | A working built there, and the magic of the place |

A lift is a place and not a vehicle. It is the tower a glider starts from. It carries a horse as it carries a dwarf.

### D9. Magic and the needs of a body

Decided (M6): find and keep only. Magic finds water and food and holds water where it would run off. It never makes food and never eases hunger, thirst or tiredness. A working treats a tired body like any other.

What follows:

- **Magic makes no material.** No step duplicates a piece. Stone that forms where lava meets water (K7) and the cover that weather lays (C5) are the two things that never run out, and neither is magic's.
- **Rain.** A rain catcher exists (Q3), and rain leaves puddles to drink (W9). A working may later catch rain into a tank or a vessel, as Rainkeepers catch clouds. It fills only while it rains and only where the world runs (X1). It never makes a source.
- **Dry land.** No water is promised anywhere (R6), and a world can begin far from water (R13). A later seeker of water and a rain-catching working are how magic helps there.
- **Open sky.** Surface food plants grow only with nothing overhead (W5). No working stands in for open sky. That would be magic growing food by another door.
- **Breath.** No worn working ends the need to breathe (D21). A default, not asked.

### D10. How the magic of a place is read

Decided (M11): the land and the workings show it. Nothing on the screen states it.

- High-magic variants and their graded signs mark the land.
- A lift shows the amount by how high it carries, so carrying a lift block around is how a dwarf measures. A seeker shows it by how far it finds.
- A carrier shows the value of its line by its look, as a picture only.
- The biome's name appears briefly below the map on a biome change (H5). Whether a high-magic variant has a name of its own there is for the Surface study and reaching-the-realms. A name is not a number.

Other teams read the same value. A placed piece or a station may ask for the magic of its place, as one of the tests of a place (H10). A territory may ask for it, so the cousin with the extra ability lives where magic is strong (life L18). All of them get a fixed value for a position.

### D11. What magic reads from a material

C2 settles where these sit: on the material, stated once. Collect-carry-make 14 lists the numbers, each from 0 to 3, and one of them is magic.

- **One tag: the affinity.** It says which verb the material works, such as turning. A working or a recipe can ask for "any turning material" or for one named material.
- **One number: magic, from 0 to 3.** It says how much magic the material keeps away from the place it came from. It is the floor of D3. Even 3 stays well below a high-magic place, or the map stops mattering.

Decided (M12): the materials with the highest number come only from creatures of magical land. This study's default for the rest: ordinary materials have 0, magical plants 1, bone from remains at most 2, and a creature of magical land 3.

A block or a gadget declared with a material reads both the tag and the number. A magical material is a material of its own. Every cut keeps the property, and only a making changes the material: planing lantern bark gives oak boards. The player learns the property from the material's look and name.

Bone never comes back, so a working of Veilborn bone is a finite good. A magical plant material regrows on its living plant, where the world runs. Default: it regrows as the magical material only where magic is high. A mantle oak moved to a mundane valley grows ordinary bark.

### D12. Carriers of magic

Decided (E5, M13): later, special carriers lead magic along a line of blocks. The map stays fixed. A line fades with length, and about 250 blocks from the strongest place nothing is left.

What a carrier does, as this study reads the two decisions:

- **A carrier is a block of a passing material.** Petalhorn bone, which the docs name for "magical lattices", is this study's candidate. A carrier makes no magic and holds none.
- **Carriers that touch by a side form a line.** A line has no marked start. Each carrier shows the highest value that reaches it: the magic of the place of any carrier of its line, less what the line loses between the two.
- **The loss.** With the placeholder scale a line loses one unit every 32 carriers, so the strongest place, at 8, reaches 256 blocks. Nothing renews a line on the way, because nothing makes magic. A redstone repeater has no counterpart here.
- **A built working that touches a carrier may use the line's value.** Its amount is the largest of three: its place, its material and the line (D3). A line never lowers a working.
- **The place loses nothing.** Any number of lines may stand in one place, and any number of workings may touch one line.
- **A worn working never reads a line.** It reads where its wearer stands.

In the engine a line is data. Its values change only when a carrier is placed, broken or moved, because the map is fixed. Those events happen only where the world runs (X1). On such an event the regions walk the line once and store each carrier's value as a sparse record (Q27). Nothing ticks, and no carrier is a process.

A carrier of magic is not a machine component. It takes nothing from a machine's budget (E1) and is not a redstone wire. This study proposes that the capability is magic's, under Q28.

What a line is for: a strong lift at a home in mundane land near a magical valley. The other way to strong magic far from magical land is a creature's material (D25). A line reaches at most 256 blocks. A material reaches anywhere and gives at most 3 of 8.

### D13. Enchantment

Not asked. It follows from M1, C2 and C3.

Enchantment is material choice. An enchanted door is a door faced with lantern bark. An enchanted tool is a made thing in which one of the materials is a magical one, and that material adds at most one trait through its numbers. There is no table, no random roll and no cost in experience (M1). A mark on one piece is not possible (C3), so an enchanted thing is a kind of its own. Collect-carry-make and combat carry the rest.

### D14. How a spell is made

Decided (M10): from parts that combine. Blocks placed together each add one, so a dwarf builds spells that nobody listed.

The glossary gives "part" to an eighth of a block of material. So this study calls the three things a spell is made of its **elements**:

- **The kind** is the affinity: keep, turn, seek or pass. A block of a magical material gives it. Its material also gives the magic number.
- **The reach** is where the working acts: a column, a ring, a line.
- **The trigger** is when it acts: always, on use, or when switched by a signal (D15).

What follows:

- The lift of the first slice is a kind block alone. It has the plain reach of its kind, the column above it, and it is always on. Nothing more is built until a second built spell needs a reach or a trigger.
- Every block is declared by hand (Q22), and each effect is a capability (Q28). So the elements are declared blocks, and what they add up to is worked out when one of them is placed or broken. That is an event in loaded terrain, and the result is a sparse record. Nothing ticks.
- Named examples teach the elements, and the dwarf recombines them.

Which blocks give a reach or a trigger, and how they join the kind block, is in the last section.

### D15. Control and machines

With engineering and blocks-that-do-things.

- **The signal is redstone wire (E7).** A strength of 0 to 15 that fades by one per block, with levers, plates, repeaters and torches. Magic has no signal of its own.
- **A working reads it through its trigger.** A working with the "when switched" trigger is on while a signal reaches it. A working without that trigger ignores signals. A switched working keeps its state while its place is away (X1).
- **A working is no load and no drive on a machine's budget (E1).** Its power comes from its place and material only (M1). It never stalls a network.
- **A worker that causes an effect while driven** is engineering's and is a load. The vent is one. It feeds the same rising air as a lift.
- **A drive may take motion from what a working moves.** A wheel in a lift's rising air is a drive, and how much it adds to a budget is engineering's number.
- **Machines place, break and move blocks (E3, E8).** A machine may place or break a working or a carrier like any block. A working or a carrier that a structure moves counts as broken in one place and placed in the next.

### D16. The danger of magic

Not asked. Default: the danger is the effect itself. A lift drops whoever leaves it at the top, and a fall hurts from about 10 blocks. No corruption and nothing that spreads, since both would be a decline during play.

A lift is a hazard of the land, so it keeps the whole hazard rule (point 31). The clue is the drops and petals that rise in it. The moment to retreat is the slow start at its foot. The way out without a tool is down the same column, where rising air slows the fall.

Magic adds no second way to recover health. Protection is possible later as an ability on the one path of harm (Q10): a worn working that lowers one kind of harm.

Magical land has a danger that is not magic's: the creature that lives there (life L18), which may chase (L8).

### D17. The magic map in each realm

Not asked. Each realm already picks its biome from its own fields. Default: each realm also has its own magic, so a mundane wood can stand over a highly magical cavern. The other choice is one map through all realms, so that a magical valley marks the cavern below and the islands above. Who builds the map, at what scales, and how Elixir reads it in batches are facts for this study to look up.

### D18. How many workings a place sustains

Not asked. Default: no limit. A budget needs state for every region and should wait for a real problem.

### D19. Workings that change blocks and liquids

Later. Every change of substance happens at a station, each kind of station declares how it is worked (C1), and a station may name tests of its place (H10). So magical processing is a station whose test is the magic of its place. It works only where the world runs (X1). Whether it burns fuel is collect-carry-make's rule for stations.

Held water is a keeping working that holds a liquid in or out of an opening. Blocks-that-do-things D20 shows that a dry room under water can be built without magic, so held water is for openings with no block in them, such as a doorway of water.

### D20. Words

Proposed for the glossary. None is confirmed.

- **Working**: materials arranged so that the magic of a place does one thing. It lasts until it is taken apart or burns.
- **Spell**: the design of a working. A dwarf casts by setting off a working that waits.
- **Affinity**: the kind of thing a material's magic does: keep, turn, seek or pass.
- **Element**: one of the three things a spell is made of: its kind, its reach or its trigger. Hannah's answer M10 calls them parts, and the glossary uses "part" for an eighth of a block of material.
- **Carrier of magic**: a block that leads the magic of a place along a line. The docs' "magical lattice" is a line of them.
- **Lift** and **seeker**: the first two workings.

"Effect" is not proposed. After Q28 each effect is a capability with its own name.

### D21. Gates and water breathing

**Gates.** Decided (M14): a pass working never hands on a body. Every journey crosses the land, the sea or the air, so routes, mounts, gliders and lifts keep their worth. What pass does hand on is a sight or a sound, as the Borrowed Sky and the Late Light do. Items go by hopper (E4) and water by pipe (E10), with no magic.

**Water breathing.** Not asked. Default: no worn working ends the need to breathe. Air is a capability that body-danger-failure and reaching-the-realms design (Q28). A keeping working may later feed it in a space, which stays a place.

### D22. The lift

Decided (M8): one lift block carries about 4 blocks at home and about 32 in the strongest magic. A taller rise is a shaft with several blocks. The 4 is for a plant material, whose magic number is 1. A turning material from a creature of magical land would carry about 12 at home (D25).

Its role, after R2, W6 and W12. The windward side of any floating island makes rising air, so nothing in the skies needs a lift. Some wind always blows, and each front turns it. A lift is different in three ways:

- **It is steady.** It follows the map of magic, which never changes, and not the wind.
- **It works where no wind blows.** In a cavern, in a hall, in the lee of a ridge.
- **Its air is strong.** It raises any body, a walking dwarf and a mount included, and not only a glider.

The way down: a body that falls back into the column is caught by rising air. Stepping off the top is a fall like any other, so a lift above 10 blocks wants a landing.

The natural Upfall is the generator's and carries as far as the land was made, toward the dangling roots.

Changing-world's proposal for the engine is taken: nothing searches for bodies. A lift is one sparse record in its region (Q27), and the value of the air is asked at each body's place, in one batch per region. Nothing ticks.

### D23. Workings and items that lie in the world

Decided: a pile rests, never slides or rolls, and is carried by flowing water. A hopper takes in items lying on it (E4).

- **Rising air lifts a pile.** As a bubble column does in Minecraft. Collect-carry-make proposes the same line (their 42), so the two studies agree. Hannah has not been asked.
- **A seeker for a dwarf's dropped things.** Offered in M9 and not picked. Reaching-the-realms keeps it as later content.
- **A passing working that hands piles along a line.** Dropped. A hopper does this with no magic.
- **A keeping working that stops piles from vanishing.** Not proposed. It changes one piece of a rule that Hannah took whole from Minecraft.

### D24. Workings and fire

Fire spreads and burns blocks, as in Minecraft (Q29). A fire waits with its place (K1, X1). Lava and lightning light fires, and rain puts most of them out (K2, W2). Taken whole:

- A working burns if its block burns. Whether a block burns belongs to the block: wood and leaves do, stone and bone do not. A working has no protection of its own.
- A burned working is gone and leaves nothing. A porch faced with lantern bark burns like oak. A bolt can light a wooden lift that stands open to the sky.
- A burned carrier breaks its line.
- A pile that lies in fire is destroyed.
- No working starts or places a fire. None of the four affinities makes heat. Whether a creature's fire breath lights blocks is for life and combat.
- Rising air neither fans nor carries fire. Minecraft has no such rule and none is added.

So bone and stone are the safe materials for a working, and that gives them a role beside wood.

Whether magic may protect against fire is in the last section.

### D25. What magic takes from a kill

Decided (F6, M12): the materials that keep the most magic far from magical land come only from creatures of magical land. Food without a kill still holds (L3).

What follows:

- **Three sources.** Magical plants regrow and give a magic number of 1. Bone from remains is collected and never comes back. Creatures come back over time (L2), and theirs is the highest number.
- **A peaceful dwarf can practise all of magic in magical land.** The first lift and the first seeker need no kill.
- **A fight buys distance from magical land.** A lift that carries about 12 blocks at a mundane home, or a seeker that finds about 190 blocks away in mundane land, needs a creature's material.
- **The creature** is the cousin with the extra ability that lives where magic is strong (life L18). Which kinds exist, which affinity each one's material has, and whether the drop comes every time or by chance (C4) are for life and combat.

## The first slice, in steps

Each step is playable.

1. A lift block that feeds strong rising air in a column of fixed height. It needs changing-world's capability for rising air.
2. The magic of the place scales the column, from 4 blocks to 32. It needs a magic value for a position, from the Surface work.
3. A seeker of remains in a gadget slot. It needs the gadget slots, a way to show a direction, and remains that the generator has placed.

### A sketch of the contract

Only to show the size of the first slice. Names and macros are placeholders. Every block is declared by hand (Q22), and the numbers sit on the material (C2).

```elixir
defmaterial UpfallRoot do
  tags ["wyram:wood", "wyram:turning"]
  numbers magic: 1
end

defblock UpfallRootLift do
  material UpfallRoot
  capability %RisingAir{strength: :strong, blocks_per_unit: 4, fed_by: :magic}
end

defgadget RemainsSeeker do
  material CompassBriar
  ability {Seek, target: :remains, blocks_per_unit: 64}
end
```

`RisingAir` is the capability that feeds changing-world's value. `fed_by: :magic` scales it by the larger of the magic of the place and the material's magic number. No working is a process and none stores anything.

## Needs from other teams

- **changing-world**: the rising air value and the capability that feeds it, with room for "fed by magic". Whether a layer that weather lays on a lift stops its column. Dusk, rain and the two shelter tests as facts a working can read.
- **blocks-that-do-things**: how a block is switched by a wire (E7). The sparse record of Q27. How a group of blocks that add up to one working, or to one line of carriers, is worked out on an event, also when it reaches into terrain that is away. Their two questions to this study are answered here: no working places fire (D24), and a carrier gives a value only to a built working that touches it (D12).
- **collect-carry-make**: the line on which pushes move a pile (their 42). Their three questions are answered here: the magic number of a material is the floor of a working's amount (D11), a thing made with a magical material is a kind of its own (D13), and the first worn gadget is a seeker of remains (D7).
- **engineering**: its E5 now takes the fade of M13, a line of about 250 blocks, and leaves the fade and what a working reads at the end of a line to this study. Still to agree: what a carrier is made of, where this study's candidate is Petalhorn bone. A wheel in rising air as a drive.
- **reaching-the-realms**: in its section for the whole screen, how a worn seeker shows a direction. Where natural Upfalls stand. Breath, before any working feeds air.
- **life**: how remains are stored, so that a seeker can ask for the nearest ones that still hold bone. The creature of magical land (L18), the affinity of its material and its drop (D25). Whether fire breath lights blocks.
- **combat**: the fight that yields magic's strongest material (M12).
- **body-danger-failure**: the path of harm, before any working may protect.
- **building-and-habitation**: the one list of tests of a place. Their question is answered here: a working asks from the same list as a station (D4).
- **Surface study** (not a team): who builds the magic map and when ADR 0008 merges.

## Round 1 (answered)

Asked by question dialog on 2026-12-25.

| Question | Answer |
| --- | --- |
| M1 power | Place and material (recommended) |
| M2 the map | Fixed for good (recommended) |
| M3 place | Stronger with magic (recommended) |
| M4 form | Both at once (against the recommendation) |
| M5 kinds | The land's four (recommended) |
| M6 needs | Find and keep only (recommended) |
| M7 flight | Never (recommended) |
| M8 lift | Tens of blocks (recommended) |

## Round 2 (answered)

Asked by question dialog on 2026-12-26.

| Question | Answer |
| --- | --- |
| M9 seeker | Remains (against the recommendation of water) |
| M10 spell | Parts that combine (recommended) |
| M11 reading | Land and workings (recommended) |
| M12 kill | The strongest materials (against the recommendation of worn gadgets) |
| M13 carriers | It fades with length (recommended) |
| M14 gates | Never a body (recommended) |

## Open questions (not asked)

Each is asked when its feature is about to be built. Until then the default holds.

| # | Question | Default | Waits for |
| --- | --- | --- | --- |
| 1 | Is the first pair a lift block and a worn seeker? | Yes. It was stated in M9 and not objected to. | The first slice of magic. |
| 2 | How does a worn seeker show its direction, given that the screen adds nothing for magic (M11)? | A mark on the compass bar while a seeker is worn. The other way is a sign in the world, such as motes that drift toward the find. | Reaching-the-realms' section for the screen. |
| 3 | Which remains does a seeker count? | The nearest that still hold bone, whatever their age, and never ones a dwarf has emptied. | Life, on how remains are stored. |
| 4 | Are the numbers right: magic of a place 0 to 8, a lift 4 blocks a unit, a seeker 64 blocks a unit? | Yes, as numbers to start walking with. | The magic map and a walk with the first lift. |
| 5 | What magic number does each source have below the top? | Plants 1, bone from remains at most 2, creatures of magical land 3 (M12). | Collect-carry-make's first numbers of a material. |
| 6 | Does a magical plant regrow as the magical material in mundane land? | No. Only where magic is high. | The Surface study and changing-world's growth. |
| 7 | Which blocks give a reach or a trigger, and how do they join the kind block (M10)? | They touch the kind block by a side. A kind block alone has its plain reach and is always on. | The second built spell. |
| 8 | Does the strength of a signal scale a working, or only switch it (E7)? | It only switches. | Blocks-that-do-things, on how a block is switched by a wire. |
| 9 | May a working give a signal, as a sensor does? | Not at first. A built seeker may later give a signal that grows as what it seeks comes near. | A built seeker. |
| 10 | What is a carrier made of, and can a line be switched? | Petalhorn bone. A line is switched by a carrier with the "when switched" trigger. | Carriers, which are later (E5), and engineering. |
| 11 | How is a line walked when it reaches into terrain that is away? | Stored values stay. The loaded stretch is walked on the event and the rest when it loads. | Blocks-that-do-things. |
| 12 | What does a pass working hand on? | A sight or a sound. Never a body (M14), and no item or liquid. | The first pass working. |
| 13 | Does strong rising air lift a pile? | Yes, one place a step, as a bubble column does. | Collect-carry-make 42. |
| 14 | Does a layer that weather lays stop a lift's column? | No. Strong rising air keeps its column clear. | Changing-world. |
| 15 | Does each realm have its own map of magic (D17)? | Yes. | The biomes of the other realms. |
| 16 | May magic protect against fire (D24)? | No. Bone and stone are the safe materials. | A first home lost to fire, or a keeping working. |
| 17 | May a worn working end the need to breathe (D21)? | No. | Breath, from body-danger-failure and reaching-the-realms. |
| 18 | Is the danger of magic only the effect itself (D16)? | Yes. No corruption, no backfire and no healing. | The first working that can hurt. |
| 19 | Is there a limit on workings in one place (D18)? | No. | A real problem. |
| 20 | Is enchantment material choice, with no table and no roll (D13)? | Yes. An enchanted thing is a kind of its own. | Collect-carry-make and combat, on made things. |
| 21 | What does a rain-catching working fill? | A tank or a vessel, while it rains and where the world runs. | Tanks (E10) and the first keeping working. |
| 22 | Are the words working, spell, affinity, element, carrier of magic, lift and seeker right (D20)? | Yes. | The glossary pass. |
| 23 | May the F3 debug screen list the magic of a place? | Yes, as a debug entry that is off at first. Play still reads it from the land (M11). | Reaching-the-realms' F3 screen. |

## Prior art

Written from memory of these games. Not checked online.

- **Minecraft and its magic mods.** Thaumcraft gave places a magical charge that workings drained, and a pollution that spread. Players moved the charge to their base or switched the pollution off. Botania turned magic into a fluid made by flowers and piped to devices, and its free sources were farmed until the author made them wither. Lessons: a place that can be drained gets stripped (D2), and magic that is piped becomes a second engineering (D12). In the base game, enchanting is a random roll that players go around to buy exact results (D13). A beacon is a core block whose built pyramid sets its range, and it gives effects to every body in range (D5, D14). The bubble column, one block that lifts whatever is in the water above it, shows that a one-block lift is useful and readable (D22). Redstone loses one step of strength with each block and is gone after 15 (D12, D15). A recovery compass points to where its bearer last died, and it drops there with the rest (D23). Nether portals join two far places, and players build travel around them (D21). Brewing cannot start without a blaze rod, which only a fight gives (D25). Wings with rockets made horses, rails and boats pointless late in the game, which is the case against carried flight (D8).
- **The Create mod.** A shaft passes turning on with no loss at any length. Each network has a budget of stress, and it stops as a whole when its loads exceed its drives (D12, D15).
- **Vintage Story.** Each place has a hidden stability. Unstable places wear the player down, so homes there are a mistake that players find out late. Many turn the rule off. Lesson: a map value should reward and never punish, and it should be readable in the land (D3, D10).
- **Noita.** A wand is a container of spell elements. A few of them combine into inventions nobody listed, which is the heart of the game. The rules are hard to learn without outside help. Lesson: build spells from few elements, and teach each one in the world first (D6, D14).
- **Dungeons and Dragons, on the table.** A low-level spell feeds a whole party. Groups that want travel and survival to matter usually ban or limit it. Lesson: one spell that answers a need removes the need (D9).
