# Decisions of the mechanics design meeting

Hannah's decisions on game mechanics, taken since 2026-12-25, in the order she made them. Ten studies were written beside it, one per group of mechanics, and each lists what is agreed and what is still open:

- [Collect, carry, make](collect-carry-make.md)
- [Body, danger and failure](body-danger-failure.md)
- [Blocks that do things](blocks-that-do-things.md)
- [Life](life.md)
- [A changing world](changing-world.md)
- [Reaching the realms](reaching-the-realms.md)
- [Building and habitation](building-and-habitation.md)
- [Combat](combat.md)
- [Engineering](engineering.md)
- [Magic](magic.md)

This page is the authority. Where a study and this page disagree, this page holds. Nothing here is built. Before a mechanic is built, its open questions are settled and it goes through the feature workflow in [AGENTS.md](../../../AGENTS.md).

## How to read it

- A line in bold is a decision. Where Hannah typed her answer, her words are quoted as she wrote them.
- "Picked" names the option she chose in a question dialog, with the option's text. "Against the recommendation" means the team or the coordinator had proposed something else.
- "Coordinator's reading" marks an interpretation that Hannah did not state. It can be wrong, and she can overrule it.
- "Team" names one of the ten studies. "Coordinator" is the session that ran the meeting.
- Numbers such as Q7, K5 or X1 are the labels she saw on the questions.
- **Working rule.** When Hannah says "like Minecraft", the Minecraft behaviour is taken whole. A different rule for a part of it is proposed only where a project rule forces it.

## Read this first: what later answers took back

The record is in order of time, so an early answer can be changed by a later one. These are the changes. In each row the later answer holds.

| Earlier answer | What holds now |
| --- | --- |
| Meeting 1, point 5 and its round 2 (9, 34 to 38): the pack is limited by volume, no stack has a limit, a hot bar slot is a shortcut linked to a kind, and the pack screen is a table by material. Q15 and Q16: piles of any amount, and the room left on the pack screen. C7: shortcuts change only by hand. H6: the step key and the row per material. G11: the pack is limited by its volume. | **SV12.** The inventory is Minecraft's, with slots and stacks of up to 128. The step key is open again until there are cuts to step through. |
| Meeting 1, point 4: the technique decides what a collect gives. | **SV2.** A block names the kind of tool that it needs, and a tool names its kinds. |
| Meeting 1, point 8: the first slice has a hand-made tool. | **SV1.** No crafting yet. |
| Q15: X drops one, Ctrl+X all. | **G60 and SV12.** G drops one, and Ctrl+G the stack. |
| G40 and G51: ammunition never runs out, and Survival has no gadgets. | **SV5 and SV9.** Ammunition is counted, and gadgets come over from Creative with the rest of the inventory. |
| R11 places a separate held item below the hot bar. | **Survival first pass.** Center the vertical hot bar along the left edge. It is a carousel with the selected shortcut always in the middle. Expand from the middle slot in both directions and collapse back to it. Show the item in the dwarf's main hand, chosen by the player (left or right). There is no held-item HUD component. Hide the empty hand in first person. Dynamic components fade in, expand, collapse and fade out, in that order. |
| Round 0, point 4: far places catch up by elapsed time. Q24: catch-up by arithmetic. Point 30: a place that was away draws each block's state by chance. Q6: a sleep skips growth and stations. E9: fire boxes work while away. | **X1.** Everything that depends on ticks happens only in loaded terrain. Nothing catches up, and a sleep catches up nothing. |
| Q6: hunger and thirst jump with a sleep. B4: a sleep by day can cost a whole day of hunger and thirst. B6: health over a sleep moves as awake. | **X4.** A sleep moves the clock and the weather and nothing else. That a dwarf may sleep at any time (B4) still holds. |
| Meeting 1, point 3: nothing lies loose in the world. Meeting 2, point 6: nothing is lost for good. | **Correction: dropped items.** Items lie in the world as in Minecraft, and a dwarf that fails drops everything. |
| Meeting 1, point 6: every change of substance happens at a station. Meeting 1, point 7: rock and sediment never come back. | Both hold, with two exceptions decided later. **K7:** lava that water touches becomes stone. **C5 / W8:** a layer that weather laid gives its material. |
| Round 0, point 1 and the inventory: stamina is ruled out. | **Meeting 2, point 1.** There is no stamina bar. A hungry or thirsty dwarf is tired, and tired is what low stamina means. |
| Combat's request that a need never changes a timing. | **Q7 and F4.** A tired dwarf's strike lands about 0.2 seconds late. |
| Meeting 2, point 6: the camp is set by resting on safe ground. | **H1.** The bed or hearth slept at last holds the camp. |
| Meeting 2, round 2, point 4: every hazard leaves a way out that works without a tool. | **Point 31.** Against a creature that chases, the way out may be a gadget. |
| Meeting 1, round 2, point 10: one grappling hook in progression play. | **Q19.** "A hook is just a gadget. No special treatment." |
| Meeting 1, point 4: nothing made wears out, weapons included. | **G10.** Gear wears out. How it is mended is designed later. |
| C3: two equal pieces are always one kind, and no piece carries data. | **G11.** A piece can carry data. Pieces stack when their data is equal, and the pack is still limited by its volume. |
| F9: a creature raises its blow for about half a second first. | **G14.** Removed. Creatures fight by the same rules as a dwarf. |
| F12: a shield is raised with the right button (reading of H2). | **G12.** A key of its own blocks, with a shield or without. The shield still takes a gadget slot. |
| F7: armor reads the direction of a strike. | **G6.** Weak spots need the part that was hit. Armor by part stands and reads that part. |
| Q14: a dropped item only falls straight down and rests. | **G32.** What lies loose has full physics. Ammunition is the first, and dropped items follow when they are built. |
| G9: what misses can be picked up, what hits is spent, thrown blades come back. | **G37.** Each projectile has one chance to survive a hit and one to survive a miss. |
| H2 and H4: what the right button does. | **G13.** A tap uses, a hold charges or consumes. |
| R8: coordinates on the screen from the start. Q12: health shows only when it matters. | **R11 and X2.** Coordinates are on the F3 debug screen. Each component of the screen has a Dynamic setting, off at first. |

## Round 0: premises for every team (2026-12-25)

1. **Hunger and thirst exist. Warmth is not a need for now.**
   Hannah's words: "Hunger and thirst yes. Warmth not for now". The coordinator had recommended no needs at all, and Hannah decided otherwise.
   Not decided yet: what hunger and thirst do to a dwarf, how fast they grow, what happens when one is ignored, and whether other creatures have them.
   Owners: body-danger-failure designs the two needs. collect-carry-make designs food and drink as carried things. life designs where food comes from. changing-world designs how food grows back. blocks-that-do-things and building-and-habitation design where food is prepared and where water is kept.
   Stamina stays ruled out (an earlier decision). How hunger and thirst differ from stamina is for body-danger-failure to propose.

2. **One human player per world.** Rules are written per character and never per "the player". Multiplayer is parked.

3. **There will be a glider and mounts.** Mounts include horses and flying creatures.
   Hannah's words: "There will be a glider and mounts (horses, flying creatures, etc)".
   Not decided yet: how a mount or a glider is obtained, what each can reach, and how they sit beside the hook and creative flight.
   Owners: reaching-the-realms designs the journeys they make possible. life designs mounts as creatures. collect-carry-make and engineering design the glider and riding gear as made things. combat says what fighting looks like around a mount.

4. **The world runs only near the player.** Far places catch up by elapsed time where it matters.

5. **Meetings follow the dependency order:** collect-carry-make, body-danger-failure, blocks-that-do-things, life, changing-world, reaching-the-realms, building-and-habitation, combat, engineering, magic.

## Meeting 1: collect, carry, make (2026-12-25)

Hannah's words: "Yes to everything else" for Q1 to Q4 and Q6 to Q8. She changed Q5.

1. **Creative and progression are two ways to play the same world**, switched in the menu at any time. There is one set of rules. Creative waives every cost, and also harm, hunger and thirst.
2. **Everything carried is a count of pieces, and a piece is a material in a form** (mantle oak as log, board or rod). Tools and containers are forms too, with parts filled by materials.
3. **Withdrawn.** It read: a collected piece goes straight into the pack in one step, and nothing ever lies loose in the world. Hannah later said she had misunderstood the question. See "Correction: dropped items" below, which replaces it.
4. **Collecting takes a short time set by toughness, and the technique decides what you get.** Bare hands are always enough for soft and loose things. Tools add techniques and speed. **Nothing made wears out**, weapons included. A block is never destroyed for nothing.
5. **The pack is limited by volume, not by the number of kinds, and it is very large. No stack has a size limit. A hotbar slot is a shortcut linked to a kind and can use up the whole amount of that kind.**
   Hannah's words: "so i was thinking about volume based storage not kind based. And yes the dwarf would have a fucking massive pocket to hold all that. Hotbar is a shortcut linked to a kind, it can consume all the amount of that item. Ie no size limited stacks".
   The recommendation (a limit on the number of kinds) was rejected.
   Not decided yet: the unit of volume, how large the pack is, and whether tools and worn things take volume.
   Coordinator's reading, not Hannah's words: "no weight and no effect on movement" still holds, because she did not change that part.
6. **Simple shaping is made by hand from a list. Every change of substance happens at a station placed in the world.** There is no crafting grid.
7. **Rock, sediment and bone never come back once taken. Living things regrow only from a living part that was left or planted.** No deposit refills on a timer. Whether the creatures of a territory come back is not settled by this. It is asked in life's meeting.
8. **First slice:** the switch between creative and progression, a pack with counts that survives save and reload, timed collecting by hand, placing that spends pieces, and one hand-made tool (a loose stone bound to a branch) that makes logs collectable. No stations and no new shapes.

## Meeting 2: body, danger and failure (2026-12-25)

Hannah's words: "Yes to everything else" for Q2 to Q8. Q1 is open.

1. **A hungry or thirsty dwarf is tired, and tired is what low stamina means.** The recommendation (needs grow with time alone and never touch how a dwarf moves) was rejected. Hannah's words, first: "needs are stamina". Then, asked what that means: "means that if you are hungry or thristy you are tired (ie low stamina)".
   Coordinator's reading, not her words: stamina is not a bar of its own that actions spend. It is how tired a dwarf is, and that follows from hunger and thirst.
   Not decided: what being tired does (which moves weaken, by how much, and whether any timing changes), how it shows, and whether effort makes a dwarf hungry or thirsty faster. She did not say that it does. Owner: body-danger-failure.
   Still binding: the feel and the numbers of the hook are settled. Combat asked that a need change amounts and never timings; Hannah decided otherwise on Q7 (a tired strike also lands later).
