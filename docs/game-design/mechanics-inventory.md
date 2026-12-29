# Mechanics inventory

Taken on 2026-12-25 at commit `e3cf0d69`. This page lists every game mechanic that the docs name and nobody has started. It also records what is ruled out, so that later work can tell a gap from a decision. Built and not built come from reading the code and the docs, not from playing. Rows marked "Decided" carry Hannah's first decisions from the design meeting of the same day.

**Update of 2026-12-26.** The design meeting went on to cover every group below. Each group now has a study under [mechanics](mechanics/), and Hannah's answers are in the [decisions](mechanics/decisions.md), which hold where a row here says less. Nothing in the list is built. Each study ends with the questions that are still open.

Sources marked *Surface* are the Surface design docs: [Surface biomes](surface-biomes.md) and [Surface block palettes](surface-palettes.md). They were on the `design/surface-biomes` branch when this page was taken and have been merged since. Main has also gained Surface work since then, such as the Woodland family and walkers that climb half-block steps, going by its commit titles. This page was not read again against that work. Words follow the [glossary](../../GLOSSARY.md).

## What exists

- **Traversal.** Walking, running, jumping, sneaking, crawling, sliding, rolling, wall sliding, scrambling, hanging, swimming and diving, bouncing, a grappling hook with swing and reel, and free flight. Every move is a plugin ability. See the [gameplay plan](../gameplay-plan.md).
- **Creative editing.** Blocks break and place at once, within reach, and the engine checks each edit. Breaking yields nothing. The inventory is an unlimited palette with a hotbar of nine blocks.
- **A world that is a picture.** Four realms, six biomes, remains in three generations, day and night, weather by biome. None of it changes a rule. There is no sound.
- **One idle companion.** It has a body and abilities. Nothing drives it.

## Not started

A mechanic is here when no design and no code exist for it. "Named only" means a doc mentions it as future work. "Open" means a doc states the decision and leaves it. "Principles" means the direction is settled and the mechanic is not. "Decided" means Hannah settled the one point stated and nothing else.

### 1. Collect, carry, make

Design: [Collect, carry, make](mechanics/collect-carry-make.md).

