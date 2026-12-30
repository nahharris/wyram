# Body, danger and failure

Status: The design meeting is closed. What Hannah decided is under Agreed. Everything else is this study's design and its starting numbers. What is still open is at the end, under "Open questions (not asked)".

**Changed since, by the [combat session](decisions.md#combat-design-session-2026-12-26):** being hurt has three steps that slow and weaken a creature, and they add up with being tired (G7). Gear wears out (G10). Text below that says otherwise is older.

**Changed since, by the [survival mechanics session](decisions.md#survival-mechanics-session-2026-12-29):** a bed sets the camp from the start, and there is no key press for it (SV3). The inventory is Minecraft's, with slots and stacks of up to 128. The pack has no volume, a hot bar slot really holds its stack, and there is no table by material (SV12). Text below that says otherwise is older.

This study covers five rows of the [mechanics inventory](../mechanics-inventory.md#3-body-danger-and-failure): health and damage including falls, breath and exposure, harmful contact, death and recovery, and hunger, thirst and temperature. Words follow the [glossary](../../../GLOSSARY.md). Words this study proposes are marked as working names.

Everything below describes progression play. Creative play waives harm, hunger and thirst (Meeting 1).

## What exists

Nothing in this area is built. No creature has health or needs, nothing harms a body, and nothing ends or restarts a life. These are the pieces the area would stand on, read at commit e3cf0d69.

| Piece | What it does today | File |
| --- | --- | --- |
| Landing | Reads the speed of the impact. Below 20.5 blocks/s nothing happens. From there a landing costs sideways speed, down to 20% at 40 blocks/s. A roll pressed in time keeps the speed. A comment in `land/1` says that anything else a fall should cost, such as health, belongs there. | `apps/wyram_plugin_api/lib/wyram/ability/land.ex` |
| Impact, touch and immersion | Every step already tells each ability how fast the body hit (`impact`), which block stopped it on each axis (`touched`, with the block's name and side) and which liquid it is in and how deep (`immersion`). | `apps/wyram_plugin_api/lib/wyram/character/contact.ex`, `touch.ex`, `immersion.ex` |
| Swimming and diving | A dwarf dives where it looks, at 3.5 blocks/s, or 5.5 while running. Nothing limits the time under the surface. Lava allows a third of that speed. | `apps/wyram_plugin_api/lib/wyram/ability/swim.ex` |
| Liquids | A liquid declares how it flows, its thickness and its buoyancy. It declares nothing about harm or about drinking. The game has two liquids, water and lava. | `apps/wyram_plugin_api/lib/wyram/capability/liquid.ex` |
| Sides of blocks | A side declares slipperiness, bounciness and whether a hook holds. It declares nothing about harm. | `apps/wyram_plugin_api/lib/wyram/capability/surface.ex` |
| Body | Radius, postures, gravity, speed limits and buoyancy. No health, no breath, no needs, no weight. | `apps/wyram_plugin_api/lib/wyram/character/body.ex` |
| Abilities | The public contract has no way to say "this hurts". An ability changes motion, posture, pose and its own private state. The settings of an ability are fixed when the game is built. One ability cannot read the state of another. | `apps/wyram_plugin_api/lib/wyram/ability.ex`, `character/turn.ex` |
| Owner of creatures | One process steps all creatures every 20 ms and publishes snapshots. It builds every creature from its definition at each start, at the world's starting point. Nothing about a creature is saved. | `apps/wyram_engine/lib/wyram/engine/characters.ex` |
| The two creatures | The player and the companion both list `Land` and `Swim`. Only the player lists `Fly` and `Hook`. | `plugins/wyram/lib/characters.ex` |
| Clock | One hour of the world lasts a minute, so a day lasts 24 minutes. The time is saved. There is no count of days. | `apps/wyram_engine/lib/wyram/engine/sky.ex` |
| Climate | Biomes already carry temperature and humidity, for world generation only. | `docs/world-generation.md` |

Facts worked out for this study:

- **Fall speeds.** Gravity is 36 blocks/s² and the fastest fall is 40 blocks/s. A fall of 5 blocks ends at 19 blocks/s, 6 at 20.8, 10 at 26.8, 16 at 33.9, and 22 or more at 40. A fall from 22 blocks and one from 500 hit the ground equally hard.
- **Ways that already soften a fall.** A wall slide slows it. Water takes speed where it is deep enough: 2 blocks for a fall of 8, about 6 for the fastest. A bouncy side takes the landing over. A hook turns the fall into a swing. All of them work by lowering the impact, so harm that reads the impact gets them for free. A glider and a mount that lands softly will work the same way.
- **Depth of the ocean.** The ocean realm reaches from 0 to -300. Diving straight down at full speed takes about 55 seconds to its floor.
- **Distances.** First-generation remains lie about 3,000 blocks apart, second about 1,300, third about 500. A dwarf runs at 10 blocks/s, so 3,000 blocks is five minutes of running.
- **No new native work for the first hazards.** Falls, lava and breath need only `impact` and `immersion`, which every step already has. Harm from a block that a body merely overlaps without being stopped by it, such as loose thorns, is not visible to a step today.
- **Water on land.** The sea is the only water the generator makes. There are no rivers, lakes or springs yet, and the ponds and brooks of islands are not liquids. This is as reaching-the-realms reports it. This study did not check further.
- **No way to drink.** Nothing answers to being used today. Drinking is the right button on aimed water (Agreed, line 47), so it needs a liquid that answers a use.
- **Speeds a hook gives.** A reel pulls at 14 blocks/s. Pumping a swing works up to 20 blocks/s at the lowest point of the rope. A swing fed by a long fall can pass that, up to the body's limit of 30 (`apps/wyram_plugin_api/lib/wyram/ability/hook.ex`, `body.ex`).
- **Speeds of a dwarf.** It walks at 5 blocks/s, runs at 10, sneaks at 2, swims at 3.5 and fast at 5.5, and leaps out of water with up to 12 (`plugins/wyram/lib/characters.ex`, `walk.ex`, `sneak.ex`, `swim.ex`).
- **Reaches the kit promises.** Five blocks are always out of reach, and the kicks of a scramble end with the hands 4 blocks up. A bank of 3 blocks can be climbed out of water with Space, and one of 4 with a leap and a scramble. A slide needs 6 blocks/s left after a landing. A roll covers 3 blocks in 0.35 seconds (`docs/gameplay-plan.md`).
- **Where "no stamina" comes from.** Issue #90 lists "Stamina, now and for the foreseeable future" among the things the movement work left out. The same list holds health, damage, breath, items and hooking onto creatures. The gameplay plan says of the scramble: "There is no wall jump and no stamina."
- **No sound.** The game has no sound at all. Every warning has to work by sight for now.

## Settled before this study

### Decided by Hannah in the meeting, Round 0 (2026-12-25)

| Decision | What it means here |
| --- | --- |
| "Hunger and thirst yes. Warmth not for now". | This study designs the two needs. An earlier draft recommended no needs at all. That is rejected. Temperature is not designed. |
| Stamina stays ruled out. | Meeting 2 says how to read it: there is no bar that actions spend, and stamina is how tired a dwarf is (Agreed, line 0). |
| One human player per world. Rules are written per character, never per "the player". | Every rule here is about a creature that declares something. |
| There will be a glider and mounts, including horses and flying creatures. | Falls from a glider or a flying mount belong to this study. |
| The world runs only near the player. Far places catch up by elapsed time where it matters. | Hannah later took the catch-up back (Agreed, line 51). A need on a creature far away waits with its place. |
| Food and drink are split across teams. | This study owns the needs. collect-carry-make owns food and drink as carried things, life where food comes from, changing-world how it grows back, blocks-that-do-things and building-and-habitation where food is prepared and water is kept. |

### Decided by Hannah in Meeting 1, collect, carry, make (2026-12-25)

| Decision | What it means here |
| --- | --- |
| Creative and progression are two ways to play the same world, switched in the menu at any time. Creative waives every cost, and also harm, hunger and thirst. | This settles how harm is switched off (D22). Any world in progression play is a place where bodies can be harmed. |
| Withdrawn. It read: a collected piece goes straight into the pack, and nothing ever lies loose in the world. | Hannah said she had misunderstood the question. Items lie in the world as in Minecraft (Agreed, lines 16 to 18, and D18). |
| The pack is limited by volume and is very large. No stack has a size limit. The coordinator reads "no weight and no effect on movement" as still holding. | The body does not limit carrying. What a failure drops can be a whole pack (D18). |
| Nothing made wears out, weapons included. | Armor and the glider do not wear either. Harm never damages a thing. |
| Living things regrow only from a living part that was left or planted. | Food can run out in a place. That sets how hard hunger can press. |
| First slice: a pack with counts that survives save and reload. | A record of a character exists. Health, the camp and the needs can join it (D19). |

### From the docs

| Constraint | Source |
| --- | --- |
| Danger must be readable: the player can notice it, prepare for it and decide what to attempt. The tone is awe, curiosity, vulnerability and the wish to inhabit a place. | [World vision](../world-vision.md#atmosphere-and-readable-danger) |
| The world is decaying but not dying. It is worth living in. | [Living world design](../../superpowers/specs/2026-12-24-living-world-design.md#why) |
| Damage from falls belongs in `land/1` of `Wyram.Ability.Land`, next to the cost in speed. | [Gameplay plan, Landing](../../gameplay-plan.md#landing) |
| A heavy landing only takes speed. It never holds the character. | [Gameplay plan, Landing](../../gameplay-plan.md#landing) |
| Rolling adds no combat or invulnerability semantics. Replaced by Hannah's answer on the roll (Agreed, line 44). | [Gameplay plan, Four-direction rolling](../../gameplay-plan.md#four-direction-rolling) |
| The feel of the hook is approved: tap and hold on F, reel on R, the swing. Its numbers are kept. | Hannah, before this meeting |
| Add the smallest reusable action, health or hazard contract needed for the first chosen danger. Do not build whole frameworks ahead of need. | [Roadmap, F0.2](../roadmap.md#f02-minimum-resource-and-creation-contracts) |
| The first ocean release still needs exposure, breathing or protective rules. | [Roadmap, O1](../roadmap.md#o1-coast-and-a-first-living-ocean-region) |
| Access, preparation, carrying, a home and "returning after a mistake" are weighed together. | [Resources and creation](../resources-and-creation.md#exploration-and-habitation) |
| Harmful contact is a contact effect a block declares. The gameplay owner applies it, bounded. | [Plugin framework plan](../../plugin-framework-plan.md), [#53](https://github.com/nahharris/wyram/issues/53) |
| The quicksand study has no required tool, no damage and no death. A recoverable crossing must never become a permanent trap. | Surface palettes, "Ground a player can learn" (unmerged) |
| A creature is a body plus abilities. A creature can only do what it has an ability for. Mechanics are generic and the game plugin uses only the public API. | [ADR 0001](../../adr/0001-creatures-are-bodies-plus-abilities.md), [living world design](../../superpowers/specs/2026-12-24-living-world-design.md#way-of-working) |
| No rule depends on light. So darkness cannot be a danger by itself. | Shared brief, rule 5 |
| Nothing decays or dies as a process of the world while the player watches. This is about the decline. It does not forbid a creature from dying. | [World vision](../world-vision.md#a-world-that-shrank) |

## Agreed

All of it decided by Hannah on 2026-12-25 and 2026-12-26. The lines are the decisions as recorded, with her words where she changed a recommendation.

### Meeting 2, first round

Her words on the round: "Yes to everything else", for all but the first question.

0. **Tired.** A hungry or thirsty dwarf is tired, and tired is what low stamina means. Hannah's words, first: "needs are stamina". Then, asked what that means: "means that if you are hungry or thristy you are tired (ie low stamina)". The coordinator's reading, not her words: stamina is not a bar of its own that actions spend. It is how tired a dwarf is, and that follows from hunger and thirst. The recommendation that needs never touch how a dwarf moves was rejected.
1. **Recovery.** Health comes back by itself, slowly, only while a dwarf is neither hungry nor thirsty. Food and drink restore health by keeping the dwarf sated, not as an instant cure.
2. **An ignored need.** An empty need makes health sink slowly to about a quarter and stay there. It never kills by itself.
3. **Pace and answer.** Thirst lasts about one day of the world's clock, 24 minutes, and is answered by drinking from any water in the world with bare hands. Hunger lasts about two days and is answered only by food. The sea counts (line 22). Time empties both needs at this pace, and actions cost on top (lines 37 to 39). No water is promised anywhere (line 45).
4. **Who has what.** Health, harm and needs are generic pieces that any creature of any plugin can declare, with no special rule for the character a human plays. Only dwarves have hunger and thirst at first. Wild creatures and mounts never starve.
5. **Running out of health.** A dwarf whose health runs out comes back with full health at a camp it set earlier by resting on safe ground: a key press at first, a bed or hearth once homes exist. The world and everything stored stay untouched. The words "nothing is lost for good" are withdrawn for what the dwarf carries and wears (lines 12, 16 and 17). Since line 46 the camp is the bed or the hearth slept at last.
6. **Order of slices.** First health, harm from falls and lava, and the camp. Second thirst. Third hunger, with the first food. Fourth breath, with the first way to go deep.
7. **Falls.** Falls start to hurt from about 10 blocks. The fastest fall, 22 blocks or more, takes all the health of an unhurt dwarf. A rolling landing takes a fixed bite off. Wall slides, water, bounces and the hook help as they do today.

### Meeting 2, second round

Her words on the round: "everything else approved", for all but lines 9, 10 and 12.

8. **When a dwarf is tired.** A dwarf is tired from the moment either need falls below a third, the same point where its health stops coming back, in one step with one set of numbers. The need shows on screen from half, and tired comes on over about ten seconds. Since line 53 "shows from half" is the Dynamic setting of its bar.
9. **What tired does.** A tired dwarf cannot run. Later it is also weaker: it breaks blocks slower and hits with less strength. Hannah's words: "Tired cannot run. And (when the time comes) they get weaker (breaks blocks slower and hit with less stregnth)". The recommendation, a quarter slower and nothing else, was rejected. Approved with the rest: heights and reaches (jump, scramble, pulling up, climbing out of water), walking, the hook, the glider and mounts do not change. Fast swimming and how much weaker were decided later (line 24).
10. **Effort.** Effort consumes hunger and thirst. Hannah's words: "effort should consume hunger and thirsty". The recommendation, time alone, was rejected. Which efforts count and how they cost were decided later (lines 25 and 26).
11. **One rule for every hazard.** A clue before contact, a moment to retreat at first contact, and a way out that always works without a tool. The only instant death is a fall at full speed. For a creature that chases, the way out may be a gadget (line 42).
12. **What a failure drops.** When a dwarf fails, its items drop, and they vanish if the dwarf does not get there in time. Hannah's words: "Like minecraft, items drop, if you dont get there in time they will despawn like any dropped item". The recommendation, one marked holder with no timer, was rejected. It went against "nothing ever lies loose in the world" (Meeting 1) and "nothing is lost for good" (line 5). Hannah then withdrew both for this case (lines 16 and 17).
13. **The numbers of a fall.** Harm begins at 27 blocks/s, a fall of 10 blocks, and rises evenly to all health at 40. A rolling landing counts as 8 blocks/s slower. Numbers to start walking with. Each creature has its own.
14. **Lava by depth.** Ankle deep leaves several seconds to step back, fully under takes all health in about three, and nothing keeps burning once the dwarf is out.
15. **Walls never hurt.** Only the downward part of an impact harms.

### Correction: dropped items

Decided by Hannah on 2026-12-25. It replaces Meeting 1, point 3, and changes line 5.

16. **Items lie in the world as in Minecraft.** A dwarf can drop items, and breaking something drops it. Hannah's words: "I misunderstood it. You can drop items like in minecraft. Breaking stuff drops it".
17. **A dwarf that fails drops everything, what it wears included, and a dropped item vanishes after a time.** Asked whether the armor and gadget slots should be spared, her words were: "That does not even make sense considering I said "like in minecraft"".
18. **Working rule.** When Hannah says "like Minecraft", the Minecraft behaviour is taken whole as the starting point. No different rule is recommended for a part of it, and she is not asked about that part again. The only exception is a project rule that forces a difference. Then it is said plainly, with the nearest thing that keeps the feel.

### Answers by question dialog

Decided by Hannah on 2026-12-25, each as the option she picked. The numbers in brackets are the ones she saw.

From the cross-team round:

19. **The word "ability" (Q1).** An ability is "one thing a creature does or undergoes". Needs, breath and armor are abilities (D14).
20. **Nothing kept gets worse, except fuel (Q2).** Nothing spoils or withers, as in Minecraft. A hearth or furnace burns fuel.
21. **No carried water source (Q3).** Water at home comes from building beside water, a channel, a rain catcher, a pump, or a vessel filled by hand.
22. **The sea is drinkable (Q4).** Any water quenches thirst for now. reaching-the-realms owns where water lies in each realm (D28).
23. **Sleep jumps to morning (Q6).** Growth, stations, hunger and thirst jump with it. The clock stops while the pause menu is open. Against the recommendation of this study (D29). Taken back except for the clock: a sleep moves the clock and the weather and nothing else (lines 51 and 52).

Round 3 of this study:

24. **The rest of tired (Q7).** A tired dwarf cannot swim fast and still leaps out of the water as high as ever. It collects and strikes at three quarters of its strength, and a tired strike also lands later. The last of these is against the recommendation.
25. **The cost of effort (Q8).** As in Minecraft, each action has its own hidden cost. Against the recommendation, one rule by time.
26. **Which of our own actions cost (Q9).** Climbing, rolling and working a crank cost. The hook is free. Stated with the question as free: gliding, a slow fall in rising air, running a working. Minecraft's list is taken whole: sprinting, jumping, swimming, breaking and attacking cost, riding and placing do not. Not asked: hand work at a station.
27. **One path for harm (Q10).** Every harm is proposed with a kind and an amount, and a strike adds a push and a direction. The abilities of the harmed creature see it in listed order and may lower or refuse it. Health takes the rest. Armor and a body that fire cannot hurt are abilities.
28. **A weight on the body (Q11).** A body has one weight, read only when bodies act on each other. It never changes the creature's own movement. Worn armor adds to it, against the recommendation. What is carried in the pack was not offered as adding weight.
29. **How harm shows (Q12).** Health shows only while it is not full or something is harming, with a flinch of the body and a mark on the screen from the side the harm came from. Since line 53 "only while" is the Dynamic setting of the health bar, which is off at first.
30. **Running out of breath (Q13).** An empty breath harms per second and never at once, with about ten seconds for an unhurt dwarf to reach air. Swimming hard uses breath up faster, against the recommendation.

From other meetings, where they bind this study:

31. **Dropped items are piles (Q14, Q15).** A pile is data that its region holds. It falls straight down and rests, and never slides or rolls. Piles of one kind that meet become one. Picking up takes what the pack has room for. The five minutes, the wait where the world is not running and the carry by flowing water stay as in Minecraft.
32. **Slots, and the hook (Q18, Q19).** There are three gadget slots that take any gadget, and Minecraft's four armor slots. Her words: "A hook is just a gadget. No special treatment. We just have the hook by default now because we are testing the game".
33. **Time away (Q24, point 30).** A place away from the player catches up when it loads again. Lying items pause. Random ticks run while a place is loaded. The catch-up is taken back by line 51: a place that is away waits.
34. **Falling material (Q25).** A block that loses its support breaks and drops its item. Loose material falls one place per step and is never a body in flight.
35. **What a block gives a body (Q28).** Each effect, harm, drink and air, gets its own block capability, designed by its own team. Harm still goes the one path of line 27.
36. **Fire (Q29).** Fire spreads and burns blocks, as in Minecraft.

### Round 4 of this study

Decided by Hannah on 2026-12-26 by question dialog.

37. **Time and the needs (B1).** Time empties both needs at the agreed pace, thirst in about 24 minutes and hunger in about 48, and actions cost on top.
38. **How actions empty thirst (B2).** Thirst falls two points where hunger falls one.
39. **The size of the costs (B3).** Every cost is a fifth of Minecraft's, so a full hunger carries a running dwarf about 4,000 blocks.
40. **When a dwarf may sleep (B4).** At any time. A sleep by day jumps to the next morning, which can cost a whole day of hunger and thirst. Against the recommendation, which was only at night. Since line 52 a sleep costs no hunger and no thirst.
41. **Burning on (B5).** As in Minecraft, a body that touched fire burns on for 8 seconds unless water or rain puts it out. Lava stays as decided (line 14). Against the recommendation.

### From the rounds of the other teams

Decided by Hannah on 2026-12-26. Only what binds this study.

42. **A creature that chases (L8, point 31).** As in Minecraft, the first creature that attacks follows a dwarf it has noticed until the dwarf is far away. Asked how that fits a tired dwarf and the hazard rule, her words were: "That's where gadgets join the party. Also we should evaluate making creatures tired in the future". The coordinator's reading, not her words: for a creature that chases, the way out may be a gadget, and "without a tool" stays for hazards of the land. Creatures that get tired are a later idea and are not designed (D9).
43. **A strike (F1, F3, F4).** As in Minecraft, a strike lands at the click, and the weapon then needs a moment before it hits at full strength again. Only a tired dwarf's strike takes about 0.2 seconds to land, and its cooldown is no longer. Harm and push grow with the closing speed, up to twice a standing strike.
44. **The roll (F5).** For the first part of a roll nothing can strike the dwarf.
45. **Water and breath (R4, R6).** No drinkable water is promised anywhere. It lies only where the landscape calls for it, so the underworld and the deserts can be truly dry. A breath lasts about a minute at an easy stroke.
46. **Where a dwarf sleeps (H1).** A bed and a hearth can both be slept at, and the one slept at last holds the camp.
47. **The right button and drinking (H2, H4).** The right button uses the aimed block. It drinks from aimed water only when the selected shortcut is empty or greyed. A tool or a weapon blocks drinking.
48. **What starts a fire (K1, K2, W2).** Lava lights what burns beside it. A bolt of lightning lights what burns where it lands, and rain puts most such fires out. A fire left behind waits with its place.
49. **Also binding here.** A flowing liquid pushes every body (K6). Stairs and half blocks are walked without a jump (K4). How far the world runs is a setting apart from how far it is shown (W1). Among creatures only dwarves break and place blocks (H7), and nothing is sent to a home (H8). A mount must be tamed and saddled (L5) and waits where it was left (L6). A hook holds a creature unless its kind refuses (L7). Every realm has a food that needs no kill (L3). A map and a compass are there from the start, with nothing made (R8), and coordinates have moved to the F3 screen (line 53). Armor protects by body part (F7). Magic finds water and food and never eases hunger, thirst or tiredness (M6). A full and an empty waterskin are two kinds (C3). Each kind of station declares how it is worked (C1).

### Round 5 of this study, and the answers that closed the meeting

Decided by Hannah on 2026-12-26 by question dialog. Only what binds this study.

50. **Health over a sleep (B6).** Picked as recommended: health moves over a sleep as over the same hours awake. Made void by line 52 on the same day.
51. **One rule for ticks (X1).** Her words: "Honestly let's simplify and all events that depends on ticks only happens in loaded terrain. Single rule for everything (sleeping also no longer catches up ticks)". Nothing that depends on ticks moves while its place is away, and nothing catches up. This takes back line 33 and what line 23 says about growth and stations. The coordinator's reading: loaded terrain is where the world runs, which is its own setting (line 49).
52. **A sleep and the body (X4).** As in Minecraft, a sleep moves the clock and the weather and nothing else. Hunger, thirst and health stay as they were. This takes back the rest of line 23 and the cost named in line 40.
53. **The screen (R10, R11, X2, X3).** Health, thirst and hunger are bars at the top left. Her words: "Health, thirst and hunger bars: top left. Dynamic shows each when low". Dynamic is a presentation setting of each component of the screen. At first every component shows all the time, and Dynamic is something a player turns on. The compass is a bar at the top and points to the camp. The map is at the bottom right, and a large map opens on a key. It marks the camp and the dwarf's own named marks. Coordinates move to a debug screen on F3. This study owns the three bars, and reaching-the-realms writes the one section for the whole screen.
54. **Water (R13, R14, W9, W10).** The start is wherever it falls, also far from water. Some halls of the underworld hold a lake or a seep, never promised. Rain leaves puddles in hollows open to the sky that quench thirst and dry up after. Only solid blocks count as overhead, so leaves and glass let the sky through.
55. **Lava and water (K7).** As in Minecraft, flowing lava that water touches becomes stone, so lava can be crossed.
56. **Creatures (F9, F13, L9).** A creature raises its blow for about half a second before it lands. A mount whose health runs out dies for good and drops its saddle, as in Minecraft. Bodies that meet are nudged gently apart and never block each other.
57. **Also binding here.** The shield takes one of the three gadget slots (F12). A tool strikes harder than a bare hand (F10). A rider breaks, places and uses from the seat (L12). Shortcuts change only when the player sets them (C7). A bed or a hearth is slept at wherever it stands (H9). A pump moves counted water through pipes into tanks (E10). The first seeker of magic points at buried remains, not at water (M9). "Instinct" is the word for one reason a creature acts (L14). The companion leaves the main world (L13).

Hannah is done with questions for this meeting. What is still open is listed at the end of this study, under "Open questions (not asked)", each with a default.

## The decisions in detail

### The shape proposed, in one view

Working names: **health**, **harm**, **kind**, **need**, **point**, **exhaustion**, **reserve**, **sated**, **camp**, **weight**.

- A body declares `health`, one number. A body without it cannot be harmed.
- **Harm** is an amount of health taken, with a **kind** that a plugin names, such as `impact`, `heat` or `airless`.
- Three things can cause harm, and none of them knows who plays the creature: an **ability** (`Land` for falls, later a strike), a **block** that declares harm (lava, fire), and a **place the body is not made for** (water over the head). All three go one path (D26).
- A **need** is a reserve that empties and that only something from the world refills. Hunger and thirst are the first two. Each holds 20 points. Time empties it slowly, and each action empties it further at its own hidden cost (D2).
- **Tired** is the state of a creature whose need is low. The needs set it and abilities read it. What it does is D1.
- The owner of creatures applies harm and counts needs inside the 20 ms step it already runs. No new process, and for the first hazards no new native query.
- When health runs out, the creature's declared end applies: an ordinary creature dies, a dwarf returns to its **camp**.

```
D1 what tired is (decided)
D2 what effort costs (decided) ── D2.4 numbers for the other teams
D9 the hazard rule (agreed, changed for creatures that chase)
D10 fall numbers (agreed)
D12 harm, drink and air as capabilities of a block (decided, designed here)
D13 lava (agreed), fire and burning on (decided), a bolt (from Minecraft)
D15 breath (decided)
D18 what a failure drops (settled, from Minecraft)
D19 saving ── D20 the words for it (from Minecraft)
D21 the three bars (decided) ── the section on the screen (reaching-the-realms)
D23 walls (agreed), glider, mounts, falling material
D26 one path for harm (decided) ── the safe moment of a roll, D11 kinds, D17 the end of other creatures
D27 weight (decided, with numbers)
D29 sleep (decided: the clock and the weather, nothing else)
Settled: D14, D22, D24, D25, D28
Open, with defaults: the list at the end
```

### D1. What being tired is

Decided (lines 0, 8, 9, 24 and 43). A hungry or thirsty dwarf is tired. It is tired from the moment either need falls below a third, in one step. A tired dwarf cannot run and cannot swim fast. It still leaps out of the water as high as ever. It collects and strikes at three quarters of its strength, and its strike lands about 0.2 seconds after the click. Heights and reaches, walking, the hook, the glider and mounts do not change. Nothing in D1 is open for Hannah.

The shape: **tired** is a state of a creature. It follows from its needs. No bar stands for it. The needs set it, and abilities read it. Each ability says in its own settings what tired does to it, and the default is nothing. So the engine still knows no ability by name, a creature of a plugin can be tired in its own way, and a creature without needs is never tired.

**D1.1 No running.** Decided. In numbers: for a tired dwarf the run speed is the walking speed, 5 blocks/s in place of 10. That is one number in `Walk`. What follows:

- A run of 3,000 blocks takes 10 minutes in place of 5.
- A jump from a walk crosses about half of what a running jump crosses.
- A slide cannot start from the ground, because it needs 6 blocks/s. Speed that comes from elsewhere, a fall or a swing, is kept as today, and a slide out of it still works.
- The hook stays whole and costs nothing (line 26). So where something holds a hook, a tired dwarf that wears one still travels fast.
- A roll stays as it is, with its safe moment (line 44). combat asks for that, and line 9 names no change to it. A roll costs like a jump while running (D2.2). A walk with a roll at every chance moves at about 6.5 blocks/s against 5, and it empties the needs nearly three times as fast as walking does.

**D1.2 No fast swimming.** Decided (line 24). A tired dwarf swims at 3.5 blocks/s and not at 5.5. It leaps out of the water as high as ever, so a bank of 4 blocks is still climbed. A tired diver gets less far in a given time, and it never pays the extra breath of swimming hard (D15).

**D1.3 Weaker, and later.** Decided (lines 24 and 43).

- A tired dwarf collects at three quarters of its speed, so a collect takes a third longer. collect-carry-make says the same (their 44).
- A tired dwarf strikes with three quarters of its push and harm.
- A rested strike lands at the click. A tired one lands about 0.2 seconds after it. The cooldown of the weapon is not lengthened (line 43). combat owns both times.
- Tired is read at the click. A strike that has begun keeps the strength and the delay it began with. So tired never arrives inside a strike.
- A strike grows with the closing speed (line 43). A tired dwarf cannot run, so on foot it rarely gets that. A swing on the hook still gives it.
- A tool or a weapon does not change this. Nothing made wears out, and tired is a state of the dwarf, not of the thing.
- A tired dwarf works a crank with three quarters of its strength, like any other work of the hands. engineering reads that in its budget of drives.

**D1.4 How tired shows.** The bars of the needs are in D21. Decided: tired comes on over about ten seconds (line 8). The cost of an action is hidden, as in Minecraft (line 25), so nothing on screen marks a single cost. Proposal for the rest: in the last minute before tired the bar of the need grows restless, and at 6 points or fewer it looks different. The body shows tired too, with dropped shoulders and visible breath, for the views that see the body. A drink or a meal that lifts the need above a third ends tired at once. There is no sound yet, so all of this is by sight.

**D1.5 The whole ladder,** by the lower of the two needs. A need holds 20 points (D2.1).

| Level of the need | State | What it does |
| --- | --- | --- |
| Above 10 points | Sated | Nothing shows. Health comes back. |
| 10 to 7 points | Sated | The need shows. Nothing else yet. |
| 6 points or fewer, which is below a third | Hungry or thirsty, so tired | Health stops coming back. No running and no fast swimming. Work and strikes at three quarters, and strikes land 0.2 seconds late. |
| Empty | Tired | Health also sinks to about a quarter. No further weakness. |

At the lowest rung a dwarf still walks at full walking speed, jumps and climbs as high as ever, swims, leaps out of water, hooks, glides and rides. So on foot it can still go to water and food, however far they lie, and the hazard rule holds for the hazards of the land (D9). Minecraft stops the sprint at 6 of 20 as well (looked up).

**To measure or walk.** The movement playground, tired. A table of the gaps that a jump from a walk no longer crosses, so that no route needs a running jump as its only way. Rolling as travel when tired.

**Teams it binds.** combat: a tired dwarf cannot run toward or away from a threat, strikes with three quarters and 0.2 seconds late, and keeps the roll with its safe moment. reaching-the-realms: no route may need a running jump as its only way. life: the first creature that attacks chases a dwarf that may only walk at 5 blocks/s, and a gadget or a mount is the answer (D9). collect-carry-make: timed collecting reads tired.

### D2. What effort costs

Decided (lines 10, 25, 26 and 37 to 39). Time empties both needs at the agreed pace. Each action costs on top, with Minecraft's hidden costs at a fifth of their size. Thirst falls two points where hunger falls one. Of the actions Minecraft does not have, climbing, rolling and working a crank cost. The hook, a glide, a slow fall in rising air, riding, placing and running a working are free. Nothing in D2 is open for Hannah.

**D2.1 What Minecraft does, taken whole.** Looked up on minecraft.wiki on 2026-12-25 and 2026-12-26 (the pages Food, Healing and Tutorial: Hunger management), except where a line says "to check". "To check" marks a number from memory.

- Three numbers. The food bar holds 20 points and is shown. A hidden reserve, which Minecraft calls saturation, sits on top of it. A hidden count, which Minecraft calls exhaustion, runs from 0 to 4.
- Each action adds to the exhaustion. When it reaches 4 it starts again and takes one point from the reserve. When the reserve is empty it takes one point from the food bar.
- Food fills the food bar and the reserve, each food by its own two amounts. The reserve never holds more than the food bar does (to check).

| Action | Exhaustion |
| --- | --- |
| Sprinting | 0.1 for each block |
| Swimming | 0.01 for each block |
| A jump | 0.05 |
| A jump while sprinting | 0.2 |
| Breaking a block | 0.005 |
| An attack that lands | 0.1 |
| Taking harm that armor could lower | 0.1 for each blow |
| Health that comes back by itself | 6.0 for each point of health, of 20 |
| Walking, standing | nothing |
| Sneaking, riding, placing a block, gliding | nothing (to check) |

- What the food bar does. At 18 points or more, health comes back, one point every 4 seconds. With a full bar and some reserve left it comes back much faster, one point every half second. At 6 points or fewer the player cannot sprint. At 0 health sinks, to a floor that depends on the difficulty (to check).
- Time alone costs nothing. A player that stands still never grows hungry.
- A full food bar with no reserve is 80 exhaustion, which is 800 blocks of sprinting. Minecraft's sprint is 5.6 blocks/s (to check), so that is about two and a half minutes.

**D2.2 The reading for a dwarf.** Taken whole, as line 18 asks, at a fifth of the size (line 39).

- A need holds 20 points. Tired begins at 6 points or fewer, which is "below a third" (line 8) and is Minecraft's own number.
- One exhaustion is counted for each creature that has a need. Hunger loses a point for every 4, as in Minecraft. Thirst loses a point for every 2 (line 38).
- Time adds one exhaustion every 36 seconds while the dwarf is awake in the running world (line 37). That alone empties thirst in 24 minutes and hunger in 48. A sleep adds none (line 52), and neither does the pause menu. So the needs count minutes awake, and not days of the clock.
- Every row of Minecraft's table is taken, also the two that the recorded list leaves out: harm taken, and health that comes back. Health that comes back is then paid for in food and drink. That is what line 1 means by "food and drink restore health by keeping the dwarf sated".
- The reserve is taken for hunger. It empties before hunger does, so good food lasts longer (D24). Thirst has no reserve: Minecraft has no thirst, and water in the world costs nothing to drink.
- Running is Minecraft's sprinting. Collecting a block is breaking a block. A strike that lands is an attack, and a miss costs nothing. Swimming costs by the block at either speed (to check for Minecraft's fast swimming).

| Action | Exhaustion | What one point of thirst pays for |
| --- | --- | --- |
| Time | 1 every 36 seconds | 72 seconds |
| Running | 0.02 for each block | 100 blocks |
| A jump | 0.01 | 200 jumps |
| A jump while running | 0.04 | 50 jumps |
| Swimming | 0.002 for each block | 1,000 blocks |
| Collecting a block | 0.001 | 2,000 blocks |
| A strike that lands | 0.02 | 100 strikes |
| A blow taken that armor could lower | 0.02 | 100 blows |
| Health that comes back | 1.2 for each point of health, of 20 | 1.7 points of health |
| A roll | 0.04 | 50 rolls |
| Climbing: a scramble, pulling up | 0.04 for each block of height | 50 blocks |
| Working a crank | 0.1 for each second | 20 seconds |
| Walking, sneaking, crawling, standing, a slide, a fall | nothing | |
| The hook, a glide, a slow fall in rising air, riding, placing, a working | nothing | |

Hunger loses half as many points as thirst in every row. The roll, climbing and the crank are actions Minecraft does not have. Their numbers are numbers to start walking with.

- A roll costs like a jump while running. combat asked for no more than that (their D17). An earlier version of this study priced it as three blocks run.
- Climbing costs like a jump while running for each block of height. Walking up stairs and half blocks is walking and costs nothing (line 49).
- A crank costs half of what running costs in the same time. engineering tunes it with this study.
- Hand work at a station costs nothing by itself, as crafting in Minecraft costs nothing. Each kind of station declares how it is worked (line 49). Where that is a crank, the crank is the cost.

Where a decision of Hannah's differs from Minecraft, her decision stands:

- Time alone empties a need (line 37).
- Health comes back while both needs are above a third, and slowly (lines 1 and 8). Minecraft asks for 18 of 20, and its fast recovery on a full bar is not taken.
- An empty need lets health sink to about a quarter and never kills (line 2).
- A need shows on screen only from half (line 8). Minecraft always shows its bar.

Numbers of health, to start walking with. A dwarf has 20 points of health, as Minecraft's player has, so Minecraft's numbers read directly. Each creature declares its own.

- Health comes back one point every 4 seconds, which is Minecraft's pace. All of it takes 80 seconds and costs 12 points of thirst and 6 of hunger. So a full thirst pays for all of a dwarf's health about once.
- With a need empty, health sinks one point every 4 seconds, down to 5 points.
- If the walk shows that 80 seconds is not "slowly" (line 1), the pace goes down and the cost of a point stays.

The contract: an ability reports what it did in its step, as a cost. The needs add the costs up. An ability of a plugin reports its own cost the same way, and the engine knows no ability by name. A creature without needs ignores the costs.

**D2.3 What was asked.** Round 4 asked three things, and all three went as recommended: time empties both needs (line 37), thirst falls twice as fast as hunger (line 38), and the costs are a fifth of Minecraft's (line 39). The other choices were: only actions cost, as in Minecraft; thirst as fast as hunger; Minecraft's own size, about 800 blocks of running for a full hunger; and one thirty-sixth of it, about 29,000 blocks. The 4,000 blocks of line 39 count the cost of running alone. With time on top a full hunger is about 3,500 blocks.

**D2.4 New numbers for the other teams.** They replace every earlier table of this study. "Tired" means from full to 6 points. Time is counted in every row.

| What a dwarf does | Until thirst makes it tired | Until hunger makes it tired |
| --- | --- | --- |
| Rests, walks, builds, rides, glides or reels | 17 minutes. At a walk that is 5,000 blocks, and on a horse at 18 blocks/s about 18,000. | 34 minutes |
| Runs | 2 minutes, 1,230 blocks | 4 minutes, 2,460 blocks |
| Walks and rolls at every chance | 6 minutes, 2,360 blocks | 12 minutes |
| Works a crank | 3 minutes 40 seconds | 7 minutes 20 seconds |
| Fights: a strike landed every 2 seconds, a roll every 6, a blow taken every 12, half of the time running | 3 minutes 10 seconds | 6 minutes 20 seconds |

| What happens | Thirst | Hunger |
| --- | --- | --- |
| A run of 500 blocks, from one third-generation remain to the next | 5.7 points | 2.8 points |
| A run of 1,300 blocks, between second-generation remains | 14.8 points. The dwarf turns tired just before it arrives. | 7.4 points |
| A walk of 3,000 blocks, between first-generation remains, in 10 minutes | 8.3 points | 4.2 points |
| A climb of 100 blocks by scrambling, without its time | 2 points | 1 point |
| A fight of two minutes, as in the table above | 8.8 points | 4.4 points |
| All health coming back | 12 points | 6 points |
| 24 minutes awake at rest, or building | 20 points, one drink | 10 points, half a hunger |
| 24 minutes of active play | 66 points, three to four drinks | 33 points, one and two thirds of a hunger |
| 24 minutes of constant running | 164 points, eight drinks | 82 points, four hungers |

Active play is assumed as, in 24 minutes: 6 minutes of running, 60 jumps while running, 20 rolls, 100 blocks climbed, 30 strikes and half of health coming back. That mix has to be counted once from a few real sessions. 24 minutes is a day of the clock with no sleep in it.

What each team takes from it:

- **reaching-the-realms.** No water is promised (line 45), so the numbers are per drink and not per leg. Before a dwarf is tired, one full thirst is 5,000 blocks at a walk, 1,230 at a run and about 18,000 on a horse. A drink taken at that moment gives the same again. So a dry crossing of 3,000 blocks takes less than half a thirst at a walk, a full thirst and two drinks on the way at a run, and about 2 points on a horse. Thirst is empty after 24 minutes at rest, which is 7,200 blocks at a walk. It never kills (line 2): the dwarf goes on tired, at a quarter of its health. So truly dry country is country where one fall or one creature ends the journey. The preparation is a carried drink or a mount, and a mount that dies is gone for good (line 56). Puddles after rain and a lake in some hall of the underworld are drinks too, and neither is promised (line 54). The start may lie far from water: a new dwarf has both needs full, which is 5,000 blocks at a walk before it is tired. Water answers thirst only: a dwarf that runs on fresh drinks is hungry after 2,460 blocks. Stairs cost nothing, a scramble costs 2 points of thirst for 100 blocks of height, and swimming costs next to nothing but breath (D15). The old "8 minutes of running" and the legs between two waters are gone.
- **changing-world.** For the size of a garden (their I4): in 24 minutes awake a dwarf empties half a hunger at rest or building, about one and two thirds in active play, and about four in constant running. A raw piece fills a quarter of hunger and a cooked one half (D24). With about 96 minutes to bear again, which is their four days of the clock, and if a harvest gives two pieces, a dwarf at rest needs four plants raw or two cooked. An active dwarf needs about thirteen raw or seven cooked. A sleep moves neither the plants nor the needs (lines 51 and 52), so it changes nothing in that sum. The two clocks differ in one way: the needs run wherever the dwarf is awake, and a plant grows only while the world runs around it. So a garden stands still while its dwarf is away and eating, and the sum holds for a dwarf that stays near. A bolt can hurt a body (D13).
- **combat.** A landed strike costs like a block run, a miss nothing, a roll like a jump while running, and a blow taken like a block run. A fight of two minutes costs about 9 points of thirst and 4 of hunger, and two thirds of that is its running. A fed dwarf fights about three minutes before it turns tired. One that starts at half thirst has under a minute. All health coming back afterwards costs 12 points of thirst, more than the fight did. A tired dwarf strikes at three quarters and 0.2 seconds late, cannot run, and keeps the roll with its safe moment (D1.3, D26).
- **engineering.** A crank costs 0.1 for each second. A fed dwarf cranks a little over three and a half minutes before it is tired, and at three quarters of its strength after that.
- **collect-carry-make.** Collecting a block costs 0.001, so 2,000 blocks are one point of thirst. Their shares of food and drink stand, and the reserve is a second number on a food (D24).
- **building-and-habitation.** A sleep costs nothing in hunger, thirst or health (D29).
- **life and magic.** Riding and a working cost nothing. A tired dwarf rides at full speed (line 9).

**D2.5 The loop.** Running empties the needs, a low need makes tired, and tired stops the run. It limits itself: a tired dwarf walks, walking costs nothing but time, and so the needs slow down again. It never closes: from tired to empty a dwarf still walks about 7 minutes, then its health sinks to a quarter and it still walks, jumps, climbs and hooks. It ends at once: a drink that lifts thirst above a third ends tired, and the run is back.

D3 to D8 of the first round are under Agreed.

### Later decisions

Each of these says what is decided and what this study designed around it. What is not decided is a default, and the list at the end names it.

**D9. The hazard rule.** Agreed (line 11), and changed for creatures that chase (line 42). Nothing in D9 is asked.

- **Hazards of the land.** Every hazard of the land gives a clue before contact, a moment to retreat at first contact, and a way out that always works without a tool. That covers falls, lava, fire, soft beds, water and its currents, an empty breath, weather and dry country. The one instant death is a fall at full speed, whose clue is the height itself.
- **A creature that chases.** The clue and the moment still hold: the creature can be noticed before it attacks, and no first blow takes all the health of an unhurt dwarf. life and combat design both. A creature raises its blow for about half a second before it lands (line 56), which a step aside or a roll answers. The way out may be a gadget. Hannah's words: "That's where gadgets join the party". So against such a creature the hook, the glider and whatever else a dwarf wears are the way out, and going out without them is a risk the dwarf takes.
- **What a tired dwarf with no gadget still has.** None of it is promised to be enough.
  - It walks at 5 blocks/s. It keeps the roll and its safe moment, and a walk with a roll at every chance moves at about 6.5 blocks/s.
  - It jumps, scrambles 4 blocks and pulls up as high as ever. It swims, and leaps out of water.
  - A drink or a meal that lifts the need above a third ends tired at once, and the run is back. A carried drink is the cheapest way out there is.
  - Placing blocks costs nothing, and no other creature breaks or places a block at first (line 49). So a wall is a way out for a dwarf that carries blocks.
  - It strikes at three quarters, 0.2 seconds late.
  - A mount carries it at full speed, if it has one tamed and saddled.
- **After a failure.** A dwarf comes back sated, so it can run, but it wears nothing (D18). The way back to its things may pass the creature that ended it. A spare gadget kept at the camp is the answer.
- **Later idea, not designed.** Creatures that get tired, so that a chase ends by itself. Her words: "we should evaluate making creatures tired in the future". Only dwarves have needs at first (line 4). It belongs in life's list of later questions.

What the rule binds elsewhere:

- A current is a hazard of the land, so a body with nothing must be able to leave it. A tired dwarf swims at 3.5 blocks/s. So a first current is weaker than that, or has a bank in reach (blocks-that-do-things, K6).
- Lava harms by depth, a short touch of fire does not set a body burning, and a bolt never takes all health (D13).
- An empty need never kills (line 2), so dry country alone ends no life, also at a start far from water (line 54).
- Lava can be crossed where water is led to it (line 55). The rule asks nothing more of lava.
- combat builds its threats on the clue and the moment.

**D10. The numbers of a fall.** Agreed (line 13), as numbers to start the walk with: harm begins at 27 blocks/s and rises evenly to all health at 40 blocks/s. A fall of 16 blocks then takes about half. A rolling landing counts as 8 blocks/s slower, so it makes falls of up to 17 blocks painless and the fastest fall cost about 40%. These are settings of `Land`, so each creature has its own. A creature without `Land`, such as one that flies, takes no harm from falls.

**D11. Kinds of harm.** Harm has a kind from the first slice, because it costs one name: `impact`, `heat`, later `airless`. Lava, fire and burning are all `heat`. A bolt gets a kind of its own when changing-world builds it. Combat proposes one kind, `blow`, for the first strikes (their D14). What lowers harm of a kind is decided in D26.

**D12. What a block gives a body.** Decided (line 35): each effect gets its own block capability, designed by its own team, and harm still goes the one path. The earlier recommendation, one path of named effects, was rejected. This study designs three capabilities. Their names are working names.

- **Harm.** A block, a state of a block or a liquid declares a kind, an amount per second and where it acts: on touching a named side, or while a body is inside it. The amount may grow with how deep the body is in it, which is how lava works (line 14). It may also declare that the harm lasts: how long a body goes on taking it after it has left, after how long a stay that begins, and what ends it early. Fire declares 8 seconds, after a stay of one second, ended by water or rain (D13). Lava declares none. The owner of creatures reads the declaration in the step it already runs and proposes the harm into the one path (D26). It is bounded to one proposal for each body, kind and step. The side gives the direction.
- **Drink.** A block or a liquid declares that a use of it fills thirst, and by how much. Water fills it whole and loses nothing (line 22). The use is the right button on aimed water, and it works only while the selected shortcut is empty or greyed (line 47). So a dwarf with a tool selected steps to an empty shortcut to drink, and a dwarf back from a failure, whose shortcuts are all greyed, can always drink. Shortcuts change only when the player sets them (line 57), so an empty one stays empty. Drinking needs no key of its own. Use is an ability, so any creature that a plugin gives it to can drink. The sea, a lake, a seep in a hall and a puddle after rain are all water (line 54). Whether a dwarf drinks at a tank is for engineering (line 57).
- **Air.** A block or a place declares that a body inside it breathes. It refills breath at once (D15). reaching-the-realms uses it for a dry room and for an air supply.

A creature without health, without the need or without breath ignores the capability. Rest is not an effect of this kind. What a dwarf sleeps at is a capability of building-and-habitation (D29). Fire is a block of blocks-that-do-things that declares Harm of the kind `heat`.

**D13. Lava, fire and a bolt.**

- **Lava by depth.** Agreed (line 14): harm grows with how much of the body is in the lava. Ankle deep allows a retreat of several seconds. Fully under takes all health in about three. Nothing keeps burning once the dwarf is out. In Minecraft a body burns on for 15 seconds after lava. Hannah decided against that twice (lines 14 and 41).
- **Lava and water.** Flowing lava that water touches becomes stone, as in Minecraft (line 55). So lava can be crossed where water is led to it, and a dwarf never carries a water source (line 21). blocks-that-do-things writes out which meeting gives which rock. What happens to a body in a place that turns to stone is open (Open questions).
- **Fire.** Decided (lines 36 and 41), and taken from Minecraft whole. Looked up on minecraft.wiki on 2026-12-26, on the pages Fire and Damage.
  - A body inside a fire takes one point of health every half second.
  - A body that stayed inside for a second or more burns on after it leaves: one point every second, for 8 seconds. A stay of less than a second does not set a body burning. That is the rule of Minecraft's Java edition, and it is the moment to retreat that the hazard rule asks for.
  - Water puts a burning body out, and so does rain. Rain reaches a body that has nothing overhead, which is the roof test decided for shelter (W7). Only solid blocks count as overhead (line 54), so rain reaches a body under leaves.
  - So a second in a fire costs a dwarf up to 8 points after it is out, two fifths of its health, unless it reaches water.
  - Armor does not lower the harm of burning. In Minecraft only an enchantment does. Here that would be an ability that refuses `heat` (D26).
  - Burning is a state of the body that the Harm capability sets (D12). Any creature with health burns the same way, so the creatures of life need no rule of their own (their L45). A kind that fire cannot hurt never burns.
  - A burning body lights nothing. A pile that falls into a fire is destroyed (D18.1). One dropped on plain ground by a burning dwarf is not.
- **A bolt.** Lightning lights what burns where it lands (line 48), and changing-world asks whether it can hurt a body. Taken from Minecraft whole, on the page Thunderstorm: a bolt that strikes a body takes 5 points, a quarter of a dwarf's health, and sets it burning, and the rain puts the burning out quickly. Armor can lower the harm of the bolt. It goes the one path. Where bolts land, how often, and whether a roof keeps them off are for changing-world. A bolt alone never ends an unhurt dwarf.
- Hot ground waits for the volcano biome. Harmful thorns wait for a query that sees them.

**D14. Are needs and conditions abilities.** Decided (line 19): (a). Growing hungry and holding one's breath are not ways of moving, which is how the glossary defines an ability. Options: (a) widen the word to "one thing a creature does or undergoes", so `Hunger`, `Thirst` and `Breathe` are abilities with their own settings and state; (b) "one thing a creature can do", with needs and armor kept in the body and the engine; (c) leave the word to movement and name a second contract. Recommendation: (a). It reuses the whole public contract, a plugin can write a new need, and a fish simply lists a different `Breathe`.

**D15. Breath.** Decided (lines 30 and 45): a breath lasts about a minute at an easy stroke. An empty breath harms per second and never at once, with about ten seconds for an unhurt dwarf to reach air, and swimming hard uses breath up faster. The recommendation of this study, time under the surface alone, was rejected.

- Breath empties with time spent with the head under a liquid the body cannot breathe.
- While a dwarf swims fast, breath empties twice as fast. That is a number to start walking with. So a breath is a minute and 210 blocks at the easy stroke, or half a minute and 165 blocks at the hard one. Swimming hard arrives sooner and reaches less far.
- On one breath a dwarf goes 105 blocks down and back at the easy stroke, with nothing to spare. The shelf at -50 leaves half a minute to look around. The floor at -300 needs air on the way.
- A tired dwarf cannot swim fast (line 24), so it never pays the extra.
- Reeling on the hook, rolling or striking under water cost no extra breath. The decision names swimming hard.
- Breath refills at once in air, and where a block gives Air (D12).
- When it is empty, harm of the kind `airless` starts: 2 points of health every second, which is the ten seconds of the decision.
- A current carries a swimmer (line 49). What it adds or takes from a dive is for reaching-the-realms.
- Whether a creature of the water runs out of breath in air is for life. The contract allows it.
- Minecraft counts breath by time alone. Hannah decided otherwise.

**D16. Exposure.** Warmth is not for now, by decision. If cold, heat, depth or height ever become dangers, the proposal is to build them like breath: a reserve that drains only in that place and causes harm only when empty. By line 30, hard effort would drain it faster, as with breath.

**D17. The end of other creatures.** With life and combat. The contract only needs each creature to declare what running out of health means: it dies, or it returns. A dwarf returns. A mount whose health runs out dies for good and drops its saddle, as in Minecraft (line 56). So a hard landing or a fight can cost a mount for good. The return stays in the contract for the dwarf, and for any creature of a plugin that declares it. What a creature leaves when it dies is life's (their L44), taken from Minecraft whole: the creature is gone after a moment, and what it leaves drops at that place as items that lie like any dropped item. The word "remains" is taken by colossi and ancient trees. Life also asks what a hard fall does to creatures: the same as to a dwarf, through `Land`, with their own numbers. Creatures that get tired are a later idea of Hannah's (line 42) and are not designed here.

**D18. What a failure drops.** Settled (lines 12, 16 and 17), and designed from the Minecraft behaviour taken whole (line 18). When a dwarf fails, everything it carries and wears drops where it failed, lies for a time and vanishes. The earlier recommendation of this study, one marked holder with no timer, was rejected. Nothing in D18 is asked in a round.

**What Minecraft does.** Looked up on minecraft.wiki on 2026-12-25, on the pages Item (entity), Item, Death and Lava.

- On death everything carried and worn drops at the place of death and scatters around it.
- A dropped item vanishes after 6,000 game ticks, which is 5 minutes. The time counts only while the place is loaded and its entities are being run. It stops when the place unloads, and goes on when the place loads again.
- Fire, lava, a cactus, an explosion and the void destroy a dropped item. Under water it rises to the surface, and flowing water carries it along.
- An item is picked up by walking over it, after a wait of half a second, or of two seconds if a player threw it. Two stacks of one kind that touch become one and keep the longer of the two times.
- The player comes back at its bed or respawn anchor. With neither, or with the bed gone or blocked, it comes back near the place where it first entered the world. It has full health, a full food bar, and nothing carried or worn.
- Nothing on screen says where the items are or how long they have. A made item, the Recovery Compass, points to the place of the last death.
- A game rule that keeps everything on death exists. It is off unless the player turns it on.

**D18.1 The failure of a dwarf, taken from it.**

- Everything drops: the pack, with the weapons and tools the hotbar points to, the four armor slots and the three gadget slots (line 32). A hook or a glider is a gadget like any other, so it drops.
- It drops where the dwarf failed. Each kind is one pile, which falls straight down and rests, and never slides or rolls (line 31). Minecraft scatters the items, and the decision on piles replaces that. Whether piles of different kinds share one place is for collect-carry-make (their 42).
- Each pile vanishes after 5 minutes. The time counts only while its place is running. Away from the dwarf a pile waits, as in Minecraft, and as everything now does (line 51). A sleep does not age it either.
- Lava and fire destroy a pile, and in water it rises to the surface. So a failure in lava loses at once whatever lands in the lava, the hook and the glider included. A failure in the deep sea leaves its items afloat above the place. A failure from a fall leaves them where the body landed.
- The dwarf comes back at its camp with full health and both needs full, so the way back never starts tired. Minecraft fills the food bar. It has no thirst, and thirst is read the same way. With no camp, or with the bed or the hearth that holds it gone or blocked (line 46), the dwarf comes back where it first entered the world.
- Minecraft shows a screen after a death and waits for the player, and the place of death keeps running meanwhile. The same holds here: the time counts until the dwarf has come back and is far from the place. The words on that screen are D20.
- Picking up is walking over the item. It goes into the pack if there is room, and a returning dwarf has an empty pack. A shortcut on the hotbar keeps its kind and shows it greyed until the piece is back (Meeting 1, round 2, point 9). How a picked-up hook or armor gets back into its slot is for collect-carry-make.
- Nothing on screen marks the place or the time left. The map marks the camp and the dwarf's own named marks, and nothing else (line 53). So a dwarf that sets a mark before an attempt finds the place again, and the compass leads back to the camp. Coordinates are on the F3 screen. A made thing that points to the place of the last failure is content for later, as the Recovery Compass is.
- A second failure drops what the dwarf carries by then, at the new place. Each pile has its own time.
- Everything stored and everything placed stays untouched (line 5).

**D18.2 What a project rule forces.** Said plainly, as line 18 asks. None of these changes what the player does.

- **One pile per kind.** Decided (line 31). Minecraft drops one item for each stack of up to 64. Here no stack has a size limit, and the pack holds about 4,000 blocks. So a failure drops one pile for each kind, of any amount. A full pack is then tens of piles and not thousands.
- **No process per item.** Decided (line 31). A pile is data that its region holds, and the client draws it. The time of a pile is one number, saved with its place.
- **Authority in Elixir.** The drop, the time and the pickup are decided in Elixir. The proof that a piece is never doubled or lost by a repeated or stale request has to cover the drop of a failure and its pickup. collect-carry-make flagged loose items as the harder case.
- **Generic for any creature.** Dropping is not a rule written for the dwarf. A creature declares what the end of its health means: it dies or it returns, and whether what it carries and wears drops. A creature of a plugin declares the same.

**D18.3 What the camp and the way back mean.** Whatever the dwarf wore lies at the place of failure, a hook and a glider included. The dwarf comes back with its body alone.

- What the body still does: it runs at 10 blocks/s, jumps, scrambles up to 4 blocks, pulls up, slides, rolls, swims and leaps out of water. It is sated, so nothing is taken from it.
- Distance is not the limit. The time of the items waits while their place is not running. A camp 3,000 blocks away is 5 minutes at a run, and on arrival the items have aged only by the time their place was running.
- A failure close to the camp is the one on a clock. A place runs while it lies within the distance the world runs around the dwarf. That is now a setting of its own (line 49). Today it is the loaded ball of 11 chunks, 176 blocks (`chunk_stream.ex`, `view_radius`; changing-world H1). So a camp within that distance of the failure keeps the 5 minutes counting from the failure.
- Height is the limit. Most failures of a climb are falls, and a fall leaves the items at the foot, where the body reaches them. A failure that is not a fall, such as a blow from a creature on a ledge, leaves them where only the hook or the glider went. Then there are three ways: a spare hook kept at the camp, a way built up from blocks collected by hand, or a new hook made from nothing. A hook is made and worn like any gadget (line 32), so a spare is a matter of making one, and a dwarf may have had no hook at all. Minecraft asks the same of a player that dies wearing its wings.
- Building up beneath the items is a race, because the place is running. Walking far away stops the time. That is an oddity of Minecraft, and it is kept.
- So the camp changes its meaning. It is no longer only the place where the dwarf comes back. It is where a spare hook, a spare glider, food and a filled vessel are stored before an attempt, because stores stay untouched. Where the camp is set becomes a choice: near the attempt the way back is short and the clock runs, far from it the way is long and the clock waits. Moving the camp takes a sleep (line 46), which costs only the hours of the clock (D29).
- The hazard rule matters more (line 11). A dwarf without its hook must still get out of every hazard of the land, and that is why that way out never needs a tool. Against a creature that chases, a gadget may be the way out (D9). A failure near such a creature is the case for a spare at the camp.
- Creative play is the switch that takes all of this away. It is in the menu at any time and it waives harm (Meeting 1). A setting that keeps everything on a failure while harm stays is not proposed here. Minecraft has one, off by default.

**What it needs.** collect-carry-make: the pile, its time and the pickup (their 42). reaching-the-realms: what the way back to a far place or to another realm is for a dwarf with its body alone, with no route that assumes a hook. building-and-habitation: a store at the camp.

**To measure or walk.** How high a dwarf builds by hand in 5 minutes.

**D19. Saving.** Nothing about a creature is saved today. The first slice of collect-carry-make saves the pack of a character. The camp, health, the needs with their exhaustion and reserve, breath and a burning that has not ended go into the same record. Piles are saved with their place, each with its time (D18.2).

**D20. The words for it.** Read from Minecraft with the rest of the failure (line 18). Hannah has not confirmed it (Open questions). The screen says that the dwarf died, names what ended it, and waits for the player. The same dwarf then stands at its camp, and no story explains the return. If Hannah wants other words, only words and pictures change. This study keeps "failure" as its working word for the event. The glossary needs entries for health, harm, kind, need, sated, tired, camp and weight once agreed. The entry for tired should say that stamina is no bar of its own. "Bed" now means two things, the piece a dwarf sleeps in and the soft bed that a body sinks into. building-and-habitation asks that one of them gets another word.

**D21. How harm and needs show.** Decided (lines 29 and 53). This study owns three bars. The section on the screen in [reaching-the-realms](reaching-the-realms.md#h-the-screen) (their H1 to H3) says where every component sits and how its settings work, and this study follows it.

- **The bars.** Health, thirst and hunger are three bars at the top left of the screen. Each is a component of its own, with its own Dynamic setting.
- **At first.** Dynamic is off, so all three bars show all the time (line 53).
- **With Dynamic on.** A bar shows only when it is low. For a need, low is from half down, which is the earlier decision that a need shows from half (line 8). For health, low is not full, or something harming at that moment, which is the earlier decision on how harm shows (line 29). Both readings of "low" are defaults (Open questions).
- **What a bar holds.** 20 points each. The exhaustion and the reserve stay hidden, as in Minecraft.
- **Tired on the bar.** At 6 points or fewer the bar of that need looks different, since that is where a dwarf turns tired (D1.4).
- **Beside the bars.** A flinch of the body, and a mark on the screen from the side the harm came from (line 29). A burning body shows flames on the body and at the edge of the screen, as in Minecraft (from memory).
- **Not said.** Where breath shows is open (Open questions). So is where notices show, which collect-carry-make asks too.
- **Sound.** changing-world owns it (their F). There is none yet, so every warning also works by sight.
- Nothing on screen marks what a failure dropped or how long it has, as in Minecraft (D18.1).

**D22. Creative play.** Settled in Meeting 1: creative play waives harm, hunger and thirst, and the switch is in the menu.

**D23. Walls, the glider, mounts and falling blocks.** With reaching-the-realms, life, combat and blocks-that-do-things.

- **Hitting a wall at speed.** Agreed (line 15): walls never hurt. Options that were weighed: (a) no: only the downward part of an impact ever harms; (b) yes, from the speed at which a fall starts to hurt. Recommendation: (a). It leaves the hook exactly as it is, and its feel and numbers are settled. A swing into a cliff keeps costing the stop and nothing else. Under (b) a reel (14 blocks/s) and a pumped swing (20) would stay safe, but a swing fed by a long fall reaches up to 30 and would hurt from 27, so the boldest swings near rock would be punished. For a glider or a flying mount the wall ends the flight, and the fall that follows is the danger. Reopen it only if Hannah asks.
- **Mounts.** The body that touches the ground takes the impact, so a mount takes its own landing through its own `Land`. A rider takes nothing while seated. A rider that is thrown in the air (combat D20) falls like anyone, and the glider and the hook answer it. A landing that takes all of a mount's health ends it for good (line 56).
- **Glider.** It is an ability that slows the fall, so its landing is light. It needs no rule here.
- **Falling material.** Loose material falls one place per step and is never a body in flight (line 34). So nothing lands on a dwarf with an impact. What happens to a body in a place that fills with material is for blocks-that-do-things. If it harms, it is their block declaring Harm (D12).

**D24. Needs in detail.** With collect-carry-make, life and changing-world. Amounts are shares of a need.

- A drink at water in the world fills thirst whole, with one use (D12). A carried drink, the waterskin of collect-carry-make 26, is one drink and fills thirst whole. The waterskin is their reading and is not yet asked.
- No water is promised anywhere (line 45). So in dry country the carried drink is the only drink, and how many skins a dwarf carries decides how far it goes (D2.4). The pack is very large, so the limit is the making of skins and not the room. The start may lie far from water (line 54). A new dwarf starts with both needs full, which is 17 minutes or 5,000 blocks at a walk before it is tired. Rain leaves puddles to drink, so even dry country gives a drink after rain.
- Food fills hunger by a share, and the shares of collect-carry-make 25 stand. Raw food fills a quarter of hunger, 5 points. Cooked food fills half, 10 points. A meal fills it whole, 20 points. At rest that is two raw pieces or one cooked piece in 24 minutes awake, and three to four times as much in active play. A sleep costs no food (line 52).
- What better food gives beyond filling more is the reserve, as in Minecraft, where cooked food gives far more of it than raw food (to check). Numbers to start with: raw food gives none, cooked food 5 points, a meal 10. A reserve of 10 points keeps hunger full for 24 minutes at rest. So a meal lasts about 72 minutes awake at rest, where line 3 says about 48. That is the gain of cooking. The reserve never holds more than hunger does. collect-carry-make keeps the number on the food.
- A dwarf returns to its camp with both needs full, as Minecraft fills the food bar (D18.1).
- Rain. A catcher that fills a counted vessel, as changing-world proposes, is one more source of a drink (line 21).
- Food does not spoil (line 20). Magic finds water and food and never eases a need (line 49). Its first seeker points at remains (line 57), so water found by magic is for later.

**D25. What speeds recovery.** Nothing does. Health comes back at one pace while both needs are above a third (D2.2). A sleep mends nothing (line 52). In Minecraft, too, only being fed mends a body. Whether a roof or a lit hearth should add anything is for building-and-habitation to raise. This study proposes nothing.

**D26. Harm on another creature, and what lowers harm.** Decided (line 27): one path. Every harm, from an ability, a block or a place, is a proposal: a target, a kind, an amount, and for a strike a push and a direction. The owner of creatures collects the proposals of a step and applies them at its end, in a fixed order. The abilities of the harmed creature see each one in listed order and may lower, turn or refuse it. Health takes what is left. Details:

- `Turn.harm` gets an optional target and push. Without a target it means the own creature, so `Land` stays as proposed.
- What a creature is made of is one built-in ability with a number for each kind. A creature of lava lists it with heat at nothing.
- Armor is an ability on the wearer. A worn plate grants it the same way a made thing grants any ability (collect-carry-make 17 and 24). It reads the direction and the height of a strike, so a blow from above meets the head piece (line 49).
- The safe moment of a roll (line 44) is an ability on this path. At the start of a roll it refuses every harm that a strike of another creature proposes, with its push. It refuses nothing else. A fall, lava, fire, burning, a bolt, an empty breath and an empty need harm a rolling dwarf as they harm any other. How long that moment lasts belongs to combat. The line of the gameplay plan, "Rolling adds no combat or invulnerability semantics", is replaced by her answer.
- A strike carries the amount it began with: three quarters when tired, and up to twice with speed (line 43).
- The shield takes a gadget slot (line 57). It is an ability on this path, as armor is.
- A creature raises its blow for about half a second (line 56). The harm is proposed when the blow lands, and the safe moment of a roll is read then.
- A block reaches the path through its Harm capability (D12).
- The proposer reads the outcome in its next step: how much was taken and whether health ran out.
- Each blow taken that armor could lower also costs the harmed creature a little exhaustion, as in Minecraft (D2.2). A blow that was refused costs nothing. Burning costs none either, since armor does not lower it, and the same is read for a fall and an empty breath (to check).
- Nothing in the first slice needs the callback. It arrives with combat's first protection.

**D27. A weight on the body.** Decided (line 28): a body has one weight, read only when bodies act on each other. It never changes the creature's own movement, and worn armor adds to it. The recommendation of this study, that it never grows with what is worn, was rejected.

- A push moves a body by the push divided by its weight.
- The weight of a creature is its own weight plus the weight of each piece of armor it wears, in the four armor slots (line 32). A dwarf alone weighs 1.0. A kind of creature declares its weight with its body.
- Gadgets and the pack add nothing. The decision names armor, and the pack was not offered.
- What a worn piece weighs is a number of its own on the piece, in this unit, and collect-carry-make keeps it (their 24). Their first numbers stand: light armor adds nothing and the heaviest adds 0.1 a piece, so a full heavy set makes a dwarf 1.4. Minecraft's heaviest armor resists a push by a tenth a piece (their note, from memory). The earlier size of this study, about half, is withdrawn.
- So armor has two sides in a fight. A dwarf at 1.4 is pushed about seven tenths as far, and on a hook it pulls a lighter creature toward itself.
- How a pull is shared, which life asks (their L42): each of two bodies on a rope covers the other's share of their weight together. Two equal bodies meet in the middle. A dwarf at 1.0 that hooks a creature of 3.0 covers three quarters of the way. A hook holds a creature unless its kind refuses (line 49).
- Bodies that meet are nudged gently apart and never block (line 56). The reading here is the same share: each gives way by the other's share of their weight. life owns the nudge.
- Gravity, speed, jump and falls do not read weight. Armor never slows a dwarf.
- The hook on terrain does not read it, so its feel and numbers stay.
- It arrives with combat's first strike that pushes, and not before.

**D28. Whether the sea can be drunk.** Decided (line 22): any water quenches thirst for now. Nothing promises water (line 45). reaching-the-realms owns where it lies in each realm, and changing-world says what counts as water.

**D29. Sleep, rest and safe ground.** Decided (lines 40, 46, 51 and 52). A dwarf may sleep at any hour, and a sleep jumps to the next morning. As in Minecraft, it moves the clock and the weather and nothing else. Hunger, thirst and health stay as they were, and nothing in the world ticks over it. A bed and a hearth can both be slept at, wherever they stand, and the one slept at last holds the camp. The clock stops while the pause menu is open. Earlier versions of this study worked out what a sleep costs in hunger, thirst and health. All of that is gone.

What Minecraft does, looked up on the page Bed: a sleep is allowed at night and in a thunderstorm, and not while a monster is within 8 blocks of the bed. Using a bed by day sets the place to come back to, without sleeping. Here a sleep is allowed at any hour (line 40).

- **Morning.** Morning is 08:00, the hour at which a new world starts (`sky.ex`, `@morning`). A sleep at 07:00 skips one hour, and a sleep at 09:00 skips 23.
- **What a sleep gives.** The hour, and with it the light, the weather and which creatures are out, since each kind keeps its hours (life). It gives no health, no growth and no work done at a station.
- **What a sleep costs.** Nothing. A hungry dwarf wakes exactly as hungry. So the needs count the time a dwarf is awake in the running world, and not the days of the clock (D2.2).
- **Setting the camp.** The camp is set by sleeping (line 46). So moving it takes a sleep, which costs only the hours of the clock.
- **When a sleep is refused.** Read from Minecraft, and not confirmed: not while a hostile creature is near. life says which creature is hostile and how near is near, where Minecraft uses 8 blocks. Added here: not while something is harming the dwarf, a burning included. So a sleep is never a way out of a chase.
- **What safe ground is.** The same test serves the key press that sets a camp before homes exist (line 5): the dwarf stands on firm ground, it is not in a liquid, nothing is harming it, and no hostile creature is near. An island counts, and so does a dry room under the sea. Ground beside lava counts as long as nothing harms. A soft bed that a body sinks into is not firm ground. The key press passes no time.
- **When the camp is lost.** Only when the bed or the hearth that holds it is gone or blocked, as in Minecraft. Then the dwarf comes back where it first entered the world (D18.1). Whether a cold hearth still holds the camp, and whether a bed can burn, are for building-and-habitation and blocks-that-do-things.
- **Piles.** A pile does not age over a sleep, because nothing ticks over it (line 51).

## Round 2

Answered on 2026-12-25. Five questions were approved and three changed. All eight are under Agreed, lines 8 to 15.

## Round 3

Answered on 2026-12-25 by question dialog, as Q7 to Q13. Three answers followed the recommendation and four went against it. All seven are under Agreed, lines 24 to 30.

## Round 4

Answered on 2026-12-26 by question dialog, as B1 to B5. Three answers followed the recommendation and two went against it. All five are under Agreed, lines 37 to 41.

## Round 5

Answered on 2026-12-26 by question dialog. It had one question, B6, what a sleep does to health. Hannah picked the recommendation, and her later answer on sleep made it void: a sleep moves the clock and the weather and nothing else (Agreed, lines 50 and 52).

The meeting is closed, and no further round is written. What is still open is under "Open questions (not asked)", at the end.

## Needs from other teams

| Team | What this study needs from them |
| --- | --- |
| collect-carry-make | The pile, its time and the pickup (their 42). The reserve as a second number on a food (D24, their 25). The waterskin, which is still their reading, and how early a dwarf can make one (their 26). |
| life | Where food comes from, and how early a dwarf can find some by hand. Which creature is hostile and how near is near, for refusing a sleep (D29). How far "far away" is for a creature that chases (D9). Creatures that get tired, in their list of later questions (line 42). How bodies are nudged apart, read here by weight (D27). |
| changing-world | What counts as water, with the puddles that rain leaves. Where bolts land and whether a roof keeps them off (D13). A sound for each warning, once sounds exist (their F). |
| blocks-that-do-things | That a block can declare Harm, Drink and Air (D12), with harm that lasts for fire. The use of aimed water with an empty or greyed shortcut (line 47). A first current weaker than the easy stroke, or with a bank in reach (D9). What happens to a body in a place that turns solid, as when lava becomes stone (line 55). Whether a bed can burn. |
| building-and-habitation | The piece that is slept at, and whether a cold hearth holds the camp (their D2). A store at the camp, where spares are kept (D18.3). |
| reaching-the-realms | The one section on the screen, which places the three bars of D21, says how Dynamic works, and says where breath shows. Where water lies, with nothing promised, worked with the numbers per drink of D2.4. The deep-sea legs with the breath of D15. The way back for a dwarf with its body alone, with no route that assumes a hook (D18.3). |
| combat | How long the safe moment of a roll lasts, and that it refuses strikes only (D26). The cooldown of each weapon and the 0.2 seconds of a tired strike (D1.3). That no first blow takes all the health of an unhurt dwarf (D9). The kinds of blows (their D14). Armor and the shield as abilities on the one path. The first strike that pushes, which is when weight arrives (D27). |
| engineering | The crank at 0.1 for each second, to tune with this study. A tired dwarf's crank at three quarters. Whether a dwarf drinks at a tank (D12). |
| magic | Healing and protection as users of the same contract. A working costs nothing (line 26). |

Nobody owns the generator work for water on land. The sea is the only water today, and the start may lie far from it (line 54). The thirst slice can start with the sea and a carried drink, and all country away from the coast is then dry country.

changing-world owns sound (their F). There is none yet, so warnings are designed to work by sight.

## Prior art

Minecraft's rules for dropped items, death, hunger, healing, sleep, fire and lightning were looked up on minecraft.wiki on 2026-12-25 and 2026-12-26, through search summaries of its pages and not the full pages, and those lines say so. A line marked "to check" is from memory. Everything else is recalled from the published rules of these games and was not looked up again. Check a number before using it for tuning.

### Needs that players kept on, and needs they switched off

- **A block-building sandbox (Minecraft).** Hunger gates recovery: health returns only with a nearly full bar. That is the model for the agreed recovery. A food bar at 6 of 20 or below forbids sprinting, and the sprint is back at 7 (looked up). That is the agreed rule for tired, at nearly the agreed level (lines 8 and 9). Each action has its own cost, and the whole table is in D2.1 (looked up). Hannah chose it (line 25). What went wrong there: the cost of effort runs through a second hidden value that nobody can read, and once a farm exists, eating is one click every few minutes and decides nothing. Starving kills only on the hardest setting. On the ordinary one it stops just short of death, which is the model for the agreed rule on an empty need.
- **An ocean survival game (Subnautica).** Food and water both drain with time, water faster, and an empty one kills. A way to play without them ships with the game, and many choose it. Early on, water forces short trips. Later a base makes both trivial, and they remain as a chore. It supports the agreed split: thirst belongs to places, and the pace is slow.
- **A survival game without starvation (Valheim).** Nobody starves. Food only raises health, recovery and a separate stamina bar that every sprint, jump and swing spends within seconds. A bar of that kind is what issue #90 left out. Different foods do different things, so players care about meals without being threatened (D24).
- **A cold-wilderness survival game (The Long Dark).** Needs wear health down slowly and do not kill at once. Effort makes hunger grow faster, as agreed here (line 10). Tiredness is a need of its own there and lowers how long a walker can sprint. Starving cost so little that players starved on purpose and ate only before sleeping, until a bonus for staying fed was added. It warns that an empty need has to cost something that matters.

What the needs players keep have in common: they are slow, their answer lies in the world and is a choice, being sated gives something, and the warning is long. What the ones they switch off have in common: they are fast, they interrupt building, one farmed food answers them forever, and they kill from a timer.

### Health, falls and failure

- **Minecraft.** A fall of 23 blocks is fatal from full health, which is close to the agreed fall and is a height players can judge. What it does on death is listed in D18, looked up. Hannah chose it whole (lines 16 to 18).
- **Valheim.** Shelter and a fire give a rested state that speeds recovery (D25). Death leaves a marker with everything carried and no timer, but also drains skills. The skill drain and the unprotected run back into the place that killed you were the common complaints, and the game later added settings to soften both. Hannah chose the Minecraft way, where what is worn drops too and the time runs.
- **Subnautica.** Breath is the heart of it and works because it belongs to a place, has a clear display and can be extended step by step. It supports the agreed order: breath arrives together with the first way to go deep.
- **Two more, briefly.** An open-world adventure (Breath of the Wild) treats cold and heat as dangers of regions that show themselves and are answered by preparation, which is the shape D16 keeps for later. A side-view sandbox (Terraria) lets early accessories remove fall harm completely, so falls stop mattering. Equipment should soften a hazard and never delete it (D10, D26).

## Open questions (not asked)

Hannah is done with questions for this meeting. Each of these is asked when its feature is about to be built. Until then the default holds. A default is this study's reading and not her decision.

| Question | Default | Waits for |
| --- | --- | --- |
| How fast does health come back, and how fast does it sink with a need empty? | One point of 20 every 4 seconds, both ways, as in Minecraft. | The first slice and its walk. |
| What does the screen say when health runs out? | That the dwarf died, and what ended it, as in Minecraft. The same dwarf comes back. | The first slice. |
| Where does a dwarf with no camp, or with its camp gone, come back? | Where it first entered the world, as in Minecraft. | The first slice. |
| What makes ground safe, for setting a camp and for sleeping? | Firm ground, not in a liquid, nothing harming, and no hostile creature near. | The first slice, and life's first hostile creature. |
| What is "low" for each bar when Dynamic is on? | A need from half. Health when it is not full or something is harming. | The section on the screen (reaching-the-realms). |
| Where does breath show on the screen? | As a fourth bar with the three, only while the head is under a liquid. | The section on the screen, and the breath slice. |
| Is a drink one use that fills thirst whole and at once? | Yes. | The thirst slice. |
| Does a new dwarf start with anything to drink, now that the start may lie far from water? | No. It starts with both needs full and an empty pack. | The thirst slice, and the first water on land. |
| Does better food fill a hidden reserve, as Minecraft's saturation does? | Yes: raw food none, cooked food 5 points, a meal 10. | The hunger slice and the first cooked food (collect-carry-make 25). |
| Do harm taken and health that comes back cost food and water? Minecraft's table has both rows, and the list Hannah saw did not. | Yes, at a fifth, like every other row. | The hunger slice. |
| What do a roll, a climb and a crank cost? | A roll, and a block of height, like a jump while running. A crank half of what running costs. | The walk of the hunger slice, combat and engineering. |
| Is hand work at a station free? | Yes, as crafting in Minecraft. A crank is the cost where a station is driven by hand. | The first station. |
| Does rolling stay a way to travel when tired, at about 6.5 blocks/s? | Yes. | The walk of the thirst slice. |
| How much faster does a hard stroke empty breath? | Twice as fast. | The breath slice. |
| Does a bolt of lightning hurt a body? | Yes, as in Minecraft: a quarter of health, and it sets the body burning. | changing-world's lightning. |
| What does the safe moment of a roll refuse? | Strikes of another creature only. A fall, lava, fire and an empty breath harm as ever. | combat's first creature that strikes. |
| What happens to a body in a place that turns solid, as when lava becomes stone or material falls into it? | It is moved to the nearest free place, unharmed. | blocks-that-do-things. |
| How do two bodies share a pull or a nudge? | Each gives way by the other's share of their weight together. | combat's first push, and life's hook on a creature. |
| Should a world have a setting that keeps a dwarf's things at a failure, as Minecraft has? | No. Creative play is the switch. | A player who asks for it. |
| Does a need of a creature away from the dwarf move? | No. It waits with its place, like everything else (line 51). | The first creature other than a dwarf that has a need. |
| Do creatures get tired, so that a chase ends by itself? Hannah's later idea. | Not designed. Only dwarves have needs. | life's list of later questions. |
| Do cold, heat, depth or height become dangers? | Not for now. If ever, like breath: a reserve that drains only in that place. | Hannah reopening warmth. |
| Hot ground, and thorns that harm. | They wait. | The volcano biome, and a query that sees a body overlap a block. |
| Which words go into the glossary? | Health, harm, kind, need, sated, tired, camp and weight. "Bed" needs a second word for ground that a body sinks into. | The spec of the first slice. |

To measure, with no question: the mix of active play behind the numbers of D2.4, how high a dwarf builds by hand in 5 minutes, and the gaps that a jump from a walk no longer crosses.