2. **Health comes back by itself, slowly, only while a dwarf is neither hungry nor thirsty.** Food and drink restore health by keeping the dwarf sated, not as an instant cure.
3. **An empty need makes health sink slowly to about a quarter and stay there.** It never kills by itself.
4. **Thirst lasts about one day of the world's clock (24 minutes) and is answered by drinking from any water in the world with bare hands. Hunger lasts about two days and is answered only by food.** Whether the sea counts is in the cross-team round. The pace may change with the answer to point 1.
5. **Health, harm and needs are generic pieces that any creature of any plugin can declare**, with no special rule for the character a human plays. **Only dwarves have hunger and thirst at first.** Wild creatures and mounts never starve.
6. **A dwarf whose health runs out comes back with full health at a camp it set earlier by resting on safe ground** (a key press at first, a bed or hearth once homes exist). The world and everything stored stay untouched. "Nothing is lost for good" is withdrawn for what the dwarf carries and wears: see "Correction: dropped items" below.
7. **Order of slices:** first health, harm from falls and lava, and the camp. Second thirst. Third hunger, with the first food. Fourth breath, with the first way to go deep.
8. **Falls** start to hurt from about 10 blocks. The fastest fall (22 blocks or more) takes all the health of an unhurt dwarf. A rolling landing takes a fixed bite off. Wall slides, water, bounces and the hook help as they do today.

## Meeting 1, round 2: collect, carry, make (2026-12-25)

Hannah changed three of the eight questions (points 1 to 3). For the rest her words were: "yes to the rest of collect-carry-make round 2" (points 4 to 10), given after she had seen the corrected Q2, Q3 and Q5.

1. **Each cut is its own worked form.** A slab, stair, post, beam or panel is made ahead and carried as its own kind, like a log or a board. The recommendation (a cut is never carried and is chosen while placing) was rejected. Hannah's words: "no, each is its own worked form".
2. **The amount is always shown, as an amount and not as a volume.** The recommendation was a fullness bar that stays out of sight until the pack is nearly full. Hannah's words: "no it should always show the relevant amount number (not volume, amount)".
   Coordinator's reading, not her words: every hotbar shortcut always shows how many pieces of its kind the dwarf carries. What the screen shows about the room left in the pack is not decided.
3. **There are slots for armor and for gadgets. Weapons and tools sit in the hotbar, like building blocks.** Hannah's words: "we are gonna have slots for armor and gadgets. Weapons and tools need to be in the hotbar as building blocks".
   Coordinator's reading, not her words: the grappling hook and the glider are gadgets. She did not comment on "one hook, with its settled numbers whatever it is made of"; the hook's numbers were settled before this meeting in any case.

4. **One unit for amount and room.** Every piece holds a whole number of parts of its material, eight to a full block, and that number is the room it takes in the pack. A slab holds four, a stair six, a thin cover one. No step, cutting included, returns more parts than it took, except growth. On screen an amount stays a count of pieces.
5. **Words for the glossary:** material (what a thing is made of: birch, slate), form (what it is made into: log, planks, rod), cut (a worked form with its own shape: slab, stair, post), piece (a material in a form), part (an eighth of a block of material) and pack. The `Material` capability in the code, which says how a block is drawn, becomes `Look`.
6. **The pack holds about 4,000 blocks**, a solid cube of stone 16 blocks on a side, as a setting of the creature that is tuned by walking.
7. **Everything in the pack takes room by its parts**: stone, tools, weapons and food alike. A piece that sits in an armor or gadget slot is out of the pack and takes none.
8. **A store, a station and a mount's bags are each a holder with its own room**, counted like the pack and without slots. Pieces move between holders in the one step already agreed. Bags are reached at the mount. (Superseded in part by "Correction: dropped items": a collect now drops an item, which is then picked up.)
9. **The rest of the hotbar question:** a shortcut keeps its kind when the amount runs out and shows it greyed until more arrives. A shortcut is set by dragging from the pack or by picking the piece aimed at. A refused collect says why at the crosshair. The hidden fullness bar stays rejected (point 2).
10. **The rest of the worn-things question:** in progression play there is one grappling hook, with its settled numbers whatever it is made of. Coordinator's reading: this was part of "the rest".

## Meeting 1, round 3: collect, carry, make (2026-12-25, partly answered)

Hannah commented on four of the eight questions. Q3 (taking back), Q4 (the room left in the pack), Q5 (three armor and three gadget slots) and Q8 (no ladder of tools) are not answered. The main part of Q6 (a new dwarf starts without the hook and makes it) is not answered either.

1. **A cut is made by crafting.** Her one word on "Where a cut is made": "Crafting".
   Coordinator's reading, not her words: a cut is a recipe like any other, in the list of things made by hand that Meeting 1 decided. She said nothing about a key that makes more without opening the list, so it is not accepted.
2. **No offcuts. Things can be cut further.** Hannah's words: "no offcuts but things can be cut further". The recommendation (what is left over comes out as offcuts, one part each) was rejected.
   Not decided: what happens to parts that a cut does not use. The agreed rule still holds that no step returns more parts than it took.
3. **In creative play a gadget is an item in the creative inventory that the player has to equip.** It is not granted at once. Hannah's words: "It actually is an item in the creative inventory the player has to equip. Think of minecraft and baubles amulets, samething".
4. **A recipe may ask for a specific material or for any item with a tag.** Hannah's words: "Like in minecraft, it depends. Some recipes might ask for a specific wood, other ask for any item with the tag wood". The recommendation (roles and grades, never a named material) was rejected as a rule. Whether grades exist beside tags is not decided.

## Meeting 2, round 2: body, danger and failure (2026-12-25)

Hannah changed three questions (points 2, 3 and 5). For the rest her words were: "everything else approved". The coordinator takes that as the rest of this round only, and has asked whether it also covers other open rounds.

1. **A dwarf is tired from the moment either need falls below a third**, the same point where its health stops coming back, in one step with one set of numbers. The need shows on screen from half, and tired comes on over about ten seconds.
2. **A tired dwarf cannot run. Later it is also weaker: it breaks blocks slower and hits with less strength.** The recommendation (running and fast swimming a quarter slower, nothing else) was rejected. Hannah's words: "Tired cannot run. And (when the time comes) they get weaker (breaks blocks slower and hit with less stregnth)".
   Approved with the rest: heights and reaches (jump, scramble, pulling up, climbing out of water), walking, the hook, the glider and mounts do not change. Not decided: fast swimming, and how much weaker.
3. **Effort consumes hunger and thirst.** The recommendation (time alone) was rejected. Hannah's words: "effort should consume hunger and thirsty". Not decided: which efforts count and how much. The agreed pace (thirst about one day of the world's clock, hunger about two) needs restating as the pace at rest or the pace of ordinary travel.
4. **One rule for every hazard:** a clue before contact, a moment to retreat at first contact, and a way out that always works without a tool. The only instant death is a fall at full speed.
5. **When a dwarf fails, its items drop, and they vanish if the dwarf does not get there in time.** The recommendation (one marked holder with no timer, slots staying on the dwarf) was rejected. Hannah's words: "Like minecraft, items drop, if you dont get there in time they will despawn like any dropped item".
   This went against Meeting 1, point 3 and Meeting 2, point 6. She resolved it: see "Correction: dropped items" below.
6. **Falls:** harm begins at 27 blocks a second (a fall of 10 blocks) and rises evenly to all health at 40. A rolling landing counts as 8 blocks a second slower. Numbers to start walking with. Each creature has its own.
7. **Lava harms by depth:** ankle deep leaves several seconds to step back, fully under takes all health in about three, and nothing keeps burning once the dwarf is out.
8. **Walls never hurt.** Only the downward part of an impact harms.

## Correction: dropped items (2026-12-25)

This replaces Meeting 1, point 3 and part of Meeting 2, point 6.

1. **Items lie in the world as in Minecraft. A dwarf can drop items, and breaking something drops it.** Hannah's words: "I misunderstood it. You can drop items like in minecraft. Breaking stuff drops it".
2. **A dwarf that fails drops everything, what it wears included, and a dropped item vanishes after a time.** Asked whether the armor and gadget slots should be spared, her words were: "That does not even make sense considering I said "like in minecraft"". Her earlier words: "Like minecraft, items drop, if you dont get there in time they will despawn like any dropped item".
3. **Working rule for every team.** When Hannah says "like Minecraft", take the Minecraft behaviour whole as the starting point. Do not recommend a different rule for a part of it, and do not ask her about the part again. The only exception is a project rule that forces a difference (authority in Elixir, no process per block or per entity, mechanics generic for any creature, no decline during play). Then say so plainly and propose the nearest thing that keeps the feel.

Not decided: how a dropped item is picked up, how long it lies, whether it lies longer where the world is not running, what happens to a broken block's item when the pack is full, and whether a creature's yield and a block that loses its support drop items too. The Minecraft reading answers most of these, and the teams should start from it.

## Cross-team round

Asked on 2026-12-25 as seven questions. The first, what "needs are stamina" means, is answered: see Meeting 2, point 1. The other six (the word "ability", nothing kept gets worse, no carried water source, drinking the sea, one rising air, rest and the clock) were answered later by question dialog: see "Answers by question dialog", points 1 to 6.

## Answers by question dialog (2026-12-25, from 21:45)

Hannah asked for the question tool instead of printed rounds ("Why dont you use your question tool instead of printing the questions this way?"). From here on each answer is the option she picked, quoted by its label, with the option's text. Numbers are the ones she saw (Q1 to Q29).

### Cross-team round

