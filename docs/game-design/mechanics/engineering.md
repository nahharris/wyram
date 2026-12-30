# Engineering and machines

Status: Proposals for review. Nothing here is agreed until the Agreed section says so.

**Changed since, by the [combat session](decisions.md#combat-design-session-2026-12-26):** gear wears out (G10), and a piece can carry data and stacks with pieces whose data is equal (G11). A station that recovers gear is still to be designed. Text below that says otherwise is older.

**Changed since, by the [survival mechanics session](decisions.md#survival-mechanics-session-2026-12-29):** a holder has slots, as in Minecraft, and no room counted in parts (SV12). Text below that says otherwise is older.

Engineering is one of the four creation domains, with combat, magic and building. The player promise includes "invent a machine". This page is the design tree for that promise and for the glider. Words follow the [glossary](../../../GLOSSARY.md). Words from other studies (station, holder, place) are used as those studies propose them. The glossary gives "part" to an eighth of a block of material, so this page says component for a block of a machine and for the frame or skin of a made thing.

Decisions on this page carry the numbers that Hannah saw in the question dialog (E1 to E12). The table "Old numbers" maps the numbers that other studies still quote. Both rounds are answered. What is still open stands at the end, each with a default.

## What exists

Nothing of engineering exists. No block has a state that a plugin can author, a behaviour, stored data or a tick. Nothing is carried, made or worn. The pieces below exist and can carry a first machine and a first glider. The code was read at commit `e3cf0d69`.

- **A local rule that spreads a small level from place to place.** `apps/wyram_engine/lib/wyram/engine/liquid_flow.ex` holds the pure rule `next/4` over one neighbourhood. `verification/lean/Liquid.lean` proves things about that very code. Water has seven levels and lava three. A flowing place drains when its supply goes.
- **A bounded coordinator for such a rule.** `apps/wyram_engine/lib/wyram/engine/liquid_simulation.ex` visits at most 8 regions and 64 places per region every 100 ms, and only regions with due work. Flow across regions uses snapshots and conditional writes.
- **Regions own the places and the pending work.** `apps/wyram_engine/lib/wyram/engine/region.ex` keeps pending positions, saves them, and finds them again after a crash. A region with pending liquid work does not unload (lines 9 and 183 to 186).
- **Levels stored as block handles.** `apps/wyram_engine/lib/wyram/engine/block_registry.ex` derives one handle for the source, one per flow level and one for falling liquid. A plugin declares the liquid once.
- **What a neighbour can read about water.** The liquid table gives each handle its `level` and whether it is `falling`. So "water flows beside me" and "water falls on me" are readable from one neighbourhood.
- **Thin shapes that find their neighbours by tag.** `apps/wyram_plugin_api/lib/wyram/shape/connecting.ex` has `holds` (a list of tags) and `width` (in pixels). Connections follow from the neighbours and are never stored.
- **Drawings that move.** A texture can set `motion`, up to 3.875 blocks per second in steps of an eighth (`docs/plugins.md`). It was made for liquids.
- **Flight as an ability.** `apps/wyram_plugin_api/lib/wyram/ability/fly.ex` flies freely at 12 blocks per second. Every ability has typed settings with ranges. A body falls at 40 blocks per second at most. Nothing glides.
- **Weather** is a function of seed and time (`apps/wyram_engine/lib/wyram/engine/weather.ex`). No wind value exists.
- **Planned and open:** finite block states (#51), geometry and orientation (#52), interactions and sparse data (#53), support and discrete gravity (#54).

Three facts shape what follows:

1. **Channels already work.** Water runs seven places on the flat and starts again below each drop of one place. A channel that falls one in seven carries water any distance.
2. **Any block stops a stream.** A thin block shares its place only with a source (`docs/plugins.md`, "Blocks in liquids"). A wheel stands beside or under a stream.
3. **Nothing makes a water source.** A placed source stays for ever, and the flow rule neither adds nor removes one.

## Settled before this study

Decided by Hannah ([decisions](decisions.md)). Only what touches this study is listed.

Round 0: hunger and thirst exist. One human player per world. There will be a glider and mounts.

Collect, carry, make:

- Creative and progression are two ways to play the same world. Creative waives every cost, and harm, hunger and thirst.
- Everything carried is a count of pieces, and a piece is a material in a form. Two equal pieces are one kind with one count, and a single piece holds no data of its own (C3).
- Items lie in the world as in Minecraft. A dropped item is a pile that its region holds. It falls straight down and rests, and flowing water carries it (Q14). A drop may be by chance (C4).
- Working rule: where Hannah names a game, its behaviour is taken whole, unless a project rule forces a difference.
- Nothing made wears out. Nothing kept gets worse, except that a hearth or furnace burns fuel (Q2).
- The pack holds about 4,000 blocks. No stack has a size limit. A store, a station and a mount's bags are each a holder with its own room.
- A gadget is an item equipped into one of three gadget slots that take any gadget (Q18). The hook is a gadget with no special treatment, and its approved numbers stand (Q19).
- A recipe may ask for a specific material or for any item with a tag. A material states a few small numbers once, and each tool, weapon or component declared with that material reads them (C2).
- No ladder of tools. The kind of tool decides what it can break, and a better head only works faster (Q20).
- How a station is worked "depends on the kind of station": only while driven by a crank or a machine, at once from a list, or alone over time (C1). A station may name plain tests of its place (H10).
- Rock, sediment and bone never come back once taken. Two things do not run out: a layer that weather laid (C5), and the stone that forms where flowing lava meets water (K7).

Body, danger and failure:

- Time empties both needs, and actions cost on top, each its own amount (B1, Q8). Climbing, rolling and working a crank cost. The hook, gliding and running a working are free (Q9).
- A dwarf is tired once either need falls below a third. It cannot run, and it collects and strikes at three quarters of strength (Q7).
- Every harm goes one path (Q10). A hazard of the land gives a clue before contact, a moment to retreat at first contact, and a way out that works without a tool (point 31 keeps this for hazards of the land).
- No water source is carried by a dwarf. Water comes home by building beside water, a channel, a rain catcher, a pump or a vessel filled by hand (Q3).

Blocks and the world:

- **Everything that depends on ticks happens only where the world runs (X1).** No machine, station, hopper, fire box, plant or fire moves while its place is away. Catching up by arithmetic is taken back. A sleep moves the clock and the weather and nothing else (X4). How far the world runs is a setting of its own (W1).
- Every shaped block is declared by hand as its own block (Q22). A custom model holds at most 4 drawn boxes, 2 sheets and 2 boxes that collide (K3).
- A block that loses its support breaks and drops its item (Q25). A block may keep a sparse record and answer a use, and a broken holder drops what it held. Use, breaking and placing are abilities of any creature (Q27). Among creatures only dwarves break and place at first (H7).
- Each effect a block gives a body gets its own block capability, designed by its own team (Q28).
- Fire spreads and burns blocks. Lava and lightning light what burns (Q29, K2, W2). A flowing liquid pushes every body (K6).
- There are no plans. Only the ghost of one piece exists (H11).
- Rising air is one thing, fed by slopes facing the wind, by the windward side of any island, by a vent block and by a magic lift. It has no ceiling (Q5, R2). Some wind always blows (W12). "Sheltered" means a roof, or something solid upwind (W7).
- A mount must be tamed and saddled to be steered (L5), and it dies for good when its health runs out (F13). Some materials that engineering needs come only from fighting a creature (F6).
- The map of magic is fixed for good (M2). A line of carriers loses a little with each block, so about 250 blocks from the strongest place nothing is left (M13). A magic lift carries about 4 blocks at home and about 32 in the strongest magic (M8).

From the docs:

- The player can "invent a machine". Each system should "offer room for useful combinations beyond its tutorial examples". Source: `world-vision.md`, "The player promise".
- "Named recipes can introduce those rules while modular interactions allow additional inventions." "Arbitrary scripts" are not wanted. Source: `resources-and-creation.md`, "Composable creation domains".
- No material is "inherently superior to all its peers". Crownback bone is for "strong machine components", Stormwing bone "stores force", Veilborn bone is for "magical machinery". Source: `resources-and-creation.md`.
- Elixir owns authority. Region actors own dense chunk data. No process per block or entity. Calls are batched. The renderer never waits. Source: `AGENTS.md`.
- A state is a small finite value compiled to a shared handle. Cascades and queues are bounded. Source: `docs/plugin-framework-plan.md`.

## Agreed

Hannah's answers to both rounds of this study, on 2026-12-26.

| Number | Decision |
| --- | --- |
| E1 | A machine runs on a summed budget, as in the Create mod. Each network adds up its drives and loads, with speeds and gear ratios, and stalls as a whole when overloaded. |
| E2 | A machine is turned by the forces of a place, by muscle, and by fuel: a fire box turns it in any place while it burns. |
| E3 | Components break and place blocks, as in the Create mod, so a quarry or a builder runs with no hand. |
| E4 | Minecraft's hopper takes in items lying on it and passes them to the next holder. |
| E5 | Later, special carriers lead magic along a line of blocks. |
| E6 | Materials change a glider's flight. The glider keeps the material of its frame. |
| E7 | The signal is Minecraft's redstone wire: a strength of 0 to 15 that fades by one per block, with levers, plates, repeaters and torches. |
| E8 | A structure of blocks moves step by step, one whole place per step, as Minecraft's pistons and slime blocks do. The client draws the glide. Nothing turns. |
| E9 | Taken back by X1. Every machine stops with its place and over a sleep, as in the Create mod and Minecraft. |
| E10 | A pump moves counted water through pipes into tanks, as in the Create mod. |
| E11 | The material of shafts and gears sets top speed. A network turns no faster than its weakest component allows. |
| E12 | The first machine is the mill: a water wheel and a millstone. |

Eight of the twelve went against this study's recommendation: E1, E2, E3, E4, E5, E9, E10 and E12.

## Starting behaviour: the games Hannah named

Their behaviour is taken whole. What follows is from memory. Lines marked "to check" must be checked against the game before a number or a rule is built on them.

### The Create mod: the network (E1)

- Components that mesh form one network: shafts, small and large gears, a box that turns a corner, a belt between two shafts.
- Every drive adds capacity and every worker adds load. Both grow with speed: a worker that turns twice as fast asks twice as much.
- When the load is more than the capacity, the whole network stands still until load is taken off or a drive is added.
- A shaft loses nothing, and a network may be any length.
- Each drive has a speed of its own. A large gear that turns a small one doubles the speed, and the other way halves it. The top speed is 256 turns a minute (the number is to check).
- Turning has a direction, and each meshing of two gears reverses it. A block that would join two networks turning against each other breaks and drops as its item (to check).
- Work goes faster with speed. Some workers ask for a least speed (to check).
- A clutch frees a shaft and a gearshift reverses it, each on a signal.
- Load and speed show through worn goggles and on gauge blocks.
- A hand crank turns while it is held, at 32 turns a minute (to check). A water wheel turns in flowing water at a slow fixed speed (to check). A steam engine sits on a boiler heated by burners that burn fuel.

### The Create mod: break and place (E3)

- A drill breaks the block before it, faster with speed and slower for a harder block. It harms a body that touches it (to check).
- A saw cuts wood and fells a whole tree from its base (to check).
- A harvester takes ripe plants and plants them again, and a plough tills. Both work only on a moving structure (to check).
- A deployer does what a hand does with the piece it holds: it places it or uses it.

### The Create mod: pipes and tanks (E10)

- A pump is a worker on a network. It pushes a fluid along pipes, in the direction its turning gives, for a limited length of pipe (to check).
- Pipes join their neighbours by themselves. A fluid moves faster at a higher speed.
- A tank holds a counted amount and shows its level. Tanks set side by side and above each other are one tank (to check).
- An open pipe end at a source takes it once a full block's amount is drawn, and an open end sets a source once a full block's amount arrives (to check).

### Minecraft: the hopper (E4)

- It takes in items that lie on it, and pieces from a holder above it.
- It passes pieces into the holder it points at, below or beside it, one piece every 0.4 seconds.
- It holds five kinds at once.
- A signal holds it still.
- Which holder of a station it feeds follows its side, as at a furnace: from above the input, from the side the fuel, and a hopper below takes the result.

### Minecraft: redstone (E7) and pistons with slime blocks (E8)

- A lever, a button or a plate gives a signal of 15. Wire carries it and loses one per block. A repeater brings it back to 15 after a short delay and passes it one way. A torch turns it around. A comparator reads how full a holder is.
- A piston pushes up to 12 blocks one place. A slime block carries the blocks that touch it. A block that holds things does not move.

### What the project rules change

| Rule | What has to differ | What the player notices |
| --- | --- | --- |
| Regions own every block. No body is made of blocks. | Create's moving structure cannot leave the world as one free body. Decided in E8: steps of one place. | Structures move in steps, drawn as a glide. Nothing turns. |
| No process per block, and none per network. Queues are bounded. | One coordinator sums every network, with a budget of work per step. The timers of hoppers, drills and pumps are entries in the regions' queues. One network has a largest size. | A very large network takes a moment to start. Under heavy load machines slow down together, and the game does not. |
| A state is a small finite value. | Speed comes in nine steps: 1, 2, 4 and so on to 256 turns a minute. Create's controller that sets any speed is left out. | Speeds double and halve, and nothing else. |
| Calls are batched and the renderer never waits. | A change of speed, a drill's break and a structure's step are written per region in one batch. Turning is drawn by the client from the block's state. | Nothing. |
| No step duplicates a piece, also across a restart. | A break gives its drop once. A deployer's placing takes one piece. A hopper's pass or a structure's step across the border of two regions is one handoff that both regions complete or neither. | At a region's border a pass can take a moment longer. |
| A model holds at most 4 boxes, 2 sheets and 2 colliding boxes (K3). Every shaped block is its own declared block (Q22). | A component is a small model. A large wheel or a set of sails is several blocks, or linked blocks as the two halves of a door are. Each component of each material is declared by hand. | Machines are built from many small components. |
| Mechanics are generic for any creature. | A crank is worked by any creature that has the use ability. A machine's breaking and placing are the same typed commands that the abilities of a creature give. | A plugin's creature can crank. |
| A hazard of the land gives a clue and a way out. | A drill or a saw that harms shows its turning, harms little at first touch and can always be walked away from. | Machines are dangerous and fair. |

Where the games and the rules agree: everything stops with its place (X1), and nothing wears.

## Decisions

```text
E1 a summed budget
 +- E11 material sets top speed
 +- E7 the signal is redstone wire
 +- E9 machines stop with their place
E2 drives: place, muscle, fire box
E3 machines break and place blocks
 +- E8 structures move step by step
E4 the hopper
E10 pipes and tanks
E12 the first machine is the mill
 +- stations under a drive
E5 magic led along carriers, later
E6 the glider's materials
lifts, creatures at work, stored force
```

### E1. A summed budget (decided)

The behaviour is in "Starting behaviour". What this study adds:

- **Three capabilities** beside the six that exist, as data only at first. `Drive` names a condition, a speed and a capacity. `Carry` names the faces that mesh and whether the block doubles, halves or reverses. `Work` names a load and a least speed, and the block is in its driven state while its network turns fast enough. The names are placeholders. A capability per job is the pattern Hannah chose for effects (Q28).
- **What a driven state does** is said by the capabilities that state declares: a shape that is open, a harm, a feed of rising air.
- **The network is derived, never saved.** Regions save only block states. The sums of a network are worked out again from its blocks when a place starts to run or a component changes. A crash then cannot leave a network that disagrees with its blocks.
- **A component's state** holds its axis, its direction and its speed step. That is at most 3 times 2 times 10 values, inside the 64 that blocks-that-do-things proposes per block.
- **Stall is the one failure.** Nothing wears, jams for good or breaks from use. The one break is Create's: a block that joins two networks turning against each other drops as its item.
- **Reading a machine.** Turning is drawn at its speed. A stalled network stands still and shows it at its drives. A gauge block shows load against capacity. Nothing of a machine is on the screen.

### E11. Material sets top speed (decided)

- Every shaft and gear is declared with a material and reads that material's top speed (C2).
- The sum that is made anyway checks it. Where a component would turn faster than its material allows, the whole network slows by whole steps until none does. It does not stall for that.
- A wooden train is slow, and bone or metal runs fast. Crownback bone runs fastest, which is "strong machine components".
- Work goes faster with speed, so the material is felt in every worker.
- Heads of drills and saws read their material as tools do: a better head only works faster (Q20).
- Wood burns (Q29), so a train beside lava or a fire is built of what does not.

### E7. The signal is redstone wire (decided)

- A signal is a strength of 0 to 15 at a block. The `signal` event of blocks-that-do-things is "the strength reaching this block changed".
- It is a local rule with a level that falls, like the liquid rule. It stops by itself when its source goes, lives in block states inside regions and can be proven beside `Liquid.lean`. It runs in the regions' queues and stops with its place.
- It is free. A wire is no load on a network.
- A signal meets a machine at the clutch and the gearshift, at the hopper and at the fire box, which a signal holds still. A door and a lamp read it. A working of magic is switched by it.
- Each component is its own declared block with a small model.

### E9. Machines stop with their place (E9 taken back by X1)

Hannah picked "Fire boxes too" and then set one rule for everything: what depends on ticks happens only where the world runs.

- No machine, hopper, pump, fire box or driven station moves while its place is away, and a sleep moves none of them.
- A machine works only while a dwarf is within the distance at which the world runs (W1).
- On return it goes on from the state it was left in. A fire box has burned nothing, a tank holds what it held, and a millstone is where it stopped.
- Nothing is worked out for the time away, and no proof is owed for it.

This is what the Create mod and Minecraft do, so nothing differs from them here.

### E2. Drives: place, muscle and the fire box (decided)

| Drive | Where | What it costs |
| --- | --- | --- |
| Crank | Anywhere | Hunger and thirst of the creature that holds it (Q9) |
| Water wheel | Beside flowing or falling water | The place and the building |
| Sail | Where wind reaches, so not behind a windbreak (W7) | The place and the building |
| Heat of lava | Beside lava | The place. What burns must be kept away (K2) |
| Fire box | Anywhere | Fuel |
| A creature at a wheel | Anywhere | A tamed creature and a harness |

- **The crank.** One turn is one action, and body-danger-failure sets its cost.
- **The fire box** is a holder for fuel and a drive while it burns. Fuel and burn times are collect-carry-make's (their 32), as in Minecraft. It is a closed fire and lights nothing beside it. Several fire boxes add up, as every drive does.
- **Wind is real here.** Create's windmill needs no weather. Hannah's answer names wind as a force of a place. Some wind always blows (W12), so a sail never stands quite still.

### E3. Machines break and place blocks (decided)

Components, starting from Create's list: a drill, a saw, a harvester, a plough and a deployer.

- **A break by a machine is a creature's break.** It is the same typed command, with a kind of tool and a material. A drill counts as a pick and a saw as an axe, so the kind decides what it can break (Q20).
- **What is broken drops as a pile** before the component, by chance where the block's drop is by chance (C4). Water or a hopper gathers it. A broken holder drops what it held.
- **A deployer** holds pieces in a small holder. Placing takes one piece and sets one block, and it is refused where a body stands. Using does what the use ability does.
- **No machine builds from a plan.** There are no plans (H11), so Create's builder that works from a drawing is left out. A deployer sets one piece at a time where it points.
- **Felling a tree** runs as a bounded cascade, a few blocks per step.
- **What runs out and what does not.** Rock, sediment and bone never come back, so a quarry empties its ground. Three things last: plants and creatures come back, weather lays its layers again (C5), and flowing lava that water touches becomes stone without end (K7). A drill before such a place makes stone for as long as it turns, as in Minecraft.
- **Harm.** A drill or a saw declares the harm capability in its driven state (Q28), and the harm goes the one path (Q10).

### E8. Structures move step by step (decided)

- The blocks attached to a mover move together one whole place per step. Every block is in a region at every moment, so saving, collision and the proofs stay as they are.
- The client draws the glide between two steps.
- A mover is a worker on a network: a piston, and later a pulley and a gantry. Its direction follows the direction of turning, so a gearshift on a signal sends it back.
- A step carries the bodies that stand on the structure, and it is refused where it would put a block inside a body.
- Nothing turns. Sails and wheels are drive blocks with their own small models, not structures.
- A quarry is a row of drills on a structure that steps forward.

### E4. The hopper (decided)

The behaviour is in "Starting behaviour". What differs:

- There are no stacks, so the hopper is a holder with its own room, set by collect-carry-make.
- It acts on events and a timer in its region's queue, not on a poll.
- It stops with its place, like everything else.

A chain of hoppers and stations runs with no hand while a dwarf is near. Sorting uses the comparator, which reads how full a holder is.

### E10. Pipes and tanks (decided)

- Water in a machine is a counted amount. A pump moves it through pipes, and a tank stores it.
- A pump is a worker with a load. It works faster at a higher speed.
- This does not take back that a dwarf carries no source (Q3). The water is held by blocks.
- Flowing water in the world stays under the flow rule. Pipes are a second system beside it, and the two meet only at open pipe ends.
- A rain catcher is a tank that fills in rain, where the world runs.

How an open end takes and gives water, and whether a dwarf drinks at a tank, are in "Open questions".

### E12. The first machine is the mill (decided)

A water wheel and a millstone. It waits for pieces and for stations, which collect-carry-make builds.

Steps, each playable:

1. A water wheel beside a stream and a millstone that meshes with it. The millstone is a station worked only while driven.
2. A shaft and gears between them. A larger gear makes the stone turn faster and grind faster.
3. A crank on the millstone, as the second drive. This is the useful alternative the design asks of a first slice.
4. A second millstone on the same wheel, which stalls it.

What the millstone grinds is collect-carry-make's.

### Stations under a drive (follows C1)

| Way | First stations | Whose |
| --- | --- | --- |
| Only while driven | Millstone, saw bench, press | Engineering, as workers |
| At once from a list | The bench where cuts are made | collect-carry-make |
| Alone over time | Hearth, furnace, kiln, vat | collect-carry-make |

- A crank is a drive, so "by hand" at a driven station is a crank on it. Its cost is the crank's, which is decided.
- A driven station works faster at a higher speed, as in Create.
- A heavy job is a worker with a large load, so it asks for more than a crank gives.
- A driven station may name tests of its place, as any station may (H10).
- Every station stops with its place.

### E5. Magic led along carriers (decided, for later)

- The map of magic stays fixed (M2). A carrier moves no magic. It lets a working at its end draw on the place where the line begins.
- The line loses a little with each block, so about 250 blocks from the strongest place nothing is left (M13). Magic owns that number and what a working reads.
- The carriers are declared blocks, each with its material. The materials that keep the most magic come only from creatures of magical land (M12).
- Nothing is built before magic's slices ask for it.

### E6. The glider's materials (decided)

- The glider is a gadget in one of three slots. A hook and a glider can be worn together.
- Each glider is declared with the material of its frame and reads that material's numbers (C2): how light it is moves how far the glider carries, how supple it is moves how tightly it turns, and how tough it is moves the cap on a dive.
- No material wins on all three among its peers.
- How light a material is matters to flight only. It is no carrying weight.
- Nothing in the skies is beyond a glider (R2). The range of the numbers is reaching-the-realms' (their B2).
- The hook's numbers stand. This study proposes no change to them.

### Lifts, creatures at work, stored force

- **Lifts.** A vent block feeds the one rising air (decided). In Create a fan pushes bodies before it and reaches farther at a higher speed (to check). So a vent is a worker with a load. A weak vent carries a glider, and a strong one lifts any body.
- **Creatures at work.** A harness lets a tamed creature turn a wheel, as a crank that needs no dwarf. It waits for mounts.
- **Stored force.** A spring that winds while driven is the first use of Stormwing bone. Create has none. It waits for that lineage's content.

## Rounds (both answered)

| Header | Asked | Picked |
| --- | --- | --- |
| E1 travels | What travels between components | A summed budget, as in the Create mod |
| E2 drives | Whether fuel may turn a machine | Fuel too |
| E3 blocks | Whether a machine moves, breaks or places blocks | Break and place, as in the Create mod |
| E4 hopper | Whether a machine takes in a lying item | Hopper, as in Minecraft |
| E5 magic | Whether magic is led along a line of blocks | Led along carriers, later |
| E6 glider | Whether materials change flight | Materials change flight (as recommended) |
| E7 signal | What carries a signal | Redstone wire (as recommended) |
| E8 moving | How a structure of blocks moves | Step by step (as recommended) |
| E9 away | Which drives work while away | Fire boxes too, then taken back by X1: none |
| E10 pump | How a pump brings water up | Pipes and tanks, as in the Create mod |
| E11 material | What the material of shafts and gears changes | Top speed (as recommended) |
| E12 first | Which machine is built first | Mill |

## Needs from other teams

**blocks-that-do-things**

- States as handles (D1), with room for axis, direction and speed step, and capabilities that differ by state.
- The one bounded queue per region (D6), with entries for the timers of hoppers, drills, deployers and pumps, and for the signal's rule.
- The `signal` event as "the strength reaching this block changed" (E7).
- One whole place per step for a set of blocks, a step that carries the bodies on it, and its refusal where a body would be hit (E8).
- A model that turns around an axis at a speed given by state, inside the budget of K3.
- The handoff of a piece or a block between two regions that holds across a restart.
- The block that holds a counted amount (their D14), and an outlet state that counts as a source while its tank holds water (their D17), for E10.

**collect-carry-make**

- Decision 16: the millstone as the first station worked only while driven, and what it grinds (E12).
- Decision 32: fuels and burn times, for the fire box.
- The room of a hopper and of a deployer's holder. Which holder of a station each side of a hopper feeds.
- The numbers a material states (C2): top speed for shafts and gears, and how light, how supple and how tough for a glider's frame.
- Decision 30: the harness. How a vessel filled by hand meets a tank.

**body-danger-failure:** the cost of one turn of a crank. The harm capability for drills and saws. The drink capability, if a dwarf drinks at a tank.

**combat and life:** what a creature brought down by a machine leaves (F6). Whether a tamed creature can be put to work at a wheel.

**changing-world:** the strength of wind at a place. The one value for rising air, which a vent feeds.

**reaching-the-realms:** the range of the glider's numbers (their B2).

**magic:** what a working reads at the end of a line of carriers (E5).

**building-and-habitation:** a machine breaks and places blocks (E3). H7 is about creatures and still holds.

## Old numbers

Other studies quote the numbers this page used before 2026-12-26.

| Old | Topic | Now |
| --- | --- | --- |
| E1 | What a machine is | Components, from the docs. No number |
| E2 | What drives a machine | E2 |
| E3 | What travels between components | E1, and E7 for the signal |
| E4 | What machines may do | E3 and E8 |
| E5 | A machine left running | E9 and X1: it stops with its place |
| E6 | Hunger and thirst | E12 and "Stations under a drive" |
| E7 | The glider | E6 |
| E8 | The first machine | E12 |
| E9, E10 | The public contract, who runs motion | Under E1 |
| E11 | What a component is made of | E11 |
| E12 | Driven stations | "Stations under a drive" |
| E13 | Water components | E10 |
| E14 | Stored force | "Lifts, creatures at work, stored force" |
| E15 | Wind and heat | Under E2 |
| E16 | Items that lie in the world | E4 |
| E17 | Machines and bodies | Under E3 and E8 |
| E18 | Machines and magic | E5 |
| E19, E20 | Failure, reading a machine | Under E1 |
| E21 | Riding gear and creatures at work | "Lifts, creatures at work, stored force" |
| E22 | Lifts | "Lifts, creatures at work, stored force" |

## Prior art

**The Create mod (a Minecraft mod).** The starting behaviour for E1, E3 and E10. Machines are arrangements of shafts, gears and workers, and that is why it feels like inventing. What it teaches beyond its rules: a stall of the whole network is hard to read without goggles and gauges, so the cause must show in the world (E1). Its moving structures are the most loved feature and the heaviest and most fragile one, which is why E8 keeps every block in the world. Its materials are steps of recipes and change nothing in how a shaft behaves, where E11 gives them a speed.

**Minecraft.** The starting behaviour for the hopper (E4), the signal (E7) and the moving of blocks (E8). Redstone is one carrier with a strength that falls by one per block, so a line switches off without a search. Pistons react to power that is not next to them, a bug that was kept because machines came to depend on it. Lesson: the rule must be small, written down and proven before players build on it. Machines stop when their chunks unload, and players answer with tricks to keep chunks loaded (E9). Its glider is one item with fixed numbers, and rockets from the pack push it upward for ever. Lesson: lift should come from a place, such as a slope or a vent, and never from the pack.

**Vintage Story.** Power comes from wind through rotors, axles and gears to a quern, a hammer and a pulverizer. The quern also turns by hand, slowly, while the player holds it, so the machine is comfort and scale and never a gate (E12). Two things went wrong: calm weather leaves the player waiting, and the list of workers is so short that one windmill is the whole domain. Lesson: give a second drive from the start, and let workers be components a plugin can add (E2).

**Dwarf Fortress.** Levers and plates link to gates, bridges and floodgates. Water wheels and windmills drive pumps and mills through axles. A wheel and a pump that feed each other give free power for ever. Lesson: players will find free power, so say from the start which power is free (E2, E10).

## Open questions (not asked)

Each has a default that holds until the feature is about to be built. Defaults marked "reading" are this study's reading of an answer and were not confirmed.

| Question | Default | Waits for |
| --- | --- | --- |
| How does an open pipe end meet the water of the world? | As blocks-that-do-things proposes: an intake beside a source fills by count and leaves the source, and an open outlet runs a stream while its tank holds water and spends the amount by time. No source is ever made. Create takes and sets whole sources (to check), which would empty a pond here, since nothing refills one. | blocks-that-do-things D17. The check of Create. The pump's build. |
| In what unit is water counted? | In parts, eighths of a block, as every material is. | collect-carry-make's vessel and the block that holds an amount. |
| Does a dwarf drink at a tank? | Yes. A use gives drink and takes a small amount. | body-danger-failure's drink capability. The thirst slice. |
| Which of Create's pipe components come first? | Pump, pipe and tank, and nothing else. | The pump's build. |
| May a block keep its place running while the dwarf is away? | No. A home works only while a dwarf is within the distance at which the world runs. X1 opens this. | Play with the first machines. |
| What does a network do where it crosses the edge of the land that runs? | The components beyond the edge do not count, and the rest is summed alone. | The network's build. |
| Are nine doubling speed steps enough? | Yes, and Create's controller for any speed is left out (reading). | blocks-that-do-things' states. |
| How large may one network be? | 1,024 components. | A measurement when the network is built. |
| What happens where two networks turn against each other? | As in Create (to check): the block that joins them drops as its item. | The check of Create. |
| What are the capacities, loads and speeds? | Create's (to check), set so that a crank turns one millstone slowly and a wheel turns it well. | The mill's build. |
| What top speed does each material allow? | Wood 32, metal and common bone 128, Crownback bone 256 turns a minute. Over the limit the network slows and does not stall (reading). | collect-carry-make's numbers on a material. |
| How does a fire box burn? | One block. Like a furnace it starts a new piece of fuel only while its network has a load. Create's boiler of many blocks comes later (reading). | collect-carry-make 32. Its build. |
| How does a sail read the wind? | Its speed step follows the strength of wind at its place, and it gets nothing behind a windbreak (reading: Create's windmill needs no weather). | changing-world's wind value. |
| How does a tired dwarf crank? | One speed step lower. | body-danger-failure. |
| Which signal components come first, and is redstone's order of updates copied? | Lever, wire, lamp and clutch, then repeater, torch, plate and comparator. The rule is written and proven first, and the oddities of Minecraft's update order are not copied (reading). | The `signal` event. The first slice with a signal. |
| Is there a piston that a signal alone moves, as in Minecraft? | No. A mover is a load on a network, and a signal reverses it through a gearshift (reading). | The first moving structure. |
| What joins blocks to a mover, and how many move at once? | As in Minecraft: a sticky block carries the blocks that touch it, at most 12 blocks move, and a block that holds things does not move. | The first moving structure. The proof of the handoff between regions. |
| Which breaking and placing components come first? | Drill and deployer, then the saw. Harvester and plough come with moving structures. | The first slice after the mill. |
| What does a creature brought down by a machine leave? | As in Minecraft: what only a fight gives drops only at a dwarf's own kill. | combat and life. |
| How much room has a hopper, and how much does it take from a pile? | Room for five kinds, and one piece per pass. | collect-carry-make. |
| How does a line of magic carriers meet a machine? | Carriers are declared blocks. Magic owns the fade and what a working reads. | Magic's later slices. |
| How far does each number of a frame's material move a glider? | One small step each, inside reaching-the-realms' range. The skin moves nothing. | reaching-the-realms B2. collect-carry-make's numbers. |
| How high does a vent lift? | About 4 blocks at the lowest speed and about 32 at the highest, the scale of the magic lift. | changing-world's rising air. The check of Create's fan. |
| What does a creature at a wheel give? | A crank's capacity, with a harness. | Mounts. collect-carry-make 30. |
| Is there a spring? | Not until Stormwing bone has content. | That lineage's scope. |
| Are goggles a gadget? | Later. A gauge block and the turning itself come first. | The first network that is hard to read. |
| What follows the mill? | The signal with a clutch, then pump, pipe and tank, then drill and hopper, then movers. | The mill. |
