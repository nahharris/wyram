# Life: creatures, mounts, food and the companion

Status: Proposals for review. Nothing here is agreed until the Agreed section says so.

**Changed since, by the [combat session](decisions.md#combat-design-session-2026-12-26):** a creature fights by the same rules as a dwarf and no longer raises its blow for half a second first. Difficulty sets its skill (G14). Text below that says otherwise is older.

Words follow the [glossary](../../../GLOSSARY.md). This page covers the Life rows of the [mechanics inventory](../mechanics-inventory.md): what drives a creature, where creatures come from, the companion, and the grappling hook on creatures. Since Round 0 of the design meeting it also covers mounts as creatures, where food comes from, and what happens to creatures left behind. Dwarf inhabitants are deferred and are not designed here.

## What exists

- **One owner steps every body.** `apps/wyram_engine/lib/wyram/engine/characters.ex` is a single process that holds all bodies in one map and advances them every 20 ms. It only steps while a client is connected. It holds no save code. The roster is rebuilt from the game's declarations at each start.
- **Only the player gets input.** The same file checks for the id `"player"` in three places. Every other body receives `Input.idle()` with its own look (lines 227 to 231). So the companion stands under gravity and collision and does nothing.
- **The step is batched.** `apps/wyram_plugin_api/lib/wyram/character/step.ex` gathers the terrain questions of all creatures by phase. One terrain call takes 256 sweeps and rays. The step asks terrain only. Bodies pass through each other, and no body can carry another.
- **Abilities are driven by one input struct.** `apps/wyram_plugin_api/lib/wyram/character/input.ex` has `forward`, `right`, `yaw`, `pitch`, `running`, `jump`, `hook`, `reeling`, `sneaking`, `crawling`, `rolling` and four counted presses. That is everything an ability can be told. There is no way to declare a new input action.
- **Keys are fixed in the client.** `native/crates/wyram_client/src/main.rs` names each key in code (Q, F and R at lines 1356 to 1399) and sends the two mouse buttons as block edits (lines 1773 and 1774). Nothing can be rebound, and a plugin cannot add a key.
- **Only the player changes blocks.** `apps/wyram_engine/lib/wyram/engine/player_edit.ex` (line 61) looks for the id `"player"`. No other creature can break, place or use anything.
- **Abilities can only ask about terrain.** `apps/wyram_plugin_api/lib/wyram/character/query.ex` offers `sweep`, `support`, `ray` and `block`, at most 8 per ability and step. Nothing can ask about another creature. The contract says later versions add new kinds of query.
- **Kind and individual are one thing.** `apps/wyram_plugin_api/lib/wyram/character/definition.ex` holds id, model, body, abilities, poses and a starting place together. `catalog.ex` allows 1 to 16 definitions and 1 to 16 models, and one must be `player`.
- **Spawns are fixed at startup.** `apps/wyram_plugin_api/lib/wyram/game.ex` has `spawn Module, id:, position:` and `spawn_policy :surface | :configured`. `plugins/wyram/lib/game_setup.ex` spawns the companion 2.5 blocks beside the player.
- **The companion is a second dwarf.** `plugins/wyram/lib/characters.ex` gives it a dwarf body and ten abilities, without the hook, flight, scramble or wall slide. It was built to prove that rigs and animations work for a second character.
- **A body is one upright cylinder.** `apps/wyram_plugin_api/lib/wyram/character/body.ex`: radius 0.1 to 2.0 blocks, three postures, gravity, speed limits and buoyancy. There is no weight and no place for a rider.
- **Flight is free flight.** `Wyram.Ability.Fly` hovers, rises and sinks in place at 12 blocks a second. Nothing flies like a wing, which has to keep moving.
- **Standard animations are for two legs.** `docs/plugins.md` (Body roles): a model without the `"humanoid"` capability gets no standard animation and shows only poses written as data, 1 to 24 frames each. No role exists for a second pair of legs, a tail or a wing.
- **The hook holds blocks.** `apps/wyram_plugin_api/lib/wyram/ability/hook.ex`: the anchor is the first solid block within range, and a block can refuse hooks. It lets go when that block changes.
- **Nothing can be eaten.** No block yields anything, and no creature has a need.
- **Measured cost.** `docs/benchmarking.md`: one step of 256 running creatures took 2.8 to 4.5 ms with walking and jumping, 6.8 to 12.5 ms with nine abilities, and 15 to 17.6 ms when each also asked eight terrain questions. The machine was busy. The goal of 5 ms with nine abilities was missed.
- **Three living creatures are drawn and described.** `docs/game-design/art/crownbacks/README.md`: a goat-sized grazer, a root grubber and a browser, the small descendants of Sixpeak, Furrowhorn and Windcomb. "Only the small descendants described below live today."

## Settled before this study

From the design meeting, Round 0 ([decisions](decisions.md), 2026-12-25):

- **Hunger and thirst exist.** Warmth is not a need for now. Stamina stays ruled out. Whether other creatures have needs is not decided. This team designs where food comes from.
- **One human player per world.** Rules are written per character and never per "the player".
- **There will be mounts**, among them horses and flying creatures, and a glider. This team designs mounts as creatures. The journeys belong to reaching-the-realms, riding gear to collect-carry-make and engineering, fighting around a mount to combat.
- **The world runs only near the player.** Round 0 added that far places catch up by elapsed time. X1 took that back: nothing that depends on ticks moves while its place is away.

From Meeting 1, collect-carry-make (same file):

- **Items lie in the world as in Minecraft.** A dwarf can drop items, breaking something drops it, and a dropped item vanishes after five minutes. A dropped item is a pile that its region holds as data. It falls straight down and rests, piles of one kind merge, and lying items pause where the world is not running (Q14, Q15).
- **When Hannah says "like Minecraft", the Minecraft behaviour is taken whole.** No team recommends another rule for some of it or asks about it again, unless a project rule forces a difference.
- Collecting takes a short time, and the technique decides what one gets. Nothing made wears out. Every change of substance happens at a station.
- A dwarf has Minecraft's four armor slots and three slots that take any gadget (Q18). **"A hook is just a gadget. No special treatment."** (Q19). Nothing may assume that a dwarf has a hook. The hook's approved feel and numbers stand.
- A mount's bags are a holder with their own room, reached at the mount. Slots for a mount's gear are proposed by collect-carry-make (its 30) and are not decided.
- **Living things regrow only from a living part that was left or planted.** Hannah accepted this for plants. For creatures Hannah decided otherwise in Round 1: they always come back over time.

From Meeting 2, body-danger-failure (same file):

- **Health, harm and needs are generic, and any creature of any plugin can declare them.** Only dwarves have hunger and thirst at first. Wild creatures and mounts never starve.
- Thirst is answered by drinking from any water with bare hands, the sea included (Q4). reaching-the-realms owns where drinkable water lies. Hunger is answered only by food. The first food arrives with that team's third slice.
- **A hungry or thirsty dwarf is tired.** It is tired from the moment either need falls below a third. A tired dwarf cannot run or swim fast. It collects and strikes at three quarters of strength, and its strike lands later (Q7). Heights and reaches, walking, the hook, the glider and mounts do not change.
- **Effort costs per action, as in Minecraft** (Q8). Of Wyram's own actions, climbing, rolling and working a crank cost. **Riding, placing, the hook and gliding are free** (Q9).
- **Every harm goes one path** (Q10). It is proposed with a kind and an amount, seen by the harmed creature's abilities in listed order, which may lower or refuse it, and then taken by health. Armor is an ability, and so is a body that fire cannot hurt.
- **A body has one weight** (Q11). It is read only when bodies act on each other: how far a push moves it, and which of two creatures on a hook is pulled. Worn armor adds to it. It never changes the creature's own movement.
- **A dwarf whose health runs out comes back at a camp, and it drops everything it carries and wears** where it failed. Those items vanish after a time like any dropped item.
- One rule for every hazard: a clue before contact, a moment to retreat at first contact, and a way out that always works without a tool.

From the question dialog and after it (same file, points 1 to 30):

- **An ability is "one thing a creature does or undergoes"** (Q1). It covers strikes, use, riding and casts, and also needs, breath and armor.
- **Use, breaking and placing become abilities**, so any creature a plugin gives them to can do them (Q27).
- **Nothing kept gets worse, except that a hearth burns fuel** (Q2). Kept creatures never go hungry.
- **Everything that depends on ticks happens only where the world runs** (X1). Hannah's words: "Single rule for everything". Nothing moves while its place is away, and nothing is made up for when the place loads again. This replaces Q24 and point 30. What follows the clock still follows it: the sky, the hour and the weather a place has.
- **A sleep moves the clock and the weather and nothing else**, as in Minecraft (X4). Hunger, thirst, health, growth and stations stay as they were. This replaces Q6.
- **Fire spreads and burns blocks, as in Minecraft** (Q29).
- **Rising air is one thing with no ceiling** (Q5). A glider or a wing rides weak air.
- The loaded ball around the player is 176 blocks.

From the rounds of 2026-12-26 (same file). This team's own answers are under Agreed. From the other teams:

- **How far the world runs is a setting apart from how far it is shown**, as in Minecraft (W1). Far things can stand still in sight.
- **Only dwarves break and place blocks among creatures** at first (H7). Machines may too (E3).
- **Nothing is sent against a home** (H8). Creatures stay where they live and enter a home only by walking in where their bodies fit.
- **Some materials come only from fighting a creature** (F6). Food without a kill still holds.
- **A strike lands at the click and then needs a cooldown**, as in Minecraft (F1). It hits what its shape touches (F2). At the start of a roll nothing can strike the dwarf (F5).
- **A body that touched fire burns on for 8 seconds** unless water or rain puts it out (B5). A fire left behind waits with its place (K1). Lava and lightning light fires (K2, W2).
- **A flying mount soars**: it must keep moving, cannot stop in the air, and climbs slowly anywhere (R3). A glider climbs at the windward side of any island (R2).
- **Surface food plants grow only with nothing overhead**, and food underground must be plants of its own (W5). No drinkable water is promised anywhere (R6).
- **The near reaches of each realm are open with nothing**: the first caves, the shallow shelf and the lowest islands (R1).
- **A dwarf may sleep at any time**, and a sleep jumps to the next morning (B4).
- **The magic of a place follows from the seed and the position** and never changes (M2).
- Walking up half a block is a setting of each creature's walk (K4). A flowing liquid pushes every body (K6). Weather lays real layers of snow, ash or sand (W3).
- **For a creature that chases, the way out may be a gadget** (point 31). Hannah's words: "That's where gadgets join the party. Also we should evaluate making creatures tired in the future". The clause "a way out that works without a tool" stays for hazards of the land and is dropped for creatures that chase.

From the second set of rounds and the closing answers of 2026-12-26 (same file). This team's own answers are under Agreed. From the others:

- **A mount whose health runs out dies for good and drops its saddle**, as in Minecraft (F13).
- **A creature raises its blow for about half a second before it lands** (F9).
- **A drop may be by chance**, as in Minecraft (C4).
- **The materials that keep the most magic come only from creatures of magical land** (M12).
- The map shows the camp and the dwarf's own marks, and the compass points to the camp (R10, R11).
- Only solid blocks count as overhead for a food plant (W10). Some wind always blows (W12). A plugin declares sounds as small recipes that the client plays (W13).
- A wire carries a signal, with levers and plates, as in Minecraft (E7).

From the documents:

- A creature is a body plus abilities. An ability only proposes motion, and the engine owns collision and the final position. ([ADR 0001](../../adr/0001-creatures-are-bodies-plus-abilities.md))
- Creature means any living body, and the word says nothing about whether it attacks. Avoid animal, beast, monster and mob. A dwarf is a sentient creature. ([Glossary](../../../GLOSSARY.md))
- Creatures make evolutionary sense. Some descend from the colossi, and the game never says so. Life is everywhere. It would be a failure if the world felt dead or one realm felt like a side trip. ([Living world](../../superpowers/specs/2026-12-24-living-world-design.md), [world vision](../world-vision.md))
- Every realm must give reasons to make a home there. (World vision)
- Step 5, "First life: a few creatures in each realm", unlocks "danger, behavior, families of creatures" and gets its own round of questions. (Living world)
- Cities and dwarf inhabitants wait until the world is mature. (Living world)
- The decline is over. Nothing shrinks or dies as a process while the player watches. (World vision)
- One controller directs each character through ordinary inputs. A character is distinct from its controller. "Autonomous NPC intelligence" is out of that work's scope. (Issue #151)
- Creature controllers, AI and pathfinding were left out of the movement work, and so was hooking onto creatures. (Issue #90, [inventory](../mechanics-inventory.md))
- No process per entity. Region actors or a bounded owner hold dense state. Native calls are batched. ([Roadmap](../roadmap.md), `AGENTS.md`)
- No rule may depend on light. So no creature sees worse in the dark. (Brief, rule 5)
- Mechanics are generic and the Wyram plugin uses only the public API. (Living world, way of working)
- Magic has its own geography, apart from climate. (ADR 0008, unmerged Surface work)

## Agreed

Hannah's answers to Round 1, on 2026-12-26:

- **Creatures come from territories placed by the seed** (L13). Each biome lists its kinds.
- **Creatures always come back over time**, also when every one was taken (L14).
- **Every realm has at least one food that needs no kill** (L22).
- **Plugins declare named actions** (L5). A plugin names an action with a suggested key, and any ability reads it by name.
- **A creature must be tamed and must also wear a saddle before it can be steered**, as in Minecraft (L29). The recommendation was a bond alone.
- **A mount waits where its dwarf got off or failed**, as in Minecraft (L20). The tether does not bring it home.
- **A hook holds a creature as an anchor that moves**, and a kind may refuse hooks (L41).
- **The first creature that attacks chases a dwarf it has noticed until the dwarf is far away**, as in Minecraft (L37). The recommendation was that it holds its spot. The way out may be a gadget (point 31).

Hannah's answers to Round 2, on 2026-12-26, all as recommended:

- **Bodies that meet are nudged apart** and never block, as in Minecraft (L8).
- **A new member appears only out of sight**, at a seeded place of its territory that no dwarf can see (L14).
- **Each kind names the hours its members are out** (L16).
- **A rider breaks and places blocks and uses blocks and gadgets from the seat**, as in Minecraft (L34).
- **The companion leaves the main world.** It stays in the playground and in tests as the second rig (L40).
- **Instinct** is the glossary word for one reason a creature acts (L2).

From the closing answers:

- **Creatures come back only where the world runs**, and a kept creature is given nothing for the time its dwarf was away (X1, on L14 and L21).
- **A sleep moves only the clock** (X4).
- **A mount whose health runs out dies for good and drops its saddle** (F13, on L44).

Settled by answers to other questions: who is pulled on a hook (L42, by weight), what a ride costs (L32, nothing), whether creatures have needs (L25, no), whether creatures change blocks (L17, only dwarves), how a flying mount flies (L35, it soars), how a bond begins (L30, as in Minecraft).

## Open decisions

Decisions are numbered L1 to L45. "Hangs off it" names what cannot be decided before. **Instinct** is agreed for the glossary. This page still proposes five words: **territory**, **awake**, **asleep**, **bond** and **seat**. Each is explained where it first appears.

The review pass of 2026-12-25 made this team the owner of named input actions (L5) and of the fallen creature (L44). A decision marked "asked in ..." is put to Hannah in another meeting and is not in this team's round. Numbers of other studies are as they stood on that day.

Round 1 (L1 to L8) and Round 2 (L9 to L14) near the end of this page hold the questions put to Hannah. Both are answered, and no further round is written. What is still open is gathered under "Open questions (not asked)" at the end. Their headers number the questions. They are not the decision numbers used here, and each question names the decision it settles.

### A. What drives a creature

**L1. How a creature without a player is driven.**

- (a) By the same input a player's keys produce. Whoever supplies it is the creature's controller: a player's client, an agent, or the creature's own behavior. One at a time.
- (b) By abilities that move the body on their own and never read input.
- (c) By an engine-side AI that plugins configure with data only.

Hangs off it: L2 to L5, mounts (section G), the companion, and whether a player can ever play another creature.

Recommend (a). Every ability already works from input, so every creature can use every ability unchanged. Riding then needs no movement code of its own: the rider's input reaches the mount. It matches issue #151.

Not asked. Issue #151 already says that one controller directs each character through ordinary inputs, and Q27 makes use, breaking and placing abilities that any creature can be given. (a) is the reading of both and is the working basis of this page. It is listed under open questions as a reading she has not confirmed.

**L2. The unit of behavior, and its name.**

- (a) One module per kind of creature.
- (b) A list of small units with settings, in order, where the earlier one that wants control wins. A grazer lists flee, stay with the group, graze, wander.
- (c) A tree written as data.

The plugin author writes one like an ability: settings, private state, what it wants to sense, and one callback that returns an input or nothing. Elixir already uses the word "behaviour" for a contract, so the module needs another name.

Recommend (b), and the glossary word **instinct**: one reason a creature acts, with its own settings. It mirrors the ability list, so authors learn one pattern.

Minecraft does (b) as well. Its Java code keeps an ordered list of goals for each creature, and its add-ons give each behavior a priority. So the ordered list is the working basis of this page.

**Agreed** (Round 2, L14): the word is instinct, and it goes into the glossary.

**L3. What an instinct may know.**

- (a) Everything within a radius.
- (b) Creatures within a radius it declares, plus the terrain questions abilities have. Line of sight is one more ray when an instinct wants it.
- (c) Simulated senses with hearing and smell.

A creature says what it is with tags, as blocks do, so `flee from: [:dwarf]` works on creatures a plugin has never heard of. How far away a creature notices another may depend on the other's posture and speed. That gives sneaking a use. It may never depend on light.

Recommend (b), with tags on creatures. One new kind of query, "creatures near here", serves instincts, the hook, riding and later combat.

Round 1 took Minecraft's chase, which begins when a creature has noticed a dwarf. Minecraft's creatures are reported to notice within a distance and in a clear line, and sneaking shortens the distance. That is (b), so it is the working basis and is not asked.

**L4. Where and how often instincts think.**

- (a) Inside the step, every 20 ms.
- (b) Inside the step, a few times a second.
- (c) In one process for all minds, beside the step. It reads the published snapshots, thinks about five times a second for each creature, spread over the steps, and sends inputs the way a client does.

Recommend (c). A slow instinct then delays a thought and never the step. It is one process, never one per creature.

**L5. Named input actions: how an ability that is not movement gets a key.** This team owns it. Combat follows it, and blocks-that-do-things and building-and-habitation use the same.

A strike, using a block, getting on a mount or a mount's kick needs an input that `Input` does not have.

- (a) A new field in `Input` for each such ability. The engine and the client change every time, and a plugin cannot add one.
- (b) Named actions. A plugin declares an action: a name, a label, a suggested key, and whether it is held or counted by press. The client gets the list with the models, binds the keys, counts presses as it does for Space, Q, V and F today, and sends a held flag and a count for each. An ability reads an action by name. An instinct presses it by name. Today's keys keep their fields.
- (c) As (b), and today's keys move over as well, so there is one path.

Several abilities may listen to one action, and the earlier one in the creature's list that wants it wins, as everywhere else. So one "use" action can mean getting on a mount, using a block or milking a creature, depending on what is in reach. A game has at most 32 actions, and the suggested key of an earlier plugin wins a clash.

Hangs off it: every ability that is not movement, and the rule for what the two mouse buttons do (building-and-habitation D8).

Recommend (b) now and (c) later, without touching the feel of the keys that exist.

Two answers make this the one path. An ability is anything a creature does or undergoes (Q1), and use, breaking and placing become abilities that any creature can be given (Q27). So a key that is not movement reaches an ability only through a named action, the two mouse buttons included, and an instinct presses the same action a player's key does. The code still lets only the id `"player"` change blocks, which those teams undo with Q27.

**Agreed** (Round 1, L4): plugins declare actions. Minecraft's answer was the other choice: a short fixed list of actions that everything shares.

What the two mouse buttons do on top of it is decided with building-and-habitation. The right button uses the aimed block and places while sneaking (H2). The left button breaks, whatever is held (H3). Changing a key in the client's settings follows from "a suggested key" and is not asked.

### B. Finding the way

**L6. How first life finds its way.**

- (a) Local steering only: probe ahead, hop one block, turn at drops and walls, stay out of liquids it cannot swim, stay inside its territory.
- (b) A bounded search over blocks.
- (c) Prepared navigation data per chunk.

Recommend (a). A grazer, a shoal and a flier never need a route, and a ridden mount is steered by its rider. Each only needs not to get stuck or fall.

**L7. When a creature must reach a place.**

A follower, a mount that comes when called, or a hunter in caves needs a route. Recommend one new batched query, answered by native code over packed chunks, with a hard limit on distance and work. Add it with the first creature that needs it, not before.

**L8. Bodies meeting bodies.**

- (a) Pass through, as today.
- (b) Make room: an ability nudges bodies apart. Nobody is ever blocked or trapped.
- (c) Solid bodies.

Hangs off it: pens, crowds in narrow caves.

Recommend (b). A solid body can trap a dwarf in a tunnel one block wide, and nothing in the game could free it. Sitting on a creature is a seat (L27), not physics. A body has a weight since Q11, so of two bodies that meet the lighter one gives way more.

Minecraft does (b): its creatures push each other gently apart and never block. Creatures enter a home only where their bodies fit (H8), which (b) and (c) both keep. Under (c) a creature in a doorway also shuts it.

**Agreed** (Round 2, L9): (b), as in Minecraft.

### C. Who is alive

Round 0 settled the principle: the world runs only near the player. What is left are the shape and the numbers.

**L9. Kind and individual.**

Today one definition is both. Options: (a) keep it and raise the limit of 16, (b) split it: a kind is declared once (model, body, abilities, instincts, tags, seats), and an individual is data (kind, place, state).

Recommend (b). The limit on kinds can stay small. The number of individuals becomes a budget, not a catalog size.

**L10. How many are simulated near a character with a player.**

Two states. **Awake**: stepped every 20 ms. **Asleep**: data only, no step. A third state that moves creatures cheaply off screen is not proposed.

Creatures are awake wherever the world runs. Round 0 decided that the world runs near the player. How far that is became a setting of its own, apart from how far the world is shown, as in Minecraft (W1). changing-world owns the number, and 176 blocks is the ball that is loaded today. A body without terrain freezes, so nothing can be awake beyond it. reaching-the-realms H2 needs a flock to lead a dwarf within the ball, and a flying mount at 20 blocks a second would cross a smaller one in a few seconds.

This page first proposed a ball of about 96 blocks, before mounts were decided. That is withdrawn. A smaller ball for creatures would be a rule of its own that nothing asks for, so the size is no longer a question.

What is left is a budget, and it is an author's call: at most about 128 awake at once. By the measurements that is about 2 ms a step for simple creatures. Territories are placed far enough apart to keep to it. A group wakes whole or not at all, nearest first, and a creature with a bond (L30) always has a place.

**L11. Who owns them.**

Recommend: awake creatures live in the one shared step owner. Asleep ones are a few numbers that belong to the region they are in and are saved with it.

**L12. What is seen beyond the awake radius.**

- (a) Nothing. Creatures fade in.
- (b) Still or looping figures with no step.
- (c) Life drawn by the client alone, such as a far flock, that nobody can touch.

Hangs off it: whether a herd can be seen from a ridge or from a flying mount.

This page reads W1 as settling it. W1 took Minecraft's behaviour: the world can be shown farther than it runs, and far things stand still in sight. So (b). Hannah has not confirmed this reading, and it is listed under open questions. The members of an asleep territory are drawn standing still at their seeded places wherever their terrain is shown, and so is a mount that waits. They wake when the world runs there. They are figures without a step, so they count against a budget of drawn figures and not against the awake budget. The first slice may start with (a) and add the still figures after. If (c) ever comes, only beyond reach, because everything alive within reach must be a creature.

### D. Where creatures come from

**L13. Origin.**

- (a) By rule around the character: appear when conditions fit, vanish when far.
- (b) Individuals placed when terrain is generated, kept forever.
- (c) **Territories** placed with the world by seed: a kind, a group size and an area. A biome lists who lives in it and how far apart, as it lists features and remains.

Recommend (c). It is the same in every visit, costs a few numbers to save, and makes "who lives where" something a dwarf can learn.

**Agreed** (Round 1, L1): territories by seed. Minecraft uses the other two: its creatures that attack follow (a), and its cows and sheep follow (b).

**L14. What happens when members are gone.**

- (a) Gone for good.
- (b) The count climbs back to full over time.
- (c) Simulated breeding.
- (d) Only from survivors: the count climbs back while at least one member is left, and an emptied territory stays empty.

Recommend (b), also when every member is gone. Life near a home never runs out, and nothing has to be simulated. A territory is a steady state, so it does not continue the decline.

**Agreed** (Round 1, L2): always, over time. Some materials come only from a kill (F6), and because creatures come back those materials never run out.

**Only where the world runs** (X1). Creatures coming back depends on ticks, so the count climbs only while the territory's place runs. It stands still while the place is away, nothing is made up for when the place loads again, and a sleep moves only the clock (X4). So a herd beside a home comes back while its dwarf is at home. A far territory that was emptied is still empty on the next visit, and it fills again while the dwarf stays near. This page first proposed that the count climbs by the time passed while the place was away. That is withdrawn.

**Where a new member appears.** **Agreed** (Round 2, L10): only at a seeded place of its territory that no dwarf can see. If every such place is in sight, the member waits. Minecraft lets a creature appear in plain sight at least 24 blocks away, which Hannah did not choose.

How fast the count climbs is an open question with a default, at the end of this page.

The other positions. Hannah accepted in Meeting 1 that rock and bone never come back and that "living things regrow only from a living part that was left or planted". That was decided for plants. Read for creatures it is (d). Minecraft is close to (a): creatures placed with terrain are reported to come back rarely, and a herd grows when the player feeds two of its members. Hannah chose (b).

**L15. Ecology.**

- (a) Simulated hunger, breeding and food chains.
- (b) Authored: who lives where, who flees from whom, who follows whom. Chases happen near the dwarf. Wild creatures do not hunt each other to death on their own: a chase ends in an escape.

Recommend (b). It is the same choice as for the decline: told by design, not run as a process.

This decision first ended with "only a character's own actions remove a creature". Combat pointed out that this blocks a mount that a threat can hurt (its D21), because that needs creatures to harm creatures. The sentence is withdrawn. Harm between creatures is allowed and goes through combat's strike like any other. What stays is that no creature is removed as a background process. A mount whose health runs out dies for good (F13). For other kinds, whether a hurt creature dies or returns is declared per kind (body-danger-failure D17).

**L16. Time and weather.** Recommend that a territory may name hours of the day and kinds of weather in which its members are out. That reads the clock and the weather, never light.

- (a) Hours by kind: each kind names the hours its members are out, so day and night show different life in the same place.
- (b) Attackers only at night. This is the nearest thing to Minecraft, whose creatures that attack come out in the dark. Wyram cannot read light, but it can read the clock. The day is then safe on the surface, and a sleep skips the danger.
- (c) Always out: every creature is out at all hours, and danger depends only on the place.

Recommend (a). It is one generic setting for any plugin, it gives the night a life of its own, and it does not make the day safe by rule. Nothing is sent against a home either way (H8).

**Agreed** (Round 2, L11): (a). The hour follows the clock and not ticks, so it holds wherever a territory wakes (X1). Weather can follow later by the same setting, with the two tests for "sheltered" (W7).

**L17. Creatures changing blocks.** The root grubber "rakes earth". Recommend that first life changes no block and shows such things as poses. Settled by H7: in the Wyram game only dwarves break and place blocks among creatures at first. Since Q27, breaking and placing are abilities that any creature can be given, so a creature that changes a block one day does it by the rule a dwarf uses. The code still writes that rule for the id `"player"` alone.

**L18. Cousins made different by magic.** Relatives share a model family and tags and differ in their ability list. Recommend that a territory may ask for the magic of its place, so the cousin with the extra ability lives where magic is strong. The magic of a place follows from the seed and the position and never changes (M2), so a territory can read it once, when it is placed. Which cousins exist waits for the magic team's four kinds (M5).

M12 gives this decision a duty. The materials that keep the most magic come only from creatures of magical land. So magical land must have kinds of its own, and a territory must be able to name the least magic its place needs.

### E. Creatures left behind

Far places do not run, and since X1 nothing in them moves and nothing is made up for later. For creatures this needs three rules.

**L19. A wild creature that falls asleep.**

- (a) Each one is saved with its place.
- (b) It is forgotten as an individual. Its territory keeps a count, and members wake at seeded places inside it. A wild creature that was led or chased out of its territory is counted back into it at the moment its place stops running. That is an event and not a tick, so X1 allows it.

Recommend (b). The cost stays a few numbers per territory, and no herd is ever found stranded.

**L20. A creature with a bond that is left behind.**

- (a) It waits where it was left, comes to no harm while asleep and is saved one by one.
- (b) It wanders, or goes back to the wild after some time.
- (c) It has needs and may be dead on return.

Recommend (a). Nothing happens where the world does not run, so nothing can happen to it. Losing a mount to a timer would punish exploring, which is the point of having one. So to keep a creature anywhere, in a pen or a stable, a dwarf bonds with it first. Q2 settles (c): kept creatures never go hungry.

**Finding it again.** Four studies touch this, and it is asked once, here:

- reaching-the-realms B7: a mount stays where it was left, saved with its place and its pack, and there is no call from afar.
- building-and-habitation D5: a tether is a piece any plugin can declare, and a creature tied to it waits near it. It also asks that a mount with a tether is found there again after it was left behind far away, to spare the walk back.
- combat first proposed that a mount whose health runs out throws its rider, flees and is back later. F13 settled it otherwise: the mount dies for good and drops its saddle.

Options: (d) always where its dwarf left it, or at its tether when it was tied there; (e) at its tether whenever it was left far away; (f) called from anywhere.

Recommend (d). A mount that went home by itself would leave its dwarf stranded at the cliff where it had left it. Sending a mount home on purpose can be a later choice of the dwarf. Minecraft does (d): a mount stays where its rider got off. The second half of building-and-habitation D5 was the other position, (e).

**Agreed** (Round 1, L6): (d), as in Minecraft. The tether does not bring a mount home. A tether still does the first half of D5: a creature tied to it stays near it. A mount that waits is seen standing where it was left from as far as its terrain is shown (L12). The map shows the camp and the dwarf's own marks and no other place, and the compass points to the camp (R10, R11). So a dwarf that wants to find its mount again sets a mark where it leaves it.

**When its dwarf fails.** The dwarf comes back at its camp and drops what it carries and wears where it failed. Under (d) the mount waits at that place too. Its bags are its own holder, so what is in them is not dropped and does not vanish. That makes a mount's bags the safe place on a journey, and it makes the way back to the mount a cost of failing. Minecraft does the same: a mount stays where its rider died and keeps what it carries.

**L21. What a kept creature gives while its dwarf is away.** Nothing, and that is decided.

Kept creatures never go hungry (Q2), so nothing about a kept creature gets worse. And everything that depends on ticks happens only where the world runs (X1). So a kept creature lays, sheds or fills only while its place runs, nothing is made up for when its dwarf comes back, and a sleep moves only the clock (X4). This is what Minecraft does: a chicken lays an egg as a dropped item every 5 to 10 minutes while its place is loaded, and nothing happens while it is not.

This page first proposed one item lying beside the creature on its dwarf's return. That is withdrawn. What a kept creature lays is a pile like any dropped item, and its five minutes run only where the world runs (Q14). A hopper under it takes the item in (E4).

### F. Where food comes from

Round 0 made hunger and thirst real. body-danger-failure designs the needs, collect-carry-make the carried food, changing-world how food grows back.

**L22. Sources.**

- (a) Plants only.
- (b) Creatures only.
- (c) Both, in every realm.

Recommend (c). Plants are the staple that is always nearby. Creatures give richer food for more effort. Each realm gets at least one of each, and at least one food that needs no kill, so a dwarf can live in any of them and none becomes a side trip. The first food of all, for the third slice of body-danger-failure, should be a plant.

**Drink is settled.** Any water quenches thirst, the sea included, and reaching-the-realms owns where drinkable water lies (Q4). This team adds nothing to it for now. Milk, or a plant that holds water, can come later as content.

This decision is the one place where "food in every realm, without a kill" is asked. Its answer also settles the same point in combat Q8 and building-and-habitation D10. **Agreed** (Round 1, L3): every realm has at least one food that needs no kill. Three later answers shape it:

- Surface food plants grow only with nothing overhead, so the underworld's food without a kill is a plant of its own that grows under a roof (W5).
- No drinkable water is promised (R6). A realm can be dry and still feed a dwarf.
- Some materials come only from a kill (F6). The promise covers food and nothing else.

**L23. Food plants.** Recommend that they are blocks placed by the world per biome, as features are, and collected like any block that yields something. No new system on this team's side. By Meeting 1 a plant regrows only from a living part that was left, so picking the fruit keeps the plant and digging it out ends it. Growth runs by ticks and only where the world runs, and a sleep does not move it (X1, X4). Only solid blocks count as overhead, so a food plant under leaves or glass still grows (W10). How fast it grows back belongs to changing-world.

**L24. Food from creatures.**

- (a) Only from a creature that was killed.
- (b) Also from a living creature that lets a dwarf take it, such as milk or eggs.

Hangs off it: whether keeping creatures is a project of its own.

Recommend (b). Food from a kill waits for health and combat. Food given alive works without them, and it makes a kept herd worth building for. How the food changes hands starts from Minecraft, now that items lie in the world. What is taken with a vessel fills the vessel, as a bucket used on a cow fills with milk. What a creature lays or sheds drops beside it as an item, as an egg does. What a creature leaves when it dies drops where it fell (L44). Each of these is a pile under the one rule for dropped items (Q14), and collect-carry-make 42 now says the same. A creature's drops are materials as well as food, since some materials come only from a kill (F6).

**L25. Whether creatures eat and drink.**

- (a) They have needs like a dwarf's and can starve.
- (b) They are seen eating and drinking through their instincts, and they take food that is offered. No creature has a need that can harm it.
- (c) Only creatures with a bond have needs.

Hangs off it: how a bond begins (L30), what a mount needs (L32).

Recommend (b). Watching a grazer crop grass tells a dwarf what to offer it. Starving herds would be a decline that runs while the player watches, and far places do not run at all.

**Mostly settled.** Meeting 2, decision 5: only dwarves have hunger and thirst at first, and wild creatures and mounts never starve. Q2 adds that kept creatures never go hungry. That rules out (a) and (c). Two things are left to this team. Creatures are seen eating and drinking through their instincts, which body-danger-failure D5 hands to this team as design. And a creature takes food that is offered although it has no need. collect-carry-make now says so too and leaves the question to this team. It follows from taming as in Minecraft, where a creature takes offered food (L30), so it is not asked.

**L26. Creatures and the world's food.** Recommend that a wild creature's eating changes no block at first (L17). Herds that strip a field can come later as a chosen danger.

### G. Mounts

Mounts are creatures. Nothing in this section is special to a horse or to the dwarf.

**L27. What makes a creature rideable.**

- (a) Mounts are a separate thing with their own movement code.
- (b) A **seat** declared on the kind: a place on its body and the size of rider it carries. The rider needs an ability to ride. Any creature with a seat can carry any creature that fits.

Recommend (b). A plugin makes a mount by adding a seat to a kind. A small creature could later sit on a dwarf's shoulder by the same rule. Riding is an ability that is not movement, which Q1 allows.

**L28. What the rider controls.**

- (a) Nothing. The rider is a passenger.
- (b) Everything the mount can do. The rider's input reaches the mount's own abilities: a horse runs and jumps with its `Walk` and `Jump`, a flier flies with its own flight. The rider's body is carried at the seat and keeps its look.
- (c) Direction only, while the mount picks speed and path.

Recommend (b), written as one more instinct in the mount's list: obey the rider. Instincts listed before it still win, so a skittish kind bolts from what it fears and a calm kind never does. A kind with a seat and no such instinct is living transport that goes its own way. Since Round 1 the instinct obeys only when the creature is tame and wears a saddle (L29).

**L29. How a dwarf comes to ride.**

- (a) Any creature with a seat can be steered at once.
- (b) Anyone who reaches a seat may get on: on foot or by sneaking up. A dwarf that carries a hook can also hook the creature and reel in, if hooks hold creatures (L41). A creature that has no bond with its rider keeps its own will and carries a passenger. It obeys only a rider it has a bond with.
- (c) Riding needs gear first.
- (d) Both, as in Minecraft: the creature must be tamed and must wear a saddle before it can be steered.

This page recommended (b): clinging to a wild flier is play from the first minute, and steering is earned. No seat needs a hook to reach, because a dwarf may have none (Q19).

The other positions. collect-carry-make first wrote that a saddle is what lets a creature sit and steer. It withdrew that and leaves the question here. Under (b) a saddle would add saddlebags and a firmer seat. combat D20 reads it that way: gear raises how hard a push the rider withstands. Slots for a mount's gear are proposed (collect-carry-make 30) and not decided.

**Agreed** (Round 1, L5): (d), as in Minecraft. The recommendation (b) is withdrawn. Taken whole:

- Anyone may get on a creature with a seat. A creature that is not tame throws its rider after a moment. A tame creature without a saddle carries its rider where the creature wants to go.
- A tame creature that wears a saddle obeys its rider.
- The saddle is a made piece that sits in a gear slot of the mount, so a mount has at least that one slot. The piece and the slot are collect-carry-make's.
- For a dwarf that carries a hook, hooking the creature and reeling in is still one way to reach its seat (L41).

**L30. How a bond begins.** A **bond** ties a creature to one character.

- (a) By offering the creature the food it eats, a few times.
- (b) By staying on while it tries to shake the rider off.
- (c) By gear alone.

Settled by Round 1, L5, which took Minecraft's taming whole. Minecraft uses (a) and (b), each for its own kinds. A wolf is tamed by food. A horse is tamed by getting on again and again until it stops throwing its rider, and food makes that quicker. So a kind declares how its bond begins, and both ways exist. The first mount follows the horse: (b), helped by (a). A creature with a bond is called tame. It takes offered food although it has no need (L25), so offering is a step of its own and not the eating that answers hunger. This page recommended (a) alone, and that is withdrawn. Not asked.

**L31. Whether a bond can be lost, and how many a dwarf may have.** Recommend that a bond is never lost by neglect. A dwarf can end one on purpose, and the creature then goes back to the wild. Each creature with a bond is saved one by one and always has an awake place (L10), so the number needs a limit. Recommend 16, enough for two mounts and a small herd. Minecraft never loses a tamed creature by neglect and has no limit. A limit would be a budget of this engine, and it is asked in the round in which keeping creatures is asked.

**L32. What a mount needs.**

- No needs at first: only dwarves have hunger and thirst, and wild creatures and mounts never starve (Meeting 2). So a mount is never tired. Food is how the bond begins.
- **What a ride saves.** Decided, not asked. Effort costs per action as in Minecraft, and riding is free (Q8, Q9). A tired dwarf cannot run, and mounts do not change when their rider is tired. So a tired dwarf rides at full speed, and a ride saves food and water.
- Bags that are a holder of their own (Meeting 1, round 2). The bags are not dropped when the dwarf fails (L20). Slots for its gear are proposed (collect-carry-make 30) and not decided.
- A weight, declared by its kind with its body (Q11). What a mount wears adds to it by the same rule as a dwarf's armor.
- A place to wait, and one rule for finding it again (L20). There is no call from afar.
- Health, if its kind declares it. A mount whose health runs out dies for good and drops its saddle, as in Minecraft (F13). So a dwarf leaves a good mount at home when it matters.
- Room: a ridden mount is swept with the height of both bodies.

**L33. Getting off.** Recommend one named action for getting on and off. The rider gets off at a clear place beside the mount. It is thrown off when the mount falls asleep, dies or loses the room for both.

**L34. What the rider's hands may do.**

- (a) Everything hands do: break, place and use. Minecraft's rider is reported to use items and place blocks from the saddle.
- (b) Use only: blocks and gadgets, and no breaking or placing. Nothing is built from the saddle.
- (c) Steering only. Every other action means getting off first.

Recommend (a). A mount that freezes the hands turns every stop into getting off. A gadget that moves its bearer, such as a hook, takes the rider off the seat. Striking from a seat is combat's.

**Agreed** (Round 2, L12): (a), as in Minecraft.

**L35. How a flying mount flies.**

- (a) With `Fly`: it hovers, backs up and rises in place.
- (b) With a new winged ability: it must keep moving, banks to turn, climbs slowly and dives fast. The glider is the same ability without the climb.

Recommend (b). Free flight is a tool for building. A wing gives the skies a feel of their own and one flight rule for fliers and the glider.

Asked in the meeting of reaching-the-realms. Four studies describe this one ability: collect-carry-make 29, reaching-the-realms B2, engineering E7 and this decision. That meeting says what the glider and the flying mount must and must not reach. This team then only writes the mount's side of it.

Q5 decided the air it flies in: rising air is one thing with no ceiling, and a glider or a wing rides weak air. So the winged ability reads that air, and a flier's instincts can use it to climb. **Settled** by R3: a flying mount soars. It must keep moving, cannot stop in the air, and climbs slowly anywhere. That is (b). A glider climbs at the windward side of any island (R2), so nothing in the skies needs a flying mount. Each front brings its own wind (W6), which a flier's instincts can read as a dwarf does.

### H. First life

**L36. Order of the first creatures.**

- (a) The three Crownback descendants first, all on the surface.
- (b) The grazer alone, then the horse as the first mount, then one creature each in ocean, underworld and skies, then the two other descendants.

Recommend (b). The grazer is the smallest slice one can walk and judge. The horse reuses its gait and proves riding on the ground before anything has to fly. Every realm then gets life before the cousins arrive.

Combat's position: none of the first five attacks, and the second step of combat D7 needs "one creature that shows its attack and then charges". Its candidate is the cousin that stands its ground. With the order above, that step would wait for five other creatures. Recommend that the cousin that stands its ground is not tied to its place in the list. It is built when combat's second step is built. It shares the grazer's family, body and gait, so it costs little once the grazer walks.

| Creature, by role only | Realm | What it proves |
| --- | --- | --- |
| Grazer, groups of four to six | Surface | Territory, group, instincts through input, a four-legged gait, sneaking up as play |
| Horse | Surface | A seat, a bond through food, steering through input, a creature that waits where it is left |
| A shoal of small swimmers | Ocean | A body with only `Swim`, steering in three directions, many small bodies against the budget |
| A walker that comes closer and trails the dwarf | Underworld | The opposite temper, and life in the dark with no light rule |
| A flier with a seat | Skies | Winged flight under instincts, a territory with height, getting on where it lands with no gadget |
| Root grubber and browser | Surface | Relatives look alike. One of them stands its ground |

Looks, names and anatomy stay content decisions.

The order is this team's plan in small steps and is not asked. Hannah can change it at any time. The first creature of each realm lives in its near reaches, which are open with nothing (R1). Since Round 1 the cousin that "stands its ground" chases a dwarf it has noticed (L37). The name is kept here only because combat D7 uses it.

**L37. Temper before health exists.** There is no health or damage yet. Recommend that the contract, the interface and all names carry no "hostile" or "peaceful" category. A kind's instincts decide. The first creatures ignore, watch, keep their distance, flee, approach or follow. The first one that attacks is the cousin that stands its ground. It waits for health from body-danger-failure (its first slice) and for the strike from combat, and then comes as early as combat needs it (L36). Its instinct presses the strike by name (L5). A creature raises its blow for about half a second before it lands, so a step aside or a roll at the right moment answers it (F9).

**The chase.** **Agreed** (Round 1, L8): the first creature that attacks chases a dwarf it has noticed until the dwarf is far away, as in Minecraft. The recommendation, that it holds its spot, is withdrawn. Taken whole:

- It notices a dwarf within a declared distance and in a clear line (L3). Sneaking shortens that distance.
- It shows itself before it moves: it turns, takes a pose and then comes. That is the clue before contact.
- It follows wherever its body can go, also out of its territory, and gives up once the dwarf is beyond a declared distance. Then it walks home. A creature that falls asleep outside its territory is counted back into it at that moment (L19).
- It breaks and places no block (H7), so a wall or a shut door stops it. It comes into a home only where its body fits (H8).
- It raises its blow for about half a second before it lands (F9). That is the moment to step aside or roll.

**The way out.** Decided by point 31. This page had a rule that no creature may be escapable only by outrunning it, because a tired dwarf cannot run and every hazard must leave "a way out that always works without a tool". Hannah's answer: "That's where gadgets join the party." So for a creature that chases, the way out may be a gadget: the hook, the glider and whatever else a dwarf carries. The rule of this page is withdrawn, and with it the three rules for every instinct that chases. The clause about a tool stays for hazards of the land. A dwarf without a gadget still has a wall, a shut door, a gap its pursuer does not fit and a fight. Not asked.

Her second sentence, "we should evaluate making creatures tired in the future", is a later idea. It is listed under later questions and not designed here.

**L38. Four legs.** Recommend new optional roles for a second pair of legs and for wings, and one standard gait for four legs in the client. Swimmers can live on poses written as data.

**L39. Long bodies.** The cylinder fits a horse poorly but well enough. Recommend keeping it for step 5 and choosing first creatures that fit.

### I. The companion

**L40. What the companion is for.**

- (a) It leaves the main world. It stays in the playground and tests as the second rig and as the first body an instinct drives.
- (b) It becomes a dwarf that follows the player's dwarf.
- (c) The companion is whichever creature a dwarf has a bond with.

Recommend (a) now and (c) as the lasting answer. Dwarf inhabitants are deferred. A follower that keeps up with a hook, a swing and flight is the hardest wayfinding problem in the game. A mount, or a small creature in a seat on the dwarf, keeps up without any.

Minecraft has the other way to have a follower: a tamed wolf follows its owner and is brought to it when left behind. A third choice was to leave the companion standing as it is until dwarf inhabitants are designed.

**Agreed** (Round 2, L13): (a). The companion stays in the playground and in tests as the second rig, and no dwarf accompanies the player in the main world.

### J. The grappling hook and creatures

**L41. Whether a hook holds creatures.**

- (a) Never.
- (b) Yes, as an anchor that moves. The rope rules stay as they are. Each kind may refuse hooks, as blocks can.
- (c) Yes, every creature, and no kind can refuse. Minecraft's fishing rod is reported to hook any creature.

Recommend (b). It lets go when the creature falls asleep or dies. For a dwarf that carries a hook it is one more way to reach a seat (L29).

A hook is just a gadget (Q19). A dwarf may have none, so no creature, seat or route in this page needs one. The feel of the hook is settled: F for a tap or a hold, R to reel, the swing, and all their numbers. None of that changes. What is new is one more kind of anchor: a creature, which moves, where a block does not. The rope then follows a moving point by the rules it already has. **Agreed** (Round 1, L7): (b). A hook is also one of the gadgets that get a dwarf away from a creature that chases (point 31).

**L42. Who moves.** Settled by Q11. A body has one weight, and it says which of two creatures on a hook is pulled. Worn armor adds to it. So a kind declares its weight with its body, and this page asks nothing here. The earlier proposal, that the dwarf is always the one pulled, is withdrawn. How a pull is shared between two bodies of nearly the same weight belongs to body-danger-failure.

**L43. What the creature does about it.** Recommend nothing special: being hooked is something an instinct can sense, and a kind without such an instinct carries on.

### K. Deferred, not blocked

Dwarf inhabitants would reuse controllers, tags, territories and seats. Nothing here is designed for them, and nothing here assumes creatures cannot speak, trade or own a place.

### L. A fallen creature

**L44. What happens when a creature dies.** This team owns it. It was first asked as "how long a fallen creature lies, and what it is called".

This decision was first written under "nothing lies loose" and proposed a carcass that holds its yield until it is emptied. That is withdrawn with the rule it rested on. Items now lie in the world as in Minecraft, and the starting point is what Minecraft does when a creature dies.

What Minecraft does: the creature tips over, turns red, and is gone about a second later in a puff. What it leaves drops at that place as items. They lie like any dropped item and vanish after five minutes, counted only while the place is loaded. A mount that dies drops its saddle and what it wore.

Reading for Wyram, taken whole:

- A creature that dies does not lie. It is gone after a moment, so there is no word to find for it. The proposed word "carcass" is dropped, and "remains" stays with colossi and ancient trees.
- What it leaves drops where it fell, as piles under the one rule for dropped items (Q14): they fall straight down, rest, merge, and vanish after five minutes where the world runs.
- A kind declares what it drops, as it declares its abilities. A drop may come only sometimes or in a varying amount, as in Minecraft (C4). Whether the technique of the last blow changes that is for collect-carry-make and combat.
- The materials that keep the most magic drop only from creatures of magical land (M12). So those kinds declare them (L18).
- A mount whose health runs out dies for good, as in Minecraft (F13). Its saddle, whatever else it wears and what its bags hold drop where it fell.
- A creature of a kind that returns, which body-danger-failure D17 still allows for kinds other than mounts, drops nothing.
- A dwarf is different, and that is decided: it returns at its camp and drops everything it carries and wears where it failed.
- Minecraft also drops experience. Wyram has none, so nothing stands in for it.

No project rule forces a difference. Dropped items are held by their region as data and not by a process each (Q14). So this is not asked again. collect-carry-make 42 follows the same reading.

### M. Fire

**L45. What creatures do about fire.** Fire spreads and burns blocks, as in Minecraft (Q29), and only where the world runs. Taken whole. Nothing here is a real choice, so nothing is asked.

- **Harm.** A creature in fire is harmed like any body, through the one path of Q10. It burns on for 8 seconds after it leaves the fire unless water or rain puts it out, as in Minecraft (B5). A kind that fire cannot hurt declares an ability that refuses the harm.
- **Burning.** A creature that burns runs for water it can reach, as Minecraft's creatures are reported to do. That is one more instinct, listed first.
- **Steering.** Local steering (L6) treats a burning block as it treats a drop or a liquid the creature cannot swim: it does not walk in. Minecraft's creatures are reported to steer around fire in the same way.
- **Instincts.** A burning block has a tag, so fleeing from fire is the ordinary flee instinct with a block tag where it otherwise has a creature tag. A creature reacts to the burning block and never to its light.
- **Territories.** A fire changes blocks and not the count. Members that die in it are missing like any others, and whether they come back is L14. A territory whose ground burned keeps its place.
- **Asleep.** Nothing asleep can burn. A fire left behind waits with its place and burns on when a character comes back (K1), so no fire runs through a territory while it is asleep. Lava and lightning can light one while it is awake (K2, W2).
- **Kept creatures.** A fire in a wooden stable is an event and not upkeep, so "nothing kept gets worse" does not forbid it. A creature with a bond can be hurt by fire while awake, and a mount whose health runs out dies for good (F13). A stable of stone is the answer, and that is a reason to build one.
- **What a creature leaves.** Dropped items burn in fire in Minecraft. That is collect-carry-make's to state.

## Needs from other teams

- **collect-carry-make**: the saddle as a made piece, and the gear slot of a mount it sits in, now that steering needs one (L29). Which materials come only from a kill, so that kinds can declare them as drops (L24, L44). How a drop by chance is declared, so that a kind can use it (C4). Whether dropped items burn (L45).
- **body-danger-failure**: the first slice of health, which the first creature that attacks waits for (L37). What a hard fall does to a mount and its rider. A weight in the body's declaration, and how a pull is shared between two bodies of nearly the same weight (L42). That it words the way out from a creature that chases as this page does (L37, point 31). That its D17 follows F13 for mounts.
- **blocks-that-do-things**: a tag on a burning block that steering and instincts can read (L45). Use, breaking and placing as abilities on named actions (L5, L17).
- **changing-world**: how fast food plants grow back, and a food plant for each realm that grows where a dwarf of that realm lives, under W5 (L22, L23). The clock and weather as facts a territory can read (L16). How far the world runs, as its own setting (L10).
- **reaching-the-realms**: where each realm's near reaches lie, for the first creatures (L36, R1).
- **building-and-habitation**: the tether as a piece (its D5) and the rule for what the two mouse buttons do (its D8), on top of named actions (L5). Pens, stables and troughs, and whether fences and doors hold creatures.
- **combat**: the strike as an ability that an instinct presses by name (L5, L37). When its second step is built, which sets when the cousin that stands its ground is built (L36). Fighting from a seat (L34). The query "creatures near here" should be shared. That its D21 follows F13: a mount dies for good.
- **engineering**: the glider as a made thing that uses the winged ability (L35). Whether a creature's body presses a plate and is moved by a moving structure, as in Minecraft (E7, E8).
- **magic**: how a territory reads the magic of its place, and which materials the creatures of magical land must drop (L18, M12).
- **changing-world**, sound: how a plugin writes a sound recipe (W13), so that a kind can name the sounds it makes.

## Round 1 (answered)

Written for the question dialog on 2026-12-25 and answered on 2026-12-26. Each question has a header, the question, and its options with the recommended one first. The headers number the questions of this round. The decision each one settles is named beside it.

Hannah picked: L1 Territories by seed. L2 Always, over time. L3 Food without a kill. L4 Plugins declare actions. L5 Bond and saddle. L6 Where it was left. L7 Yes, kinds may refuse. L8 Chases on sight.

**Header:** `L1 origin` (decision L13)

**Question:** Creatures are awake only inside the loaded ball of 176 blocks around the player, and all four realms have life. Nothing is decided about where creatures come from. How should creatures get into the world?

- **Territories by seed (Recommended)**: Each biome lists its kinds and the seed places their home areas, so the same herd lives in the same valley on every visit.
- **Appear near the player**: As in Minecraft for creatures that attack, they appear by rule around the player and vanish when the player is far away.
- **Placed once with terrain**: As in Minecraft for cows and sheep, each one is placed when its terrain is made and is saved one by one from then on.

**Header:** `L2 refill` (decision L14)

**Question:** Rock and bone never renew, and a plant regrows only from a living part left or planted. That was decided for plants. When a dwarf has taken creatures from a place, do creatures come back there over time?

- **Always, over time (Recommended)**: The number climbs back to full by elapsed time even when every one was taken, so life near a home never runs out.
- **Only from survivors**: The number climbs back while at least one is left, and a place emptied of its creatures stays empty for good, as with plants.
- **Bred by hand**: As in Minecraft, creatures rarely come back by themselves, and a herd grows only when a dwarf feeds two of its members.

**Header:** `L3 food` (decision L22)

**Question:** Hunger is answered only by food, and thirst by any water. A dwarf should be able to make a home in each of the four realms. Food can come from plants and from creatures. What is promised about food in each realm?

- **Food without a kill (Recommended)**: Every realm has at least one food that needs no kill, such as a plant, so a dwarf can live anywhere without killing.
- **Food, sometimes by killing**: Every realm has food, but in some it comes only from killing a creature, which makes those realms harder homes.
- **No promise**: As in Minecraft, food lies where the land happens to put it, and a dwarf carries food into a realm that has none.

**Header:** `L4 keys` (decision L5)

**Question:** Use, breaking and placing become abilities any creature can be given, and strikes and riding are abilities too. Today every key is written into the engine and the client, and a plugin cannot add one. How should an ability that is not movement get its key?

- **Plugins declare actions (Recommended)**: A plugin names an action with a suggested key, and any ability reads it by name, so a new ability needs no change to the engine.
- **Fixed short list**: As in Minecraft, the engine has a few fixed actions such as use and attack, and every ability of every plugin shares them.

**Header:** `L5 steering` (decision L29)

**Question:** Mounts are decided, and riding costs no effort. A creature that can carry a rider has a seat. A bond ties a creature to one dwarf, and how it is earned is asked later. What must be true before a creature obeys the dwarf on its seat?

- **A bond (Recommended)**: It obeys only a rider it has a bond with, and no gear is needed to steer it.
- **Bond and saddle**: As in Minecraft, it must be tamed and must also wear a saddle before it can be steered.
- **A saddle alone**: Any creature that wears a saddle obeys whoever rides it, so the gear is the whole price.
- **Nothing**: Any creature with a seat obeys whoever sits on it, at once.

**Header:** `L6 waiting` (decision L20)

**Question:** The world runs only near the player. A mount's bags are its own holder, so they are not dropped when its dwarf fails. Where is a mount found after its dwarf left it far away, or failed and came back at its camp?

- **Where it was left (Recommended)**: As in Minecraft, it waits where its dwarf got off or failed, and the dwarf goes back for it.
- **At its tether**: A mount that has a tether is found there again after it was left far away, which spares the walk back.
- **Called from anywhere**: A call brings the mount to its dwarf from any distance, so it is never left behind.

**Header:** `L7 hook` (decision L41)

**Question:** A hook is just a gadget, and its feel and numbers are settled. Today it holds only blocks, and a block can refuse it. A body's weight already decides which of two creatures on a hook is pulled. Should a hook hold creatures?

- **Yes, kinds may refuse (Recommended)**: A hook holds a creature as an anchor that moves, and a kind of creature can refuse hooks as a block can.
- **Yes, every creature**: As in Minecraft, where a fishing rod hooks any creature, a hook holds every creature and no kind can refuse it.
- **Blocks only**: A hook never holds a creature, so the settled mechanic stays exactly as it is.

**Header:** `L8 threat` (decision L37)

**Question:** A tired dwarf cannot run, and every hazard must leave a way out that works without a tool. The first creature that attacks shows its attack and then charges. What does it do when the dwarf walks away?

- **Holds its spot (Recommended)**: It strikes only at whoever stays close and never follows, so walking away always ends it.
- **Chases a short way**: It follows a dwarf it has noticed and gives up at the edge of its home area or at ground it cannot climb.
- **Chases on sight**: As in Minecraft, it follows a dwarf it has noticed until the dwarf is far away, which a tired dwarf may not manage.

Not in this round, and why:

- How a creature is driven (L1) follows issue #151 and Q27.
- How far creatures are awake (L10) follows Round 0: the whole loaded ball.
- The order of the first creatures (L36) is this team's plan.
- Who is pulled on a hook (L42) is settled by weight, what a ride costs (L32) by Q9, drink (L22) by Q4, a kept creature's hunger (L25) by Q2.
- What a creature leaves when it dies (L44) and what creatures do about fire (L45) follow Minecraft whole.

## Round 2 (answered)

Written for the question dialog on 2026-12-26 and answered the same day. Six questions, numbered on from Round 1. Hannah picked the recommended option in all six.

**Header:** `L9 bodies` (decision L8)

**Question:** Today bodies pass through each other. A body has one weight, read when bodies act on each other, and creatures enter a home only where their bodies fit. What happens when two bodies meet?

- **Nudged apart (Recommended)**: As in Minecraft, bodies push each other gently apart and never block, so no body can trap another.
- **Solid**: A body stops another like a wall, so a creature in a doorway shuts it and a herd can wall a dwarf in.
- **Pass through**: As today, bodies ignore each other, so a whole herd can stand in one spot.

**Header:** `L10 return` (decision L14)

**Question:** Creatures always come back over time, and a territory beside a home never stops running. Where may a new member appear while a dwarf is nearby?

- **Only out of sight (Recommended)**: It appears at a seeded place of its territory that no dwarf can see, so no creature pops into view.
- **Anywhere not too close**: As in Minecraft, it may appear in plain sight as long as it is at least 24 blocks from the player.
- **Only while away**: The number climbs only while the territory is not running, so a herd beside a home refills after its dwarf has been away.

**Header:** `L11 hours` (decision L16)

**Question:** Creatures live in territories placed by the seed, and nothing is sent against a home. No rule may depend on light, but a rule may read the clock. Does the hour change which creatures are out?

- **Hours by kind (Recommended)**: Each kind names the hours its members are out, so day and night show different life in the same place.
- **Attackers only at night**: As in Minecraft, where attackers come out in the dark, every creature that attacks is out on the surface only from dusk to dawn, so the day is safe.
- **Always out**: Every creature is out at all hours, so danger depends only on the place.

**Header:** `L12 hands` (decision L34)

**Question:** A tamed mount that wears a saddle obeys its rider, and riding costs no effort. What may a rider do with its hands from the seat? Striking from a seat is asked with combat.

- **Break, place and use (Recommended)**: As in Minecraft, a rider breaks and places blocks and uses blocks and gadgets from the seat.
- **Use only**: A rider uses blocks and gadgets from the seat but gets off to break or place, so nothing is built from the saddle.
- **Steering only**: A rider only steers, and every other action means getting off first.

**Header:** `L13 companion` (decision L40)

**Question:** The companion is a second dwarf that stands beside the player's dwarf and does nothing. It was built to prove a second rig, and dwarf inhabitants are deferred. What becomes of it?

- **Leaves the main world (Recommended)**: It stays in the playground and in tests as the second rig, and no dwarf accompanies the player in the main world.
- **Follows the dwarf**: As in Minecraft, where a tamed wolf follows and is brought to its owner when left behind, it follows the player's dwarf everywhere.
- **Stays as it is**: It keeps standing where the world begins until dwarf inhabitants are designed.

**Header:** `L14 word` (decision L2)

**Question:** What a creature does on its own is written as an ordered list of small units, as its abilities are, and the earlier unit that wants control wins. Elixir already uses the word behaviour for something else. What is one unit called in the glossary?

- **Instinct (Recommended)**: One reason a creature acts, such as flee, graze or obey the rider, in a word that fits a body that does not plan.
- **Goal**: As in Minecraft's Java code, where each unit is a goal, a word some plugin authors already know.
- **Behavior**: As in Minecraft's add-ons, where each unit is a behavior with a priority, at the price of confusion with Elixir's behaviours.

No further round is written. What is still open stands at the end of this page, under "Open questions (not asked)".

## Prior art

Checked on 2026-12-25. Claims marked "reported" come from search excerpts or guides and not from a first-hand source.

- **Minecraft** ([spawning](https://minecraft.wiki/w/Mob_spawning)). Creatures that attack appear by rule around the player, up to a cap of 70, and vanish at once beyond 128 blocks. Most creatures that do not attack are placed when terrain is generated and never vanish. Their cap is 10, and the survivors keep it full, so a cleared area is reported to stay empty. This is why L13 and L14 recommended territories that refill.
- **Minecraft, what creatures give** ([drops](https://minecraft.wiki/w/Drops), [egg](https://minecraft.wiki/w/Egg), [milk](https://minecraft.wiki/w/Milk_Bucket), [horse](https://minecraft.wiki/w/Horse), [hunger](https://minecraft.wiki/w/Tutorial%3AHunger_management)). A creature that dies vanishes after a moment and its drops lie as items, which are reported to vanish after five minutes in a loaded place. A chicken lays an egg item every 5 to 10 minutes. An empty bucket used on a cow fills with milk. A horse that dies drops its saddle and what it wore. Actions that are not listed cost no hunger, and riding is not listed. This is the starting point of L21, L24, L32 and L44.
- **Don't Starve** ([regrowth](https://dontstarve.wiki.gg/wiki/Regrowth)). Creatures belong to homes such as burrows and herds, which makes the ecology easy to read. A burrow that is dug up is reported to be gone for good in the single-player game. The multiplayer version added regrowth, which pauses near a player. This is why a territory is an area and not a breakable object.
- **Valheim** ([spawning](https://github.com/Valheim-Modding/Wiki/wiki/Spawning)). It mixes single spawners placed with the world and rules by biome, time of day, weather, height and progress. Creatures tied to the night vanish at dawn, reportedly even one the player is halfway through taming. This supports reading clock and weather (L16), and it is why a creature with a bond is saved one by one (L20).
- **Rain World** ([development log](https://candlesign.github.io/Rain-World-Devlog/Pages/033)). Creatures move coarsely between rooms while off screen. Its makers wrote that the coarse and the full simulation disagreed, and that the ecosystem "can churn out situations that are impossible for the player to beat". This is why L10 stops at two states and L15 simulates nothing.
- **Mounts on the ground** ([Breath of the Wild](https://play.nintendo.com/news-tips/tips-tricks/how-to-tame-horses-in-legend-of-zelda-breath-of-the-wild/)). In Breath of the Wild one sneaks up on a wild horse, gets on and calms it while it pulls its own way. A horse that is not registered returns to the wild, and the whistle only works when the horse is near. In Minecraft, as guides report, a horse is tamed by getting on until it stops throwing its rider, food speeds that up, and a saddle is needed to steer. In Valheim, as guides report, a creature is tamed by feeding over time, needs a saddle and has stamina of its own. So sneaking up, a passenger stage and food are proven steps (L29, L30). A mount that will not come when called is the complaint to design against (L32).
- **Minecraft, riding and walking** ([taming guide](https://www.pcgamer.com/how-to-tame-a-horse-in-minecraft), [riding guide](https://digminecraft.com/getting_started/how_to_tame_horse.php), [walking](https://minecraft.fandom.com/wiki/Walking)). Checked on 2026-12-26 through search excerpts, so all of it is reported. A horse is tamed by getting on again and again until it stops bucking, and food speeds that up. A tame horse without a saddle cannot be steered. A rider can use items and place blocks from the saddle. Striking from the saddle was not confirmed. A player walks at about 4.3 blocks a second. How fast Minecraft's attackers move was not found, so this page claims nothing about it. Not checked this pass: that creatures push each other apart, the 24 blocks a new creature keeps from the player, and the words "goal" and "behavior" in Minecraft's code and add-ons.
- **Flying mounts** ([report](https://www.pcgamer.com/blizzard-confirms-mounted-flight-wont-be-added-to-warlords-of-draenor/)). The lead designer of World of Warcraft said that flight had a negative effect on the game over the years. The studio removed it from new zones as an experiment and then gave it back as something to earn. This is why L35 recommends a wing that must keep moving and not free flight.
- **Companions** ([wolf](https://minecraft.wiki/w/Wolf)). Tamed wolves in Minecraft teleport when more than 12 blocks from their owner. Reported failures are suffocating or falling to death after a teleport and being left behind by fast flight. This is why L40 prefers a companion that rides to one that follows.
- **Hooks on creatures** ([Halo](https://www.halopedia.org/Grappleshot), [Sekiro](https://sekiroshadowsdietwice.wiki.fextralife.com/Grappling+Hook+Attack), [Just Cause](https://justcause.fandom.com/wiki/Protec_Grappler_G3)). Halo Infinite and Sekiro always move the player to the creature, and Sekiro allows it on some creatures only. Just Cause 2 pulls people to the player. Minecraft's fishing rod is reported to hook any creature and tug it toward the player. So a kind may refuse (L41), and weight, decided since, says who moves (L42).

## Open questions (not asked)

Hannah is done with questions for this meeting. Each of these has a default that holds until the feature is about to be built, and each is asked then.

Hannah's later idea:

1. **Should creatures get tired, so that a chase ends by itself?** Default: no, only dwarves have needs. Waits for: Hannah to take it up ("we should evaluate making creatures tired in the future", point 31). Not designed.

Opened by X1 and the answers to Round 2:

2. **How fast does a territory's count climb while its place runs (L14)?** Default: one member for each day that the place runs, so a group of five is back after five days spent near it. Waits for: the first slice with a creature that can die.
3. **What does "no dwarf can see" test, for a new member (L14)?** Default: no clear line from any character a player drives to the seeded place, and at least 24 blocks between them. Waits for: the same slice.
4. **What happens to a seeded place that a dwarf built over or dug away (L14)?** Default: it is skipped while its ground no longer fits the kind, and a territory with no fitting place left gets no new members. Waits for: the same slice.

Readings Hannah has not confirmed:

5. **Are far creatures shown standing still where the world is shown and does not run (L12)?** Default: yes, read from W1. The first slice may show nothing and add the still figures after. Waits for: changing-world's setting for how far the world runs.
6. **Is every creature driven through the same input, by one controller at a time (L1)?** Default: yes, read from issue #151 and Q27. Waits for: the first creature slice.
7. **Do the first creatures steer locally, with no pathfinding (L6)?** Default: yes. A bounded path query comes with the first creature that must reach a place (L7). Waits for: such a creature.
8. **What does a creature notice (L3)?** Default: creatures within a distance its instincts declare and in a clear line, known by tags. Sneaking shortens the distance. Never light. Waits for: the first instinct that flees or chases.
9. **How many creatures are awake at once (L10)?** Default: about 128, nearest groups first, tame creatures always. Waits for: a measurement with the first herd.
10. **In which order are the first creatures built (L36)?** Default: the grazer, the horse, one creature in each other realm, the two other descendants. The first creature that attacks comes when combat's second step is built. Waits for: Hannah's order of slices.
11. **How does a dwarf get on and off (L33)?** Default: the right button uses an aimed creature as it uses a block (H2): it gets on, offers the selected food or fills a vessel. Getting off is a named action of its own, because a rider must still sneak to place (L34). Waits for: the horse slice.
12. **Do kinds other than mounts die for good at no health (L44)?** Default: yes, as in Minecraft, unless a kind declares that it returns (body-danger-failure D17). Waits for: the first creature with health.

For the slice that keeps creatures:

13. **How many creatures may a dwarf tame, and can it end a bond (L31)?** Default: 16, never lost by neglect, ended on purpose. Minecraft has no limit. Waits for: that slice.
14. **Can kept creatures be bred by hand, as in Minecraft?** Default: not at first. A territory refills by itself where the world runs. Waits for: that slice.
15. **What does a kept creature give, and how often (L21, L24)?** Default: as Minecraft's chicken and cow: an item every 5 to 10 minutes while its place runs, or a vessel filled on use. Waits for: that slice.
16. **Do the individuals of a kind differ, as Minecraft's horses are reported to?** Default: no, every individual of a kind is equal. Waits for: the horse slice.
17. **Does a tamed creature ever follow, or sit in a seat on a dwarf (L40)?** Default: no, a tamed creature stays where it is left. Waits for: a kind that needs it, and the path query (L7).

Content that other answers call for:

18. **Which kinds live only on magical land, and what do they drop (L18, M12)?** Default: a territory may name the least magic its place needs. The kinds wait for magic's materials. Waits for: magic.
19. **Which food without a kill does each realm have (L22, W5)?** Default: a plant under open sky on the surface and the islands, a plant of its own in the underworld, a plant of the shallow shelf in the ocean. Waits for: changing-world's plants and the third slice of body-danger-failure.
20. **How does a kind name its sounds (W13)?** Default: a kind lists sound recipes for a few moments: a step, a call, a hurt. Waits for: changing-world's contract for sound.