1. **Q1, the word "ability".** Picked "Does or undergoes (Recommended)": the glossary defines an ability as "one thing a creature does or undergoes". It covers strikes, use, riding and casts, and also needs, breath and armor.
2. **Q2, nothing kept gets worse.** Picked "Yes, except fuel": as in Minecraft, nothing spoils or withers, kept creatures never go hungry and a working holds no charge, **but a hearth or furnace burns fuel**. This goes against the teams' recommendation of no fuel. Fuel is owned by collect-carry-make; building-and-habitation (hearth), blocks-that-do-things (fire as a lit state) and engineering (heat as a drive) must follow.
3. **Q3, carried water.** Picked "No carried source (Recommended)": a dwarf never picks up and places a water source in progression play. Water at home comes from building beside water, a channel, a rain catcher, a pump, or a vessel filled by hand.
4. **Q4, drinking the sea.** Picked "Sea is drinkable (Recommended)": any water quenches thirst for now. Coordinator's call, not asked: reaching-the-realms owns where drinkable water lies in each realm.
5. **Q5, rising air.** Picked "One air, no ceiling": rising air is one thing that slopes facing the wind, a vent block and a magic lift all feed; a glider or wing rides weak air and any body rises in strong air. **Slope lift carries as high as the wind does, so a glider could reach upper islands.** Against the recommendation (a low ceiling, wanted by reaching-the-realms to keep the upper islands for the flying mount). No study recommended this: changing-world C2 also had a ceiling, so reaching-the-realms and changing-world must both rework.
6. **Q6, rest and the clock.** Picked "Sleep skips everything": **sleeping jumps to morning, and growth, stations, hunger and thirst jump with it.** Against the recommendation (rest only sets the camp). Stated with the question and not objected to: the clock stops while the pause menu is open, as in single-player Minecraft. Coordinator's reading: skipped time counts as time at rest for the needs, and catch-up by the world's own time (still open as Q24) would cover the jump; both for body-danger-failure and blocks-that-do-things to state.

### Meeting 2, round 3 (body, danger and failure)

7. **Q7, the rest of tired.** Picked "Timing changes too": a tired dwarf cannot swim fast, still leaps out of the water as high as ever, collects and strikes at three quarters of strength, **and a tired strike also lands later.** Against the recommendation of body-danger-failure and combat (timings never change). Combat's Q5 must be reworked.
8. **Q8, the cost of effort.** Picked "Cost per action": **as in Minecraft, each action has its own hidden cost (a sprint, a jump, a broken block, an attack).** Against the recommendation (one rule, twice as fast, by time). By the working rule the Minecraft list is taken whole; only actions Minecraft does not have are still to be asked (climbing, rolling, the hook, a crank). The numbers other teams built on "twice as fast" (8-minute legs, 13 minutes of running, regrowth for a working dwarf) must be worked again.
9. **Q9, which efforts cost.** Asked again after Q8 as "which of our own actions that Minecraft does not have also cost", with Minecraft's list taken whole (sprinting, jumping, swimming, breaking and attacking cost; riding and placing do not). Picked "Climbing, Rolling, Working a crank". Not picked, so free: the hook. Stated with the question as free: gliding, a slow fall in rising air, running a working of magic. Not asked: hand work at a station (engineering's request).
10. **Q10, one path for harm.** Picked "One path (Recommended)": every harm is proposed with a kind and an amount (a strike adds a push and a direction), seen by the harmed creature's abilities in listed order, which may lower or refuse it, then taken by health. Armor and a body that fire cannot hurt are abilities.
11. **Q11, a weight on the body.** Picked "Weight grows with armor": a body has one weight, read only when bodies act on each other (how far a push moves it, which of two creatures on a hook is pulled); it never changes the creature's own movement; **worn armor adds to it.** Against the recommendation (never grows with what is worn). What is carried in the pack was not offered as adding weight.
12. **Q12, how harm shows.** Picked "Only when it matters (Recommended)": health shows only while it is not full or something is harming, with a flinch of the body and a mark on the screen from the side the harm came from.
13. **Q13, running out of breath.** Picked "Effort empties breath": an empty breath harms per second and never at once, with about ten seconds for an unhurt dwarf to reach air, **and swimming hard uses breath up faster.** Against the recommendation (time under the surface alone).

### Meeting 1, round 4 (collect, carry, make)

14. **Q14, dropped items in the engine.** Picked "Piles that rest (Recommended)": a dropped item is a pile that its region holds as data. It falls straight down and rests, and never slides or rolls; the client draws the toss, the fall and the bobbing. Picking up, the five minutes, waiting where the world is not running and being carried by flowing water stay as in Minecraft.
15. **Q15, piles and the drop key.** Picked "Merge, X one, Ctrl all (Recommended)": piles of one kind that meet merge into one pile of any amount. X drops one piece of the selected kind, Ctrl+X the whole amount. Picking up takes what the pack has room for and leaves the rest lying.
16. **Q16, a full pack.** Picked "Pack screen only (Recommended)": the room left shows on the pack screen as blocks used and total, with a short notice near the hotbar when an item cannot be picked up for lack of room.
17. **Q17, what a cut does with the parts it does not need.** Picked "Lose the rest": **one block gives one stair, and the parts left over are gone.** Against the recommendation (recipes that use every part). Cutting still goes only toward smaller forms, and there are no offcuts.
18. **Q18, gadget slots.** Picked "Three any-gadget slots": three slots that take any gadget, so the kit is a choice. Armor takes Minecraft's four slots (head, chest, legs, feet), stated with the question. The coordinator had shown the Baubles way (one slot per place) as the recommendation; she chose the team's.
19. **Q19, the hook.** Her words: "A hook is just a gadget. No special treatment. We just have the hook by default now because we are testing the game". Coordinator's reading: the hook is crafted and equipped like any other gadget; a new dwarf does not start with one in the designed game; nothing guarantees a cheap recipe near every start; the hook given by default today is a testing aid. Teams must drop every special case for the hook (a guaranteed hand recipe, "the decided exception", routes that assume a hook is always at hand). Its approved feel and numbers stand.
20. **Q20, a ladder of tools.** Picked "No ladder (Recommended)": the kind of tool decides what it can break, and a better head only works faster. New materials open through a new kind of tool or a station.
21. **Q21, what the proof still promises.** Not asked: it follows from her decisions. Coordinator's reading, to be told to her: no step ever duplicates a piece, also across a restart, and a piece leaves the world only by a named exit (an item that vanishes after its time, one that lava or fire destroys or that falls out of the world, food and drink consumed, what a recipe uses up, and now the parts a cut loses).

### Meeting 3 (blocks that do things)

22. **Q22, how a form sits in a place.** Picked "A block per shape": **every shaped block is declared by hand as its own block, as Minecraft does.** Against the recommendation (a material declared once, a form declared once, the engine derives each pair). A cut is still its own worked form and kind in the pack.
23. **Q23, first shapes.** Picked "Custom models too": the layer (one box against a face, 1/8 to 7/8 thick), the stair (two boxes) and the cross of two cutout sheets, **plus custom models from the start.** Against the recommendation (no custom models yet).
24. **Q24, time away from the player.** Picked "Events and catch-up (Recommended)": no random ticks; a block changes only on an event; timers, stations, growth and a machine's worker catch up by arithmetic when their place loads again; signals, turning machines and lying items pause; liquids finish before their region unloads. This is the one catch-up answer for every team.
25. **Q25, support and falling.** Picked "Falls place by place (Recommended)": a block that loses its support breaks and drops its item, with no structural strength; loose material falls by opt-in, one whole place per step, rests as a block, and drops as an item only where it cannot rest. It is never a body in flight.
26. **Q26, sides and soft beds.** Picked "Both (Recommended)": sticky and climbable are settings per side of a block that abilities read; a soft bed is its own capability (how deep a body sinks, how thick it is, how fast it yields), always with a firm floor.
27. **Q27, a block that holds things.** Picked "Any creature, by ability (Recommended)": a block may keep a sparse record in its region and answer a use; a broken holder drops what it held; use, breaking and placing all become abilities, so any creature a plugin gives them to can do them.
28. **Q28, what a block gives a body.** Picked "A capability per effect": **each effect (harm, drink, air) gets its own block capability, designed by its own team.** Against the recommendation (named effects on one path, given on use, on touch or while inside). Harm still goes the one path of Q10 once it reaches a body.
29. **Q29, fire.** Her words: "Fire spreads. Did i ruled out random ticks? The closest I remember is saying that unloaded regions would catch up with arithmetic". **Fire spreads and burns blocks, as in Minecraft.** Against the recommendation (a lit state that never spreads). A hearth burns fuel (Q2).

**Correction to point 24 (the coordinator's mistake).** The option she picked for Q24 bundled two decisions: "no random ticks" and "catch up by arithmetic". Her words on Q29 show she chose it for the catch-up only. Decided: places away from the player catch up by arithmetic when they load again; signals, turning machines and lying items pause; liquids finish before their region unloads. **Not decided: whether blocks may change by random ticks while their place is loaded.** blocks-that-do-things must propose how fire spreads and how growth advances while loaded, in a way that still catches up by arithmetic, and ask her.

Coordinator's reading of Q29 by the working rule, to be checked with her in the team's next round: as in Minecraft, fire only runs where the world runs, and lava and lightning can start it. That touches changing-world (weather would then write blocks) and building-and-habitation (a wooden home can burn).

Lesson for every round from here on: one decision per option. Never put two decisions into one choice.

### Random ticks (answered after the dialog, 2026-12-25)

30. **Random ticks happen, and a place that was away catches up by chance.** Hannah's words, on the line "Open: whether blocks may change by random ticks while their place is loaded": "Random ticks happen. The thing is that for unloaded regions, we compute how much ticks it skipped and compute a chance of which state it should be by now".
    This closes what the correction to point 24 left open. While a place is loaded, blocks may change by random ticks, as in Minecraft. When a place loads again, the engine works out how many ticks it missed and draws the state each block should have reached by now from the chances.
    Coordinator's reading, not her words: timers and stations still catch up by plain arithmetic on a stored time (point 24); signals, turning machines and lying items still pause; liquids still finish before their region unloads. Coordinator's note for the teams: the draw should be reproducible (seeded by the place and the time), so a save and reload give the same world; and a change that depends on neighbours, such as fire spreading, cannot be drawn block by block, so blocks-that-do-things must say what a fire left burning in a place that goes away becomes.

### Magic, round 1 (by question dialog, 2026-12-25 late)

M1. **Where magic's power comes from.** Picked "Place and material (Recommended)": a working draws only on where it stands and what it is made of, so the dwarf has no magic meter.
M2. **The map of magic.** Picked "Fixed for good (Recommended)": the magic of a place follows from the seed and the position; nothing drains it, refills it or moves it.
M3. **How a place acts on a working.** Picked "Stronger with magic (Recommended)": a working does more where magic is higher, and never less than its material carries by itself.
M4. **Which kind of working comes first.** Picked "Both at once": **the first slice ships one built working and one worn gadget.** Against the recommendation (a built working first).
M5. **Kinds of magic.** Picked "The land's four (Recommended)": keep, turn, seek and pass, and a dwarf works only what a place shows first.
M6. **Magic and the body's needs.** Picked "Find and keep only (Recommended)": magic finds water and food and holds water in place; it never makes food and never eases hunger, thirst or tiredness.
M7. **Magic and flight.** Picked "Never (Recommended)": a magical gadget never moves its wearer through the air; magic raises a body only where it is built into the world.
M8. **The magic lift.** Picked "Tens of blocks (Recommended)": one lift block carries about 4 blocks at home and about 32 in the strongest magic, so a tall rise is a shaft of several blocks.

### Collect, carry, make, round 5 (by question dialog, 2026-12-26)

C1. **Stations without fire.** Her words: "Depends on the kind of station". Coordinator's reading: there is no one rule; each kind of station declares how it is worked (only while driven by a crank or a machine, at once from a list as Minecraft's stonecutter does, or alone over time). collect-carry-make 16 and engineering E12 must both allow all three and say which first stations use which.
C2. **Numbers of a made thing.** Picked "On the material (Recommended)": as in Minecraft's tool materials, a material states a few small numbers once, and each tool, weapon or part declared with that material reads them.
C3. **Data on a single piece.** Picked "No, kinds only (Recommended)": two equal pieces are always one kind with one count; a full and an empty waterskin are two kinds.