| Mechanic | Where it stands | Source |
| --- | --- | --- |
| Collecting: what breaking gives you, time, tools, yields | Decided on 2026-12-29, in work | [Decisions](mechanics/decisions.md#survival-mechanics-session-2026-12-29), SV2 and SV6 |
| Owned inventory: quantities, stacks, saving | Decided on 2026-12-29, in work | [Decisions](mechanics/decisions.md#survival-mechanics-session-2026-12-29), SV5 and SV12 |
| Creative versus progression play | Open | [Roadmap](roadmap.md) |
| Items that are not blocks: tools, the grappling hook as an item, containers for water | No plugin contract exists | [Plugins](../plugins.md), [#90](https://github.com/nahharris/wyram/issues/90) |
| Crafting: recipes, interface, stations for firing, sawing, weaving and dye | "Remain open" | [Resources and creation](resources-and-creation.md) |
| Material properties: toughness, flexibility, heat, magical affinity | A list of candidates | [Resources and creation](resources-and-creation.md) |
| Tiers and the branching progression graph | Principles | [Resources and creation](resources-and-creation.md) |
| Bone extraction: yield by part, wear and generation; depletion or regrowth | Open | [Resources and creation](resources-and-creation.md) |
| Planting, transplanting and growth | Named, "remain open" | *Surface* palettes |
| Leads: maps, local knowledge, recipe discovery | Named only | [Resources and creation](resources-and-creation.md), [#151](https://github.com/nahharris/wyram/issues/151) |

### 2. Creation domains

Design: [Combat](mechanics/combat.md), [Engineering](mechanics/engineering.md), [Magic](mechanics/magic.md), [Building and habitation](mechanics/building-and-habitation.md).

| Mechanic | Where it stands | Source |
| --- | --- | --- |
| Combat: weapons, protection, threats | Designed, not built | [Combat](mechanics/combat.md#the-design-now) |
| Engineering and machines | Named only | [Resources and creation](resources-and-creation.md) |
| Magic the player practises: spells, enchantment, persistent workings | Named only. "Future uses of magic in play remain open." | *Surface* biomes |
| What makes a home or workshop work | Named only | [Roadmap](roadmap.md), release pattern |

### 3. Body, danger and failure

Design: [Body, danger and failure](mechanics/body-danger-failure.md).

| Mechanic | Where it stands | Source |
| --- | --- | --- |
| Health and damage, including falls | Left out of the movement work. Heavy landings are "expected to cause damage later". | [#90](https://github.com/nahharris/wyram/issues/90), [gameplay plan](../gameplay-plan.md#landing) |
| Breath, drowning and exposure | The first ocean release "still needs" them | [Roadmap](roadmap.md), O1 |
| Harmful contact: lava, hot ground, thorns | "Upcoming" | [README](../../README.md), [#53](https://github.com/nahharris/wyram/issues/53) |
| Death and recovery | "Failure/recovery rules" wait for scoping | [Roadmap](roadmap.md) |
| Hunger and thirst | Decided: a dwarf gets hungry and thirsty, and a hungry or thirsty dwarf is tired. Time and effort empty both needs. | [Decisions](mechanics/decisions.md), Meeting 2 and B1 to B3 |
| Warmth and temperature | Decided: not a need for now. Heat is a listed material property. | Design meeting of 2026-12-25, *Surface* palettes |

### 4. Life

Design: [Life](mechanics/life.md).

| Mechanic | Where it stands | Source |
| --- | --- | --- |
| Creature behaviour: what drives a creature, how it finds its way, whether it attacks | Left out of the movement work. Step 5 gets its own questions. | [#90](https://github.com/nahharris/wyram/issues/90), [living world](../superpowers/specs/2026-12-24-living-world-design.md) |
| Spawning, populations and ecology | Named only. Three small descendants of the Crownbacks are described. | [Roadmap](roadmap.md), [Crownbacks](art/crownbacks/README.md) |
| The companion doing anything | Decided: it leaves the main world and stays in the playground and in tests | [Decisions](mechanics/decisions.md), L13 |
| Dwarf inhabitants, settlements, boundaries and trade | Deferred by decision until the world is mature | [Living world](../superpowers/specs/2026-12-24-living-world-design.md) |
| Hooking onto creatures | Decided: a hook holds a creature, and a kind of creature may refuse hooks | [Decisions](mechanics/decisions.md), L7 |
| Agent players in releases | Specified and ticketed, not started | [#151](https://github.com/nahharris/wyram/issues/151), #177 to #190 |

### 5. Blocks that do things

Design: [Blocks that do things](mechanics/blocks-that-do-things.md).

| Mechanic | Where it stands | Source |
| --- | --- | --- |
| Block states and interaction: doors, switches, the orientation of a log | Open issues | [#51](https://github.com/nahharris/wyram/issues/51), [#53](https://github.com/nahharris/wyram/issues/53) |
| Slabs, stairs, half blocks, rotation | Open issues | [#40](https://github.com/nahharris/wyram/issues/40), [#52](https://github.com/nahharris/wyram/issues/52) |
| Support rules and block gravity | Open issue | [#54](https://github.com/nahharris/wyram/issues/54) |
| Sticky, climbable and fragile blocks | Sticky is ticketed. The others are names of properties. | [#53](https://github.com/nahharris/wyram/issues/53), *Surface* palettes |
| Data stored with one block: containers, timers | "Where first needed" | [Plugin framework plan](../plugin-framework-plan.md) |
| Fire, and liquids that react with each other | Decided: fire spreads and burns blocks, and lava that water touches becomes stone, both as in Minecraft | [Decisions](mechanics/decisions.md), Q29 and K7 |
| Currents, and holding water in a built rim | Currents were left out. Containment is "an open design problem". | [#90](https://github.com/nahharris/wyram/issues/90), *Surface* palettes |

### 6. A world that changes during play

Design: [A changing world](mechanics/changing-world.md).

| Mechanic | Where it stands | Source |
| --- | --- | --- |
| Weather with consequences: snow, ash and sand piling up, floods, wind pushing a dwarf | Decided: weather lays real layers of snow, ash or sand and takes them away, and rain leaves puddles to drink. Floods and wind on a body are open. | [Decisions](mechanics/decisions.md), W3 and W9 |
| Seasons | "Seasonal simulation waits" | *Surface* biomes |
| Sound | The game has no audio system. The agreed feel of the ground relies on one. Decided: the first sounds are made in code, with no sound files. | [#90](https://github.com/nahharris/wyram/issues/90), [decisions](mechanics/decisions.md), W13 |
| Water color and turbidity by biome | Planned | [Glossary](../../GLOSSARY.md) |
| How far the world runs | Decided: everything that depends on ticks happens only where the world runs, which is a setting of its own. Nothing catches up, and a sleep moves only the clock. | [Decisions](mechanics/decisions.md), W1, X1 and X4 |

### 7. Reaching and living in the realms

Design: [Reaching the realms](mechanics/reaching-the-realms.md), [Building and habitation](mechanics/building-and-habitation.md).

| Mechanic | Where it stands | Source |
| --- | --- | --- |
| Reaching the skies without creative flight | Needs "a dependable travel/return method" | [Roadmap](roadmap.md), K1 |
| Living under water | Access "must work" first | [Roadmap](roadmap.md), O1 |
| Seeing one's way in the underworld | "Select the lighting/visibility behavior" | [Roadmap](roadmap.md), U1 |
| Where a new player starts | Decided: wherever it falls, also far from water | [Decisions](mechanics/decisions.md), R13 |
| A trail of single bones to buried remains | Decided: the youngest remains get a few bones on the surface nearby | [Decisions](mechanics/decisions.md), R7 |
| A glider | Decided: a gadget that climbs in rising air at slopes and islands, with no ceiling | [Decisions](mechanics/decisions.md), Q5, R2 and E6 |
| Mounts, such as horses and flying creatures | Decided: tamed and saddled as in Minecraft. A mount whose health runs out dies. | [Decisions](mechanics/decisions.md), L5, L6, R3 and F13 |
| The screen: map, bars and a debug screen | Decided in Hannah's words: a clean screen whose components can each be set to show only when they matter | [Decisions](mechanics/decisions.md), R11, X2 and X3 |

## Sketched in the Surface design

The Surface biome design has proposals for these. Nothing is built, so they are not in the list above.

- **How ground feels.** Mud, quicksand, deep snow and thorns.
- **Forms of blocks.** Thin layers, cutout plants, panels and soft beds.
- **Rules of collecting.** Harvest once, and the way of collecting decides what one gets.
- **Rules of the world.** Weather that travels, magic with its own geography, and sizes of biomes chosen when a world is made.
- **Finds.** Lantern bark, and plants that point to resources.

## Ruled out and parked

| | What | Source |
| --- | --- | --- |
| Ruled out | Stamina as a bar of its own that actions spend. A hungry or thirsty dwarf is tired instead. | [#90](https://github.com/nahharris/wyram/issues/90), [decisions](mechanics/decisions.md), Meeting 2 |
| Ruled out | Catching up for places away from the dwarf, and over a sleep | [Decisions](mechanics/decisions.md), X1 and X4 |
| Ruled out | Parrying | [Decisions](mechanics/decisions.md), G3 |
| Ruled out | A crafting grid | [Decisions](mechanics/decisions.md), Meeting 1 |
| Ruled out | A water source that a dwarf carries and places | [Decisions](mechanics/decisions.md), Q3 |
| Ruled out | Plans to fill, and volume tools in creative play | [Decisions](mechanics/decisions.md), H11 and H12 |
| Ruled out | Magic that carries a body: gates, and gadgets that fly their wearer | [Decisions](mechanics/decisions.md), M7 and M14 |
| Ruled out | A magic meter on the dwarf | [Decisions](mechanics/decisions.md), M1 |
| Ruled out | Wall jumps | [Gameplay plan](../gameplay-plan.md#scrambling) |
| Ruled out | Light as a rule of the game | [Lighting](../lighting.md) |
| Ruled out | The decline as a process during play | [World vision](world-vision.md), [glossary](../../GLOSSARY.md) |
| Ruled out | A mandatory story or quest sequence | [World vision](world-vision.md) |
| Ruled out | War, attacks and diplomacy between cities | [World vision](world-vision.md) |
| Parked | Magic storms | *Surface* biomes |
| Parked | A rope that bends around corners | [#90](https://github.com/nahharris/wyram/issues/90) |
| Parked | Multiplayer. One human player per world, and rules are written per character. | Design meeting of 2026-12-25 |

## Keeping this page true

When a mechanic gets a design, link the design from its row. When it is built, move it to "What exists". When Hannah rules something out, add it to the last table with its source.
