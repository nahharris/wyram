# Collect, carry, make

Status: The design meeting closed on 2026-12-26. What Hannah decided is in the table of settled things and under Agreed. Everything else is a proposal. What is still open stands at the end, under "Open questions (not asked)", each with a default.

**Changed since, by the [combat session](decisions.md#combat-design-session-2026-12-26):** gear wears out (G10), and a piece can carry data and stacks with pieces whose data is equal (G11). A tap of the right button uses, and a hold charges or consumes (G13). A shield is raised with the block key (G12). Text below that says otherwise is older.

This page covers the loop that does not exist yet: taking materials from the world, owning them, and turning them into things. Words follow the [glossary](../../../GLOSSARY.md). See [resources and creation](../resources-and-creation.md) for the principles and the [roadmap](../roadmap.md#f02-minimum-resource-and-creation-contracts) for the F0.2 gate this loop has to pass.

## What exists

Inspected at commit `e3cf0d69`.

- **Breaking and placing are instant and free.** [`player_edit.ex`](../../../apps/wyram_engine/lib/wyram/engine/player_edit.ex) checks reach (6 blocks plus 1.5 of slack for prediction), that a broken place is not empty, that a placed block does not land in a solid block or in a body. It checks nothing about what is held and yields nothing. Reach is measured from the character with the id `player`. No other creature can ask for an edit.
- **The client decides what it places.** The `edit` packet names a position and any block number ([`client_port.ex`](../../../apps/wyram_engine/lib/wyram/engine/client_port.ex), line 307). [`characters.ex`](../../../apps/wyram_engine/lib/wyram/engine/characters.ex), line 133, hands it to `PlayerEdit`. The engine has no idea of ownership.
- **The "inventory" is a list of every block.** [`hotbar.rs`](../../../native/crates/wyram_client/src/hotbar.rs) holds nine slots of block numbers and no counts. E opens the full list in [`hud.rs`](../../../native/crates/wyram_client/src/hud.rs). The client remembers the hotbar by block name in its own settings.
- **Nothing a character owns is saved.** A region saves its edited chunks to its own file about a second after an edit ([`region.ex`](../../../apps/wyram_engine/lib/wyram/engine/region.ex)). We found no save of belongings, because there are none.
- **A place holds one block number.** Numbers go up to 65,535 ([`plugin_catalog.ex`](../../../apps/wyram_engine/lib/wyram/engine/plugin_catalog.ex), line 13). The engine already derives extra numbers on its own, one per liquid for each block that can be submerged. No position carries any other data.
- **The game plugin declares 43 blocks** in [`plugins/wyram/lib/blocks/`](../../../plugins/wyram/lib/blocks/), each one by hand. Block capabilities are Material, Geometry, Collision, Liquid, Surface and Tags ([`capability/`](../../../apps/wyram_plugin_api/lib/wyram/capability/)). `Wyram.Capability.Material` means how a block is drawn. That name collides with the design word "material".
- **The grappling hook and flight belong to the body.** They are abilities on the character ([`hook.ex`](../../../apps/wyram_plugin_api/lib/wyram/ability/hook.ex), [`rope.ex`](../../../apps/wyram_plugin_api/lib/wyram/ability/rope.ex), [`fly.ex`](../../../apps/wyram_plugin_api/lib/wyram/ability/fly.ex)). Nothing ties an ability to something carried.
- **No declaration exists** for items, recipes, tools, containers or yields. [`plugins.md`](../../plugins.md) says items stay unsupported until their runtime contract exists. The [plugin framework plan](../../plugin-framework-plan.md#growth-beyond-blocks) allows a new declaration kind only when its first real consumer is ready, and forbids an untyped catch-all.

The unmerged Surface studies name about 87 candidate materials. Their "reason to collect" and "what to bring home" columns assume this loop.

## Settled before this study

| Constraint | Source |
| --- | --- |
| The player's own projects drive progression. No quest chain, no prescribed route. | [World vision](../world-vision.md#the-player-promise), brief rule 1 |
| Tiers are levels of creation potential and processing capability. They are not one ladder of better materials. No material beats all its peers. | [Resources and creation](../resources-and-creation.md#player-projects-drive-progression) |
| Earlier materials keep a visible use in later creations. | [Resources and creation](../resources-and-creation.md#material-roles) |
| Bone is the highest natural tier. Fragile bone is useful early. Mastery comes later. Newer remains hold less material of better quality. | [Resources and creation](../resources-and-creation.md#bones-are-the-highest-natural-resource-tier), [living world design](../../superpowers/specs/2026-12-24-living-world-design.md#generations) |
| What a visible bone yields must be learnable. No invisible exceptions that turn bone into decoration. Do not assume landmarks that cannot be cut or supply that never ends. | [Resources and creation](../resources-and-creation.md#extraction-and-abundance) |
| Collection and consumption can never duplicate or lose a resource through a rejected, repeated, interrupted or stale request, also across a restart. | [Roadmap F0.2](../roadmap.md#f02-minimum-resource-and-creation-contracts) |
| The first loop shows two materials with different roles and gives an earlier material a use. A second small plugin exercises the contract. | [Roadmap F0.2](../roadmap.md#f02-minimum-resource-and-creation-contracts) |
| Material and shape are separate. A material keeps its identity through every cut. | ADR 0010, Surface thread |
| Harvest once. Cutting stems, lifting turf and digging soil each remove a different part. Nothing is awarded twice. Every output draws on the same finite block. | Surface palettes, "Collection and yield" |
| How you collect decides what you get. An exact plant and its processed bundle are alternative outputs. | Surface palettes, "Which differences should a player carry?" |
| Appearance alone makes no new kind to carry. A temporary condition (wet, warm) makes none either. | Surface palettes, same section |
| "Stone" and "wood" are recipe requirements, never materials. Common recipes accept several materials. A demanding job can ask for a property. | Surface palettes, "Agreed direction" and "Balance by project" |
| A cut uses up material. A small offcut cannot return a full log. Material put into a piece limits what can be recovered. | Surface palettes and materials |
| A palette is roughly 60 to 70% widespread, 20 to 30% regional and 5 to 15% local materials. A rare find is never the price of an ordinary wall. | Surface palettes, "Agreed direction" |
| Every collectible answers: how it is found, recognized, used, preferred, and still wanted later. | Surface palettes, resources and creation |
| A first shelter is possible without a rare find, a colossus or one particular tree. | Surface palettes, "Woodland studies" |
| Ordinary water is one material everywhere. Water in a container is foreseen. | Surface palettes, "Water"; Surface materials |
| Mechanics are generic. The game plugin uses only the public API. Elixir owns authority. No process per block or entity. Batched messages. | Brief rules 2 and 3 |
| Nothing decays as a process during play. Light never decides a rule. Stamina is ruled out. | Brief rules 4, 5 and 6 |
| Saved worlds and plugin contracts may break. Small playable steps. | Brief rules 8 and 9 |
| Cities and dwarf inhabitants wait. Trade and samples made by others wait with them. | Brief rule 7 |
| The feel of the hook is settled: F tap and hold, R reel, swing. Its numbers stay. | Hannah, earlier |
| Hunger and thirst exist. Warmth is not a need for now. This team owns food and drink as carried things. | Hannah, Round 0, 2026-12-25 |
| One human player per world. Rules are written per character and never per "the player". Multiplayer is parked. | Hannah, Round 0 |
| A glider and mounts will exist. Mounts include horses and flying creatures. This team and engineering own the glider and riding gear as made things. | Hannah, Round 0 |
| The world runs only near the player. Nothing that depends on ticks moves anywhere else, and nothing catches up. | Hannah, Round 0 and X1 |
| Thirst lasts about one day of the world's clock (24 minutes) and is answered by drinking from any water in the world with bare hands. Hunger lasts about two days and is answered only by food. | Hannah, Meeting 2 |
| Food and drink restore health by keeping a dwarf sated, never as an instant cure. | Hannah, Meeting 2 |
| Only dwarves have hunger and thirst at first. Wild creatures and mounts never starve. | Hannah, Meeting 2 |
| A dwarf whose health runs out comes back at its camp. It drops everything it carries and wears where it failed, and the items vanish like any dropped item. | Hannah, Meeting 2 and the correction on dropped items |
| A dwarf is tired from the moment either need falls below a third. A tired dwarf cannot run or swim fast, collects and strikes at three quarters of strength, and its strike lands later. | Hannah, Meeting 2, round 2 and Q7 |
| Effort costs per action, as in Minecraft: sprinting, jumping, swimming, breaking a block and attacking. Of the actions Minecraft does not have, climbing, rolling and working a crank cost. The hook, gliding, riding and placing are free. | Hannah, Q8 and Q9 |
| When Hannah says "like Minecraft", the Minecraft behaviour is taken whole. A difference is named only where a project rule or a decision of hers forces it. | Hannah, the correction on dropped items |
| Slices of the body: health and the camp first, thirst second, hunger third with the first food, breath fourth. | Hannah, Meeting 2 |
| Nothing kept gets worse: nothing spoils or withers. The one exception is that a hearth or furnace burns fuel, as in Minecraft. This study owns fuel. | Hannah, Q2 |
| A dwarf never picks up and places a water source. Water comes home by building beside water, a channel, a rain catcher, a pump, or a vessel filled by hand. Any water quenches thirst for now. | Hannah, Q3 and Q4 |
| A sleep moves the clock and the weather and nothing else, as in Minecraft. Growth, stations, hunger, thirst and health stay as they were. | Hannah, X1 and X4, which take back Q6 |
| An ability is one thing a creature does or undergoes. Use, breaking and placing are abilities, so any creature that a plugin gives them to can do them. | Hannah, Q1 and Q27 |
| Every harm goes one path, and armor is an ability on that path. Worn armor adds to a body's weight, which is read only when bodies act on each other. What is in the pack adds nothing. | Hannah, Q10 and Q11 |
| Every shaped block is declared by hand as its own block, as in Minecraft. Custom models exist from the start. | Hannah, Q22 and Q23 |
| A block may keep a sparse record in its region and answer a use. A broken holder drops what it held. A block that loses its support breaks and drops its item. | Hannah, Q25 and Q27 |
| Everything that depends on ticks happens only where the world runs: growth, grass, fire, weather's cover, stations, a hearth's fuel, fire boxes, machines, hoppers, lying items and creatures coming back. A place that was away goes on from where it stopped. How far the world runs is its own setting. | Hannah, X1 and W1, which take back Q24 and point 30 |
| Fire spreads and burns blocks, as in Minecraft. | Hannah, Q29 |
| The hook is just a gadget, with no special treatment. Its approved feel and numbers stand. | Hannah, Q19 |
| How a station without fire is worked depends on the kind of station. The numbers of a made thing sit on its material. A pack holds kinds only, with no data on a single piece. | Hannah, C1 to C3 |
| Time empties both needs, and actions cost on top, at a fifth of Minecraft's costs. Thirst falls two points where hunger falls one. A dwarf may sleep at any time, at a bed or a hearth. | Hannah, B1 to B4 and H1 |
| The creatures of a territory always come back over time. Every realm has a food that needs no kill. Some materials come only from fighting a creature, and the materials that keep the most magic come only from creatures of magical land. | Hannah, L2, L3, F6 and M12 |
| A mount must be tamed and wear a saddle before it can be steered, as in Minecraft. It waits where its dwarf got off or failed. A mount whose health runs out dies for good and drops its saddle. A rider breaks, places and uses from the seat. | Hannah, L5, L6, F13 and L12 |
| Machines run on a summed budget, as in the Create mod. A fire box turns a machine while it burns fuel. Machine components break and place blocks. A hopper takes in items lying on it and passes them to the next holder, as in Minecraft. A pump moves counted water through pipes into tanks. The first machine is the mill: a water wheel and a millstone. | Hannah, E1 to E4, E10 and E12 |
| The glider keeps the material of its frame, and that material changes how it flies. A lamp is a gadget, and so is a shield. A map and a compass need no gadget. | Hannah, E6, R5, R8 and F12 |
| A drop may be by chance, as in Minecraft. A layer that weather laid gives its material. Flowing lava that water touches becomes stone, without end. A recipe appears when a dwarf first holds one of its ingredients. Shortcuts change only when the player sets them. | Hannah, C4 to C7 and K7 |
| On the screen the held item is at the bottom left with the hot bar above it. Each component of the screen has a setting, Dynamic, and every component shows all the time at first. Coordinates are on a debug screen on F3. | Hannah, R11, X2 and X3 |
| Tools strike too, harder than a bare hand. A weapon head's material is a trade-off between heavy and quick. A station may name plain tests of its place. There are no plans and no volume tools in creative play. | Hannah, F10, F11, H10 to H12 |
| The right button uses the aimed block and places while sneaking. A weapon aimed at a block breaks it at the speed of bare hands. Drinking from aimed water needs an empty or greyed shortcut. A beam set upright is a post and a panel laid flat is a board, one kind each. Among creatures only dwarves break and place at first. | Hannah, H2 to H5 and H7 |
| Weather lays real layers of snow, ash or sand and takes them away again. Grass spreads, trees need planting, and surface food plants need open sky, which leaves and glass let through. No drinkable water is promised anywhere, also not at the start. Rain leaves puddles that quench thirst. | Hannah, W3 to W5, W9, W10, R6 and R13 |

body-danger-failure owns the needs and what tired does. Decision 44 says what follows for collecting.

## Agreed

The numbers are the decision numbers that other studies quote.

**Meeting 1, 2026-12-25.** Hannah said yes to questions 1 to 4 and 6 to 8 as recommended, and changed question 5.

1. **Creative and progression are two ways to play the same world**, switched in the menu at any time. There is one set of rules. Creative waives every cost, and also harm, hunger and thirst.
2. **Everything carried is a count of pieces, and a piece is a material in a form** (mantle oak as log, board or rod). Tools and containers are forms too, with parts filled by materials.
3. **Withdrawn.** It read: a collected piece goes straight into the pack in one step, and nothing ever lies loose in the world. Hannah later said she had misunderstood the question. The correction on dropped items, below, replaces it.
4. **Collecting takes a short time set by toughness, and the technique decides what you get.** Bare hands are always enough for soft and loose things. Tools add techniques and speed. **Nothing made wears out**, weapons included. A block is never destroyed for nothing.
5. **The pack is limited by volume, not by the number of kinds, and it is very large. No stack has a size limit. A hotbar slot is a shortcut linked to a kind and can use up the whole amount of that kind.** Hannah's words: "so i was thinking about volume based storage not kind based. And yes the dwarf would have a fucking massive pocket to hold all that. Hotbar is a shortcut linked to a kind, it can consume all the amount of that item. Ie no size limited stacks". The recommendation, a limit on the number of kinds, was rejected. The unit of volume, the size of the pack and what takes room were settled in round 2, below. The coordinator reads "no weight and no effect on movement" as still holding, because she did not change that part.
6. **Simple shaping is made by hand from a list. Every change of substance happens at a station placed in the world.** There is no crafting grid.
7. **Rock, sediment and bone never come back once taken. Living things regrow only from a living part that was left or planted.** No deposit refills on a timer. This is about rock, sediment, bone and plants. The creatures of a territory always come back over time (L2), so what a creature drops renews. Two later answers narrow it to the ground: what weather lays gives its material without end (C5), and flowing lava that water touches becomes stone without end (K7). Bone is the one material with no source.
8. **First slice:** the switch between creative and progression, a pack with counts that survives save and reload, timed collecting by hand, placing that spends pieces, and one hand-made tool (a loose stone bound to a branch) that makes logs collectable. No stations and no new shapes.

**Meeting 1, round 2, 2026-12-25.** Hannah changed three of the eight questions, the first three points below. For the rest her words were "yes to the rest of collect-carry-make round 2", given after she had seen the corrected questions on the unit, the words and what takes room.

- **10. Each cut is its own worked form.** A slab, stair, post, beam or panel is made ahead and carried as its own kind, like a log or a board. Hannah's words: "no, each is its own worked form". The recommendation, a cut that is never carried and is chosen while placing, was rejected.
- **37 and 38. The amount is always shown, as an amount and not as a volume.** Hannah's words: "no it should always show the relevant amount number (not volume, amount)". The recommendation, a fullness bar that stays out of sight until the pack is nearly full, was rejected. The coordinator's reading, not her words: every hotbar shortcut always shows how many pieces of its kind the dwarf carries. What the screen shows about the room left in the pack was not decided here. Round 4 decided it (Q16).
- **24. There are slots for armor and for gadgets. Weapons and tools sit in the hotbar, like building blocks.** Hannah's words: "we are gonna have slots for armor and gadgets. Weapons and tools need to be in the hotbar as building blocks". The coordinator's reading, not her words: the grappling hook and the glider are gadgets.
- **9 and 34. One unit for amount and room.** Every piece holds a whole number of parts of its material, eight to a full block, and that number is the room it takes in the pack. A slab holds four, a stair six, a thin cover one. No step, cutting included, returns more parts than it took, except growth. On screen an amount stays a count of pieces.
- **Words for the glossary:** material (what a thing is made of: birch, slate), form (what it is made into: log, planks, rod), cut (a worked form with its own shape: slab, stair, post), piece (a material in a form), part (an eighth of a block of material) and pack. The `Material` capability in the code, which says how a block is drawn, becomes `Look`.
- **35. The pack holds about 4,000 blocks**, a solid cube of stone 16 blocks on a side, as a setting of the creature that is tuned by walking.
- **36. Everything in the pack takes room by its parts**: stone, tools, weapons and food alike. A piece that sits in an armor or gadget slot is out of the pack and takes none.
- **18 and 39. A store, a station and a mount's bags are each a holder with its own room**, counted like the pack and without slots. Pieces move between holders in the one step already agreed. Bags are reached at the mount, and a collect always fills the collector's own pack. Since the correction on dropped items a collect drops an item, and the pickup fills the pack of whoever picks it up. Bags are still filled only by hand, at the mount.
- **37 and 38, the rest.** A shortcut keeps its kind when the amount runs out and shows it greyed until more arrives. A shortcut is set by dragging from the pack or by picking the piece aimed at. A refused collect says why at the crosshair.
- **17. In progression play there is one grappling hook, with its settled numbers whatever it is made of.** The coordinator's reading: this was part of "the rest". Replaced in round 4: the hook is just a gadget (Q19, below).

**Meeting 1, round 3, 2026-12-25.** Hannah commented on four of the eight questions. The rest was asked again in round 4 and is answered below.

- **40. A cut is made by crafting.** Hannah's one word on where a cut is made: "Crafting". The coordinator's reading, not her words: a cut is a recipe like any other, in the list of things made by hand that Meeting 1 decided. She said nothing about a key that makes more without opening the list, so it is not accepted.
- **41. No offcuts. Things can be cut further.** Hannah's words: "no offcuts but things can be cut further". The recommendation, that what is left over comes out as offcuts, was rejected. Not decided here: what happens to parts that a cut does not use. Round 4 decided it (Q17). The agreed rule still holds that no step returns more parts than it took.
- **17 and 24. In creative play a gadget is an item in the creative inventory that the player has to equip.** It is not granted at once. Hannah's words: "It actually is an item in the creative inventory the player has to equip. Think of minecraft and baubles amulets, samething".
- **13. A recipe may ask for a specific material or for any item with a tag.** Hannah's words: "Like in minecraft, it depends. Some recipes might ask for a specific wood, other ask for any item with the tag wood". The recommendation, roles and grades and never a named material, was rejected as a rule. Whether grades exist beside tags was not decided here. Round 5 decided it (C2).

Hannah points to Minecraft three times in this round. This page takes that as a signal for how making should feel: recipes, tags, items that are equipped. It does not copy Minecraft where a decision of hers says otherwise.

**Correction: dropped items, 2026-12-25.** This replaces decision 3.

- **42. Items lie in the world as in Minecraft. A dwarf can drop items, and breaking something drops it.** Hannah's words: "I misunderstood it. You can drop items like in minecraft. Breaking stuff drops it".
- **31. A dwarf that fails drops everything, what it wears included, and a dropped item vanishes after a time.** Hannah's words: "Like minecraft, items drop, if you dont get there in time they will despawn like any dropped item". Asked whether the armor and gadget slots should be spared: "That does not even make sense considering I said "like in minecraft"".
- **The working rule.** When Hannah says "like Minecraft", the Minecraft behaviour is taken whole as the starting point. No different rule is recommended for a part of it, and the part is not asked again. The only exception is a project rule that forces a difference. Then the page says so plainly and proposes the nearest thing that keeps the feel.

**Meeting 1, round 4, answered by question dialog, 2026-12-25.** The Q numbers are the ones Hannah saw. Each answer is the option she picked.

- **42 (Q14). A dropped item is a pile that its region holds as data.** It falls straight down and rests, and never slides or rolls. The client draws the toss, the fall and the bobbing. Picking up, the five minutes, waiting where the world is not running and being carried by flowing water stay as in Minecraft.
- **42 and 38 (Q15). Piles of one kind that meet merge into one pile of any amount. X drops one piece of the selected kind, and Ctrl+X the whole amount.** Picking up takes what the pack has room for and leaves the rest lying.
- **37 (Q16). The room left shows on the pack screen only**, as blocks used and total, with a short notice near the hotbar when an item cannot be picked up for lack of room.
- **41 (Q17). A cut loses the parts it does not need.** One block gives one stair, and the parts left over are gone. The recommendation, recipes that use every part, was rejected. Cutting still goes only toward smaller forms, and there are no offcuts.
- **24 (Q18). Three gadget slots that take any gadget**, so the kit is a choice. Armor takes Minecraft's four slots: head, chest, legs and feet.
- **17 (Q19). The hook is just a gadget.** Hannah's words: "A hook is just a gadget. No special treatment. We just have the hook by default now because we are testing the game". The coordinator's reading: the hook is crafted and equipped like any other gadget, a new dwarf does not start with one in the designed game, and nothing guarantees a cheap recipe near every start. Its approved feel and numbers stand.
- **12 (Q20). No ladder of tools.** The kind of tool decides what it can break, and a better head only works faster. New materials open through a new kind of tool or a station.
- **43 (Q21). What the proof promises.** Not asked, because it follows from her decisions. The coordinator's reading: no step ever duplicates a piece, also across a restart, and a piece leaves the world only by a named exit. The parts a cut loses are one of the exits.

**Meeting 1, round 5, answered by question dialog, 2026-12-26.**

- **16 (C1). How a station without fire is worked depends on the kind of station.** Hannah's words: "Depends on the kind of station". The coordinator's reading: there is no one rule. Each kind of station declares how it is worked: only while a crank or a machine drives it, at once from a list, or alone over time.
- **14 (C2). The numbers of a made thing sit on its material.** As in Minecraft's tool materials, a material states a few small numbers once, and each tool, weapon or part declared with that material reads them.
- **23 (C3). Kinds only.** Two equal pieces are always one kind with one count. A full and an empty waterskin are two kinds.

**Meeting 1, round 6, answered by question dialog, 2026-12-26.** It closed the meeting. Three of the four answers went against the recommendation.

- **45 (C4). A drop may be by chance.** As in Minecraft, a drop may come only sometimes or in a varying amount, so a rare find can hide in a common block. The recommendation, a yield that is always the same, was rejected.
- **46 (C5). A layer that weather laid gives its material.** It is a block like any other, so snow, ash and sand never run out where weather lays them. "Sediment never comes back once taken" now holds for the ground, and not for what the sky lays.
- **15 (C6). A recipe appears when the dwarf first holds one of its ingredients**, as in Minecraft's recipe book, and the list shows what is still missing.
- **38 (C7). Shortcuts change only when the player sets them.** A free one stays free, and a new dwarf sets its first shortcut before it can place. The recommendation, a bar that fills by itself and leaves one free, was rejected, and so was the Minecraft option.

**Taken back after the rounds (X1 and X4).** Hannah's words: "Honestly let's simplify and all events that depends on ticks only happens in loaded terrain. Single rule for everything (sleeping also no longer catches up ticks)". Nothing catches up, by arithmetic or by chance: no station, no fuel, no plant, no pile, no machine. A sleep moves the clock and the weather and nothing else. Every catch-up that this page had built on Q6, Q24 and point 30 is removed.

The other answers of the dialog that this study builds on are in the table of settled things above, with the question each came from.

## Open decisions

Six words are agreed: material, form, cut, piece, part and pack. Proposed beside them, for the glossary if they survive: the **stock** of a piece is how many parts it holds. A **holder** is anything that owns pieces. A **technique** is one way to take or work a material, such as dig, chop, lift or split. **Making** turns pieces into other pieces, and a **recipe** is one way of making. **Crafting** is Hannah's word for making by hand from the list. A **station** is a placed block where a material changes substance. A **gadget** is an item that is equipped into a gadget slot and works from there. A **pile** is a dropped item: one kind and a count, lying at a place. Where Hannah says item, this page says piece. In a declaration, `defitem` names a kind that cannot be placed.

Decisions keep their numbers, because other studies quote them. 1 to 8 are agreed above. 9 to 22 were the first tree. 23 to 30 came after Round 0, 31 to 33 after the review, 34 to 39 after Meeting 1, 40 and 41 after the answers to round 2, 42 to 44 after the correction on dropped items. Round 2 asked 9, 10, 17, 18, 24 and 34 to 39, and all of it is answered. Round 4 asked 12, 17, 24, 37, 41, 42 and 43, and all of it is answered. Round 5 asked 14, 16 and 23, and all of it is answered. 45 and 46 came after the answers of 2026-12-26. Round 6 asked 15, 45, 46 and one point of 38, and all of it is answered. The meeting is closed. What is still open stands at the end of this page, under "Open questions (not asked)", each with a default. A decision that is agreed says so and keeps only what follows from it. A decision that another meeting settles says so.

### How the agreed decisions are meant to be built

These are sketches and consequences. They are proposals.

**The switch (1).** It is a state of the one character, saved with the world. It covers costs, harm, hunger and thirst. That settles D22 of body-danger-failure and free flight in reaching-the-realms. Creative play has no volume tools (H12), and coordinates are on the F3 screen in either way of play (R11).

**Kinds, declared by hand (2, 10 and Q22).** Every kind to carry is declared by hand, as in Minecraft. The sketch that this study shared with blocks-that-do-things is gone with Hannah's answer to Q22: a material declared once, a form declared once, and every pair worked out by the engine.

- A kind that can be placed is a block. blocks-that-do-things owns how a block is declared, its shape included. An oak slab is one block, declared beside oak planks and the oak stair.
- A kind that cannot be placed is an item: a rod, a tool, a food, a gadget. It is the first declaration that is not a block, and it arrives with the first slice. This study owns it.
- What this study needs on every kind, block or item, is small: its stock in parts, its tags, and the material and the form that it says it is.

```elixir
# A material, declared once, for its numbers only (C2, decision 14).
defmaterial Oak do
  %{numbers: %{speed: 1, edge: 0, heft: 2, protection: 1, toughness: 2, suppleness: 1, magic: 0}}
end

# A block, declared by hand. Shape, look and the rest belong to blocks-that-do-things.
defblock OakSlab do
  %{material: Oak, form: :slab, stock: 4,
    tags: ["wyram:wood", "wyram:slab"], ...}
end

# An item: a kind that does not sit in a place.
defitem HazelRod do
  %{material: Hazel, form: :rod, stock: 1,
    tags: ["wyram:wood", "wyram:rod", "wyram:supple"]}
end

# A recipe names one result and is written by hand, as in Minecraft.
defrecipe OakSlab do
  %{from: [{OakPlanks, 1}], gives: {OakSlab, 2}, by: :hand}
end

defrecipe OakStair do      # two of the eight parts are lost (decision 41)
  %{from: [{OakPlanks, 1}], gives: {OakStair, 1}, by: :hand}
end
```

Names are illustrations.

- "Material" and "form" stay the agreed words for what a kind is made of and what it is made into. In a declaration a kind names its material and its form. The material is a small declaration of its own that carries numbers and nothing else (C2, decision 14). The form is a plain field. No kind is worked out from either. The pack screen reads them for its rows and columns (decision 38).
- What the kinds of one wood share, such as the tag `wyram:wood`, each kind states again. A plugin's new stone gets no cuts for nothing: its author declares each cut and each recipe. That is the price of Q22, and it is Minecraft's.
- How many block numbers a shape needs is counted by blocks-that-do-things (their D1). Declaring by hand does not change it. An earlier figure on this page, "about a thousand", was wrong.

The word is settled in round 2. "Material" means birch, as in ADR 0010. The capability that says how a block is drawn becomes `Look`.

**Dropped items (42, replaces 3).** Items lie in the world as in Minecraft. The table starts from what Minecraft does, looked up on 2026-12-25 (see Prior art), and names each point where something forces a difference.

| Point | Minecraft | Here |
| --- | --- | --- |
| Breaking | The block is gone and its item lies where it was. | The same. One step removes the block and creates the item, or does neither. |
| The wrong tool | The block breaks and drops nothing. | Different, by Hannah's decision 4: a block is never destroyed for nothing. The collect is refused and the block stays. |
| Picking up | By itself, when the item is within 1 block to the side of the player and half a block above or below. | The same, for any creature that lists collecting. The engine decides it. |
| Delay | Half a second after an item appears. Two seconds for an item the player threw. | The same. |
| How long it lies | 5 minutes, counted only while its chunk is loaded and running. | The same. The 5 minutes count only where the world runs around a character. How far that is, is a setting apart from how far the world is shown, as in Minecraft (W1). A region kept loaded only by its liquids does not count. Elsewhere the item waits, as everything that depends on ticks does (X1). A sleep does not use the time up: it moves only the clock and the weather, as in Minecraft (X4). |
| Merging | Items of one kind that touch become one stack, up to the stack limit. | The same without a limit, because no stack has one. A pile holds any amount. |
| A full inventory | As many as fit are taken. The rest stays on the ground. | The same, with room counted in parts. Nothing is refused. |
| The drop key | Q drops one of the held stack. Ctrl+Q drops the stack. Dragging a stack out of the inventory window drops it. | The drop key drops one piece of the selected kind. With Ctrl it drops the whole amount of that kind, and so does dragging it out of the pack screen. The key is X, because Q is the roll here. Decided (Q15). |
| What destroys an item | Lava, fire, cactus, explosions, falling out of the world. | Lava, fire and falling out of the world. Others when they exist. |
| Water | An item floats up in still water and is pushed by flowing water. | It rests at the surface. Flowing water carries it along, one cell at a time on the region's step, once water flows. That is a change to the region's table and needs no physics per item. Decided (Q14). |
| What else moves it | A bubble column lifts an item. Pistons and explosions push it. | A pile moves only by whole places, on the region's step. It falls when the block under it goes. Flowing water carries it. Proposed: strong rising air, from a vent or a lift of magic, raises it one place a step, as a bubble column does. Wind, a push and a strike do not move it. |
| A hopper | It takes in items that lie on it and passes them to the next holder. | The same (E4). A pile in the place above a hopper passes into it, as many pieces as the hopper has room for. |
| Failure | Everything carried and worn drops where the player died and scatters (from memory). | The same, by decision, without the scatter. One pile per kind, all in the place where the dwarf failed. Piles of different kinds share a place, and the client fans them out for the eye. |
| A fallen creature | Drops its items where it fell. | The same. |
| Creative play | Breaking drops nothing (from memory). | The same. |

Where a project rule forces a difference:

- **No process and no physics per item.** A dropped item is a pile: a kind, a count, a place and an age. Its region holds all its piles as data beside the chunks. A pile falls straight down to the first place that can hold it and rests there. The engine works that out with one batched query to the native side, when the pile appears or when the block under it goes. The client draws the toss, the fall and the bobbing. A pile never slides or rolls.
- **No timer per item.** A region keeps one clock that counts the time it has run where the world runs around a character, and a queue of piles ordered by the time they end. Each step of the region removes the piles that are due. When the region stops running, its clock stops, and the piles are saved with the region.
- **Authority.** The engine decides every pickup. Each step, the creatures that list collecting send their positions to their regions in one message. The region answers with what each one picks up.
- **Batches to the renderer.** Each step a region sends one packed message with the piles that appeared, changed their count, moved or went, and why they went: picked up by which creature, vanished or destroyed. The client flies a picked pile to its collector. A region that comes into view sends all its piles once. The renderer never asks.
- **Generic.** Picking up belongs to collecting, which any creature of any plugin can list (decision 33). A pile does not know what a dwarf is. A hopper picks up through the same step (E4). It is a block of the region that holds the pile, so its pickup needs no message.

A pickup has two sides, because the pile belongs to a region and the pack to a character. The region takes the pieces off the pile and hands them over with a numbered receipt. The pack adds them once and confirms. Until then the region keeps the receipt, also in its save. After a restart an unconfirmed receipt puts the pieces back on the ground. So a pickup never duplicates and never loses, whatever is interrupted. A pile that falls from one region into another is handed over the same way.

Three cases follow.

- *What a creature yields.* As life now has it: a creature that dies is gone after a moment, and what it leaves drops as items where it fell. A kind declares its drops, which may be by chance (C4). A mount that dies drops its saddle (F13). What a living creature lays or sheds drops beside it, and a vessel used on a living creature fills. No body is skinned or butchered in turns.
- *A felled tree, and what hangs on a block.* A tree is taken log by log, and each log drops as an item. Decided since (Q25): a block that loses its support breaks and drops its item, as a torch does in Minecraft. Loose material falls place by place and rests as a block, and drops as an item only where it cannot rest. A broken holder drops what it held (Q27).
- *Running out of health.* A dwarf that fails drops everything, what it wears included (decision 31).

Loose shards and plates are generated blocks that a hand can pick, and breaking one drops it. So are the single loose bones of a trail (H5 of reaching-the-realms). Moving pieces between holders, such as the pack and a store, stays one step that is applied once.

**Harvest as data (4).** A block declares what each technique removes, what it yields and what it leaves behind. Time comes from the material's toughness and the tool. The engine counts the time in its own steps and stores no progress in the block. An interrupted collect changes nothing. A finished collect drops its yield at the place of the block. A collect that cannot work, for lack of the technique, is refused with a reason the player can read, and the block stays. A full pack refuses nothing: the item lies until there is room or its time ends. A technique comes from the tool in the hand, from the creature itself (decisions 12 and 33) or from the machine component that breaks (E3). Anything in the hand that is no tool counts as bare hands. A yield may be by chance (C4, decision 45): a technique then declares a few outcomes, each with its chance.

```elixir
harvest GrassBlock, by: :lift, yields: [{Turf, 1}], leaves: Soil
harvest GrassBlock, by: :dig,  yields: [{Soil, 1}], leaves: :nothing
harvest Log,        by: :chop, yields: [{Log, 1}],  leaves: :nothing

# A yield by chance: one outcome is drawn, and the chances add up to one.
harvest Gravel,     by: :dig,  leaves: :nothing,
  yields: [{0.9, [{Gravel, 1}]}, {0.1, [{Flint, 1}]}]
```

**The first slice and the first save (8).** The pack is the first thing the engine saves for a character. body-danger-failure can put health and the camp into the same record (their D19). The first slice now needs dropped items: breaking drops a pile, the dwarf picks it up by walking near, the pile vanishes after its time, and piles are saved with their region. The drop key belongs in the same slice, since it is the only way to put a piece down without placing it. What a failed dwarf drops arrives with the first slice of body-danger-failure.

### 9. How amounts are counted

Agreed in round 2: every piece holds a whole number of parts of its material, eight to a full block. No step, cutting included, returns more parts than it took, except growth. On screen an amount stays a count of pieces.

What follows. Eighths match the drawing scale of the Surface studies, and blocks-that-do-things already states each shape's stock that way. A slab holds four, a stair six, a thin cover one, a narrow bone tip two. "A small offcut cannot return a full log" becomes one rule that can be proven: no step increases the parts of a material, except declared growth. Decision 34 makes the same number the room a piece takes. Since Q17 a cut may return fewer parts than it took: the parts it does not need are lost (decision 41).

### 10. Where a cut happens

Agreed in round 2: every cut is made ahead and carried as its own kind. The recommendation was the other option, a cut chosen while placing.

What follows.

- Each cut of each material is a block of its own, declared by hand (Q22). An oak slab and a birch slab are two blocks.
- Which worked forms come first is D7 of building-and-habitation. Its first cuts are four beside the full block: slab, stair, beam and panel, with a post as an upright beam and a board as a flat panel. With a log or raw rock beside them, four woods and three stones are about 40 kinds of building piece. Room is no issue, since a slab takes its four parts either way. The hotbar and the pack screen have to carry the load (decision 38).
- Where a cut is made is decision 40. What cutting returns, and whether a cut can be worked again, is 41. Taking a placed cut back is 11.

### 11. Taking back what was placed

Round 3 asked this (Q3) and it was not answered. Minecraft answers it, so it is no longer asked: a placed block is broken like any other block and drops itself. A slab drops a slab.

What follows. Taking back is collecting. It takes the time that the material's toughness and the tool set, wherever the piece stands and whoever placed it, and it needs the technique that the material needs. No place records who put a block there. A lifted beam is reused elsewhere, as the Surface studies say. A wall already filled with daub drops a filled wall, because its material was spent.

The earlier proposal, that worked and made forms come back at once and without a tool, is withdrawn. It was a rule of its own for one part of breaking. building-and-habitation asks that a worked piece comes back whole and quickly. Whole is given. Quickly is a matter of toughness and tools. Which button breaks, and with what in the hand, is their D8.

### 12. What a tool is

Decided (Q20): no ladder. The kind of tool decides what it can break, and a better head only works faster. New materials open through a new kind of tool or a station. Minecraft's ladder of wood, stone, iron and diamond is not taken, because the settled principles say that tiers are not one ladder of better materials. That nothing made wears out is agreed (4). That tools and weapons sit in the hotbar is agreed (24).

What follows. A tool is a kind declared by hand. It says which techniques it grants and how fast it works. No block is ever closed to a tool because its head is too soft: a stone axe stays slow, never useless. What opens new materials is a tier as a capability (decision 21). The answer is worded for tools. combat asks the same for weapons, that no material is too soft to hurt a creature, and the second review keeps Q20 as the one answer for both. The number for "faster" sits on the material of the head (C2, decision 14). Decided since: a tool strikes too, harder than a bare hand, as in Minecraft (F10). The material of a weapon's head is a trade-off, heavy with a harder push and a longer cooldown or quick and keen, so no material replaces another (F11).

### 13. What a recipe asks for

Agreed in round 3: a recipe may ask for a specific material or for any item with a tag. The recommendation, roles and grades and never a named material, was rejected as a rule.

What follows. An input of a recipe is a count of one named kind, or of any kind that carries a tag. Tags sit on each kind (`wyram:wood`, `wyram:planks`). A recipe never asks for a number. Where it needs supple wood, supple is a tag.

A recipe names one result, as in Minecraft, where any planks give the same chest and oak planks give oak stairs through a recipe of their own. Hannah's answer was "it depends". An earlier version of this page had one recipe serve every material and let the result keep the material of an input. That went with the derived pairs (Q22). A thing that should show what it is made of is declared once for each material, with a recipe each: a hazel wattle panel from hazel rods. That keeps a material's identity through making (ADR 0010), at the price of one recipe per material. A recipe names its station by tag and at most one condition that the station reports, such as being driven, which engineering asks for.

```elixir
# Any kind with a tag gives one fixed result.
defrecipe Handle do
  %{from: [rod: %{tag: "wyram:rod", count: 1}], gives: {Handle, 2}, by: :hand}
end

# A specific material gives a specific result. Only lantern bark will do.
defrecipe LanternShade do
  %{from: [{LanternBarkSheet, 2}], gives: {LanternShade, 1}, by: :hand}
end
```

### 14. Which properties a material has

Decided in round 5 (C2): the numbers of a made thing sit on its material. As in Minecraft's tool materials, a material states a few small numbers once, and each tool, weapon or part declared with that material reads them. The other choices, numbers on each made thing and a thing built from its parts, were not picked.

What follows.

- A material is declared once, for its numbers only. Tags stay on each kind, and a recipe asks for a kind or a tag and never for a number (13). A trait that only answers yes or no is a tag, stated by hand on each kind: supple, cleaves.
- A number is a small whole number with a name. The engine gives it no meaning. The kind, the timing or the ability that reads it says what it does with it.
- A kind names one material. A slate axe and a flint axe are two kinds declared by hand, each with a recipe, and each reads its stone. A thing made of two materials names the one that sets its numbers: an axe its head, a glider its frame (E6).
- So "slate is tough and heavy" is said once and holds for every slate thing. That is how a player learns a material.

**Where the numbers start.** Minecraft's tool material states how many uses a tool has, how fast it mines, how hard it hits, which blocks it may mine and how well it takes an enchantment. Its armor material states how much each piece protects and how well it resists a push (from memory). Two of these are not taken: the uses, because nothing made wears out (4), and the blocks it may mine, because there is no ladder (Q20). The rest is the starting point, under the names the reading teams already use. The glider's three traits come from E6, where Minecraft has no answer.

Proposed first numbers, each from 0 to 3, as magic already counts. One fact about a material can serve several readers.

| Number | What it says | Who reads it |
| --- | --- | --- |
| Speed | How fast it works | How fast a tool with a head of it collects (12). |
| Edge | How hard it hits | The harm of a weapon (combat). |
| Heft | How heavy it is | The push of a weapon and how well armor withstands one (combat). The weight a piece of armor adds (24, body-danger-failure). How far a glider with a frame of it carries (E6). |
| Protection | How much it stops | How much a piece of armor lowers a harm (combat). |
| Toughness | How hard it is to break | The time to collect its blocks (4). How fast a glider with a frame of it dives (E6). |
| Suppleness | How far it bends | How tightly a glider with a frame of it turns (E6). |
| Magic | How much magic it carries | Whatever magic computes with it. |

The names heft and edge are combat's, and the glider's three traits are engineering's. This study owns only the contract: a named small number on a material, read by name. Each reading team owns what its reader computes and may rename its number. A number is added on the day something computes with it, and not before. The first slice needs speed and toughness only.

Decided since. The material of a weapon's head is a trade-off (F11), which edge and heft carry between them. The material of shafts and gears sets the top speed of a network, so a wooden train is slow and bone or metal runs fast (E11). That is one more reader, and engineering says which number it reads. The materials that keep the most magic far from magical land come only from creatures of magical land (M12), so the highest magic number belongs to drops and never to a block of the ground.

### 15. How a dwarf comes to know what can be made

Decided in round 6 (C6): as in Minecraft's recipe book, a recipe appears when the dwarf first holds one of its ingredients, and the list shows what is still missing. The other choices, every recipe from the start and a recipe that appears only when every ingredient was held, were not picked.

What follows.

- A character keeps the set of kinds it has ever held. It is saved with the pack and only grows. A recipe is in the list when one of its ingredients is in that set. An ingredient asked for by tag counts when any kind with that tag was held.
- "Held" means that the kind entered the pack. A kind in a store or lying on the ground does not count.
- A missing ingredient in the list is a lead to follow. The world carries more leads: a potter's star marks clay, a row of birches marks an old trunk.
- There is no crafting grid (6), so the list is the only way to make a thing. In Minecraft a recipe that the book does not yet show can still be laid out by hand. Here a recipe that is not in the list cannot be made. That is the one difference, and decision 6 forces it.
- A failed dwarf loses its pack and keeps what it knows.
- In creative play every recipe is listed, as every kind is.
- A recipe learned from a find in the world waits with cities, as samples and local knowledge do.

### 16. Stations

Settled since: a station is a placed block that is a holder with its own room (round 2). A block may keep a sparse record in its region and answer a use, and a broken holder drops what it held (Q27). A station works only where the world runs, and a sleep does not move it (X1, X4). A hearth or furnace burns fuel, as in Minecraft (Q2). A station may name plain tests of its place, so each realm has work that is done best there (H10). There is one station per change of substance.

Decided in round 5 (C1): how a station without fire is worked depends on the kind of station. Hannah's words: "Depends on the kind of station". There is no one rule. Each kind of station declares its way.

**A station with fire.** Decided, as Minecraft's furnace. Pieces go in, the fire burns fuel while it has something to work on, each piece takes its time, and the result waits inside. It works alone for as long as fuel and input last (decision 32).

**A station without fire** declares one of three ways.

| Way | What happens | Known from |
| --- | --- | --- |
| Driven | It works only while something turns it: a dwarf who holds its crank, which costs effort (Q9), or a machine. | The Create mod's millstone (from memory) |
| At once, from a list | The station only has to stand there. Using it opens its list, and the result comes at once, like crafting by hand. | Minecraft's stonecutter and loom |
| Alone, over time | Pieces go in and the result waits inside after a while, with no fuel and no drive. | Minecraft's campfire |

The way belongs to the kind of station and never to a recipe, so one station has one way. A recipe names its station by tag (13).

**Which first stations use which.** Proposed with engineering: alone for heat and for waiting, a hold or a drive for force.

| First station | What it does | Way |
| --- | --- | --- |
| Hearth or furnace | Cooks food, chars wood, fires clay, smelts | Alone, on fuel (decided, 32) |
| Millstone | Grinds grain and stone | Driven (decided as the first machine, E12) |
| Vat | Soaks, tans and steeps | Alone, over time |
| Frame | Weaves and binds | At once, from a list |

The hearth comes first, with cooking (27). Decided (E12): the first machine is the mill, a water wheel that turns a millstone. It serves hunger, and it waits for pieces and stations to exist. So the millstone is the first driven station, its first recipe grinds a grain into flour, and bread is flour cooked at the hearth. The others come when their materials do. Sawing a log into planks is shaping and stays in the list made by hand (6, 40), so there is no saw station.

**Where a station works (X1).** A station holds its input, its output and how far the piece in work has come, saved with its region. It works only where the world runs around a character. When its place stops running, the station stops where it is: the piece in work keeps its progress, and a lit piece of fuel keeps the time it has left. When the place runs again, the station goes on from there. Nothing catches up, and a sleep moves nothing (X4). So a home works only while a dwarf is within the distance the world runs, as in Minecraft. A station that works at once is not touched by this. No process per station: a station is a row in its region's table, and the region's step moves the rows.

**Machines at a station.** A driven station is a load on its network, which adds up its drives and loads and stalls as a whole when overloaded (E1). A hopper fills a station and empties it, as in Minecraft (E4), so a chain of stations runs with no hand. Each pass is the step that moves pieces between holders (43). A machine and a hopper stop with their place too (X1). Whether hand work at a crank costs more than Q9 says is for engineering and body-danger-failure.

### 17. Things that grant abilities

Decided (Q19): the hook is just a gadget, with no special treatment. Hannah's words: "A hook is just a gadget. No special treatment. We just have the hook by default now because we are testing the game". This replaces "one grappling hook" of round 2.

The rule: a piece can grant an ability to the creature that carries it in a slot or in the hand. It joins this loop to ADR 0001 with one rule that any plugin can use for any creature.

What follows for the hook.

- It is a gadget declared like any other, with a recipe like any other. The recipe is content, to be written with the first gadgets. Nothing promises that it is made by hand, cheap, or possible near every start.
- A new dwarf does not start with a hook in the designed game. The hook that every dwarf has today is a testing aid. It stays until gadgets can be crafted and equipped.
- A failed dwarf drops its hook with everything else. It has none until it gets its things back or crafts another.
- Its approved feel and numbers stand: F tap and hold, R reel, swing. They are the numbers of that gadget. Nothing stops a plugin from declaring another hook with other numbers.
- In creative play it is an item in the creative inventory that the player equips, as agreed in round 3.

Dropped from this page: "one hook whatever it is made of", "a second hook is refused", the hand recipe that had to be cheap, and the hook as an exception to how a made thing gets its numbers.

### 18. Containers

Agreed in round 2: a store, a station and a mount's bags are each a holder with its own room, counted like the pack and without slots. Pieces move between holders in one step that is applied once. Since the correction a collect drops an item, and the pickup fills the pack of the creature that picks it up. A failing dwarf's mount keeps what is in its bags, as life has it.

What follows. A store holds counts by kind and has room in parts. It has no stack limit, like the pack. How much a store holds is a setting of its block. building-and-habitation asks for a first number, because a store is now the safe place: what is stored stays untouched when a dwarf fails. Proposed and not asked: a first store holds three quarters of a pack, about 3,000 blocks. That is Minecraft's ratio of a chest, 27 slots, to what a player carries, 36. It is a number to tune by play. A dwarf carries no bags: the pack is already very large, and growing it piece by piece is the grind that prior art warns of.

A vessel for a liquid is a made thing whose content is one of its parts. A full waterskin and an empty one are two kinds (decision 26). A dwarf never picks up and places a water source (Q3), so there is no pail. A vessel filled by hand is one of the ways water comes home that her answer names. A broken store drops what it held (Q27). A hopper passes pieces from one holder to the next, as in Minecraft (E4). Each pass is the step that moves pieces between holders, so a store filled by a hopper is counted like one filled by hand.

Decided since (E10): a pump moves counted water through pipes into tanks, as in the Create mod. A tank is a holder of water, and water in a tank is an amount. This page counts it in parts, eight to a block of water, so that a drink and a full skin are one part each (26). Q3 stands: a tank is a block and no dwarf carries it full. How a tank meets flowing water in the world is for engineering and blocks-that-do-things. What a dwarf does at a tank is under "Open questions".

### 19. Taking bone

Not asked. Option B follows from what is decided, so it is the default. It stands under "Open questions" until bone is first collected.

- **A. Every bone block yields the same.**
- **B. Generation is quality, shape is quantity, technique is the choice.** No hidden condition per block. Bone never renews, as agreed. (follows)
- **C. Hidden wear or condition per block.** Ruled out: a pack holds kinds only (C3).

Since C4 a bone block may also give by chance, like any block. The chances are declared with the block and are the same for every block of that kind, so there is still no hidden condition. Bone is the one material with no source: weather lays none and no creature of today drops the bone of remains (7). The first seeker of magic points at the nearest buried remains, so bone is found without digging blind (M9).

Why B follows. Each generation of each lineage is a material, and a material states its numbers once (C2), so younger bone simply has better numbers. Every bone block is declared by hand with its stock (Q22), so shape is quantity. The technique decides what a block gives (4). Bone never renews (7). The youngest remains show a few bones on the surface, and older ones are found by their exposed edges or by digging (R7). Bone of remains is not what a creature drops when it dies. That is a drop of its kind, and it renews with the creatures (L2, F6). A tip holds fewer parts than a shaft. Loose plates and shards come away by hand. Sound bone needs a technique. A whole fitting and a heap of shards are alternative yields from the same block. building-and-habitation proposes that old bone builds and young bone crafts (their D14), which fits.

### 20. Planting, transplanting and growth

Depends on life and on the changing world.

- **A. Transplanting only.** A plant lifted whole is a piece and is placed on ground that carries the right tag. (recommended first)
- **B. Growth in stages** from seed or cutting. (recommended next)

Recommendation: A first, since it is collect and place with nothing new. B needs growth, which is decided since: a plant grows by ticks, and only where the world runs. A plant whose place is away stays as it is, and a sleep does not grow it (X1, X4). So a field grows while a dwarf is near it. Growth needs no year. Grass spreads by itself, and trees need planting (W4). Surface food plants grow only with nothing solid overhead, leaves and glass let the sky through, and food underground has to be plants of its own (W5, W10). What a dwarf plants is content. With drops by chance (C4) the Minecraft way is open: a tree's leaves sometimes drop a sapling. That is the default, under "Open questions".

### 21. Tiers and the progression graph

Decided in substance (Q20): new materials open through a new kind of tool or a station. That is option B. The content waits for the domain teams.

- **A. A tier is a rank of material.**
- **B. A tier is a capability:** a technique or a station that changes what every material can become. (recommended)

Recommendation: B. Hand work, fire, a metal edge and bone treatment are tiers. Oak is in all of them. The player never sees a tier number. Content waits for the domain teams.

### 22. Maps

Decided (R8, R11). Hannah's words on R8: "I actually wanna start with HUD coords, map and compass with no gadget required". Progression play starts with a map and a compass, and neither is made or equipped. Changed since (R11): coordinates are no longer on the screen. They are on a debug screen on F3. The compass is a bar at the top that points to the camp, the map sits at the bottom right, and a large map opens on a key (X3). All of that is written in the section on the screen in [reaching-the-realms](reaching-the-realms.md). None of it is a piece, so this study carries nothing here. An earlier line on this page, that a map and a compass are gadgets when they come, is withdrawn. Local knowledge still waits for cities.

### 23. Whether a piece has private state

Decided in round 5 (C3): no. A pack holds kinds only. Two equal pieces are always one kind with one count. The first slice saves the pack as a list of counts.

- **A. No.** A piece is fully told by its kind. Equal pieces are one kind with one count. (recommended)
- **B. Yes.** A piece can carry data of its own, such as a name, how full it is or a mark of magic. Minecraft's items can.

What hangs off it: a waterskin that is half full, how a pack is saved and proven, how magic marks a piece.

What follows from A. A pack is a list of counts, and the proof that nothing is duplicated stays small. The usual reasons for private state are decided away: nothing made wears out (4), nothing spoils and a working holds no charge (Q2). What is left has another home. A full skin and an empty skin are two kinds. The time a piece of fuel has left belongs to the station that burns it. A thing with a working laid on it is a kind of its own with a recipe, which magic has to build on. B, Minecraft's way, was not picked, so no piece carries a name.

### 24. Armor slots, gadget slots and the hand

Agreed in round 2: there are slots for armor and for gadgets, and weapons and tools sit in the hotbar like building blocks. The recommendation, a few worn places that link to pieces in the pack, was changed. Also agreed: a piece in a slot is out of the pack and takes no room (36), and a dwarf that fails drops what is in its slots (31). Decided in round 4 (Q18): three gadget slots that take any gadget, and armor in Minecraft's four slots.

**What a gadget is.** An item that is equipped into a gadget slot and works while it sits there. It grants an ability to the creature, and that ability's own key or the situation sets it off. It is not used with the two buttons of the hand, with one exception: the right button raises a shield, as [combat](combat.md) has it. The grappling hook is a gadget (Q19). The glider is one by the coordinator's reading of round 2. A lamp is a gadget that glows around its bearer and takes one of the three slots (R5). A shield is a gadget too: it takes one of the three slots and is raised while a weapon is selected (F12). The first slice of magic ships one worn gadget (M4), a seeker that points at the nearest buried remains (M9). This study proposes an air supply as a gadget. A map and a compass are no gadgets: they need nothing made or equipped (R8). The key of a gadget is an action that its plugin declares (L4). Gadgets are also the way out from a creature that chases (point 31 of the decisions), so a dwarf that has lost its kit has lost that too.

**What armor is.** An item that is equipped into an armor slot and works while it sits there. By Q10 it grants an ability that sees a harm on its one path and may lower it. A strike from above meets the head piece, a level one the chest, and a low one the legs and feet (F7), which is what the four slots are for. How much a piece lowers is combat's.

**What the hand is.** A weapon or a tool is a kind like any other. Its shortcut shows its amount, and it works while its shortcut is the selected one. Decided since: the left button breaks the aimed block whatever is held, and a weapon breaks it at the speed of bare hands (H3). The right button uses the aimed block, and places while sneaking (H2). Drinking from aimed water needs a selected shortcut that is empty or greyed, and a tool or a weapon blocks it (H4). So a builder with a slab selected can still take a placed piece back, and selects an empty or greyed shortcut to drink.

**How many slots.** Decided (Q18). Armor takes Minecraft's four: head, chest, legs and feet. A dwarf has three gadget slots, and each takes any gadget. The other choice, one slot per place worn as in Baubles, was not picked. There are six first gadgets: the hook, the glider, a lamp, a shield, a seeker and, as a proposal, an air supply. So the kit is a choice: a dive costs the lamp or the glider, and a shield costs one of the three for as long as it is worn. A plugin's new gadget needs no new slot, and a carried working needs no place of its own.

**What a worn piece weighs.** Decided (Q11): worn armor adds to a body's weight, which is read only when bodies act on each other. Proposed here, for body-danger-failure D27, which owns the body's weight and how it adds:

- A piece of armor reads its weight from its material, like every number of a made thing (C2). The number is heft (14). It is not read from the parts of the piece. Parts say how much material a piece is, and a thin plate of bone can sit heavier than a thick coat of hide.
- Minecraft does it this way: its armor material carries how well a piece resists a push, and only the heaviest material has any, a tenth for each piece worn (from memory).
- First numbers, in the unit of D27, where a dwarf is 1.0: a piece of the heaviest material adds 0.1 and a piece of a light one adds nothing, so a full heavy set makes a dwarf 1.4.
- A gadget states no weight, because her answer names armor. What is in the pack adds nothing, as decided.

**What a slot is.** A slot holds the piece. The piece leaves the pack and takes no room there, as agreed. The engine keeps the slots, because they decide abilities. Moving a piece between the pack and a slot is the one agreed step. The slots are a setting of the creature, so a mount has slots for its gear (decisions 30 and 39).

**Equipping.** Agreed in round 3: in creative play a gadget is an item in the creative inventory that the player has to equip. The rest is taken from Minecraft and Baubles and is not asked. It is one rule for both ways of play, and for armor too:

- The pack screen shows the slots beside the pack. An item is equipped by moving it onto a slot and taken off by moving it back. Each move is the one agreed step.
- Equipping onto a slot that is taken swaps the two items in one step. The swap is refused when the pack has no room for the item that comes off.
- Nothing refuses two gadgets of one kind. The second adds nothing unless its ability says so.
- Equipping takes no time and can be done anywhere.
- In progression play the item has to be in the pack. In creative play the pack screen lists every kind at no cost, and the step is the same. Nothing is equipped by itself, in either way of play.
- An item taken in creative play stays when the dwarf switches to progression play. The switch is the player's own choice, so nothing guards it.

Other positions. With the glider a gadget, the hands are free, and whether a strike runs during a glide is a setting of gliding, for combat. reaching-the-realms B2 lets the glider close when a hook holds, so the hook fires during a glide.

### 25. Food and drink as carried things

A reading, not a decision, kept under "Open questions". Hannah has not said "like Minecraft" about food. This page reads it that way, and she can change it: food is a kind in the hotbar, eaten from there, and each food has its own amount. Thirst is the second slice of the body and hunger the third. Since Meeting 2 a hungry or thirsty dwarf is tired, so food matters more than it did. What tired does belongs to body-danger-failure.

- **A. A kind of its own**, with its own rules.
- **B. Pieces like any other: a material in a form.** A food says how much of hunger it fills, and a drink how much of thirst. (recommended)

Recommendation: B. Hookberry as fruit and the meat of a grazer are each a material in a form. Food is a kind in the hotbar, like a block or a tool, and is eaten from there. Eating is one step that takes the piece from the pack, or does nothing. Where the eater has a need, the need receives its amount in the same step. Eating is refused while the need is full, so no food is spent for nothing. Food keeps a dwarf sated and is never an instant cure, as agreed in Meeting 2. Something edible can always be gathered by hand, so a new arrival is never stuck.

**In parts.** Every food is one part, the smallest piece there is. It takes one part of room, so a pack holds far more food than a dwarf will eat. A picked food plant gives a few pieces, one part each. A food made from several holds the parts that went into it.

**How much it fills.** One number on the kind, stated as a share of a full hunger. An earlier version counted in days. A day no longer means one amount, because hunger also falls with each costly action (Q8).

| Food | Parts | Fills |
| --- | --- | --- |
| Raw, as gathered: a fruit, a root, raw meat | 1 | a quarter of hunger |
| Cooked at a fire | 1 | half of hunger |
| A meal, made from two cooked foods | 2 | all of it |

At rest hunger lasts about two days (Meeting 2, B1), and actions cost on top, at a fifth of Minecraft's costs (B3). So a dwarf at rest eats two raw pieces a day, or one cooked, and more when it runs and digs. Every realm has a food that needs no kill (L3). A meal is the food that fills an empty hunger at once. It fills no more than its two parts would. For scale, in Minecraft raw meat fills 3 of 20, cooked meat 8 of 20 and a stew 10 of 20 (looked up). The shares here are larger because hunger here also falls at rest (B1). A sleep does not touch hunger or thirst (X4), so a night costs no food. The first machine serves hunger (E12): a millstone grinds a grain into flour, and bread is flour cooked at the hearth. What a meal gives beyond filling, and whether these shares are right, is for body-danger-failure, which owns the need.

Taking food needs no need. Only dwarves have needs at first, yet life has creatures take offered food, and feeding begins a bond (their L25 and L30). A mount has to be tamed before it can be steered (L5), and how taming works is life's.

### 26. How water is carried

Decided in substance. Hannah's answer to Q3 names "a vessel filled by hand" among the ways water comes home, so a filled vessel exists. The answer she picked for C3 says that a full and an empty waterskin are two kinds. What stays a reading is how much a skin holds: one drink, read from Minecraft's water bottle, which is filled at water and emptied by drinking. She can change that number. A dwarf already drinks from any water with bare hands, by Meeting 2, and any water quenches thirst for now (Q4).

- **A. Not at all.**
- **B. A waterskin is a made thing.** Filling it at any water turns an empty skin into a full one. Drinking turns it back. One skin is one drink. (recommended first)
- **C. A pail carries a source** and places it again. Answered: no (Q3).
- **D. Water as a piece** with no vessel.

What hangs off it: how far from water a dwarf can go, in the desert, the underworld and the skies. No drinkable water is promised anywhere (R6), and the start can fall far from the first drink (R13). So in dry country a full skin is the only drink, beside the puddles that rain leaves for a while (W9) and the rare lake in a hall of the underworld (R14).

Recommendation: B first. A skin makes dry country a matter of preparation: three full skins fill thirst three times. It needs no private state.

**In parts.** A drink is one part of water, and it fills thirst whole. A full skin is the skin and its one part of water, so it takes one part more room than an empty one. Filling takes nothing from the world, because a source of water never runs out. A skin is a kind in the hotbar, as a tool is. Using a full skin drinks from it. Using an empty skin at water fills it. Drinking from open water needs an empty or greyed shortcut (H4). A skin is drunk from its own shortcut, so that rule does not touch it.

With no carried source, the basin of building-and-habitation D3, which stood on one, has to be filled in one of the ways her answer names. Decided since (E10): one of them is a pump that moves counted water through pipes into a tank. Water in a tank is an amount, counted here in the same parts as the water in a skin (18). Ordinary water stays one material.

### 27. Where food is prepared

A reading, not a decision, kept under "Open questions". It follows from Meeting 1, where a change of substance happens at a station, and from Minecraft, where food is cooked at a fire that burns fuel. Hannah has not said it about food, and she can change it. Depends on 25 and on fire (decision 32). Decided since (E12): the first machine is a mill that serves hunger, so grinding a grain at the millstone is the second way food is prepared at a station.

- **A. Eaten as found.** No preparing.
- **B. By hand for cutting and mixing, at a fire for cooking.** Cooking is a change of substance. (recommended)
- **C. An interface of its own** for cooking.

Recommendation: B. It is the agreed decision 6 with nothing added. Raw food keeps a nomad going. A fire gives more from the same food, so the hearth is the first station and a pull toward a home. What a meal gives beyond filling is for body-danger-failure. Cooking burns fuel (decision 32). The hunger slice can ship with raw food alone. Cooking arrives with the first station, the fire. Cutting and mixing food is crafting from the list.

### 28. Whether food spoils

Decided (Q2): never. As in Minecraft, nothing spoils or withers. Drying, smoking and salting can still exist as kinds that fill differently.

### 29. The glider

Shared with engineering. Decided since: the glider keeps the material of its frame (E6), and nothing in the skies is beyond a glider (R2).

- **A. An ability every dwarf has.**
- **B. A gadget: a made thing that grants gliding from its slot.** (recommended, and the coordinator's reading of round 2)
- **C. A machine** that a dwarf boards.

Recommendation: B. It is decision 17 again. The recipe asks by tag: a frame of light or supple rods, a skin of something thin and wide, a binding. Decided (E6): the glider keeps the material of its frame, and a light, supple or tough frame carries farther, turns tighter or dives faster. So there is one kind of glider for each frame material, declared by hand, and each reads the numbers of that material (C2, decision 14). reaching-the-realms sets the range. Slope lift has no ceiling (Q5) and the windward side of every island lifts (R2), so nothing in the skies is beyond a glider. In creative play it is an item in the creative inventory that the player equips.

### 30. Riding gear

Decided (L5): as in Minecraft, a creature must be tamed and must also wear a saddle before it can be steered. The recommendation of life, a bond alone, was not picked. Shared with engineering. Mounts as creatures are life's.

- **A. No gear.**
- **B. Gear is a made thing that sits in a slot of the mount.** A mount has slots for gear as a dwarf has slots for armor and gadgets. (recommended)
- **C. Gear is held by the rider.**

B is what her answer needs: the saddle is a made thing that sits on the mount.

What follows.

- A saddle is a made thing with an ordinary recipe. It sits in the saddle slot of the mount, as in Minecraft, and is put there by hand at the mount.
- A mount has a saddle slot. A kind that carries also has bags, which are a holder of their own (39). Armor for a mount would be a further slot, for combat and life, when a mount first has to take a hit.
- The saddle and the bags stay on the mount. A dwarf that fails drops what it carries and wears. Its mount keeps its gear and waits where it was left (L6).
- Decided since (F13): a mount whose health runs out dies for good and drops its saddle, as in Minecraft. The saddle lies as a pile where the mount fell and vanishes like any dropped item. So a saddle outlives its mount if the dwarf gets there in time. What happens to the bags is under "Open questions", with Minecraft's answer as the default: they drop too, with what they held.
- A rider breaks and places blocks and uses blocks and gadgets from the seat, as in Minecraft (L12). So collecting, placing and the pack work from the saddle as on foot.
- A saddle is a kind like any other and reads the numbers of its material (C2). combat D20 lets gear raise how hard a push the rider withstands.
- A harness that lets a mount pull or drive something is engineering's.
- Hide is the plain choice for a first saddle, and hide comes from a creature. That would make the saddle one of the things that need a kill (F6). Which drops exist is for life.

### 31. What a failed dwarf leaves behind

Decided in Meeting 2, round 2, and in the correction on dropped items: a dwarf that fails drops everything, what it wears included, and the items vanish like any dropped item. The recommendation of both studies, one marked holder with no timer, was rejected. So was sparing the armor and gadget slots.

What follows. Each kind drops as one pile at the place of failure, and the piles fall and rest like any other. They vanish after 5 minutes, counted only where the world runs around a character (decision 42). A dwarf that comes back far from the place finds them waiting until it gets near, as in Minecraft. A sleep does not use the time up. A pile that lands in lava is gone, and one in water rests at the surface. A dwarf at its camp has an empty pack and empty slots, and no hook until it gets its things back or crafts another (decision 17). What is in a store stays untouched, and so does what is in a mount's bags.

### 32. Fuel for a fire

Decided (Q2): a hearth or furnace burns fuel, as in Minecraft. Nothing else kept gets worse. The recommendation of three studies, no fuel, was rejected. This study owns fuel. building-and-habitation (the hearth), blocks-that-do-things (fire as a lit state) and engineering (the fire box, E2) follow it.

**What Minecraft does**, taken whole. Looked up on 2026-12-25, see Prior art.

- Fuel burns only for work. A furnace takes one piece of fuel when it has something to work on and none is burning. An idle furnace takes none.
- A piece of fuel burns for its own time. Once lit it burns to its end, also when the input runs out, and what is left of its time is lost.
- One piece of work takes 10 seconds. So a piece of coal, at 80 seconds, cooks 8 pieces, and a log, at 15 seconds, cooks one and a half.
- What burns is a list of kinds, each with its own time.

| Fuel in Minecraft | Burns | Pieces cooked |
| --- | --- | --- |
| Bucket of lava | 1,000 s | 100 |
| Block of coal | 800 s | 80 |
| Block of dried kelp | 200 s | 20 |
| Blaze rod | 120 s | 12 |
| Coal, charcoal | 80 s | 8 |
| Boat | 60 s | 6 |
| Log, planks, wooden stairs, most wooden blocks | 15 s | 1.5 |
| Wooden slab | 7.5 s | 0.75 |
| Stick, sapling (from memory) | 5 s | 0.5 |

**Here.**

- A kind that burns says so with one number, its burn time, declared by hand with the kind. The fuel place of a fire takes any kind that has one. The first numbers are Minecraft's: 15 seconds for a block of wood and a cut by its parts, as Minecraft's slab at half. Charcoal burns 80 seconds, and one piece of work takes 10.
- A hearth is a fire in this sense. It burns fuel only while it cooks or smelts. An idle hearth burns nothing and asks for no feeding, so a home has no upkeep. This is the Minecraft reading of her answer. The other reading, a fire that needs fuel to stay lit, is not what Minecraft's furnace does and is not taken.
- Whether an idle hearth still shows a flame is a look, and light decides no rule. That is for building-and-habitation. Minecraft's campfire burns for nothing and is always lit.
- The fuel and the input of a fire have no stack limit. They take room in the station, like anything in a holder.
- Lava is left out as fuel. Nothing carries a liquid source (Q3).

**Away and asleep.** As in Minecraft, with no difference left (X1, X4).

- *Away.* Minecraft's furnace stops while its chunk is not loaded. So does a fire here: it works only where the world runs. When its place stops, a lit piece of fuel keeps the time it has left and the piece in work keeps its progress. When the place runs again, the fire goes on from there. No fuel burns and nothing cooks while the dwarf is away.
- *Sleep.* A sleep moves the clock and the weather and nothing else. A hearth that was cooking when the dwarf lay down has cooked nothing more by morning, and it has burned nothing more.

An earlier version of this page had a fire catch up by arithmetic after time away and after a sleep. That is gone with X1.

**The proof.** Fuel that burns is used up by the work it does, which is a named exit (43). The time a lit piece of fuel has left is state of the station and never of a piece (23). It is saved with the region, so a stop and a restart neither give fuel back nor take it twice. Decided since (E2): a fire box turns a machine in any place while it burns fuel. The burn time of a kind is the one number that a hearth and a fire box both read. A fire box stops with its place too (X1). A dwarf may sleep at any time, at a bed or a hearth, wherever it stands (B4, H1, H9).

### 33. Collecting and placing for any creature

Decided since: an ability is one thing a creature does or undergoes (Q1), and use, breaking and placing are abilities, so any creature that a plugin gives them to can do them (Q27). That is option B.

- **A. Written for the dwarf.** Today only the character with the id `player` can edit.
- **B. Collecting and placing are abilities that a creature lists, with their own settings.** (decided)

What follows. Reach becomes a setting, 6 blocks for a dwarf. The techniques a creature has without a tool are a setting too: hands dig and pick, claws dig. A tool in the hand adds techniques. The size of the pack and the slots are settings as well. The engine checks every request the same way, whoever sends it. Creative play is a creature that pays nothing. The harvest table is then the one rule by which any creature changes a block, which changing-world asks for (their I7).

Decided since (H7): among creatures only dwarves break and place in the Wyram game at first. Machine components break and place blocks too, as in the Create mod (E3). A component goes through the same checks and the same steps as a creature (43). One that breaks names the technique it works with, as a tool does, and a block it has no technique for stays, because a block is never destroyed for nothing (4). The Create mod's drill breaks whatever stands in front of it (from memory). That part is not taken, by decision 4: a drill digs, a saw fells, and each leaves what it cannot work. Which components exist is engineering's. A component works only where the world runs, like everything else (X1). combat D16 and building-and-habitation D17 want no creature to break what a dwarf built. No place records who put a block there (decision 11), so such a rule can only read the form, or be "no creature lists collecting".

### 34. The unit of volume

Agreed in round 2, with 9: the part. The number of parts a piece holds is the room it takes in the pack.

What follows. One number does two jobs: how much material a piece is, and how much room it takes. A made thing takes the room of the parts that went into it. A separate bulk number per form, so that straw is bulky and ore is dense, can come later as one more field. Nothing needs it now.

### 35. How large the pack is

Agreed in round 2: about 4,000 blocks, a solid cube of stone 16 blocks on a side, which is 4,096. It is a setting of the creature and is tuned by walking.

For scale: a hall 30 by 20 by 10 with walls, floor and roof one block thick is about 2,200 blocks.

What follows. An ordinary outing never fills the pack, and a hall fits in one load. A tower or a causeway asks for stores and a mount, which gives both a use. A plugin's creature has its own size. If "full" shows up in ordinary play, raise it.

### 36. What takes room

Agreed in round 2: everything in the pack takes room by its parts, stone, tools, weapons and food alike. A piece that sits in an armor or gadget slot is out of the pack and takes none.

What follows. The room used is one sum over everything in the pack. That keeps the rule and its proof small. Tools and food are tiny beside stone, an axe is under one block, so the rule never bites in ordinary play.

### 37. What the screen shows about the room left

Agreed: amounts are always shown, as amounts and not as volume, and a bar that hides until the pack is nearly full is rejected. A full pack refuses nothing: the item stays on the ground, as in Minecraft. Decided in round 4 (Q16): the room left shows on the pack screen only, as blocks used and total, with a short notice near the hotbar when an item cannot be picked up for lack of room.

What follows. Nothing about room is on the play screen. The engine sends used and total room with the pack, and says why a pickup left pieces lying. The client draws both. Where notices show on the new screen was not said (R11). The default keeps Q16: beside the hot bar, at the bottom left.

### 38. The hotbar and the pack screen with many kinds

Agreed: a shortcut is linked to a kind, can use up the whole amount of that kind, and always shows the amount. It keeps its kind when the amount runs out and shows it greyed until more arrives. It is set by dragging from the pack or by picking the piece aimed at. Tools and weapons are shortcuts like building blocks.

Nine shortcuts now face about 40 kinds of building piece (decision 10). Decided (H6): a key steps the selected shortcut through the carried cuts of its material and crafts nothing, holding the button keeps placing, a ghost shows the piece before the click, and the pack screen has one row per material. The sketches below show the first and the last. What stays here:

- **A new kind.** Decided in round 6 (C7): shortcuts change only when the player sets them. A newly collected kind goes into the pack and takes no shortcut. The recommendation, a bar that fills by itself and leaves one shortcut free, was rejected, and so was Minecraft's way, where a picked-up item goes to the hotbar first. What follows:
  - A new dwarf has nine empty shortcuts. It sets its first one, by dragging from the pack screen or by picking the aimed piece, before it can place.
  - A free shortcut stays free until the player sets it. So the empty shortcut that drinks from open water (H4) is never taken away.
  - The step key of H6 moves a shortcut the player has set to another cut of its material. It is the player's own key, so it fits.
  - A shortcut is cleared by hand on the pack screen. That is a default, under "Open questions".
- **Dropping.** Decided (Q15): X drops one piece of the selected kind, and Ctrl+X the whole amount of that kind. Dragging a kind out of the pack screen drops its whole amount too, as in Minecraft. There are no stacks, so "the stack" of Minecraft is read as "all of that kind". Minecraft's key is Q, which is the roll here.
- **Stepping.** Decided (H6). building-and-habitation proposes G as the key.
- **Where it lives.** In the client, as today. A request to the engine names a kind. So another creature or an agent needs no shortcuts.

If nine prove too few, building-and-habitation names a second row of shortcuts as the fallback.

**On the screen (R11, X2).** This study owns two components of the screen: the held item and the hot bar. The layout of the whole screen, the Dynamic setting and the F3 screen are written once, in the section on the screen in [reaching-the-realms](reaching-the-realms.md). What belongs here:

- The hot bar of R11 is the hotbar of this page: the row of nine shortcuts, each with its kind and its amount. It sits at the bottom left, above the held item.
- The held item is the kind of the selected shortcut, shown larger at the bottom left with its name and its amount. An empty selected shortcut shows an empty hand. A greyed one shows its kind greyed, at amount zero.
- Each of the two has its own Dynamic setting. With Dynamic on, it shows only when the item changes: the selection moves, the selected shortcut is set or stepped, or its amount changes. Every component shows all the time at first (X2), so both are always in sight until the player turns Dynamic on.
- The amount is always shown as an amount while the component shows, as agreed (37).

```
     1        2        3        4        5        6        7        8        9
+--------+--------+--------+--------+--------+--------+--------+--------+--------+
| oak    | oak    | oak    | slate  | slate  | stone  |        | hazel  | water- |
| planks | slab   | stair  | block  | slab   | axe    |        | rod    | skin   |
|    212 |     64 |      0 |  1,480 |     96 |      1 |        |     37 |      3 |
+--------+--------+--------+--------+--------+--------+--------+--------+--------+
             ^ selected       greyed at 0                 empty
```

The pack screen is a table: one row per material, one column per form, the amount in each cell, with a search box. Made things are listed below it, then the slots.

```
Pack                     room: 1,240 of 4,096 blocks              [ search ]

               log  planks  slab  stair  beam  panel  rod
mantle oak      12     212    64      0     8      -    -
white birch      -      40     -      -     -     16    -
copper hazel     -       -     -      -     -      -   37

               block  slab  stair  panel  gravel
slate          1,480    96      -      -      30

Made:     stone axe 1, waterskin full 3, waterskin empty 1, hookberry 22
Armor:    head -, chest -, legs -, feet -
Gadgets:  hook, glider, -
```

### 39. A second pack on a mount

Agreed in round 2, with 18: bags are a holder on the mount with their own room. They are reached at the mount, and a collect always fills the collector's own pack. Since the correction on dropped items a collect drops an item, and the pickup fills the pack of whoever picks it up. Bags are still filled only by hand, at the mount. A failing dwarf's mount keeps what is in its bags.

What follows. Bags are a made thing that sits in a gear slot of the mount (decision 30). How much they hold is a setting of the kind of creature, for life: a creature bred to carry holds more than a dwarf, a flying mount little. With a pack this large, bags matter for the biggest hauls and as a store that travels. That is enough. A mount is for the journey first. A mount that dies drops its saddle (F13). The default for its bags is Minecraft's: they drop too, with what they held, as a broken holder does (Q27).

### 40. Where and how a cut is made

Agreed in round 3: a cut is made by crafting. The coordinator reads this as a recipe like any other, in the list of things made by hand. The key that makes more without opening the list was not accepted and is dropped.

What follows. A cut is one more entry in the list, beside tools and gadgets. Its recipe names the kind it is cut from: an oak cut comes from oak planks, a slate cut from a block of slate. Each such recipe is written by hand, one for each cut of each material (Q22). What the recipe gives is decision 41.

How the list works is taken from Minecraft and is not asked. The list opens anywhere. An entry shows what it takes and gives, and how many times the pack allows it. It is run once, or for as many as the pack allows in one go, as a shift click does in Minecraft. A run is one request and one engine step, refused whole when the pack lacks the inputs. What is crafted goes into the pack, and it always fits, because no recipe returns more parts than it took. Forty slabs are one request, so a builder is back at the wall at once, which building-and-habitation asks for (their D13). Whether a recipe needs a tool, and which, is their D13 too.

### 41. What a cut does with the parts it does not use

Decided in round 4 (Q17): a cut loses the parts it does not need. One block gives one stair, and the parts left over are gone. The recommendation, recipes that come out even, was rejected. Agreed before, in round 3: there are no offcuts, and things can be cut further.

What follows. A cut recipe takes one piece and gives as many whole pieces of the smaller form as its parts hold. What is left is gone. Minecraft's stonecutter does the same: one block gives one stair, or two slabs.

| From | To | One piece gives | Parts lost |
| --- | --- | --- | --- |
| Block, 8 parts | Slab, 4 parts | 2 | 0 |
| Block, 8 parts | Stair, 6 parts | 1 | 2 |
| Block, 8 parts | Panel, 2 parts | 4 | 0 |
| Stair, 6 parts | Slab, 4 parts | 1 | 2 |
| Stair, 6 parts | Panel, 2 parts | 3 | 0 |
| Slab, 4 parts | Panel, 2 parts | 2 | 0 |

- The recipes are written by hand, one per result, like every recipe (decision 13). The table says what each should give. No rule of the engine works them out.
- One stair can be made alone. Forty stairs take forty blocks, and eighty parts are lost.
- The lost parts are a named exit of the proof, and the engine counts them (decision 43).
- The agreed rule still holds that no step returns more parts than it took. The engine checks every declared recipe against it when plugins are linked. A recipe that would give more is refused there.
- The count of a panel as 2 parts and the stock of a beam are for blocks-that-do-things to state (their D3). A missing number holds up only its own recipe.

Cutting goes one way, toward forms with fewer parts. Nothing is joined back up into a block, in keeping with the settled line that a cut uses up material. building-and-habitation asks for a way back up or a plain no. It is a plain no, as in Minecraft, where slabs and stairs do not go back into a block. A wrong cut is still no dead end: it can be cut further, placed, or kept for later. Two slabs placed in one place have to drop two slabs when broken, as a double slab does in Minecraft. Otherwise placing and breaking would be the way back up. blocks-that-do-things D21 has to say so.

### 42. Dropped items

Decided in the correction: items lie in the world as in Minecraft. How they are built, and each point where something forces a difference, is under "Dropped items" near the top of this section. Round 4 settled the two points that Minecraft could not.

- **Piles, not bodies (Q14).** A dropped item is a pile that its region holds as data. It falls straight down and rests, and never slides or rolls. The client draws the motion.
- **No stacks (Q15).** Piles of one kind that meet merge into one pile of any amount. X drops one piece of the selected kind, and Ctrl+X the whole amount.

Everything else is Minecraft's: picking up by walking near, the half second and the two seconds of delay, the five minutes, the wait where the world is not running, being carried by flowing water, what lava and fire do, and a full pack that leaves the item lying.

Four points that the second review asked this page to state. Each is in the table above.

- *Where the five minutes count.* Only where the world runs around a character, which is a setting of its own (W1). A region kept loaded only by its liquids does not count.
- *A sleep.* It does not use the five minutes up. A sleep moves the clock and the weather and nothing else (X4).
- *Piles at a failure.* They share the place where the dwarf failed, one pile per kind. Nothing scatters.
- *What moves a pile.* Falling, flowing water and, as a proposal, strong rising air. Nothing else. magic D23 and changing-world C3 can build on that line.

### 43. What the proof still promises

The roadmap's gate says that collection and consumption can never duplicate or lose a resource through a rejected, repeated, interrupted or stale request, also across a restart. That sentence still holds as written. What changed is that a piece can now be lost by design. It was not asked in the end (Q21), because it follows from Hannah's decisions. The coordinator tells her the reading below. Since 2026-12-26 machine components break and place blocks (E3), and a hopper takes in lying items and passes them on (E4). What they do to the promise is at the end of this decision.

Every step keeps the count exact, and each can be proven on its own:

| Step | From, to | What is proven |
| --- | --- | --- |
| Break | Block to pile | The block's part is removed and exactly one of its declared yields lies as a pile, or nothing happened. A repeated request is applied once, with the same outcome and no second draw (45). |
| Pick up | Pile to holder | What leaves the pile enters the holder, by receipt, also across a restart. |
| Drop | Holder to pile | What leaves the holder lies as a pile. |
| Place | Holder to block | One piece leaves the holder and one block stands, or nothing happened. |
| Craft | Pieces to pieces | No more parts out than in. Where a cut gives fewer, the difference is counted as lost. |
| Move | Holder to holder | What leaves one holder enters the other. |
| Merge, fall, hand over | Pile to pile | Counts add, and a pile is in one region at a time. |

A holder is a pack, a store, a station, the bags of a mount, a hopper, a tank or the holder of a machine. The one that acts is a creature or a machine component. No step asks which.

**Where a piece leaves.** Only by a named exit: a pile that vanishes after its time, a pile that lava or fire destroys or that falls out of the world, food and drink that are consumed, what a recipe uses up, its fuel included, and the parts a cut loses. The engine counts each exit. The world takes blocks away too: fire burns a block where it stands, as in Minecraft (Q29), and weather takes its cover away again (W3). That is the world changing a block, and no step of this loop.

**Where a piece comes from.** Only by a named source: the world as it was generated, growth, what a creature drops, the cover that weather lays (C5), the stone that forms where water touches flowing lava (K7), and water taken from open water into a vessel or by a pump into a tank, because a source of water never runs out (26, E10). The last three are the world changing a block, or water that was never counted until it was taken.

So the promise reads: no step ever duplicates a piece, also across a restart, and the parts of a material now are the parts at the start, plus the named sources, minus the named exits. Loss by vanishing is by design. Loss through a failed, repeated or interrupted request stays impossible.

**Chance (C4).** A break may give one of several declared yields. The promise does not change: the engine draws once, inside the Break step, and what it drew is part of what the step records. A request that is repeated, or replayed after a restart, gets the recorded outcome. No outcome holds more parts than the block had (9).

**Counted water (E10).** Water in a tank is counted like any piece. It enters at a pump, moves from tank to tank by the Move step, and leaves by a named exit. No pipe makes water and none loses it.

**Machines and hoppers (E3, E4).** They add actors and no new kind of step.

- A component that breaks a block runs the Break step. It names its technique, as a tool does, and a block it has no technique for stays (4). The yield lies as a pile, as after a dwarf's break.
- A component that places runs the Place step from the holder of its machine.
- A hopper that takes in a pile lying on it runs the Pick up step into its own holder.
- A hopper that passes on runs the Move step.

So the promise stands as written, and no row above is new. Three things have to be shown anew, because a machine works where no creature asks.

1. *One award.* A dwarf, a component and a hopper can reach for the same block or the same pile in one step of the region. The region owns its blocks and its piles. It puts the requests of a step in one order and applies each in turn. So one block gives one yield, and each piece of a pile goes to one holder.
2. *Borders.* A component or a hopper at the border of a region hands over with the same numbered receipt as a pickup. A restart between the two halves neither doubles a piece nor loses it.
3. *Stopping and going on.* Nothing moves while its place is away (X1): piles, stations, fuel, machines and hoppers stop with their place and go on from where they were. So there is no catch-up to prove, and no count is ever worked out from elapsed time. What has to be shown is smaller: everything a step left half done is saved with its region, a station's input, output, progress and the time its lit fuel has left, so stopping and starting again neither doubles a piece nor loses one.

An earlier version of this page promised that catching up by arithmetic gave the same counts as running. That promise is gone with X1, because nothing catches up.

What does change is how much there is. The creatures of a territory always come back (L2), plants grow, weather lays its cover (C5), stone forms where water touches flowing lava (K7), and a hopper carries what they give into a store with no hand. So a farm can pile up a renewing material without end, while a dwarf is near enough for the world to run there. That is by design, as in Minecraft, and it is no duplication: every piece came from a named source. Bone has no source (7), so no machine makes more of it, and a quarry only moves rock faster.

### 44. Tired, and collecting as effort

Decided: a dwarf is tired from the moment either need falls below a third (Meeting 2, round 2). A tired dwarf collects at three quarters of strength (Q7). Effort costs per action, as in Minecraft, and a broken block is one of the actions (Q8). body-danger-failure owns the needs. This is what follows for collecting.

- **Tired.** A tired creature collects at three quarters of its speed, so a collect takes a third longer. Nothing else about collecting changes: the same techniques, the same yield, the same reach. Crafting, placing, picking up and dropping are not slowed. The earlier factor of one and a half is gone.
- **A cost per broken block.** As in Minecraft, breaking a block has its own cost, charged when the block breaks. A collect that is interrupted costs nothing. Minecraft charges 0.005 for a block, where 80 empty a full bar. Every cost here is a fifth of Minecraft's (B3). So a block costs one part in 80,000 of a full hunger, and breaking a whole pack of 4,000 blocks costs a twentieth of it. Sprinting costs twenty times as much for every block of ground. So digging is cheap, and running is what makes a dwarf hungry. Time empties both needs beside that (B1). The earlier "twice the pace while collecting" is gone, and so is the fixed cost this page had before it.
- **Thirst.** Decided (B2): thirst falls two points where hunger falls one. If both needs are counted on bars of one size, which is body-danger-failure's to say, a block costs one part in 40,000 of a full thirst, and a whole pack a tenth of it.
- **Free.** Placing is free, as in Minecraft (Q9). So are crafting, picking up, dropping and equipping.
- **Generic.** Any creature that breaks blocks pays from its own needs, if it has them, and reads tired from its own body. A machine component that breaks a block pays nothing, because it has no needs. Working its crank by hand costs (Q9). Creative play waives both.

### 45. Whether a yield can be by chance

Decided in round 6 (C4): yes. As in Minecraft, a drop may come only sometimes or in a varying amount, so a rare find can hide in a common block and luck decides how long a search takes. The recommendation, a yield that is always the same, was rejected, and so was chance for creatures only. Minecraft works so: gravel sometimes gives flint, leaves sometimes a sapling, and a creature a varying number of hides (from memory).

What follows.

- A yield is a short list of outcomes, each with its chance. The chances of one technique on one block add up to one. A yield that is always the same is a list of one. The same holds for what a kind of creature drops.
- The technique still decides which list is drawn from (4). A block is still never destroyed for nothing: a collect without the technique is refused. An outcome may be empty only where its declaration says so, as leaves that give nothing most of the time.
- No outcome holds more parts than the block had (9).
- The engine draws, once, inside the Break step, and the outcome is part of what the step records. A request that is repeated, or replayed after a restart, gets the same outcome and never a second draw. The client never draws.
- The chances are declared with the kind and are the same for every block of that kind. So there is still no hidden condition on a single block, which is what "learnable" asked for. A plugin can read the chances. Whether the game shows them is under "Open questions".
- The proof reads "exactly one of its declared yields" (43).
- Nothing raises a chance at first. Minecraft does it with enchantments, and this game has none. Whether a tool, a gadget or magic may is under "Open questions".

Which drops exist is for life and combat. Some materials come only from a kill (F6), and the materials that keep the most magic come only from creatures of magical land (M12). This study owns only what a declared yield is.

### 46. What weather's cover gives

Decided in round 6 (C5, asked together with W8 of changing-world): a layer that weather laid is a block like any other and gives its material. Snow, ash and sand never run out where weather lays them. changing-world had recommended that cover gives nothing, and the coordinator snow only. Neither was picked.

What follows.

- One rule holds for every block: the technique decides what it gives, and a block is never destroyed for nothing (4). No place records who put a block there (11), so a layer that weather laid and a layer that a dwarf placed are the same block.
- Decision 7 now holds for the ground and not for what the sky lays. Sediment renews where weather lays it. Stone renews where water touches flowing lava (K7), which Hannah took whole from Minecraft. Bone is the one material with no source.
- Weather is a named source and a named exit in the proof (43). A machine that clears cover gives sand without end (E3, E4), while a dwarf is near enough for the world to run there.
- Cover is written and removed by ticks where the world runs, and it is saved like any block (X1). So a layer is there or it is not, and leaving and coming back never brings a collected layer back by itself. That is the coordinator's reading, for changing-world and blocks-that-do-things to confirm.
- A layer holds one part, like any thin cover (9), so eight layers are one block of sand, ash or snow.

How weather takes a layer away without taking one that a dwarf placed is for changing-world. This page has no rule for it, because no place records who put a block there. The plain reading is Minecraft's: weather takes any layer of its kind that lies open to it.

## Round 2 (answered)

Asked after Meeting 1 and answered in full. See Agreed. The questions are kept as asked, with the corrected wording of Q2, Q3 and Q5. Where a question carries no note of its own, Hannah's answer was yes.

**Q1 - Cuts are never carried.** Answered: no. Each cut is its own worked form (Agreed, 10).

**Q2 - One unit for amount and room.** Changed wording. Should every piece hold a whole number of parts of its material, eight to a full block, and should that same number be the room it takes in the pack? A slab holds four, a stair six, a thin cover one. No step, cutting included, would return more parts than it took, except growth.
Recommended: yes. One number then says how much material a thing is and how much room it takes. On screen an amount stays a count of pieces. blocks-that-do-things already counts each shape in eighths. "An offcut cannot return a full log" becomes one rule that can be proven.

**Q3 - Words.** Changed wording. Should the glossary take: material (what a thing is made of: birch, slate), form (what it is made into: log, planks, rod), cut (a worked form with its own shape: slab, stair, post), piece (a material in a form), part (an eighth of a block of material) and pack? The code's `Material` capability, which says how a block is drawn, would become `Look`.
Recommended: yes. "Material" has two meanings today: birch here and in ADR 0010, and a drawing in the code. This study and blocks-that-do-things need one meaning for the sketch they share.

**Q4 - How large the pack is.** Unchanged. Should a dwarf's pack hold about 4,000 blocks, a solid cube of stone 16 blocks on a side, as a setting of the creature that we tune by walking? The other choices are about 1,000 blocks, about 32,000 blocks, or no limit in practice.
Recommended: yes. It holds the walls, floor and roof of a hall 30 by 20 by 10 almost twice over, so an ordinary outing never fills it. The biggest projects still ask for stores and a mount, which gives both a use.

**Q5 - What takes room.** Changed wording. Should everything in the pack take room by its parts: stone, tools, weapons and food alike, with no exceptions? A piece that sits in an armor or gadget slot would be out of the pack and take none. The other choice is that only building materials take room.
Recommended: yes. The room used is then one sum, which keeps the rule and its proof small. Tools and food are tiny beside stone, an axe is under one block, so the rule never bites in ordinary play.

**Q6 - The hotbar and a full pack.** Answered in part: the bar is rejected, and amounts are always shown as amounts (Agreed, 37 and 38). The rest: yes. What the screen shows about the room left was asked in round 3 and decided in round 4 (Q16).

**Q7 - Stores and a mount's bags.** Unchanged. Should a store, a station and a mount's bags each be a holder with its own room, counted like the pack and without slots, with pieces moved between holders in the one step already agreed? Bags would be reached at the mount, and a collect would always fill the collector's own pack. The other choice is bags that add their room to the rider's pack.
Recommended: yes. It is one rule for every place that holds pieces. A mount is then a store that travels, and its bags stay with it when it waits elsewhere.

**Q8 - Worn things and the hook.** Answered with a change: slots for armor and for gadgets, weapons and tools in the hotbar (Agreed, 24). One hook with its settled numbers: yes (Agreed, 17).

## Round 3 (answered, the rest in round 4)

Asked after round 2. Hannah commented on four of the eight. The five she did not answer are folded into round 4, which replaces what was open here. Q3 is answered by Minecraft and is no longer asked. Q4, Q5, Q6 and Q8 are asked again there in new words. The questions below are kept as they were asked. The round left out what other rounds ask. building-and-habitation asks the step key, the pack list, the first worked forms, which tool opens which form and what the two buttons of the hand do. body-danger-failure asks what a failure leaves behind. The cross-team round asks fuel, spoiling, a carried water source and the word "ability".

**Q1 - Where a cut is made.** Should a worked form be made by hand from the list, anywhere, in any amount in one go, from a full block of the same material? The tool it needs would only have to be carried, not held. One key would make more of the selected shortcut's kind without opening the list. The other choices are a bench placed in the world, or cutting one piece at a time.
Recommended: yes. Meeting 1 put shaping in the list. Forty slabs are then one request, and the key keeps a builder at the wall, which building-and-habitation asks for.
Answered: "Crafting". A cut is a recipe like any other in the list (Agreed, 40). The key that makes more was not accepted.

**Q2 - What cutting returns.** Should cutting return exactly the parts it took, with what is left over coming out as offcuts of the same material, one part each? A block gives one stair and two offcuts. Any worked piece could be cut down further, a stair into a slab, and nothing could be joined back up into a block. The other choices are that the rest is lost, or that two slabs join back into a block.
Recommended: yes. A wrong batch can still be cut down into something smaller, and an offcut never returns a full log. Wood offcuts make pegs and handles. Stone offcuts are that stone's gravel.
Answered: no offcuts, but things can be cut further (Agreed, 41). What happens to parts that a cut does not use is for round 4.

**Q3 - Taking back.** Should a placed piece come back as the same piece, a slab as a slab, with the cost tied to its form and never to who placed it? Worked and made forms would come back at once and without a tool. Natural forms such as a log or raw rock would cost their time and technique wherever they stand, also in a wall a dwarf built.
Recommended: yes. A builder rearranges all the time and should lose nothing by it, which building-and-habitation asks for. No place records who put a block there, so the form is the only thing a rule can read.

**Q4 - The room left in the pack.** Should the room left show only on the pack screen, as two numbers in blocks, used and total, and nowhere on the play screen? A refused collect already says why at the crosshair, and it would add how much room is missing. The other choice is one small number for the room left, always shown beside the hotbar.
Recommended: yes. The hotbar shows amounts and not volume, as decided. A pack of about 4,000 blocks is rarely near full, and the refusal spells the room out at the one moment it matters.

**Q5 - Armor and gadget slots.** Changed wording. Should a dwarf have three armor slots, for head, body and legs, and three gadget slots that take any gadget? A gadget would be an item that is equipped into a slot and works from there, through its own key or by itself, and never through the hand: the hook, the glider, a lamp, an air supply. The slots would be a setting of the creature, so a mount has slots for its gear.
Recommended: yes. Three gadget slots hold hook, glider and lamp, and a dive asks for one of them back. That is the choice combat wanted from few worn places. Three armor places let armor differ by where it sits.

**Q6 - Making the hook.** Changed wording. Should a new dwarf in progression play start without the grappling hook, and craft and equip it from things that can be gathered near any start? It is decided that there is one hook, with its settled numbers. The other choice is that every dwarf starts with the hook already equipped.
Recommended: yes. Crafting the hook is a first project with the strongest reward in the game, a few minutes in. The cost is that those minutes are on foot. In creative play the hook is an item in the creative inventory that the player equips, as decided.
Answered in part: the sentence on creative play was corrected (Agreed, 17 and 24). The main part was answered in round 4 (Q19): the hook is just a gadget.

**Q7 - What a recipe asks for.** Should a recipe ask for roles and grades, any wood as a rod with flexibility 2, and never for a named material, with the result keeping the material of a named input? Grades would be small whole numbers that plugins declare, each added only when something reads it: toughness, flexibility and cleaving first.
Recommended: yes. One wattle recipe then serves hazel, willow and cane, and the panel stays what it was made of. Combat reads heft and edge and magic one tag and one grade through the same contract.
Answered: no, as a rule. A recipe may ask for a specific material or for any item with a tag (Agreed, 13). Whether numbers exist beside tags was asked in round 5 and decided: they sit on the material (C2).

**Q8 - No ladder of tools.** Should the kind of tool decide what it can do, and the material of its head only how fast and how clean it works? No material would ever be closed to a tool because its head is too soft. What opens new materials would be a new technique or a station. The other choice is a ladder, where each head material unlocks the next.
Recommended: yes. Meeting 1 says tools add techniques and speed, and the settled principles say no material beats all its peers. Combat refuses the same ladder for weapons. A stone axe stays slow, never useless.

Kept for a later round: how a dwarf comes to know what can be made (15), stations (16) once the meeting of blocks-that-do-things is answered, whether a piece has private state (23), bone (19), planting (20) and gear on a mount (30).

## Round 4 (answered)

Answered in full by question dialog, as Q14 to Q21. See Agreed. The questions are kept as they were asked on this page, each with its answer.

It replaced what was open of round 3. It asked only what Minecraft does not already answer, or what a project rule or a decision of Hannah's forces. The earlier draft of this round asked how the list works, what a tag recipe gives, grades beside tags, equipping, food as pieces, the waterskin and cooking, and this page then took all seven from Minecraft (decisions 40, 13, 14, 24, 25, 26 and 27). The second review found that Hannah had said "like Minecraft" about only some of them. So 14 was asked in round 5 and 15 in round 6, and 25, 26 and 27 stand as readings under "Open questions (not asked)".

**Q1 - Dropped items without bodies.** The project rules allow no process per item and want batched messages. Should a dropped item be a pile that its region holds as data: it falls straight down, rests, and never slides or rolls, while the client draws the toss, the fall and the bobbing? Picking up, the five minutes, the wait where the world is not running and being carried by flowing water stay as in Minecraft.
Recommended: yes. It looks and plays like Minecraft's items, and it costs the engine one small table per region and one message per step. The visible difference is that a pile stays where it lands.
Answered (Q14): yes. Piles that rest.

**Q2 - Dropped items without stacks.** There are no stack limits, so Minecraft's stack has no match here. Should piles of one kind that meet merge into one pile of any amount? And should the drop key drop one piece of the selected kind, and with Ctrl the whole amount of that kind? The key would be X, because Q is the roll. Picking up would take as many pieces as the pack has room for and leave the rest lying, as in Minecraft.
Recommended: yes. It reads "the stack" as "all of that kind", which is what a shortcut already means. A failed dwarf's pack then lies as one pile per kind and not as thousands of items.
Answered (Q15): yes. Piles merge, X drops one and Ctrl+X all.

**Q3 - A full pack.** A full pack now refuses nothing: the item stays on the ground, as in Minecraft. Minecraft has no room to show, so this stays open. Should the room left show only on the pack screen, as two numbers in blocks, used and total, with a short notice near the hotbar when an item cannot be picked up for lack of room? The other choice is the room left always in sight beside the hotbar.
Recommended: yes. The hotbar shows amounts and not volume, as decided. A pack of about 4,000 blocks is rarely full, and the notice explains the one moment when an item is left lying.
Answered (Q16): yes. The pack screen only, with the notice.

**Q4 - Cuts that come out even.** A piece holds parts, which Minecraft does not count, so Minecraft cannot say what a cut does with the parts it does not use. Should every cut recipe use every part: one block gives two slabs, three blocks give four stairs, two stairs give three slabs? Cutting would only go toward smaller forms, never back up to a block, as in Minecraft. The other choice is loss: one block gives one stair, and the rest is gone.
Recommended: yes. Nothing is wasted, and a batch reads like a Minecraft recipe, where six planks give four stairs. The price is that one stair cannot be made alone.
Answered (Q17): no. A cut loses the rest: one block gives one stair, and the parts left over are gone (Agreed, 41).

**Q5 - Gadget slots.** Armor takes Minecraft's four slots: head, chest, legs and feet. The slots of Baubles are named after jewelry, which the gadgets here are not. Should a dwarf have three gadget slots that take any gadget? There are four first gadgets, the hook, the glider, a lamp and an air supply, and a carried working of magic would be a fifth, so the kit is a choice. The other choice is the Baubles way: one slot per place worn, where all four fit.
Recommended: yes. reaching-the-realms and combat both want the kit to be a choice, and a plugin's new gadget needs no new slot. If each slot should take one type, as in Baubles, the places would be back, wrist, belt and face.
Answered (Q18): yes. Three slots that take any gadget.

**Q6 - Crafting the hook.** A failed dwarf drops what it wears, the hook included. Should the hook therefore be crafted by hand, with no station, from things found near any start, so that a dwarf can always make another? A new dwarf would start without one and craft its first. The other choice is that a new dwarf starts with a hook equipped, and still crafts the next.
Recommended: yes. A cheap recipe keeps the game's best move from being lost for long. Crafting the first hook is a first project with a strong reward, at the price of a few first minutes on foot.
Answered (Q19) in her own words: "A hook is just a gadget. No special treatment. We just have the hook by default now because we are testing the game". Neither a guaranteed hand recipe nor a hook at the start (Agreed, 17).

**Q7 - No ladder of tools.** Minecraft closes harder blocks to weaker tools: wood, stone, iron, diamond. The design docs say that tiers are not one ladder of better materials. Should the docs hold: the kind of tool decides what it can break, and a better head only works faster, as it also does in Minecraft? New materials would open through a new kind of tool or a station, never through a harder head.
Recommended: yes. It keeps Minecraft's feel of a better tool being faster and drops only the gate. A stone axe stays slow, never useless, and no material becomes the one that beats the rest.
Answered (Q20): yes. No ladder.

**Q8 - What the proof still promises.** A piece can now be lost by design. Should the promise read: no step ever duplicates a piece, also across a restart, and a piece leaves the world only by a named exit? The exits are an item that vanishes after its time, one that lava or fire destroys or that falls out of the world, food and drink that are consumed, and what a recipe uses up. No piece would be lost through a failed, repeated or interrupted request.
Recommended: yes. It is the old promise with the exits written down, so it can still be proven. Breaking, picking up, dropping, placing, crafting and moving each keep the count exact.
Not asked (Q21): it follows from her decisions. The parts a cut loses joined the exits.

## Round 5 (answered)

Answered in full by question dialog on 2026-12-26, as C1 to C3. See Agreed. The questions are kept as they were asked, each with its answer.

**C1 stations.** A change of substance happens at a station placed in the world. A hearth or furnace works alone while it has fuel, as in Minecraft, and working a crank costs effort. How does a station without fire, such as a saw or a hand mill, do its work?

- **While it is driven (Recommended).** It works only while a dwarf holds its crank or a machine turns it, so hand work makes a small batch and a wheel a large one.
- **At once, from a list.** As in Minecraft's stonecutter: the station only has to stand there, and using it gives the result at once, like crafting by hand.
- **Alone, over time.** Pieces go in and the result waits inside after a while with no fuel and no drive, so a machine could only make it faster.

Answered in her own words: "Depends on the kind of station". No option was picked. Each kind of station declares one of the three ways (Agreed, 16).

**C2 numbers.** Every shaped block is declared by hand, and a recipe asks for a specific material or a tag. Combat, engineering and magic want numbers that say how a made thing behaves, such as heft, edge and lightness. Where do those numbers sit?

- **On the material (Recommended).** As in Minecraft's tool materials: a material states a few small numbers once, and each tool, weapon or part declared with that material reads them.
- **On each made thing.** Every tool, weapon and gadget states all its own numbers by hand, so nothing is shared and two things of one material can differ freely.
- **Read from its parts.** One recipe makes an axe from any fitting stone and wood, and the engine builds each such axe as a kind of its own from the materials of its parts.

Answered: on the material (Agreed, 14).

**C3 pieces.** The pack holds counts of kinds, and nothing made wears out or spoils. May a single piece also carry data of its own, such as a name, how full it is or a mark of magic?

- **No, kinds only (Recommended).** Two equal pieces are always one kind with one count, so a full and an empty waterskin are two kinds and the pack stays a short list that is easy to save and prove.
- **Yes, data per piece.** As in Minecraft, where one item can carry its own name and data, so such pieces no longer merge into one count and each is saved by itself.

Answered: no, kinds only (Agreed, 23).

## Round 6 (answered)

Answered in full by question dialog on 2026-12-26, as C4 to C7. See Agreed. It was the last round of this meeting. The questions are kept as they were asked, each with its answer. The first option of each was the recommended one.

**C4 chance.** The technique decides what a block gives, and a kind of creature declares what it drops. In Minecraft many drops are by chance. Should a block or a creature always drop the same, or may a drop be by chance?

- **Always the same (Recommended).** Each technique on a block and each kind of creature gives one fixed yield, so what a thing gives is learned once and never left to luck.
- **By chance.** As in Minecraft, a drop may come only sometimes or in a varying amount, so a rare find can hide in a common block and luck decides how long a search takes.
- **Chance for creatures only.** A block gives the same every time and only what a creature drops can vary, so digging is sure and hunting is not.

Answered: by chance, against the recommendation (Agreed, 45).

**C5 cover.** Rock and sediment never come back once taken, and no deposit refills. Weather now lays real layers of snow, ash or sand and takes them away again. When a dwarf collects such a layer, does it get the material?

- **Yes, like any block (Recommended).** As in Minecraft, where fallen snow is shovelled up as snow, a layer gives its material, so snow, ash and sand never run out where weather lays them.
- **No, cover gives nothing.** A layer that weather laid can be cleared but gives no piece, so sand and ash come only from the ground and never renew.
- **Only snow.** Snow may be gathered without end, while ash and sand that weather laid give nothing, so sediment still never comes back.

Answered: each layer gives its material. It was asked once for this study and for changing-world (their W8), whose recommendation was that cover gives nothing (Agreed, 46).

**C6 recipes.** There is no crafting grid: a thing is crafted from a list, by hand or at a station. Cities and what they teach come later. When does a recipe appear in a dwarf's list?

- **One ingredient held (Recommended).** As in Minecraft's recipe book, a recipe appears when the dwarf first holds one of its ingredients, and the list shows what is still missing.
- **Every ingredient held.** As in Valheim, a recipe appears only when the dwarf has held each of its ingredients at least once, so the list never names a material not yet found.
- **All from the start.** Every recipe is in the list from the first minute, so nothing is hidden and nothing is discovered.

Answered: one ingredient held, as recommended (Agreed, 15).

**C7 shortcuts.** A shortcut is linked to a kind and is set by dragging or by picking the aimed piece. Drinking from open water needs a selected shortcut that is empty or greyed. When a dwarf picks up a kind it has no shortcut for, does that kind take an empty shortcut by itself?

- **Yes, one stays free (Recommended).** A new kind takes any empty shortcut except the last empty one, so the bar fills by itself and one shortcut is always left for drinking.
- **Yes, the first empty.** As in Minecraft, where a picked-up item goes to the hotbar first, so a first block can be placed at once and a free shortcut has to be cleared again.
- **No, only by hand.** Shortcuts change only when the player sets them, so a free one stays free and a new dwarf must set its first shortcut before it can place.

Answered: no, only by hand, against the recommendation and against the Minecraft option (Agreed, 38).

What was not asked in this round is now under "Open questions (not asked)" at the end of this page, each with its default.

## Needs from other teams

| Team | What we need from them |
| --- | --- |
| building-and-habitation | The set of cuts (their D7) and which tools open them (their D13). Whether an idle hearth shows a flame (32). Whether the first number for a store is right (18). Which tests of its place a station may name (H10, decision 16). |
| blocks-that-do-things | How a block is declared, now one by hand for each shape, with the stock, the tags, the material and the form that this study reads. The stock of a beam, of a panel and of a layer of cover (their D3, decision 46). That two slabs in one place drop two slabs (their D21). How a hopper and a tank are declared as blocks that hold things (E4, E10). Which rock forms where water touches flowing lava (K7). That cover is saved like any block, so a collected layer does not come back by leaving (46). |
| body-danger-failure | Whether both needs are counted on bars of one size, for the cost of a broken block (44). Whether the shares that a food and a drink fill are right (25, 26). How the weight of a worn piece adds to the body (their D27, decision 24). |
| reaching-the-realms | The one section on the screen, which this page points to for the layout, the Dynamic setting and where notices show (37, 38). Routes that no longer assume a hook is always at hand (17). Which gadgets a dive and a dark place ask for, with three slots and a shield among them (24). |
| changing-world | Whether a cut tree falls (20). How weather takes a layer away, and that it is written and removed by ticks and saved (46). Whether a puddle fills a skin (26). |
| life | Which slots a mount has beside the saddle slot, and how much its bags hold (30, 39). The drops that each kind of creature declares, with their chances, and which of them a saddle needs (30, 45). Which foods need no kill in each realm (25). |
| combat | What bone gives weapons first (19). How much each number of a material does for a weapon and for armor: edge, heft and protection (14, F11). Which materials come only from a kill (F6). |
| engineering | Which components break and place, and that each names its technique (33, 43). How much a hopper holds and how fast it passes (18). How much a tank holds, in parts, and how a tank meets flowing water (18, E10). Which number of a material sets the top speed of a network (14, E11). The glider's three traits as numbers of the frame's material (14, 29). The harness (30). |
| magic | What the magic number of a material does, and which drops carry the highest (14, M12). That a thing with a working laid on it is a kind of its own, since no piece carries a mark (23). Whether a lift block raises a pile (42). |

What we answer to other teams. A line is agreed where it follows from Meeting 1 or its round 2, and a recommendation otherwise.

| Team | Their question | Our answer |
| --- | --- | --- |
| blocks-that-do-things | What a block leaves when it lets go, breaks or falls | Decided: it drops as an item where it was, as in Minecraft (42). What hangs on a broken block drops too. A falling block stays a block. |
| blocks-that-do-things | Whether a half block is its own thing to carry | Agreed in round 2: yes. Each cut is its own worked form (10). |
| blocks-that-do-things | What a container holds | Agreed in round 2: counts by kind, with room in parts and without slots (18). |
| blocks-that-do-things | Whether a block without end from a liquid reaction is welcome | Decided (K7): yes, as in Minecraft. Flowing lava that water touches becomes stone, without end. This page had said no, by decision 7. That decision now holds for the ground, and stone from lava is a named source (43). |
| blocks-that-do-things | Whether a hearth spends fuel | Decided: yes, as Minecraft's furnace does. A fire burns fuel only while it works, and an idle hearth burns nothing (32). |
| body-danger-failure | What a dwarf carries, and whether creatures are saved | A pack of counts, limited by volume, and slots for armor and gadgets. The pack is the first thing saved for a character, so health and camp can share the record. |
| body-danger-failure | Creative play (their D22) | Agreed: creative waives costs, harm, hunger and thirst. |
| building-and-habitation | That a worked piece comes back whole and quickly | Whole, yes: breaking a placed piece drops that piece, as in Minecraft (11). Quickly is a matter of toughness and tools. The proposal of "at once and by hand" is withdrawn. |
| building-and-habitation | What cutting costs, and where a cut is made | Parts, as agreed (9). By crafting from the list, ahead of placing, as agreed (40). No offcuts, as agreed. Decided: a cut loses the parts it does not need, so one block gives one stair, or two slabs (41). |
| building-and-habitation | Whether a rule can protect what a dwarf built (their D17) | No place records who put a block there (11). A rule can read the form, or be "no creature lists collecting" (33). |
| changing-world | Whether plant growth wants a year | No. A plant grows by ticks where the world runs, and nowhere else (X1, decision 20). |
| changing-world | That nothing collectable comes from the sky | Decided otherwise (C5, their W8): a layer of snow, ash or sand that weather laid is a block like any other and gives its material (46). This page had said that a mark of weather gives no harvest. A rain catcher is one of the ways water comes home that Hannah's answer to Q3 names. |
| combat | A held or worn thing adds abilities at a fixed place in the list | Agreed in round 2: armor and gadgets in slots, weapons and tools in the hotbar (24). Decided (C2): a made thing's numbers sit on its material, and edge, heft and protection are proposed names (14). The hook is a gadget like any other (17). |
| combat | Whether tools wear, and what a fallen creature leaves | Agreed: nothing made wears out, weapons included. No ladder is decided, for tools and weapons (12). A fallen creature drops its items where it fell, as life now has it. |
| engineering | Whether pieces exist in the world outside a holder | Decided since: yes, as dropped items (42). Decided (E4): a hopper takes in items lying on it and passes them to the next holder, as in Minecraft. engineering had recommended that no machine part takes in a lying item, and that was not picked. Picking up and moving are steps of any holder, and a hopper runs them (43). |
| engineering | Whether a machine may break and place | Decided (E3): yes, as in the Create mod. A component runs the same Break and Place steps as a creature and names its technique, so no block goes for nothing (33, 43). |
| engineering | Whether a material carries traits as tags or as numbers | A yes or no is a tag, and a recipe asks for tags only. Decided (C2): numbers sit on the material, a few small ones stated once (14). |
| engineering | Whether flowing water carries a lying item | Yes, as in Minecraft, once water flows. The region moves the pile one cell at a time on its step (42). |
| body-danger-failure | The loose item itself, and timed collecting that reads tired | It lies five minutes, counted only where the world runs around a character, and a sleep does not use them up. It is picked up by coming within one block, after half a second, or two seconds when a creature threw it. Lava and fire destroy it. It rests on still water, and flowing water carries it. At a failure the piles share the place and do not scatter (42). A collect is timed, and a tired creature collects at three quarters of its speed (44). |
| building-and-habitation | A drop key, the room of a first store, a way back up from a cut, and the pack list | X, with Ctrl for the whole amount (38). Three quarters of a pack, about 3,000 blocks, as a first number (18). No way back up, as in Minecraft, and a cut can be cut further (41). One row per material and one column per form (38). |
| engineering | Whether parts are made things, and whether a recipe can ask for a driven station | Yes to both (13). Decided (C1): each kind of station declares how it is worked, and a driven station is one of the three ways (16). |
| engineering | What a fire box burns | Decided (E2): fuel. It reads the same burn time of a kind as a hearth does (32). A fire box stops with its place, as a hearth does (X1). |
| engineering | What water in a tank is | Decided (E10): an amount that pipes move and tanks hold. This page counts it in parts, eight to a block, moved by the Move step, so a pipe neither makes water nor loses it (18, 43). A drink and a full skin are one part each. |
| engineering | Which station the first machine drives | Decided (E12): the mill. The millstone is the first driven station, and its first recipe grinds a grain into flour (16, 25). |
| life | What a creature gives or leaves, and whether feeding exists | What a creature leaves drops as items, as life now has it, and a drop may be by chance (C4, 45). Feeding is the eating step with another eater, and taking food needs no need (25). |
| life | What a saddle is | Decided (L5): a mount must be tamed and wear a saddle to be steered. A saddle is a made thing with an ordinary recipe, put into the mount's saddle slot by hand, and it stays on the mount (30). Decided (F13): a mount that dies drops it as an item. |
| building-and-habitation | Whether a new kind takes a shortcut by itself | Decided (C7): no. Shortcuts change only when the player sets them, so the free shortcut that drinks stays free (38). |
| reaching-the-realms | The held item and the hot bar on the screen | This study owns the two components: what each shows and when its Dynamic setting shows it (38). The layout is in their section on the screen. |
| magic | Whether a carried thing can grant an ability | Yes, from a slot or from the hand (17, 24). |
| magic | Which cuts keep a material's property | Every cut keeps it, because the property belongs to the material. Only a making may change the material, as planing lantern bark into boards does. |
| reaching-the-realms | Hook, lamp, air supply, glider, map | The hook is a gadget like any other. No dwarf starts with one in the designed game, and its recipe is an ordinary one (17). The glider is a gadget by the coordinator's reading of round 2. A lamp is a gadget that takes one of the three slots (R5), a shield is another (F12), and an air supply is proposed as one. There are three slots that take any gadget, so the kit is a choice (24). A map and a compass need nothing made or equipped, and coordinates are on the F3 screen (R8, R11, 22). A trail's loose single bones are generated blocks that a hand can pick. |

What other teams build on from this one, most pressing first:

1. Decision 43, the steps written for any holder and any actor, with no catch-up left to prove. engineering builds machines, hoppers and tanks on them.
2. Decision 45, a yield as a list of outcomes with chances. life and combat declare drops in that form.
3. Decision 46, cover that gives its material and is saved like any block. changing-world and blocks-that-do-things declare cover in that form.
4. Decision 16, a station that works only where the world runs, and the millstone as the first driven station. engineering and building-and-habitation build on it.
5. Decision 14, the first numbers of a material. combat, engineering and magic each own what their reader computes.
6. Decision 38, the held item and the hot bar. reaching-the-realms places them on the screen.

## Prior art

Looked up on 2026-12-25. Only what changes a recommendation is kept. A line marked "from memory" was not looked up again.

### Minecraft

- A block that needs a pickaxe drops nothing without one, and takes far longer to break ([Breaking](https://minecraft.wiki/w/Breaking)). The player pays the time and loses the block. The agreed decision 4 refuses the collect instead.
- Shapes are separate items, as Hannah has now decided for cuts. The crafting table gives four stairs for six blocks. The stonecutter, added later, gives one stair for one block ([Stonecutter](https://minecraft.fandom.com/wiki/Stonecutter)). Players still ask for the wasteful recipes to be fixed. Two routes at different prices read as a trap. Hannah chose the stonecutter's way: one block gives one stair, and the rest is lost (41). There is one route, so no trap.
- A furnace takes 10 seconds for one item. Each fuel burns for its own time: coal 80 seconds, a log or planks 15, a wooden slab 7.5. The fuel gauge "gradually decreases even if the input slot becomes empty", and a furnace stops while its chunk is not loaded ([Smelting](https://minecraft.wiki/w/Smelting)). A campfire needs no fuel and cooks four items in 30 seconds each ([Campfire](https://minecraft.wiki/w/Campfire)). Decision 32 takes all of it. Since X1 that includes the stop while the place is away.
- Each action has its own cost: 0.005 for a block broken, 0.1 for a metre sprinted, 0.05 for a jump, 0.1 for an attack. Every 4.0 take one point from a bar of 20. Raw beef fills 3, a steak 8, bread 5 and a rabbit stew 10 ([Food](https://minecraft.wiki/w/Food)). Decisions 44 and 25 use these.
- Bundles were shown in 2020 as the answer to a cluttered inventory and shipped in October 2024, as a partial fix ([Bundle](https://minecraft.wiki/w/Bundle)). Clutter comes from the number of kinds. With cuts as kinds of their own, the pack screen has to carry that load: one row per material (decision 38).
- The recipe book arrived in 2017 and reveals a recipe when the player holds an ingredient ([Recipe book](https://minecraft.wiki/w/Recipe_book)). The grid stayed, but players stopped needing to remember patterns. Decisions 6 and 15 start where that ended.
- Game mode belongs to the player, in the same world (from memory). Decision 1 follows it.
- A dropped item is picked up by itself once it is within 1 block to the side of the player and half a block above or below. It waits half a second first, or two seconds when a player threw it. It vanishes after 6,000 ticks, 5 minutes, "of being in a loaded, entity-ticking chunk", and its timer stops while the chunk is not loaded. Items of one kind merge. As many as fit are picked up. Lava, fire, cactus and explosions destroy an item, and flowing water pushes it ([Item](https://minecraft.wiki/w/Item_(entity))). Q drops one item and Ctrl+Q the stack ([Controls](https://minecraft.wiki/w/Controls)). Decision 42 starts from all of it.
- A recipe can ask for one item or for any item with a tag, such as any planks (from memory). Round 3 agreed the same. Most wooden things keep their wood and a few, such as a chest, do not. Decision 13 leaves that choice to each recipe.
- The Baubles mod adds slots for an amulet, rings and a belt beside the armor slots. An item works while it sits in its slot and is put there by hand (from memory). Hannah named it for how a gadget is equipped. She did not take its slots: here three slots take any gadget (24).
- A hopper takes in items that lie in the place above it, draws from a holder above it and passes into the holder it points at, one item at a time. It does nothing while its chunk is not loaded (from memory). Hannah chose it (E4). Decisions 18, 42 and 43 build on it.
- A tool material states uses, speed, attack damage, the blocks it may mine and enchantability. An armor material states protection for each slot and resistance to a push (from memory). Hannah chose numbers on the material (C2). Decision 14 starts from these and leaves out uses and the mining level.
- A picked-up item goes to the first free place in the hotbar before the rest of the inventory (from memory). Hannah did not take it (C7): here shortcuts change only by hand (decision 38).
- A saddle goes into a slot of the mount and stays there. A horse has to be tamed first, and a mount that dies drops its saddle (from memory). Hannah chose all three (L5, F13). Decision 30 follows it.
- Many drops are by chance: gravel sometimes gives flint, leaves sometimes a sapling, and a creature a varying number of hides (from memory). Hannah chose it (C4). Decision 45 follows it.
- A sleep moves the clock and the weather. Furnaces, crops and items stay as they were, and nothing runs in a chunk that is not loaded (from memory). Hannah chose both as the one rule (X1, X4).

### The Create mod

These are from memory and were not looked up.

- A network of shafts adds up what its drives give and what its loads take, and stalls as a whole when overloaded. Hannah chose it (E1). A driven station is one load on such a network (decision 16).
- A millstone works only while it turns. A drill breaks the block in front of it and a deployer places one, each with no hand. Hannah chose components that break and place (E3). Decision 33 has each component name its technique, so that no block goes for nothing.
- A water wheel turns a millstone, which grinds what is put into it. Hannah chose it as the first machine (E12). The millstone is the first driven station of decision 16.
- A pump moves a liquid through pipes into tanks, and a tank holds an amount. Hannah chose it for water (E10). Decisions 18 and 43 count that water in parts.

### Valheim

- A recipe appears the moment the player has picked up every base material it needs ([guide](https://techraptor.net/gaming/guides/valheim-crafting-guide)). It was an option of decision 15, and Hannah picked Minecraft's way instead (C6).
- Carrying is limited by weight (300) and by a fixed grid. Ores and metals cannot pass through portals. Players worked around the rule at once, and a patch in February 2021 closed an ore-chest trick ([patch notes](https://www.shacknews.com/article/122706/valheim-update-01435-patch-notes-fix-ore-teleport-hack)). In 2023 the developers added world settings that let everything through ([changelog](https://www.dsogaming.com/patches/valheim-patch-0-217-14-released-and-heres-its-full-changelog/)). A carrying rule that players route around and its makers make optional is not doing its job. Hannah's decision 5 has no weight and no grid, so there is nothing of this kind to route around.
- A station gains levels when improvements are built near it ([guide](https://www.pcgamer.com/valheim-workbench-upgrade-level)). A workshop that grows is a tier as a capability, which is decision 21.

### Vintage Story

- Knapping and clay forming are done in the world, one small cube at a time ([Knapping](https://wiki.vintagestory.at/index.php/Knapping/en)). Players on its own forum call this a good idea that turns tedious quickly for large things. Decisions 6 and 40 keep the station in the world and the handwork in a list.
- The pack is four bag slots filled with made containers, from 3 slots for a hand basket to 12 for a mining bag ([Inventory](https://wiki.vintagestory.at/Inventory)). Players complain about smashing reeds for small upgrades. Decision 5 starts with a very large pack, and decision 18 gives a dwarf no bags to grind for.
- Pickaxes and anvils form a ladder: a bronze anvil is needed to work iron ([Anvil](https://wiki.vintagestory.at/Anvil)). This is the single sequence of better materials that the settled principles reject. Decisions 12 and 21 avoid it.

### Terraria

- The stack limit went from 999 to 9,999 in 2022 ([1.4.4](https://terraria.wiki.gg/wiki/1.4.4)). Decision 5 has no stack limit from the start.
- Making from an opened chest came years after release, and making from nearby chests only in the latest version ([Crafting](https://terraria.wiki.gg/wiki/Crafting)). Both were asked for from the start. The step that moves pieces between holders lets the list draw from any holder in reach when that day comes, with no new contract.
- A recipe the player cannot yet afford is hidden, and has to be asked for from a character. Decision 15 shows what is missing.

### Enshrouded

- The player carries plain blocks of a material and picks the shape while placing. Each shape takes a fixed count from the material: in rough stone a foundation takes 64 and a wall 16 ([building guide](https://allthings.how/enshrouded-1-0-building-mode-controls/)). Hannah chose the other way: every cut is made ahead and carried. What still holds is the price in parts (decision 9).
- A piece gives its material back only when removed with the building hammer, not with a pickaxe ([guide](https://gamespot.com/articles/enshrouded-base-building-guide/1100-6520568/)). The lesson for decision 11 is to have one way of taking a piece back, so that the wrong tool never eats a wall.

### Wear and spoiling

These three are from memory and were not looked up again.

- In The Legend of Zelda: Breath of the Wild every weapon breaks after some use. It split players, and many saved their best weapons and never used them. Meeting 1 agreed that nothing made wears out.
- In Vintage Story and Don't Starve food carries a freshness of its own. Stacks of different age have to be averaged when they meet, and storage that slows spoiling becomes a rule set of its own. That is the cost decision 23 avoids, and it speaks for 28 A.
- In Valheim food never spoils and nobody starves. Eating raises what the body can do for a while. Preparing food stays worth it with no clock on the food.

## Open questions (not asked)

The meeting is closed, and Hannah is done with questions for it. Each line below is open, has a default that this page builds on, and is asked when the thing it waits for is about to be built. A line marked "reading" is one that this page took from Minecraft or from her other answers and that she has not confirmed.

| Question | Default | Waits for |
| --- | --- | --- |
| How much does a food fill (25)? | Reading. Raw a quarter of hunger, cooked a half, a meal of two cooked foods all of it. | The hunger slice of body-danger-failure. |
| How much does a waterskin hold (26)? | Reading. One drink, which fills thirst whole. | The thirst slice. |
| Where is food prepared (27)? | Reading. Cut and mixed by hand from the list, cooked at a hearth, ground at the millstone. | The first station. |
| How long may a piece of work take, now that nothing works while a dwarf is away or asleep (X1, X4)? | Minecraft's times: ten seconds a piece at a hearth, and no single piece of work longer than a few minutes. | The first station after the hearth, the vat above all. |
| Which way does each first station work (16)? | Hearth alone on fuel, millstone driven (E12), vat alone over time, frame at once from a list. | Each station, when its materials exist. |
| Which numbers does a material state first (14)? | Speed and toughness in the first slice. Edge, heft, protection, suppleness and magic when their readers are built. Each from 0 to 3. | The first tool, weapon, armor, glider and working. |
| How is bone taken (19)? | Generation is quality, shape is quantity, the technique is the choice. Chances are declared per kind of block. | The first remains that can be collected. |
| What does a dwarf plant (20)? | Transplanting first. Then a sapling that leaves sometimes drop, as in Minecraft, and seeds from the plant. | Growth, with changing-world. |
| What are the tiers (21)? | Capabilities: hand work, fire, a metal edge, bone treatment. No tier number is shown. | The domain teams' content. |
| Does the game show the chance of a drop (45)? | No. A plugin can read the chances, and the player learns them by doing. | The first drop by chance. |
| May a tool, a gadget or magic raise the chance of a drop (45)? | No. Nothing raises a chance at first. | Magic, when it touches made things. |
| How much does a first store hold (18)? | Three quarters of a pack, about 3,000 blocks. | The first store, with building-and-habitation. |
| What does a worn piece of armor weigh (24)? | A piece of the heaviest material adds 0.1 to a body of 1.0, and a light one nothing. | Armor, with combat and body-danger-failure. |
| How is a gadget equipped (24)? | Reading. By moving it onto a slot on the pack screen, at once and anywhere. A taken slot swaps. | The first gadget slot. |
| Is the glider a gadget (29)? | Yes, by the coordinator's reading of round 2. One kind per frame material. | The glider. |
| Is an air supply a gadget (24)? | Yes. It takes one of the three slots. | The breath slice. |
| What is the hook's recipe (17)? | An ordinary recipe, written with the first gadgets. Until then every dwarf has the hook, as a testing aid. | Gadgets that can be crafted and equipped. |
| What is a saddle made of (30)? | Hide, so it needs a kill (F6). | Mounts, with life. |
| What do a dead mount's bags do (30, 39)? | They drop with the saddle, and so does what they held, as in Minecraft. | Mounts that carry bags. |
| Does a mount have a slot for armor (30)? | No, not at first. | Combat on a mount. |
| What does a dwarf do at a tank (18, 26)? | It drinks there with an empty or greyed shortcut and fills a skin there. Each takes one part from the tank, and an empty tank gives nothing. | Pumps and tanks, with engineering. |
| Does a puddle fill a skin (26)? | Yes, while the puddle lasts, like any water. | Puddles, with changing-world. |
| Does strong rising air lift a pile (42)? | Yes, one place a step, as a bubble column lifts an item in Minecraft. | The lift block of magic's first slice. |
| What happens to a pile when a moving structure pushes into its place (42)? | The pile moves one place with the block that pushes it, as a piston pushes an item in Minecraft. | Structures that move, with engineering (E8). |
| How is a shortcut cleared (38)? | By hand on the pack screen. | The pack screen. |
| Where do notices and the slots show on the screen (37, 38)? | The "no room" notice beside the hot bar. Armor and gadget slots only on the pack screen. | The section on the screen in reaching-the-realms. |
| Do nine shortcuts suffice (38)? | Yes, with the step key. A second row is the fallback of building-and-habitation. | Building with many cuts. |
| Do creatures other than dwarves pick items up (33, 42)? | No, not at first. Picking up is an ability that a plugin can give to any creature. | The first creature that collects. |