### Body, danger and failure, round 4 (by question dialog, 2026-12-26)

B1. **Time and the needs.** Picked "Yes, both needs (Recommended)": time empties both needs at the agreed pace (thirst about 24 minutes, hunger about 48) and actions cost on top.
B2. **How actions empty thirst.** Picked "Twice as fast (Recommended)": thirst falls two points where hunger falls one.
B3. **The size of the costs.** Picked "About 4,000 blocks (Recommended)": every cost is a fifth of Minecraft's, so a full hunger carries a running dwarf about 4,000 blocks.
B4. **When a dwarf may sleep.** Picked "At any time": **a sleep by day jumps to the next morning**, which can cost a whole day of hunger and thirst. Against the recommendation (only at night, as in Minecraft).
B5. **Burning on.** Picked "Yes, after fire": **as in Minecraft, a body that touched fire burns on for 8 seconds unless water or rain puts it out**; lava stays as decided (harm by depth, nothing burns on). Against the recommendation.

### Blocks that do things, round 2 (by question dialog, 2026-12-26)

K1. **A fire left behind.** Picked "It waits (Recommended)": as in Minecraft, a fire stops with its place and burns on from where it was when a character comes back.
K2. **Lava and fire.** Asked as lava alone (the team's question also covered lightning). Picked "Lava lights fires (Recommended)": as in Minecraft, lava lights what burns beside it.
W2. **Lightning and fire** (changing-world's question, asked here because it is the same decision). Picked "Bolts light fires (Recommended)": as in Minecraft, a bolt lights what burns where it lands, and rain puts most such fires out. blocks-that-do-things had recommended against it; weather may now write a block in this one case.
K3. **The size of a custom model.** Picked "Tight budget": **at most 4 drawn boxes, 2 sheets and 2 boxes that collide**; a heavier model is refused when the plugin is built. Against the recommendation (8, 4 and 4).
K4. **Walking up half a block.** Picked "Walk up half blocks (Recommended)": as in Minecraft, stairs and slabs are walked without a jump, as a setting of each creature's walk.
K5. **Doors.** Picked "Minecraft's door": **a door is one item that stands two places tall as two linked halves, and each door of a double door opens by itself.** Against the recommendation (joined panels that open as one). This needs a thing wider than one place, which the study had none of.
K6. **Currents.** Picked "Pushes every body (Recommended)": as in Minecraft, a flowing liquid carries a swimmer along with a strength set per liquid, and still water never pushes.

### Life, round 1 (by question dialog, 2026-12-26)

L1. **Where creatures come from.** Picked "Territories by seed (Recommended)": each biome lists its kinds and the seed places their home areas, so the same herd lives in the same valley on every visit.
L2. **Do creatures come back.** Picked "Always, over time (Recommended)": the number climbs back to full by elapsed time even when every one was taken.
L3. **Food in each realm.** Picked "Food without a kill (Recommended)": every realm has at least one food that needs no kill.
L4. **Keys for abilities.** Picked "Plugins declare actions (Recommended)": a plugin names an action with a suggested key, and any ability reads it by name.
L5. **Steering a mount.** Picked "Bond and saddle": **as in Minecraft, a creature must be tamed and must also wear a saddle before it can be steered.** Against the recommendation (a bond alone).
L6. **A mount left behind.** Picked "Where it was left (Recommended)": as in Minecraft, it waits where its dwarf got off or failed, and the dwarf goes back for it. The tether does not bring it home.
L7. **Hooking creatures.** Picked "Yes, kinds may refuse (Recommended)": a hook holds a creature as an anchor that moves, and a kind of creature can refuse hooks, as a block can.
L8. **The first creature that attacks.** Picked "Chases on sight": **as in Minecraft, it follows a dwarf it has noticed until the dwarf is far away**, which a tired dwarf may not manage. Against the recommendation (holds its spot). Coordinator's note: this bends the rule that every hazard leaves a way out that works without a tool; body-danger-failure and life must say what the way out is for a tired dwarf.

### Changing world, round 1 (by question dialog, 2026-12-26; W2 is recorded with blocks-that-do-things above)

W1. **How far the world runs.** Picked "Its own setting": **as in Minecraft, how far the world runs is a setting apart from how far it is shown**, so far things can stand still in sight. Against the recommendation (as far as shown).
W3. **Weather and real blocks.** Picked "Cover comes and goes": **weather lays real layers of snow, ash or sand and takes them away again, so the land changes with every front.** Against the recommendation (picture only). Weather now writes blocks in a second case; "weather is a fact, never an actor" no longer holds as written.
W4. **Plants taking new ground.** Picked "Grass spreads": **as in Minecraft, grass creeps onto bare earth beside it**, so scars and burned ground turn green, while trees still need planting. Against the recommendation (never spreads).
W5. **Where food plants grow.** Picked "Open sky above": **surface plants grow only with nothing overhead, and food underground must be plants of its own.** Against the recommendation (its ground only). The project rule that no rule depends on light stands.
W6. **How steady the wind is.** Picked "Turns with fronts": **each front brings its own wind direction**, so different slopes lift on different days and a flier reads the sky before setting out. Against the recommendation (always the same).
W7. **What "sheltered" means.** Picked "Roof and windbreak (Recommended)": two plain tests for any place: something overhead, and something solid upwind within a few blocks. One meaning for every team.

### Reaching the realms, round 1 (by question dialog, 2026-12-26)

R1. **Reach with nothing.** Picked "Near part of each (Recommended)": the first caves, the shallow shelf and the lowest islands are open on foot or by swimming; the deep sea, upper islands and sealed caverns ask for gadgets, a mount, provisions or building.
R2. **Rising air at islands.** Picked "Islands too": **a glider climbs at the windward side of any island and goes from island to island up to the highest, so nothing in the skies is beyond a glider.** Against the recommendation (only the land).
R3. **How a flying mount flies.** Picked "Soars, climbs slowly (Recommended)": it must keep moving and cannot stop in the air, but it climbs slowly anywhere.
R4. **The length of a breath.** Picked "About a minute (Recommended)" at an easy stroke.
R5. **Seeing in the dark.** Picked "A lamp that lights (Recommended)": a lamp gadget glows around its bearer as it moves and takes one of the three gadget slots.
R6. **The promise of water.** Picked "Only where land suggests": **nothing is promised; water lies only in the rivers, lakes and oases the landscape calls for, so the underworld and the deserts can be truly dry.** Against the recommendation (water promised on first routes).
R7. **The trail of bones.** Picked "Youngest only (Recommended)": the youngest remains get a few bones on the surface nearby; the older ones are found by their exposed edges or by digging.
**Survival HUD revision (#248).** “Remove the compass and put the map on the top right corner”. This supersedes the compass and map placement in R8, R11 and R12 below and in studies quoting them. See [the current layout](reaching-the-realms.md#h-the-screen).

R8. **Finding the way.** Her words: "I actually wanna start with HUD coords, map and compass with no gadget required". Coordinator's reading: progression play starts with coordinates on screen, a map and a compass, all available without making or equipping anything; markers on the screen were not asked for. Against the team's recommendation (coordinates in creative play only; a made map and compass in a later slice). What the map shows and what the compass points to are for reaching-the-realms to propose.

### Building and habitation, round 1 (by question dialog, 2026-12-26)

H1. **Where a dwarf sleeps.** Picked "Either one": **a bed and a hearth can both be slept at, and the one slept at last holds the camp.** Against the recommendation (a bed, as in Minecraft).
H2. **The right button.** Picked "Use first (Recommended)": as in Minecraft, the right button uses the aimed block, and while sneaking it places or braces instead.
H3. **A weapon aimed at a block.** Picked "Breaks the block (Recommended)": as in Minecraft, the block breaks at the speed of bare hands, so the left button means the same whatever is held.
H4. **Drinking.** Picked "Empty or greyed only": **the selected shortcut must hold nothing (empty, or greyed at amount zero) for the right button to drink from aimed water; a tool or a weapon blocks drinking.** Against the recommendation (drinks unless a piece would be placed).
H5. **A piece that is only turned.** Picked "One kind, turned (Recommended)": as in Minecraft, a beam set upright is a post and a panel laid flat is a board, and the aim decides how it lies.
H6. **Building aids.** Picked all four: a key that steps the selected shortcut through the carried cuts of its material (crafting nothing), holding the button to keep placing, a ghost of the piece before the click, and one row per material on the pack screen.
H7. **Which creatures change blocks.** Picked "Only dwarves (Recommended)": in the Wyram game no other creature breaks or places a block at first.
H8. **Danger sent to a home.** Picked "Nothing is sent (Recommended)": creatures stay where they live and enter a home only by walking in where their bodies fit.

### Combat, round 1 (by question dialog, 2026-12-26)

F1. **The wind-up of a strike.** Picked "At once, then cooldown": **as in Minecraft, the hit lands at the click, and the weapon needs a moment before it hits at full strength again.** Against the recommendation (a short wind-up). The team's F4 ("how much later does a tired strike land") was written for a wind-up, so it was asked again as "what does tired slow".
F2. **What a strike hits.** Picked "What its shape touches (Recommended)": each weapon form has a reach and a width, and a strike hits every creature its shape touches in front of the dwarf.
F3. **Speed and strikes.** Picked "Grows with speed (Recommended)": harm and push grow with the closing speed, up to twice a standing strike.
F4. **A tired strike** (asked again after F1, by the coordinator's wording). Picked "A delay when tired": **only a tired dwarf's strike takes a moment, about 0.2 seconds, to land after the click**; a rested strike lands at the click. The cooldown is not lengthened.
F5. **The roll in a fight.** Picked "A safe moment": **for the first part of a roll nothing can strike the dwarf.** Against the recommendation (the body decides).
F6. **Materials and killing.** Picked "Some need a kill": **as in Minecraft, some materials that building, engineering or magic need come only from fighting a creature**, so every dwarf has to fight at some point. Against the recommendation. Food without a kill (L3) still holds.
F7. **How armor protects.** Picked "By body part (Recommended)": a strike from above meets the head piece, a level one the chest, a low one the legs and feet.
F8. **The first piece of combat.** Picked "A strike alone (Recommended)": a strike ability on the dwarf and a target body in the playground that shows each strike and is pushed by it.

### Engineering, round 1 (by question dialog, 2026-12-26)

E1. **What travels in a machine.** Picked "A summed budget": **as in the Create mod, each network adds up its drives and loads, with speeds and gear ratios, and stalls as a whole when overloaded.** Against the recommendation (turning that fades, strength 0 to 7, power and signal at once). What a signal is for doors, switches and magic is open again, since the recommended answer had covered it.
E2. **What turns a machine.** Picked "Fuel too": **a fire box turns a machine in any place while it burns fuel**, beside the forces of a place and muscle. Against the recommendation (place and muscle only).
E3. **Machines and blocks.** Picked "Break and place": **as in the Create mod, components also break and place blocks, so a quarry or a builder runs with no hand.** Against the recommendation (a machine only switches in place). H7 (only dwarves among creatures break and place) is about creatures and still holds.
E4. **The hopper.** Picked "Hopper": **as in Minecraft, a hopper takes in items lying on it and passes them to the next holder, so farms, sorters and chains of stations run with no hand.** Against the recommendation (hands only).
E5. **Leading magic.** Picked "Led along carriers": **later, special carriers lead magic along a line of blocks.** Against the recommendation of engineering and magic (magic stays put). Coordinator's reading: the map of magic stays fixed (M2); a carrier lets a working elsewhere draw on a place without changing that place. Magic and engineering must say so or ask.
E6. **The glider's materials.** Picked "Materials change flight (Recommended)": the glider keeps the material of its frame, and a light, supple or tough frame carries farther, turns tighter or dives faster.

All sixty questions of the ten rounds put on 2026-12-26 are answered above (M1 to M8, C1 to C3, B1 to B5, K1 to K6 with W2, L1 to L8, W1 and W3 to W7, R1 to R8, H1 to H8, F1 to F8, E1 to E6).

### The way out from a creature that chases (answered after the rounds, 2026-12-26)

31. **Gadgets are the way out, and tired creatures are a later idea.** On the conflict between L8 (the first attacker chases on sight), "a tired dwarf cannot run" and "every hazard must leave a way out", Hannah's words: "That's where gadgets join the party. Also we should evaluate making creatures tired in the future".
    Coordinator's reading, not her words: for a creature that chases, the way out may be a gadget (the hook, the glider and whatever else a dwarf carries), so the clause "a way out that works without a tool" yields there. Whether it yields for every hazard or only for chasing creatures was not said; teams keep it for hazards of the land (falls, lava, soft beds, water) and drop it for creatures that chase.
    Later idea, not decided and not to be designed now: creatures that get tired, so a chase ends by itself. Only dwarves have needs at first (Meeting 2). Keep it in life's list of later questions.

### Combat, round 2 (by question dialog, 2026-12-26)

F9. **A creature's blow.** Picked "Shows it first (Recommended)": a creature raises its blow for about half a second before it lands, so a step aside or a roll at the right moment answers it.
F10. **Tools as weapons.** Picked "Tools strike too (Recommended)": as in Minecraft, an axe or a pick strikes harder than a bare hand.
F11. **A weapon head's material.** Picked "A trade-off (Recommended)": one material swings heavy, with a longer cooldown and a harder push, and another quick and keen, so no material replaces another.
F12. **The shield.** Picked "A gadget slot (Recommended)": the shield takes one of the three gadget slots and is raised while a weapon is selected.
F13 (a mount whose health runs out) is held until life's round is in.

### Collect, carry, make, round 6 (by question dialog, 2026-12-26, from 07:25)

C4. **Chance in drops.** Picked "By chance": **as in Minecraft, a drop may come only sometimes or in a varying amount, so a rare find can hide in a common block and luck decides how long a search takes.** Against the recommendation (always the same).
C5 / W8. **Weather's cover, collected.** Asked once for collect-carry-make (C5) and changing-world (W8), which disagreed. Picked "Each gives its material": **a layer that weather laid is a block like any other, so snow, ash and sand never run out wherever weather lays them.** Against the coordinator's recommendation (snow only) and against changing-world's (nothing). Coordinator's note: "sediment never comes back once taken" now holds for the ground, and not for what the sky lays. changing-world's proposal that cover is never saved must not let one layer be collected twice by leaving and coming back; changing-world and blocks-that-do-things must say how.
C6. **When a recipe appears.** Picked "One ingredient held (Recommended)": as in Minecraft's recipe book, a recipe appears when the dwarf first holds one of its ingredients, and the list shows what is still missing.
C7. **Shortcuts for a new kind.** Picked "No, only by hand": **shortcuts change only when the player sets them, so a free one stays free and a new dwarf must set its first shortcut before it can place.** Against the recommendation (a new kind takes an empty shortcut, one stays free) and against the Minecraft option.

### Body, danger and failure, round 5 (by question dialog, 2026-12-26)

B6. **Health over a sleep.** Picked "Same as awake (Recommended)": health comes back, or sinks once a need is empty, as over the same hours awake, so a fed dwarf wakes mended and pays in food and water.

### Blocks that do things, round 3 (by question dialog, 2026-12-26)

K7. **Lava meets water.** Picked "Stone forms": **as in Minecraft, flowing lava that water touches becomes stone too, so a dwarf can cross lava anywhere and make stone without end.** Against the recommendation (they stop each other). Coordinator's note: this is a substance that changes away from a station, and a rock that never runs out; "a substance changes only at a station" and "no deposit refills" yield here, as they do for weather's cover (C5 / W8). Taken whole from Minecraft: the team writes out which meeting gives which rock.
K8. **Edges to hang from.** Picked "Any solid edge (Recommended)": the top edge of a box that reaches the side of its place and is at least a quarter block thick holds a dwarf.

### Life, round 2 (by question dialog, 2026-12-26)

L9. **Bodies that meet.** Picked "Nudged apart (Recommended)": as in Minecraft, bodies push each other gently apart and never block, so no body can trap another.
L10. **Where a new member appears.** Picked "Only out of sight (Recommended)": it appears at a seeded place of its territory that no dwarf can see, so no creature pops into view.
L11. **Hours.** Picked "Hours by kind (Recommended)": each kind names the hours its members are out, so day and night show different life in the same place.
L12. **A rider's hands.** Picked "Break, place, use (Recommended)": as in Minecraft, a rider breaks and places blocks and uses blocks and gadgets from the seat.
L13. **The companion.** Picked "Leaves the main world (Recommended)": it stays in the playground and in tests as the second rig, and no dwarf accompanies the player in the main world.
L14. **The word for one unit of what a creature does on its own.** Picked "Instinct (Recommended)": one reason a creature acts, such as flee, graze or obey the rider. Goes into the glossary.

### Changing world, round 2 (by question dialog, 2026-12-26)

W8 is answered with C5 above (each layer gives its material).
W9. **Puddles.** Picked "Puddles to drink (Recommended)": rain leaves thin puddles in hollows open to the sky that quench thirst and dry up after, so even dry country gives water after rain.
W10. **What counts as overhead.** Picked "Only solid blocks (Recommended)": leaves and glass let the sky through, so, as in Minecraft, a berry under a tree bears again and a glasshouse grows food.
W11. **Where fronts come from.** Picked "Mostly one side (Recommended)": most fronts come from within a quarter turn of the region's usual side, so bent trees point to the slopes that lift most often.
W12. **Calm.** Picked "Never still (Recommended)": some wind always blows and a front only strengthens and turns it, so a flier always finds a slope that lifts and is never stranded.
W13. **Where sounds come from.** Picked "Made in code (Recommended)": a plugin declares small recipes of shaped noise and the client plays them, so there are no files, licences or asset pipeline.

### Reaching the realms, round 2 (by question dialog, 2026-12-26)

R9. **What the map shows.** Picked "A sheet per realm (Recommended)": the map shows the realm the dwarf is in: the land from above, the islands, the sea floor, or the caves it has walked at its own depth.
R10. **Marks on the map** (several could be picked). Picked "The camp" and "The dwarf's own marks": the bed or hearth slept at last shows as a mark, and a dwarf sets a named mark where it stands, with nothing made. Not picked: "Places it has found" (the team recommended against it).
R11. **The compass, and the whole screen.** Typed, her words:
    "The camp, but shown as a horizontal bar on the top

    I want a clean hud like in GTA VI that is dynamic:

    - held item on the bottom left, hot bar above. In the configs the player might make it (independently the hot bar and the selected item) dynamic: ie just shows when the item changes
    - Map on the bottom right with the biome name above. The dynamic version is showing only when the biome changes
    - Compass on the top of the screen. Dynamic version is showing when the map shows
    - Health, thirst and hunger bars: top left. Dynamic shows each when low

    `Dynamic` is a presentation setting per hud component

    Cordinates, FPS and such will be reserved for a F3 debug screen (the information there must be configurable too)"
    What this decides, in order: **the compass points to the camp and is a horizontal bar at the top of the screen.** The held item is at the bottom left with the hot bar above it. The map is at the bottom right with the biome's name above it. Health, thirst and hunger are bars at the top left. **Each component has a presentation setting, "Dynamic"**: the held item and the hot bar (each on its own) show only when the item changes, the map only when the biome changes, the compass when the map shows, each bar only when it is low. **Coordinates, the frame rate and the like move to a debug screen on F3, whose content can be configured.**
    What it changes in earlier answers: R8 put coordinates on the screen from the start; they are now on the F3 screen. Body round 3 ("health shows only when it matters") is now the Dynamic setting of the bars. Coordinator's readings, not her words: "the hot bar" is the row of shortcuts; the compass still needs no gadget (R8).
    Not said, and open: whether Dynamic is on or off at first for each component; whether a large map also opens on a key; where breath, the gadget slots and armor show; where notices show ("room left", Q16).
R12. **Where the map is seen.** Typed: "already responded". By R11: **at the bottom right of the screen, with the biome's name above it**, shown always or, with Dynamic, only when the biome changes. Neither offered option as written (on a key; always in a corner).
R13. **The start and water.** Picked "Wherever it falls": **as today, and much as in Minecraft, the first dry and clear spot near the origin is taken, so a world can begin in a desert far from the first drink.** Against the recommendation (water in reach).
R14. **Water in the underworld.** Picked "Lakes in some halls (Recommended)": some halls hold a lake or a seep, as rare as an oasis and never promised, so a long stay below can find water.

### Building and habitation, round 2 (by question dialog, 2026-12-26)

H9. **Sleep and shelter.** Picked "Sleep anywhere (Recommended)": as in Minecraft, a bed or a hearth is slept at wherever it stands, so a nomad sleeps under the sky.
H10. **Stations and their place.** Picked "Yes, some stations (Recommended)": a station may name plain tests of its place, so each realm has work that is done best there and a reason to build a workshop in it.
H11. **Plans.** Picked "No plans": **only the one-piece ghost exists, and a large build is counted and laid out in the head.** Against the recommendation (plans filled by hand) and against the Create option.
H12. **Volume tools in creative play.** Picked "None": **creative play stays one piece at a time, and nothing has to be built for it.** Against the recommendation (a small set) and against the Minecraft option (typed commands).

### Combat, round 2, the held question (by question dialog, 2026-12-26)

F13. **A mount whose health runs out.** Picked "It dies for good": **as in Minecraft, the mount is gone and drops its saddle, so a dwarf leaves a good mount at home when it matters.** Against the recommendation (down until rested). life had this in its later list; it is settled here for both teams.

### Engineering, round 2 (by question dialog, 2026-12-26)

E7. **What carries a signal.** Picked "Redstone wire (Recommended)": as in Minecraft, which the Create mod uses too, a wire carries a strength of 0 to 15 that fades by one per block, with levers, plates, repeaters and torches.
E8. **How a structure of blocks moves.** Picked "Step by step (Recommended)": as Minecraft's pistons and slime blocks do, attached blocks move together one whole place per step and the client draws the glide, so nothing turns. The rule that regions own every block stands.
E9. **Which drives work while away.** Picked "Fire boxes too": **a fire box also burns its fuel down while away and its workers work until it runs out**, beside water and wind. Against the recommendation (water and wind only). The team named the cost: arithmetic over the whole network.
E10. **How a pump brings water.** Picked "Pipes and tanks": **as in the Create mod, a pump moves counted water through pipes into tanks, so water becomes an amount that machines store and pass on.** Against the recommendation (an endless spout). Coordinator's note: Q3 said no water source is carried by a dwarf; this is water held by blocks, and it does not take Q3 back. How a tank's amount meets flowing water in the world, and whether a dwarf drinks at a tank, is for engineering, blocks-that-do-things and collect-carry-make to say.
E11. **The material of shafts and gears.** Picked "Top speed (Recommended)": a network turns no faster than its weakest component allows, so a wooden train is slow and bone or metal runs fast.
E12. **The first machine.** Picked "Mill": **a water wheel and a millstone, which serve hunger and wait for pieces and stations.** Against the recommendation (crank and gate).

### Magic, round 2 (by question dialog, 2026-12-26)

M9. **What the first seeker points at.** Picked "Remains": **it points to the nearest buried remains, so bone is found without digging blind.** Against the recommendation (water). The plan of a lift block and a worn seeker for the first slice was stated in the question and not objected to.
M10. **How a new spell is made.** Picked "Parts that combine (Recommended)": blocks placed together each add one part, a kind, a reach or a trigger, so the same turning root can lift a column, a ring or only when switched.
M11. **Reading how magical a place is.** Picked "Land and workings (Recommended)": magical land looks magical and a lift or a seeker shows the amount by how far it reaches, so the screen adds nothing.
M12. **What in magic needs a kill.** Picked "The strongest materials": **the materials that keep the most magic far from magical land come only from creatures of magical land.** Against the recommendation (worn gadgets).
M13. **What limits a line of carriers.** Picked "It fades with length (Recommended)": as redstone does in Minecraft, the line loses a little with each block, so about 250 blocks from the strongest place nothing is left.
M14. **Gates.** Picked "Never a body (Recommended)": a pass working never hands on a body. Every journey crosses the land, the sea or the air, so routes, mounts and gliders keep their worth.

### One rule for ticks, and the screen (coordinator's questions, by question dialog, 2026-12-26)

X1. **Ticks happen only in loaded terrain. This takes back the catch-up.** Asked because blocks-that-do-things (grass catches up, by point 30) and changing-world (grass waits, as in Minecraft) disagreed. Typed, her words: "Honestly let's simplify and all events that depends on ticks only happens in loaded terrain. Single rule for everything (sleeping also no longer catches up ticks)".
    What this takes back: **point 30** (a place that was away works out the ticks it missed and draws each block's state by chance), **Q24** (catch-up by arithmetic for stations and growth), the part of **Q6** by which a sleep skips growth and stations, and **E9** (fire boxes, water and wind keep a worker working while away or over a sleep): no machine, station, plant, grass, fire or weather cover moves while its place is away, and a sleep moves none of them. K1 (a fire waits with its place) is now the rule for everything, and no longer an exception.
    Coordinator's readings, not her words: "loaded terrain" is where the world runs (W1, its own setting). What depends on the clock and not on ticks still follows the clock: the sky, the hour, and which weather a place has. What a sleep does to hunger, thirst and health (Q6, B1, B6) is not said; asked as X4.
X2. **The screen at first.** Picked "All shown": **every component shows all the time at first, and Dynamic is something a player turns on.** Against the recommendation (bars dynamic, rest shown). Body round 3 ("health shows only when it matters") is now the Dynamic setting, off at first.
X3. **A large map.** Picked "Yes, on a key (Recommended)": as in GTA, the corner shows a small map and the whole map opens on its own screen, where marks are set and read and the sheets of the realms are turned.
X4. **A sleep and the body.** Picked "Nothing, clock only (Recommended)": **as in Minecraft, a sleep moves the clock and the weather and nothing else: hunger, thirst and health stay as they were.** This takes back the rest of Q6 (hunger and thirst jump with a sleep) and makes B6 (health over a sleep moves as awake) void: health does not move over a sleep.

All 49 questions of the second set of rounds are answered above (C4 to C7 with W8, B6, K7, K8, L9 to L14, W9 to W13, R9 to R14, H9 to H12, F13, E7 to E12, M9 to M14), with four coordinator's questions (X1 to X4).

## After the meeting (coordinator's notes, 2026-12-26)

Not Hannah's words. This is where the ten studies stood when the meeting closed.

Every study ends with a section "Open questions (not asked)". Each question there has a default and names what it waits for. They were not put to Hannah, and none of them is a decision. Counts at the close: collect-carry-make 28, body-danger-failure 24, blocks-that-do-things 20, life 20, changing-world 22, reaching-the-realms 52 (21 about the screen), building-and-habitation 27, combat 28, engineering 27, magic 23. Many are numbers to tune by play, or a team's reading of an answer.

Work that no study owns:

- **Water away from the coast.** No water is promised (R6), the start may be far from it (R13), and some halls of the underworld hold lakes (R14). The generator makes only the sea today. Inland water and lakes in halls need generator work, and the thirst slice away from the coast waits for it.

Points where two studies still differ. Each is listed as open in the studies named.

- **Leaves and glass overhead.** They let the sky through for growth (W10). Whether they also let rain, cover and bolts through is not decided. changing-world, blocks-that-do-things and building-and-habitation default to "they stop what falls"; body-danger-failure reads W10 as rain reaching a body under leaves.
- **When a bar counts as low.** reaching-the-realms shows each bar from half. body-danger-failure shows health whenever it is not full or something is harming.
- **How near a camp a creature may appear.** life lets a new member appear at any seeded place out of sight (L10). building-and-habitation keeps such places a set distance from a camp, for H8.
- **A weather tick.** changing-world proposes a tick that picks columns for cover, puddles and bolts. blocks-that-do-things has only said "by ticks".
- **What a breaking component may break.** collect-carry-make has it name a technique. In the Create mod a drill breaks anything.
- **The word "soft bed".** blocks-that-do-things uses it for ground a body sinks into, and "bed" is now the piece a dwarf sleeps in.
- **Whether anything keeps a place running with no dwarf near.** Open in blocks-that-do-things. X1 says nothing does.

## Survival and HUD first pass

- Start new worlds and existing worlds without a saved mode in Creative. Save the chosen mode with the character in that world. Switching to Creative hides survival bars and suspends harm, recovery and needs. Returning to progression resumes the preserved values.
- Give each HUD component Always, Dynamic and Hidden. Default to Always for applicable components. One scale applies to the HUD. Use thin continuous bars, small pixel-art icons on a consistent grid and subtle dark backgrounds. Use red for health, blue for thirst, amber for hunger and cyan for breath.
- The [screen layout](reaching-the-realms.md) revises R11. The main hand defaults to right. The player's choice applies across camera views, tools, weapons, grappling and interaction animations. It leaves HUD positions unchanged.

## Combat design session (2026-12-26)

Held after the meeting, in chat and by question dialog. [Combat](combat.md) holds the design that follows from it. Where an earlier answer differs, these hold.

G1. **The brief.** Typed, her words: "We should design for combat with lots of variation in attacks, defense and gear (dont you worry with creating gear for all materials, just a base default one is fine)". Bare hands: "punch and kicks combined with jumping, blocking and evading. No parry". Melee, single or double handed: "similar but no kicking". Ranged: "throwing projectiles (arrows, pebbles, blades) with physics and different speeds and angles". Also: "Head is more fragile to hits (potential head shots)" and "The more hurt you are the weaker/slower you get". Gear might include swords of different cuts, pierce and size, axes with one or two blades, battle hammers, bows, darts, clubs and staffs, and "« fire guns » (maybe late game engineering path)". Weapons differ in reach, area and speed. She then added "shields and hooks".
G2. **How an attack is chosen.** Picked "Movement plus light/heavy": the movement of the body picks the attack, and each situation has a light and a heavy one. Against the recommendation (movement alone).
G3. **Parry.** Picked "Nothing parries": defense is blocking and evading for everything. Against the recommendation (weapons and shields parry).
G4. **Heavy attacks.** Picked "Hold to charge (Recommended)": hold to raise the weapon, release to strike, harder the longer the hold up to a limit, moving meanwhile and visible to everyone. A light attack still lands at the click (F1).
G5. **Blocking.** Picked "Some harm gets through": every blocked hit still hurts a little, most through bare arms, less through a weapon, least through a shield. Against the recommendation (heavy attacks break a block).
G6. **Weak spots.** Picked "Each kind has weak spots (Recommended)": the head for dwarves and most creatures, about double harm, and other places for some creatures. A helmet covers a dwarf's head.
G7. **Being hurt.** Picked "In clear steps": unhurt, wounded, badly wounded, each with its own look and penalty. Against the recommendation (gradual below half). For the worst step she picked "Slower, but still runs (Recommended)": running and strikes drop to about three quarters, and jumps, rolls and the hook stay whole.
    Tired and wounded: "their effects should add up, altho we should be able to distinguish wounded from hungry or thirsty".
G8. **Kinds of harm.** Picked "Three kinds (Recommended)": cut is best on bare hide, pierce finds gaps and weak spots, blunt works through plates.
G9. **The rest of the dialog.**
    - Hooks: picked "Pull yourself to a creature" and "Pull creatures to you". Not picked: tripping and disarming, and hooked melee weapons.
    - Interrupting: picked "It works both ways": heavy hits cancel a creature's blow and a dwarf's charge alike. Against the recommendation (creatures only).
    - Two-handed weapons: picked "No shield with two-handed (Recommended)": the weapon itself blocks and lets more harm through.
    - Ammunition: picked "Misses only": what misses can be picked up and what hits is spent. Thrown blades and axes always come back. Against the recommendation (all can be picked up).
G10. **Wear.** Typed: "Starting to think gear must wear out and later we think about a recovery station or something". A direction. The details are open.
G11. **Data on a piece.** Typed: "once again, I was wrong. Items stack per data up to the summed inventory volume limit. If needed we can set a max of different stacks".
G12. **Attack and block inputs.** Typed: "left light, right heavy and keybind for block (shields would use the same keybind)".
G13. **The right button.** Typed: "tapping right means use, hold means charge (if chargeable) or consume (if consumable). Nothing can be chargeable and consumable at once".
G14. **Two-way fights.** Typed: "it's very important all rules and attacks are two way so fights are fair, difficulty level defines how skilled enemies can be". Asked about the half second in which a creature shows its blow (F9), which a dwarf does not have: "yeah we would probably need to remove it, no special rules".
    Reading, not her words: the hesitation before a creature's light attack that was proposed in its place is dropped too, since it would be a special rule.
G15. **Showing aggression.** Typed: "Maybe animation or particle could show the aggresive intentions of enemies". An idea, not yet a decision. It is presentation and changes no rule, so it fits G14.
G16. **Refusing a hook.** Asked whether a kind that refuses hooks (L7) is a special rule under G14. Typed: "rather call it a capability". L7 stands.
G17. **Variation in combos.** Typed about the first drawings of the attacks: "in combos we want variation. Like landing consecutive punches to an enemy should make you switch arms. Other could really just be mirrored and randomly pick a side (prefered hand side more often, but no different in damage dealt)".

Weapons round, by question dialog on the same day. Hannah then confirmed the plan as a whole, with the attacks and first numbers in [combat](combat.md#the-first-weapons).


G18. **The first weapons.** Picked "Sword, spear, hammer (Recommended)": a short sword, a spear and a two-handed battle hammer. Ranged weapons are a step of their own.

G19. **How attacks differ between weapons.** Picked "By fighting style (Recommended)": blades slash, polearms thrust and heavy weapons smash. Each style has its own attacks for every movement, and weapons of one style share them. This replaces the one-handed and two-handed columns that were proposed before.

G20. **A weapon and blocks.** Picked "Never breaks blocks (Recommended)": a click with a weapon never breaks a block.

G21. **Where weapons come from until there is crafting.** Picked "Creative inventory (Recommended)": beside the blocks, and from there to the hot bar.

G22. **How deadly a weapon is.** Picked "About 4 slashes": a light sword slash to the body takes about a quarter of full health. Against the recommendation (about 7).

G23. **Switching weapons in a fight.** Picked "A moment to draw (Recommended)": the new weapon starts its cooldown when it is selected, as in Minecraft.

G24. **Two-handed weapons on the rope.** Picked "Full attacks": nothing differs from the ground. Against the recommendation (attacks with one hand).

G25. **Light hits in a row.** Picked "Change direction only (Recommended)": slashes go right and then left, and harm stays the same.

G26. **A limit on harm.** Picked "No limit": full speed and the head multiply to four times, so one light slash can kill. Against the recommendation (they add up to three times).

G27. **Real harm.** Picked "Yes, in Survival (Recommended)": strikes lower the same health as falls and hunger, bare hands included. Creative play stays unharmed, and practice dummies never die.

G28. **What follows.** Picked "Blocking and shields (Recommended)".
    Reading, not her words: any creature may be given the capability, a dwarf included, so it works both ways.

G29. **The heavy attack of the spear.** Typed, after playing the long lunge: "Heavy hit should be like the player holding the spear horizontally above the head and hitting downwards on the enemy". The lunge looked like batting. Then, after watching films of all of them: "turn the sliding trip into a stab too". No attack of the spear swings.

G30. **The light attack of the hammer out of a roll.** It was a shove with the haft. After its film she asked "Is it even an attack movement?" and picked a short jab with the head of the hammer instead: "yes, swap the shove for the jab".

## Ranged weapons and entities (2026-12-27)

Held by question dialog. [Combat](combat.md#ranged-weapons) holds the design that follows, and [ADR 0014](../../adr/0014-things-that-move-share-one-entity-base.md) the shared base.

G31. **The brief.** Typed: "We would use it to start formalizing our entitie system so projectiles follow physics similar to our other future entities" and "I think we should start with a bow a cross bow and a throwing knife".

G32. **How things move.** Picked "Full physics" for what lies loose: it bounces, slides on ice and can be pushed. Against the recommendation (piles that rest, Q14).

G33. **The speed of the shooter.** Picked "Only along the aim": running at the target makes a shot faster, and moving sideways never bends it.

G34. **The buttons.** Bow: "Left quick shot, right draw (Recommended)". Crossbow: "Right loads, left shoots (Recommended)", and it stays loaded: "You keep it, as in Minecraft (Recommended)". Throwing knife: "Left stabs, right throws".

G35. **Shooting while moving.** Picked "Same shot, own animation (Recommended)": every movement has its own animation, and the shot is the same in all of them.

G36. **Aiming.** Picked "Crosshair shows the draw (Recommended)". No path is shown.

G37. **What is left of a projectile.** Typed: "we should pick any projectiles back with a chance (configurable per projectile)". Then picked "One for hits, one for misses (Recommended)". This replaces "Misses only" of G9.

G38. **A projectile in a body.** Picked "Stays stuck, drops later (Recommended)": it moves with the body and falls off later.

G39. **How strong shots are.** Picked "A bit below melee (Recommended)".

G40. **Scope.** Typed: "Forget about the collecting part. The ammunition will stay on the ground and we'll call it a day. Survival mode is imcomplete yet and that's not a problem. Focus on letting us shoot stuff". So nothing is picked up or counted yet, and ammunition never runs out. Her answers about counting, broken blocks and picking up wait for that work.
    Coordinator's reading, which she approved with the summary: what lies around vanishes after five minutes and there is a limit on how much, water slows projectiles a lot, they never change a block, bow and crossbow need both hands and still work on the rope, and a dummy that shoots back stands only in the playground.

G41. **The same buttons for every ranged weapon.** Typed: "right-click: hold to charge, release to fire. Some weapons (such as a crossbow) would lock on release" and "left-click: melee attack (like hitting the enemy with the weapon instead of shooting) or fire a locked weapon". This replaces the bow of G34, whose quick shot is gone. Letting go of a crossbow before it is loaded still loads nothing.

G42. **Aiming slows down.** Typed after playing: "while charging/holding charged a ranged weapon, you should get as slow as if you were sneaking (the dwarf is aiming, in theory)", and "The loaded crossbow should be pointing forward not in the same relaxed position". So nobody runs with a loaded crossbow. In the air, in a slide, in a roll and on the rope the speed stays.

## Blocking and the remaining weapons (2026-12-27)

By question dialog, after the first six weapons were built.

G43. **Order.** Picked "Blocking and shields" as the next group, against the recommendation (remaining melee first).

G44. **Which weapons remain.** Melee: rapier, greatsword, an axe with one blade, a two-handed axe with two, club and staff. Ranged: pebble, sling and dart. She left out the throwing axe, the throwing spear and the fire gun. Typed: "The dagger and throwing knife should be the same thing", so no separate dagger is built.

G45. **Animations.** Picked "Own full set for each": every new weapon gets all 12 attacks of its own. Against the recommendation (shared moves where they suit).

G46. **The block key.** Picked "X", held. Against the recommendation (middle mouse button).

G47. **How much a block stops.** Picked "Arms 25%, weapon 50%, shield 75%", for hits from the front. Against the recommendation (40%, 60%, 85%).

G48. **What opens a block.** Picked "Heavy hits knock it open (Recommended)": a fully charged heavy hit on a block pushes it down for about a second. Light hits never do.

G49. **Blocking while moving.** Picked "All but the roll (Recommended)": it has its own pose for each movement, and on the ground a blocker walks at sneaking speed.

G50. **Shields.** Picked "All three (Recommended)": buckler, round shield and tower shield.

G51. **Gadget slots.** Picked "Build the gadget slots now": three slots that take any gadget, and the hook moves into one. Against the recommendation (one slot for the other arm). Then picked "Three empty slots": nobody starts with a hook, and Survival has none until gadgets can be found or made. Against the recommendation (the hook already worn).

G52. **Attacking out of a block.** Picked "Shield bash": a left click behind a raised shield pushes the enemy away with little harm. Without a shield the block opens for the blow. Against the recommendation (it always opens).

G53. **Coverage.** Picked "The front, by size (Recommended)": arms and weapons cover a narrow front and a shield a wider one, around the look. A hit from the side or behind lands whole.

G54. **On the rope.** Picked "With the shield on the rope arm (Recommended)": it is strapped on and protects fully.

G55. **With a two-handed weapon.** Picked "On the back, and it protects": the weapon blocks, and the shield on the back stops a part of the harm from behind. Against the recommendation (only for show).

G56. **Projectiles.** Picked "It sticks in the shield (Recommended)".

G57. **A key for each gadget slot.** Typed: "We will have 3 slots, each bound to one key: Z, X, C. Each gadget will need to be controlled by it's own key", with "Shield: tap/hold -> protect" and "Hook: tap -> launch/release, hold -> reel". This replaces X as a block key (G46), and F and R of the hook. Holding the key with no hook out shoots, and reels in once it holds: "Launch, then reel in (Recommended)".

G58. **The gadget bar.** Typed: "The gadgets slots should appear in a second "hot bar" on the right side of the screen (dynamic exhibition means showing when a gadget activates with animation identical to the main hotbar)".

G59. **Only a shield blocks.** Picked "Only a shield blocks": bare arms and weapons don't, and without a shield a dwarf evades. This replaces G5 and G12 for arms and weapons, their 25% and 50% in G47, and the blow out of a block without a shield in G52. A two-handed weapon doesn't block either. The shield on the back stays (G55).

G60. **Other keys.** Typed: "Let Q roll, E crawl, B open the inventory and G will be for dropping items". Dropping items is not built yet, so G stays free for it.

G61. **Attacks while crawling.** Hannah saw a heavy attack lift her off the ground. Picked "Own attacks (Recommended)": each weapon gets a light and a heavy one made for lying on the ground. Spear and hammer: "Low thrusts only (Recommended)". Bow and crossbow: "Both, held flat (Recommended)". The heavy one with bare hands: "Strong punch", which pushes up from the ground, against the recommendation (a leg sweep).

G62. **When a bash comes.** Settled while building G52, not asked: a click while the shield comes up waits for it, one in the step in which the key is let go still bashes, and the shield covers its holder during the bash. One click never gives both a bash and a strike of the weapon. A bash is never heavy, so it knocks no shield open. The smaller the shield, the sooner the next full bash.

G63. **How the back is covered.** Settled while building G55, not asked: a shield covers as wide a part behind the body as it does in front, and never anything ahead. It works in every movement, also in a roll, and without its key. A heavy hit is stopped like any other and doesn't knock it off. It counts from the moment the weapon is in both hands, so a shield never guards the front and the back at once.

G64. **How the remaining melee weapons hit.** Picked "Two-handed ones hit harder": rapier 18% light and 45% heavy, greatsword 42% and 90%, one-blade axe 32% and 60%, two-blade axe 42% and twice 50%, club 22% and 45%, staff 22% and 45%. G71 changes two of them. They are built in the order rapier, greatsword, axes, club, staff. She approved the list of their attacks as a start.

G65. **The heavy attack of the rapier.** Picked "Long lunge (Recommended)": a deep step with a thin point. A lunge that hits nobody costs time: "Longer wait after a miss (Recommended)", about half a second in which she can still walk, roll and block.

G66. **The heavy attack of the greatsword.** Picked "Overhead cleave", with a full charge of "1 second". Against the recommendations (a spin, and 1.2 seconds).

G67. **The one-blade axe.** Picked "Shield down for longer (Recommended)": a fully charged hit keeps a shield down for two seconds instead of one.

G68. **The heavy attack of the two-blade axe.** Typed: "I wish the heavy attack for the two head axe to be a spin like clash royale valkyrie". It replaces "Heavy cuts there and back (Recommended)", which she had picked before, so no attack hits twice.

G69. **The club.** Picked "Plain and cheap": it has no rule of its own. Against the recommendation (a hit that cancels a charge).

G70. **The heavy attack of the staff.** Picked "Spin that hits all around (Recommended)": little harm and a push away. The battle hammer keeps its numbers: "Leave it".

G71. **Killing in one hit.** Typed: "Remember that we are considering hits of a weapon against a unarmored dwarf. So it’s reasonable for the stronger hits to be insta kill". Settled from that, not asked: a full charge of the greatsword and of the two-blade axe harms 100% at the body, instead of 90% and twice 50%. Armor is what will let somebody live through one.

G72. **What a missed lunge costs.** Settled while building G65, not asked: for half a second every light and heavy attack is at its weakest and doesn't recover, whatever weapon is in the hand. Otherwise putting the rapier away and drawing it again would end the wait. A wall in the way counts as a miss, and somebody who blocks it as a hit. The dive from the air is free of it, and a shield can still bash.

G73. **A shield that was knocked open.** Settled while building G67, not asked: the time belongs to the fighter and not to the shield. Before, taking the shield off and on again brought it up at once. Of several hits the longest time counts, and a later one never makes it shorter.

G74. **What a spin hits.** Settled while building G68, not asked: it goes level from the middle of the body, also while the fighter looks up or down, so it reaches everybody around and never the weak spot of the head. It pushes each of them away from the fighter. Somebody one block higher or lower is still hit, and nobody behind a wall.

G75. **How big weapons are held.** Settled by Hannah after playing: the two-blade axe turns its far blade inwards, and the greatsword shows its flat side, as the short sword does. Neither may cover the middle of the view.

G76. **How long a strike shows.** Settled while fixing "slaps instead of cuts": heavy weapons take longer to swing. Until then the engine squeezed every strike into the time of a fist, so the greatsword crossed the view in two pictures. Only the picture takes longer. The harm still lands at the click, and the wait until the next strike stays.

G77. **The view spins with the body.** Settled by Hannah: a strike that takes the body once around turns the first-person view with it. The aim stays where it was. Not asked: the setting "Camera effects" turns this off too, for whoever gets sick from it.

G78. **Heavy cut of the short sword.** Settled by Hannah: the same cut straight down as the cleave of the greatsword, only weaker. So it now meets who is ahead, in 30 degrees instead of 120. The harm stays at half of the health.

G79. **Second thrust of the spear.** Settled by Hannah: plain, like the first one. It goes a little higher, and nothing turns around the shaft.

## Survival mechanics session (2026-12-29)

Held by question dialog. It settles the inventory, breaking, drops and the rest of the needs. Progression is designed afterwards. "Settled" marks a default that Hannah saw in the summary and approved with it.

SV1. **Scope.** Picked "No crafting yet (Recommended)": recipes, tools and stations wait for the design of progression. Typed: "This is the survival mechanics, it does not mean the survival mode will be fully playable". So no content is added only to make Survival playable.

SV2. **What breaks a block.** Typed: "We shall, similarly to minecraft, let each block define what kind of tool is needed to break it. Those who define no needed tool can be broken by hand. So in the future, stone blocks require pickaxes, wood blocks require axes, etc. And when someone adds a tool, they define what kind (or kinds) of tool it is. Eveyrthing exposed to the modding API".
    Settled: without the tool that it needs, a block refuses and stays. In Minecraft it would break and drop nothing, but a block is never destroyed for nothing (Meeting 1, point 4).

SV3. **The camp.** Picked "Build a bed now", against the recommendation (a key press on safe ground). A bed sets the camp and sleeps to the morning, at any hour (B4). Without one a dwarf comes back at its original start.

SV4. **Wear.** Picked "Wear now, no repair", against the recommendation (only the data now). What is worn out is gone.

SV5. **Where gear comes from until there is crafting.** Picked "One pack for both modes (Recommended)": as in Minecraft, what is taken in Creative stays when the player switches to Survival, worn gadgets included.

SV6. **Tools.** Picked "Only the plugin rules", against the recommendation (a pickaxe, an axe and a shovel). An example plugin proves the rules. The blocks of Wyram name no tool until progression, so bare hands break all of them, each in its own time.

SV7. **Weapons as tools.** Picked "Only if it declares a kind (Recommended)". The weapons of Wyram declare none, so G20 stands for them.

SV8. **Food.** Picked "Hookberry only", against the recommendation (a few Surface foods). It is carried now, and eaten by holding the right button (G13). Then picked "Berries grow back (Recommended)": picking leaves a bare shrub that bears again in loaded terrain, and breaking the shrub removes it.

SV9. **Ammunition.** Picked "Counted and picked up (Recommended)": a shot spends one, what survives can be picked up, and with none left nothing is shot. Creative stays unlimited.

SV10. **What wears.** Typed: "Weapons, shields and tools. All exposed through the plugin API. We must be sure that we are not hard coding shit into specific items in the rust engine side but turning everything into composable pieces we can reuse for next items". The grappling hook does not wear. What follows is in [ADR 0015](../../adr/0015-items-are-composed-of-traits.md).

SV11. **Water.** Picked "Waterskin now (Recommended)": it is filled at any water and holds one full drink.

SV12. **The inventory.** Asked which of several worn swords a shortcut would use. Typed: "I think we should simplify our inventory to be a carbon copy of minecraft inventory (except stacks should be up to 128 and each item defines it's own stack size)". The reasons and the price are in [ADR 0016](../../adr/0016-the-inventory-is-minecrafts.md).
    Settled: gear that wears does not stack. These stay different from Minecraft because of earlier decisions: the vertical hot bar, B to open, G to drop, and three gadget slots in place of the off hand. Its 2x2 crafting grid is left out, since there is no crafting grid (Meeting 1, point 6).

SV13. **Later.** Picked "Later, with stations" for storage blocks, against the recommendation (one chest now), and "Its own work later (Recommended)" for armor with its four slots.

SV14. **Drops of creatures.** Settled: a creature declares what it drops when it dies, also by chance (C4).

SV15. **The place of the panels.** Typed on 2026-12-30: "The inventory should always keep its position at the bottom part of the screen. The future craft station UIs will be located in the same place as the creative item picker". So the pack is at the bottom in every way of playing, and what stands above it depends on what was opened. Both bars stay at the edges of the screen with their keys on the inner side, and a setting hides the keys.
