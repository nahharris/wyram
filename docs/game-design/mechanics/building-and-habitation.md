# Building and habitation

Proposals for review. Nothing here is agreed until the Agreed section says so.

**Changed since, by the [combat session](decisions.md#combat-design-session-2026-12-26):** a tap of the right button uses, and a hold charges or consumes (G13). Text below that says otherwise is older.

**Changed since, by the [survival mechanics session](decisions.md#survival-mechanics-session-2026-12-29):** the inventory is Minecraft's, with slots and stacks of up to 128. The pack has no volume, a hot bar slot really holds its stack, and there is no table by material (SV12). The step key and the row per material (H6) are open again until there are cuts. Text below that says otherwise is older.

This team owns what makes a place a home or a workshop, the builder's side of forms, and the hand: what the two mouse buttons do. Words follow the [glossary](../../../GLOSSARY.md) and the words of collect-carry-make: material, form, cut, piece, part and pack. The code was read at commit `e3cf0d69` on 2026-12-25. The Surface docs named below are unmerged and live in the `wyram-surface-biomes` checkout. This version follows every decision in [decisions](decisions.md) to its end, X1 to X4 included. It is the closing version for this meeting: both rounds are answered, and what is still open is listed at the end. Decision numbers D1 to D25 are kept so that other studies can quote them.

The proposal rests on two ideas.

- **The game knows pieces and places. It never knows buildings.** A piece is one placed block that does something. A place is a position that can answer plain questions about itself. A house is what the player means by the pieces they put together.
- **A camp is the smallest home.** One piece, the one a dwarf sleeps at, makes a place a home. A nomad and a settler use the same piece. A home is a camp that grew.

## What exists

| Area | Today | Where |
| --- | --- | --- |
| Placing and breaking | Instant, within 6 blocks plus 1.5 of slack. Placing goes into air or into a block without collision, never into a body or where its next step takes it. Breaking works on every block, bone and bedrock alike. Nothing is spent and nothing is gained. | `apps/wyram_engine/lib/wyram/engine/player_edit.ex` (lines 12, 39 to 57) |
| Who may edit | Only the character whose id is `"player"`. Round 0 asks for rules per character. | `player_edit.ex` line 61, called from `apps/wyram_engine/lib/wyram/engine/characters.ex` line 83 |
| Saving | A region applies an edit at once and saves it about a second later. Edits survive a restart. | `docs/architecture.md` |
| Supply | A panel named "Blocks" lists every block in three columns. A click or a drag puts one into a hotbar slot. No search, no grouping, no count. | `native/crates/wyram_client/src/hud.rs` (lines 319 to 359) |
| The hand | Left click breaks, right click places. Nine hotbar slots, chosen by 1 to 9 or the wheel. E opens the panel. F and R belong to the hook. Q, C and V are taken. No key uses a block. | `native/crates/wyram_client/src/hotbar.rs`, `hud.rs` (lines 52 to 79) |
| Aids | None. No picking of the aimed block, no turning of a piece, no line, no copy, no undo. | `hud.rs`, `hotbar.rs` |
| Shapes | Full cubes and connecting blocks. No block declares an orientation. | `docs/plugins.md`, "Authoring blocks" |
| Building materials | 43 blocks. Wood is one generic log with leaves, root and branch. No boards, no worked pieces. Bone has a weathered block and a bright one in four shapes. | `plugins/wyram/lib/blocks/` |
| Cover | The client already knows what is under a roof. Rain stays out of caves and houses. The engine knows nothing of it. | `docs/lighting.md`, "Underground" and "Rain and lightning" |
| Water | Placing water makes a source that stays until someone edits it. The sea is filled with sources and is the only water the generator makes. There is one water. The ponds, brooks and falls of the sky islands are pictures, not liquid. Rain falls only below the rain clouds near 600. reaching-the-realms reports that the underworld is kept dry. I did not check that. | `docs/plugins.md`, "How liquids look and flow"; `docs/world-generation.md`; `plugins/wyram/lib/blocks/skies.ex` |
| Food and fire | None. No block burns, cooks, stores or grows. | brief, "Absent entirely" |
| Bodies | The standing dwarf is six eighths wide and eleven eighths tall. One idle companion exists. No creature can be ridden or kept. | `plugins/wyram/lib/characters.ex` |
| Home | None. The player starts on the surface by the game's spawn policy. No place is remembered. | `characters.ex` line 280 |

## Settled before this study

Decided by Hannah ([decisions](decisions.md)):

- Round 0. Hunger and thirst exist. Warmth is not a need for now. One human player per world, and rules are written per character. There will be a glider and mounts. The world runs only near the player. The catch-up for far places that Round 0 added was taken back by X1.
- Meeting 1. Creative and progression are two ways to play the same world, with one set of rules. Creative waives every cost, harm, hunger and thirst. Everything carried is a piece, a material in a form. Collecting takes a short time by toughness, and the technique decides the yield. Nothing made wears out. The pack is limited by volume and is very large, no stack has a size limit, and a hotbar slot is a shortcut linked to a kind. Simple shaping is done by hand from a list, and every change of substance happens at a station. Rock, sediment and bone never come back, and living things regrow only from a living part.
- Meeting 1, second round. Each cut is its own worked form: a slab, stair, post, beam or panel is made ahead and carried as its own kind. The amount of a kind is always shown, as an amount and not as a volume. There are slots for armor and for gadgets, and weapons and tools sit in the hotbar like building blocks. A shortcut keeps its kind when the amount runs out, and is set by dragging from the pack or by picking the aimed piece. A store, a station and a mount's bags are each a holder with its own room. The pack holds about 4,000 blocks. The glossary gets material, form, cut, piece, part and pack.
- Meeting 1, third round. A cut is made by crafting. There are no offcuts, and things can be cut further. A recipe may ask for a specific material or for a tag. A gadget is an item that is equipped, in creative play too.
- Correction on dropped items. Items lie in the world as in Minecraft. A dwarf can drop items, breaking something drops it, and a dropped item vanishes after a time. A dwarf that fails drops everything it carries and wears, at the place where it failed.
- Working rule. When Hannah says "like Minecraft", the Minecraft behaviour is taken whole, unless a project rule forces a difference.
- Meeting 2 and its second round. Health comes back slowly, only while a dwarf is neither hungry nor thirsty. An empty need lowers health to about a quarter and never kills. Thirst lasts about 24 minutes and is answered by drinking from any water with bare hands. Hunger lasts about twice as long and is answered only by food. Only dwarves have the two needs at first, so mounts never starve. A dwarf out of health returns to a camp it set by resting on safe ground: a key press at first, a bed or hearth once homes exist. A dwarf is tired from the moment either need falls below a third: its health stops coming back, it cannot run, and later it breaks blocks slower and hits with less strength. Effort consumes hunger and thirst.
- Answers by dialog, cross-team (Q1 to Q6). An ability is one thing a creature does or undergoes. Nothing kept gets worse, except that a hearth or furnace burns fuel. A dwarf never carries a water source. Any water quenches thirst. Sleeping jumps to morning. What else jumped with it was taken back by X1 and X4.
- Answers by dialog, body (Q7 to Q13). Effort costs per action, as in Minecraft. Breaking, sprinting, jumping, swimming and attacking cost. Placing and riding are free. Climbing, rolling and working a crank cost, and the hook is free. A tired dwarf collects and strikes at three quarters of strength.
- Answers by dialog, collect (Q14 to Q20). A dropped item is a pile that falls straight down and rests. It is picked up by walking near, and vanishes after five minutes of the time its place runs. X drops one piece of the selected kind, Ctrl+X the whole amount. A full pack leaves the rest lying. A cut loses the parts it does not need: one block gives one stair. There are three gadget slots and four armor slots, and the hook is a gadget like any other. Tools have no ladder: the kind of tool decides what it breaks.
- Answers by dialog, blocks (Q22 to Q29). Every shaped block is declared by hand as its own block. The first shapes are the layer, the stair and the cross, with custom models from the start. A block that loses its support breaks and drops its item, loose material falls place by place, and nothing has structural strength. A block may hold things and answer a use, and a broken holder drops what it held. Use, breaking and placing are abilities that any creature can be given. Each effect a block gives a body is its own capability, designed by its own team. Fire spreads and burns blocks, as in Minecraft.
- Point 30. Random ticks happen while a place is loaded. The rest of point 30, the draw for a place that was away, was taken back by X1.
- Answers of 2026-12-26 on this study's Round 1 (H1 to H8). They are listed under "Agreed".
- Answers of 2026-12-26 from other teams that bind this study:
  - Body. Time empties both needs, and actions cost on top, with thirst falling twice as fast as hunger (B1, B2). A dwarf may sleep at any time, and a sleep by day jumps to the next morning (B4). A body that touched fire burns on for 8 seconds unless water or rain puts it out (B5).
  - Blocks. A fire waits with its place (K1). Lava lights what burns beside it (K2). A custom model holds at most 4 drawn boxes, 2 sheets and 2 boxes that collide (K3). Stairs and slabs are walked up without a jump (K4). A door is one item, two places tall as two linked halves, and each door of a double door opens by itself (K5).
  - Changing world. A bolt lights what burns where it lands, and rain puts most such fires out (W2). Weather lays real layers of snow, ash or sand and takes them away again (W3). Grass creeps onto bare earth, and trees need planting (W4). Surface food plants grow only with nothing overhead (W5). Sheltered means a roof overhead and something solid upwind (W7).
  - Life. A plugin names an action with a suggested key (L4). A mount must be tamed and saddled, and it waits where it was left (L5, L6). The first creature that attacks chases a dwarf it has noticed (L8).
  - Reaching. No drinkable water is promised anywhere (R6). Coordinates, a map and a compass are there from the start (R8).
  - Combat. A strike lands at the click and then needs a cooldown, and it hits what its shape touches (F1, F2).
  - Engineering. Machine components break and place blocks (E3). A hopper takes in items lying on it and passes them to the next holder (E4).
  - Collect and magic. Each kind of station declares how it is worked (C1). Magic finds water and holds it in place, and never makes it (M6).
- Answers of 2026-12-26, second set, that bind this study:
  - X1. Everything that depends on ticks happens only where the world runs. Nothing catches up, and a sleep catches nothing up. This takes back point 30, the catch-up of Q24 and the growth and stations of Q6.
  - X4. A sleep moves the clock and the weather and nothing else. Hunger, thirst and health stay as they were.
  - This study's Round 2 (H9 to H12), listed under "Agreed".
  - Collect. A drop may be by chance (C4). A layer that weather laid gives its material (C5). A recipe appears when one ingredient is held (C6). Shortcuts change only when the player sets them (C7).
  - Blocks. Flowing lava that water touches becomes stone (K7).
  - Life. Bodies nudge each other apart (L9). A new member of a territory appears only out of sight (L10). A rider breaks, places and uses from the seat (L12). "Instinct" is the word for one reason a creature acts (L14).
  - Changing world. Rain leaves puddles that quench thirst (W9). Only solid blocks count as overhead, so leaves and glass let the sky through (W10).
  - Reaching. The camp shows as a mark on the map, and the compass points to it (R10, R11). The start may be far from water (R13). Some halls of the underworld hold a lake (R14).
  - Combat. Tools strike too (F10). The shield is a gadget, raised while a weapon is selected (F12). A mount whose health runs out dies for good (F13). For a creature that chases, the way out is a gadget (point 31).
  - Engineering. A wire carries the signal (E7). Attached blocks move step by step (E8). A pump moves counted water through pipes into tanks (E10).

From the docs:

- The player "can roam as a nomad, build a home". Source: `world-vision.md`, "The player promise".
- Building and habitation grows by "new forms, environments, material expression and useful spaces". Source: `resources-and-creation.md`, "Composable creation domains".
- Every release decides "what makes the place worth inhabiting, how a dwelling/workshop works, and which long-term needs remain deferred". Source: `roadmap.md`, "Frontier release pattern".
- Each realm must give reasons to make a home there. Source: `world-vision.md`, "Four connected realms".
- Scenes are composed at three scales. "A small workshop inside a rib makes the rib's scale legible." Source: `world-vision.md`, "A world that shrank".
- Remains used as architecture follow the resource rules. Landmarks are not assumed indestructible. Source: `world-vision.md`; `resources-and-creation.md`, "Extraction and abundance".
- Material and form are separate. Timber keeps its species through every cut. Source: `surface-palettes.md`, "Agreed direction"; ADR 0010.
- A first shelter must be possible without a rare find, a colossus or one particular tree. Source: `surface-palettes.md`, "A walk that ends with a workshop".
- Thin cover needs support. Thin trim needs a backing. Placing never silently erases a plant. Source: `surface-palettes.md`, "Form and contact"; `woodland-details.md`.
- What a player builds keeps its shape at every graphics setting. Source: ADR 0012.
- Acceptance asks for a home in every first release: S1, U1, O1 and K1. Source: `roadmap.md`.
- Light is only presentation. The decline does not go on during play. Cities and dwarf inhabitants wait. No process per block. Source: the shared brief.

## Agreed

Decided by Hannah on this study's two rounds (2026-12-26, by dialog):

- **H1.** A bed and a hearth can both be slept at. The one slept at last holds the camp.
- **H2.** The right button uses the aimed block first. While sneaking it places or braces instead.
- **H3.** With a weapon selected, holding the left button breaks the aimed block at the speed of bare hands.
- **H4.** The right button drinks from aimed water only when the selected shortcut is empty or greyed. A tool or a weapon blocks drinking.
- **H5.** A piece that is only turned is the same kind. A beam set upright is a post, and a panel laid flat is a board.
- **H6.** All four building aids: the step key, holding to keep placing, the ghost, and one row per material on the pack screen.
- **H7.** In the Wyram game only dwarves, among creatures, break and place blocks at first.
- **H8.** Nothing is sent against a home.
- **H9.** A sleep needs no shelter. A bed or a hearth is slept at wherever it stands.
- **H10.** A station may name plain tests of its place.
- **H11.** No plans. Only the one-piece ghost exists.
- **H12.** No volume tools in creative play. It stays one piece at a time.

## Open decisions

None is open for Hannah. Every decision below is decided, and what follows from it is written under its number. What is still open is gathered at the end, under "Open questions (not asked)".

```
Decided
  D1  What the game knows about a building    W7, W10
  D2  What a dwarf sleeps at                  H1, H9, B4, X4
  D3  What a home provides                    Q3, Q4, Q8, Q9, R6, W9, E10
  D4  Time away                               X1, X4
  D5  Keeping a mount                         L5, L6, F13
  D6  Whether anything falls                  Q25
  D7  First cuts                              H5, Q17, Q22, Q23, K3
  D8  The hand                                H2, H3, H4, Q15, C7
  D9  Building aids                           H6, H11, H12
  D10 Whether a station depends on its place  H10
  D13 What opens a cut                        crafting, Q17, Q20
  D17 What comes to a home                    H7, H8, E3, L8, point 31
  D19 Placing is an ability                   Q27, L12
  D21 Fire and the home                       Q29, K1, K2, W2, B5
  D22 Weather's cover on a home               W3, C5
  D23 Sleep and shelter                       H9
  D24 Plans                                   H11
  D25 Volume tools for creative play          H12

Partly open, see "Open questions (not asked)"
  D11 The garden
  D12 The other pieces of a home
  D14 Bone and ancient wood for building
  D15 Standing where you build
  D16 Light and openings
  D18 Dry rooms, floors over the void, water on islands
  D20 What a store is for
```

### D1. What the game knows about a building

Decided (W7). "Sheltered" is two plain tests for any place: something overhead, and something solid upwind within a few blocks. It is one meaning for every team. Only solid blocks count as overhead: leaves and glass let the sky through (W10). No room is detected and no area is declared. A cave, a rib, an overhang and a hut all count.

So the game knows pieces and places, and never buildings. A house, a stable and a workshop are the player's meaning. Region actors own 4 by 4 chunk columns, so a room search would cross owners and run again after every edit near a wall. The homes the docs describe are open by nature: a floor "between the flutes" of a hollow trunk, a landing over a brook, a workshop inside a rib. A room rule would have called all of them broken.

changing-world proposes how the engine answers the roof test: each region keeps, for every column, the height of the highest block that stops rain (its D2). Declared areas can return with cities, which have boundaries.

### D2. What a dwarf sleeps at

Decided (H1, H9, B4, X4). A bed and a hearth can both be slept at, and the one slept at last holds the camp. Either is slept at wherever it stands, with no shelter needed. A dwarf may sleep at any time, and a sleep by day jumps to the next morning. A sleep moves the clock and the weather and nothing else. Hunger, thirst and health stay as they were, and no plant, station or fire moves.

So a sleep does three things: it passes the night, it changes the weather, and it sets the camp. It does not feed, heal, grow or cook anything.

The camp on the screen. The compass is a bar at the top that points to the camp, and the bed or hearth slept at last shows as a mark on the map (R10, R11). reaching-the-realms owns the screen.

What follows, worked out from the decisions. The readings that Hannah has not confirmed are listed again under "Open questions (not asked)".

- **A hearth is slept at lit or cold.** collect-carry-make reads the fuel decision as Minecraft's furnace: a hearth burns fuel only while it cooks, and an idle hearth burns nothing (its 32). So a hearth is cold most of the time, and no condition is set.
- **A cold hearth holds the camp.** The camp is a place the dwarf remembers, not a state of the fire. It is lost only when its piece is gone or blocked.
- **One use, two meanings.** The right button uses the aimed block first (H2). A hearth is a station, so its use opens it. The hearth's screen offers the sleep. A bed has one use, which is the sleep.
- **What the bed is for.** In the sleep itself the two pieces do not differ. A hearth is a station with fire and comes with the first stations. A bed is made by hand with no station, so it is the first piece a dwarf can sleep at.
- **The last one slept at.** Several beds and hearths may stand in the world. Each sleep moves the camp to the piece used.
- **When the piece is gone.** body-danger-failure says it, from Minecraft: with the camp gone or blocked, the dwarf comes back where it first entered the world. An older bed does not take over. Fire burns blocks (D21), so a wooden home can take the camp with it.
- **The bed is two places long.** A standing dwarf is 11/8 tall. A bed is one item that lies over two places as two linked halves, as Minecraft's bed does, by the rule decided for the door (K5).
- **The size of the models.** A custom model holds at most 4 drawn boxes, 2 sheets and 2 boxes that collide (K3). A bed half and a hearth must each fit that.

The capability. By Q28 each effect a block gives a body is its own capability, designed by its own team. "Can be slept at" is this team's. A block declares it, and it answers a use by a creature that has the ability to sleep. The engine then sets that creature's camp to the place and moves the clock to the next morning. Any plugin's block can declare it: a bed, a hearth, a hammock, a nest. What safe ground is belongs to body-danger-failure (its D29).

Why a camp near the work. A dwarf that fails drops everything where it failed. The five minutes of a dropped pile run only where the world runs. So the clock does not punish a far camp. The walk does. A bed set down near the work makes the way back short.

### D3. What a home provides

Settled by decisions. What follows from them:

| Need | On the road | At home | Decided by |
| --- | --- | --- | --- |
| Drink | Any water the land has: the sea, a river, a lake, a puddle after rain. None is promised, and the start may be far from water. | The home stands beside water, or brings it by a channel, a rain catcher, a vessel filled by hand, or a pump with pipes and tanks | Q3, Q4, R6, R13, W9, E10 |
| Cook | A hearth set down for the night | The hearth, which burns fuel while it cooks | Q2 |
| Sleep | A bed or a hearth set down anywhere | The same pieces | H1, H9 |
| Keep things safe | Nothing. What is carried and worn drops at a failure. | A store (D20). Everything stored is untouched by a failure. | The correction on dropped items |
| Grow food | Forage | A garden under the open sky or under glass (D11) | W5, W10 |

A home is the easy way to meet a need and never the only way. Every row has a road version.

Water decides where a home stands. Thirst returns about every 24 minutes at rest, and actions empty it twice as fast as hunger (B1, B2). A dwarf never carries a source (Q3). A home in dry country lives on built work. The decided ways are a channel, a rain catcher where rain falls, a vessel filled by hand, and a pump that moves counted water through pipes into tanks, as in the Create mod (E10). Some halls of the underworld hold a lake or a seep (R14). Magic can find water and hold it in place, and never makes it (M6).

Effort. Placing is free and breaking costs (Q8, Q9). So laying a floor never makes a dwarf hungry, and clearing a site does. A tired dwarf breaks at three quarters of strength and places as well as ever.

A sleep and the needs. A sleep leaves hunger, thirst and health as they were (X4). So a bed asks for no water or food beside it, and a sleep is never a way to wait out a need.

A home works only where the world runs. See D4.

### D4. Time away

Decided (X1, X4). Everything that depends on ticks happens only where the world runs. Nothing moves while its place is away, and nothing catches up when it loads again: no growth, no grass, no fire, no cover of weather, no station that works alone, no fuel, no machine and no hopper. A sleep moves the clock and the weather and none of these. How far the world runs is a setting of its own (W1). Earlier versions of this section described a catch-up for places that were away. It is taken back, with every number built on it.

Nothing kept gets worse (Q2). Nothing spoils or withers, and kept creatures never go hungry. A hearth burns fuel only while it cooks.

For a home this means:

- **A home works only while its dwarf is within the distance the world runs.** A pot left cooking, a garden and a mill all stand still when the dwarf walks out of that distance. They go on from where they were when it comes back.
- **A home is found exactly as it was left.** It has not grown, finished, burnt down or snowed in further. A home that was burning is still burning, and no further along.
- **Waiting is done near home.** A sleep does not finish a station or ripen a plant. What takes time is best set going where the dwarf will be: beside the build, the mine or the workshop.
- **A second home stands still.** A dwarf with homes in two realms keeps both without loss. Each works only during the visit.
- **Dropped piles** follow the same rule. Their five minutes run only where the world runs.

The sky, the hour and which weather a place has follow the clock, and not ticks.

### D5. Keeping a mount

Decided (L5, L6, F13). As in Minecraft, a mount waits where its dwarf got off or failed, and the dwarf goes back for it. A creature must be tamed and must wear a saddle before it can be steered. A mount whose health runs out dies for good and drops its saddle. The tether this team proposed is withdrawn. A mount that waits needs no piece to hold it.

What that gives a building:

- **A home is where a good mount is left when the way is dangerous.** Nothing is sent against a home (H8), and a mount never starves. So a stable has a job with no rule of its own: it is a known, safe place to leave a mount. No stable is detected.
- **Openings.** A mount that walks needs an opening its body fits and a floor it can stand on. A ridden mount needs the height of both bodies. Its own collision checks it. A mount that flies needs a place under open sky with room to land.
- **Doors.** A door is two places tall and one wide, and each door of a double door opens by itself (K5). A mount wider or taller than that needs an open arch, or a gate that is a later piece.
- **Building from the saddle.** A rider breaks and places blocks and uses blocks from the seat (L12). A mount is then also a place to build from.

### D6. Whether anything falls

Decided (Q25). A block that loses its support breaks and drops its item. Loose material falls by opt-in, one whole place per step, rests as a block, and drops as an item only where it cannot rest. Nothing has structural strength. So a floor reaches out from an island freely, and a bridge to an island is a matter of material and reach. The world itself floats, and no rule had to exempt it.

### D7. First cuts and where they are judged

Decided. Each cut is its own worked form, crafted and carried as its own kind (Meeting 1). Every shaped block is declared by hand as its own block (Q22). The shapes are the layer, the stair and the cross, with custom models (Q23) of at most 4 drawn boxes, 2 sheets and 2 boxes that collide (K3). A cut loses the parts it does not need (Q17). A piece that is only turned is the same kind, and the aim decides how it lies (H5). Stairs and slabs are walked up without a jump (K4).

This team's list of first cuts, which blocks-that-do-things asks for:

| Piece | Shape | Parts | What it builds |
| --- | --- | --- | --- |
| Full block, not a cut | The cube, in a form such as planks or dressed stone | 8 | Walls, piers |
| Slab | A layer, half a block thick, against any face | 4 | Floors, roof pitches, low walls |
| Stair | The stair, four facings, upright or inverted | 6 | Steps, eaves |
| Beam | One box along the span it is aimed along. Set upright it is a post. | 2 | Frames, rails, bridges |
| Panel | A layer two eighths thick, against any face. Laid flat it is a board. | 2 | Thin walls and decks, shutters |

The parts of the beam and the panel are the two that blocks-that-do-things works with. It owns them.

First in one wood and one rock. That is eight declared blocks beside the two full blocks. The first pieces of a home that need a model of their own are the bed (two linked halves), the hearth, the store and the door (K5). Each must fit the budget of K3.

What the answers mean for a builder:

- One block gives one stair, and two parts are lost. A stair cut wrong can be cut further into a slab, and loses again. So a builder counts before crafting. The amounts for a slab and a panel are collect-carry-make's to state (its 41).
- Nothing is joined back up into a block. Two slabs placed in one place are a doubled layer that drops two slabs.
- No key turns a piece. The ghost shows how it will lie before the click (H6).
- A door is its own item (K5). It is not built from panels.

Where the cuts are judged: in creative play, by building the brook workshop of `surface-palettes.md`: flags, oak boards on stone piers, a low room with a pitched roof. In creative play the cuts come from the creative inventory, so the scene can be walked before recipes and the collection loop exist.

### D8. The hand: what the two mouse buttons do

Decided (H2, H3, H4, Q15, Q27, C7). life owns how an ability declares a named action, and a plugin names each action with a suggested key (L4).

| The hotbar selects | Left, held on a block within reach | Left, otherwise | Right, on a block that answers to use | Right, otherwise |
| --- | --- | --- | --- | --- |
| An empty or greyed shortcut | Break by hand | Whatever the body can do | Use it. On water: drink. | Nothing |
| A building piece | Break by hand | Whatever the body can do | Use it. Sneaking places instead. | Place, also into water |
| A tool | Break with its technique | Strike, harder than a bare hand (F10) | Use it | Nothing |
| A weapon | Break at the speed of bare hands | Strike | Use it. Sneaking braces instead. | Brace |

The rules behind the table:

- **Left.** Holding the left button on a block within reach breaks it, whatever is held. What is held changes only the time and the yield. Otherwise the left button strikes. A strike lands at the click and then needs a cooldown (F1), and it hits every creature its shape touches (F2). So a click at a wall with a weapon swings at what stands in front and does nothing to the wall, and a hold breaks it.
- **Right.** The right button uses the aimed block if it answers to use. Otherwise it is the act of what the hotbar selects: place a piece, brace a weapon. Sneaking skips the use.
- **Drinking.** Water answers to use only when the selected shortcut is empty or greyed. A tool or a weapon blocks drinking.
- **Shortcuts.** A shortcut changes only when the player sets it (C7). A free one stays free, and a new dwarf sets its first shortcut before it can place. So a dwarf that leaves one shortcut unset always has the empty hand to drink with.
- **Dropping.** X drops one piece of the selected kind, and Ctrl+X the whole amount (Q15).
- **Gadgets.** A gadget is worked by its own key and claims no mouse button. The shield is a gadget that is raised while a weapon is selected (F12). combat says how the brace raises it.
- **Riding.** A rider breaks, places and uses from the seat (L12), by the same rules.

Use: open a door, sleep in a bed, open a hearth or another station, open a store, get on and off a mount.

Contract. There are three named actions: first, second and use. An ability says which one starts it. What is held and what is aimed at decide which ability answers. The left button is first. The right button asks for use, and falls through to second when the aimed thing has no use or the character sneaks. An instinct asks for an action by name. No ability and no creature is named in the engine.

The screen. The hot bar is vertical and centered along the left edge. The survival first pass moves the held item into the dwarf's chosen hand. See reaching-the-realms for layout and collect-carry-make for shortcuts.

Known costs, accepted with the answers. A piece is placed against a door or a store only while sneaking. A right click meant to brace opens a door that stands in the aim. Left Shift is sneak, and it also dives and lets out rope.

### D9. Building aids

Decided (H6, H11, H12). There are four aids, in both ways of play. There are no plans and no volume tools.

| Aid | What it does |
| --- | --- |
| Step | One key moves the selected shortcut to the next cut of the same material that the dwarf carries. The shortcut then shows that kind and its amount. It crafts nothing. |
| Hold to keep placing | Holding the button places piece after piece as the aim moves, until the amount runs out. As in Minecraft. |
| Ghost | The piece shows faintly where and how it would stand, before the click. |
| Row per material | On the pack screen each material is one row with the amount of every form and cut. The screen is collect-carry-make's. |

Decided before: picking. A shortcut is set by dragging from the pack or by picking the aimed piece, as the exact kind.

Shortcuts change only by hand (C7). The step key and the pick are both a press by the player, so this team reads them as setting a shortcut by hand. Neither ever happens by itself.

What the aids stand on. Every piece is a material in a form, so a cut names its material even though its block is declared by hand (Q22). The ghost also shows how a turned piece will lie (H5), which is why no key turns a piece.

What dropped items mean for a builder. A misplaced piece is broken, which takes its time and costs effort. Its item lies as a pile and is picked up by walking near. A piece broken over the void falls out of the world. Placing is free. So a mistake seen before the click costs nothing, and one seen after costs time and food.

A large build is counted in the head (H11). Two things help the count: the row per material, and the recipe list, which shows what a recipe still misses (C6).

All of it is client work: the hotbar lives in the client, and a request to the engine names a kind.

### D10. Whether a station depends on its place

Decided (H10). A station may name plain tests of its place, so each realm has work that is done best there and a reason to build a workshop in it. Where a test fails the station does not work, and it says why.

The tests a place can answer. None reads light, and none names a biome.

| Realm | What a place there can answer |
| --- | --- |
| Surface | Open to the sky. Rain reaches it. Open to the west at dusk. |
| Underworld | A roof overhead. Depth below the land. Lava or water beside it. |
| Ocean | Standing in a liquid, and how deep. |
| Skies | Height. Above the rain clouds. |
| Any | Neighbours by tag. Strength of magic (ADR 0008). |

Two tests exist by decision: nothing solid overhead, which food plants use (W5, W10), and sheltered, which is a roof overhead and something solid upwind (W7). Each kind of station declares how it is worked (C1). A test of its place is one more line of that declaration.

How this team would use it: sparingly, and one test at a time, added when a station first needs it. A test never names a biome. Lantern Bark needs a face open to the west at dusk, not Woodland, and that is what lets it travel. Which stations test their place is open, and collect-carry-make owns the stations.

### D11. The garden

Decided so far. Surface food plants grow only with nothing overhead (W5). Only solid blocks count as overhead: leaves and glass let the sky through, so a glasshouse grows food and a berry under a tree bears again (W10). Food underground must be plants of its own. A plant grows by ticks, and only where the world runs (X1). It does not grow while its dwarf is away or asleep. Grass creeps onto bare earth, and trees need planting (W4). Every realm has a food that needs no kill (L3).

For a builder:

- **A garden belongs where the dwarf spends its time.** It grows only while the dwarf is within the distance the world runs. A garden at a far home stands still.
- **A glasshouse works.** A roof of glass lets a food plant grow. Whether the same roof keeps rain and cover off the bed is open.
- **A hall underground** grows only the underworld's own food plants.

Proposal: a garden is food plants transplanted onto the right ground, and it never needs tending. life owns which plants are food. changing-world owns how long a plant takes to bear again.

### D12. The other pieces of a home

| Piece | What the builder needs from it | Owner |
| --- | --- | --- |
| Bed | Is slept in and holds the camp. Two places long. Made by hand. | This team (D2), collect-carry-make |
| Hearth | Cooks, burns fuel while it cooks, and can be slept at. Lights nothing beside it. | blocks-that-do-things D15, collect-carry-make 27 and 32 |
| Store | See D20. A hopper feeds it and empties it (E4). | blocks-that-do-things D14 |
| Door | One item, two places tall, as Minecraft's (K5) | blocks-that-do-things D9 |
| Vessel, channel, rain catcher, tank | Brings water to a home away from water. A pump fills a tank through pipes (E10). No source is carried (Q3). | blocks-that-do-things, engineering |
| Station | Does work, as its kind declares (C1). May test its place (H10). | collect-carry-make 16 |
| Lamp | Lights a room, as a picture | blocks-that-do-things |
| Glass | Lets the sky through to a plant (W10) | blocks-that-do-things, changing-world |

### D13. What opens a cut

Settled by decisions, and not asked. A cut is made by crafting, from the list of things made by hand. A recipe asks for a specific material or for a tag. No tool opens a cut. Tools have no ladder (Q20).

- A cut loses the parts it does not need (Q17). One block gives one stair.
- Cutting goes one way, toward smaller cuts. There are no offcuts. A wrong cut can be cut further, placed or kept.
- Nothing is joined back up into a block. collect-carry-make says so (its 41), and it is what Minecraft does.
- A broken cut drops the same cut. That is this team's reading of "breaking something drops it". collect-carry-make states it with its taking back question (its 11). A drop may be by chance (C4), so the reading is listed under "Open questions (not asked)".

### D14. Bone and ancient wood for building

Facts. G1 pieces reach 500 blocks, gray and pitted. G3 skeletons measure 30 to 60 blocks, smooth and bright. "Newer means less material of better quality." Bone never comes back once taken.

Recommendation: old bone builds, young bone crafts. Weathered G1 bone cuts like soft stone and is plentiful, so a builder can work at the scale of a monument without flooding the supply of fine material. Living inside remains spends nothing. Fire adds a point: this team asks that weathered bone does not burn (D21). Not asked in this meeting. It is listed under "Open questions (not asked)".

### D15. Standing where you build

Reach is 6 blocks, and free flight belongs to creative play. Recommendation: a cheap scaffold piece that a dwarf can climb and that breaks fast. A high home also wants an open edge for a glider. A pile falls straight down (Q14). So a piece broken over the void falls out of the world, and one broken over the sea rests at the surface (collect-carry-make 42). A builder on a high edge has to live with it. A wooden scaffold also burns (D21). A rider can also build from the seat of a mount (L12). The scaffold was not asked in this meeting. It is listed under "Open questions (not asked)".

### D16. Light and openings

A builder needs a lamp and a pane. A lamp is presentation. Decided for the pane: glass and leaves do not count as overhead, so the sky reaches a plant through them (W10). Whether glass still keeps rain, weather's cover and a bolt out is open, and changing-world owns it. Not checked: whether a blended block counts as a roof for the client's map from above today.

### D17. What comes to a home

Decided (H7, H8). In the Wyram game only dwarves, among creatures, break and place blocks at first. Nothing is sent against a home. Creatures stay where they live and enter a home only by walking in where their bodies fit.

What else changes a home, by other decisions:

- **Machines.** Machine components break and place blocks, as in the Create mod (E3). H7 is about creatures and still holds. A dwarf's own machine can change its home, and only while the dwarf is within the distance the world runs (X1).
- **Fire, weather and falling material.** See D21, D22 and D6.
- **Grass.** It creeps onto bare earth beside it (W4). A builder who wants a bare earth floor in the open must keep it bare.

What walks in. The first creature that attacks chases a dwarf it has noticed until the dwarf is far away (L8). It follows through an open door. Bodies nudge each other apart and never block (L9), so a creature in a doorway does not trap a dwarf. Fences and doors hold a creature by collision and by its abilities: one that hops a block needs a fence two high, and one without the ability to use cannot open a door. So a door closed behind the dwarf ends a chase at the wall. The decided way out from a chase is a gadget (point 31). A door near at hand is one more.

One point is open between two answers. A new member of a territory appears at a seeded place that no dwarf can see (L10). A home built inside a territory may cover such a place. It is listed under "Open questions (not asked)".

No place records who put a block there, so no rule protects "a player's pieces". The rules above say only what each actor can do to any block.

### D18. Dry rooms, floors over the void, water on islands

With D6, a floor can reach out from an island freely. How water leaves a closed space is a rule of liquids, and blocks-that-do-things owns it. Water on an island: no source is carried there (Q3). It comes by a rain catcher, by puddles after rain (W9), by a vessel filled by hand, by pipes and a tank (E10), or as water the generator puts there. None is promised (R6).

### D19. Placing is an ability

Decided (Q27). Use, breaking and placing are abilities, so any creature a plugin gives them to can do them. The rules of `player_edit.ex` move into them, and the id `"player"` disappears. Reach is a setting of the ability, 6 blocks for a dwarf. In the Wyram game only dwarves have breaking and placing at first (H7). A rider breaks, places and uses from the seat (L12).

### D20. What a store is for

A store is part of a home, and it has three reasons to exist.

- It keeps things safe. A dwarf that fails drops everything it carries and wears, and everything stored stays untouched. What a dwarf drops is not lost at once, since the five minutes of a pile run only where the world runs. It is lost when the dwarf cannot get back in time, when it failed over the void, in lava or in fire, or when the place is too dangerous to enter twice. A dwarf leaves in the store what it does not need on the road.
- It holds pieces where something other than the dwarf can reach them. A hopper takes in items lying on it and passes them to the next holder (E4), and machines break and place blocks (E3). So a store is where a farm, a sorter or a chain of stations begins and ends. All of that runs only while the dwarf is within the distance the world runs (X1).
- It shows what it holds. A rack of tools, a larder and a woodpile say what a home is for.

Decided: a store is a holder with its own room and no slots, and a broken holder drops what it held (Q27).

A piece placed as a block is safe in the same way. A wall of spare stone is a store that needs no holder. Nothing forbids it.

Open: how much room a first store holds, and whether a store burns.

### D21. Fire and the home

Decided (Q29, K1, K2, W2, B5, X1). Fire spreads and burns blocks, as in Minecraft, by ticks, and only where the world runs. Lava lights what burns beside it. A lightning bolt lights what burns where it lands, and rain puts most such fires out. A fire waits with its place. A body that touched fire burns on for 8 seconds unless water or rain puts it out. blocks-that-do-things owns fire and takes the rest from Minecraft: a burnt block drops nothing, rain puts fire out, and a torch and a hearth never spread fire.

What it means for building:

- **Material is a choice with a consequence.** Wood burns and rock does not. A wooden home is quick to build and can be lost. A stone home is safe and slower to cut. Which blocks burn is a declaration per block, as in Minecraft.
- **A burnt block is gone.** It drops nothing. A wooden wall that burns takes its material with it.
- **A hearth is safe in a wooden home.** It never spreads fire.
- **A storm is a risk to a wooden roof.** A bolt lights what burns where it lands. Rain puts most such fires out, but not under an eave and not indoors.
- **Lava.** A wooden floor beside lava burns. Flowing lava that water touches becomes stone (K7), so a dwarf with water can tame lava near a home.
- **A home on fire is dangerous to stand in.** A body burns on for 8 seconds, and water puts it out.
- **A home never burns while its dwarf is away.** Fire, bolts and rain all depend on ticks (X1). A home that was burning when its dwarf left waits, and burns on when the dwarf comes back.
- **The bed and the store.** A burnt bed loses the camp (D2). A burnt store drops what it held into the fire, and fire destroys a pile. Whether the two burn is open.
- **The remains.** Ancient wood never comes back. A first-generation trunk 500 blocks across that burns is gone for good. Whether ancient wood and bone burn is open.
- **Fire as a tool.** A dwarf can clear a wood by fire, and loses what the wood would have given. Grass comes back to burned ground (W4), and trees do not.

### D22. Weather's cover on a home

Decided (W3, C5, X1). Weather lays real layers of snow, ash or sand and takes them away again. A layer that weather laid is a block like any other, and it gives its material when collected. Snow, ash and sand never run out where weather lays them. Cover is laid and taken away by ticks, so only where the world runs. changing-world owns it.

What it means for building:

- **A roof has a job.** Cover lands on what is open to the sky. A roofed floor stays clear, and a courtyard does not.
- **A build changes its look with every front.** A dark roof turns white and clears again, while its dwarf is near. A home left under snow is found under the same snow.
- **Cover is a material.** A flat roof or a court gathers snow, ash or sand that a dwarf can collect. A builder in ash country has ash for the taking.
- **Cover is walkable.** A layer is thin, and half blocks are walked up without a jump (K4). A path under cover is still a path.

What this team asks of cover is open: that it lands only on a full top face, that it never stops a piece from working, and that it has a greatest depth.

### D23. Sleep and shelter

Decided (H9). A sleep needs no shelter. As in Minecraft, a bed or a hearth is slept at wherever it stands, so a nomad sleeps under the sky.

A sleep also moves nothing but the clock and the weather (X4). So a sleep does nothing for the body, with or without a roof. A roof serves the floor, the store and the look of a home: it keeps rain and cover off, and it stops a surface plant from growing unless it is glass. Whether a roof should give a body anything else is this team's to raise, as body-danger-failure notes. This team proposes nothing.

### D24. Plans

Decided (H11): no plans. Only the one-piece ghost exists, and a large build is counted and laid out in the head. This team had recommended plans filled by hand. The proposal is withdrawn, and so is the machine that builds a plan.

### D25. Volume tools for creative play

Decided (H12): none. Creative play stays one piece at a time, and nothing has to be built for it. This team had recommended a small set. The proposal is withdrawn.

One consequence for this study. The cuts are judged by building a scene in creative play (D7). That scene is built one piece at a time, with the four aids of D9. It should be small: the brook workshop, and not a rib.

### Owned by another team

- **Creative and progression play.** Decided in Meeting 1. Placement rules are the same both ways.
- **What a broken piece drops, and how long breaking a placed piece takes.** collect-carry-make 11. A drop may be by chance (C4).
- **Dropped items.** Decided (Q14 to Q16): piles, pickup by walking near, five minutes, and a full pack that leaves the rest lying.
- **What burns.** Fuel is collect-carry-make's (its 32). Which blocks burn is blocks-that-do-things'.
- **What safe ground is.** body-danger-failure D29.
- **Things wider than one place.** blocks-that-do-things D9, decided for the door (K5).
- **The roof test, weather's cover and where a bolt lands.** changing-world.
- **Where water lies.** reaching-the-realms. None is promised (R6).
- **The screen.** reaching-the-realms writes the one section (R11).
- **Machines, pipes and tanks.** engineering (E3, E10).

## Round 1 (answered)

Asked by dialog on 2026-12-26 as H1 to H8. The answers are under "Agreed", and the questions as asked are in [decisions](decisions.md). Two answers went against the recommendation: H1 (either piece, where the team recommended a bed) and H4 (an empty or greyed shortcut only, where the team recommended drinking unless a piece is placed).

## Round 2 (answered)

Asked by dialog on 2026-12-26 as H9 to H12. The answers are under "Agreed". Two went as recommended: H9 (a sleep needs no shelter) and H10 (some stations test their place). Two went against the recommendation: H11 (no plans, where the team recommended plans filled by hand) and H12 (no volume tools, where the team recommended a small set).

No further round is written. What is open is under "Open questions (not asked)".

## Needs from other teams

What another team must still say. Where this team has a default, the point is also a row of "Open questions (not asked)".

| Team | What this team needs |
| --- | --- |
| body-danger-failure | What safe ground is (its D29). Whether rain reaches a body under leaves or glass, which it reads from W10 and this team does not. |
| collect-carry-make | The recipe of a bed. The amounts a block gives in slabs and panels (its 41). The row per material on the pack screen (H6). What a broken placed piece drops (its 11). The room of a first store. Which stations test their place (H10). The clash of Ctrl+X with Left Ctrl as run. |
| blocks-that-do-things | A bed as two linked halves, by the rule of the door (K5). A hearth whose screen offers the sleep. Which blocks burn, and so whether a bed, a store, weathered bone and ancient wood do. Another word for "soft bed" or for the bed. How water leaves a closed space. |
| life | Whether a creature can appear inside a home that stands in its territory (L10 against H8). Which creatures can use a door. The reach of a rider (L12). Which plants are food. |
| changing-world | Whether glass keeps rain, cover and a bolt out, though it lets the sky through to a plant (W10). What cover lands on, and its greatest depth. A piece that draws bolts. How long a plant takes to bear again. Whether the distance the world runs covers a home with its garden (W1). |
| reaching-the-realms | What a glider and a flying mount need at a high home. |
| combat | How the brace raises the shield (F12). |
| engineering | Whether a dwarf drinks at a tank (E10). A gate for a wide or tall mount (E8). |
| magic | Whether a working tests its place from the same list as a station (H10). |

## Prior art

From general knowledge of these games. One lookup was made, on which Minecraft blocks fire leaves standing, and it gave no clear answer.

- **Minecraft.** A home is functional blocks plus a bed. The bed is slept in, skips the night and holds the place of return, apart from any fire. It needs no roof. A sleep changes the hour and clears the weather, and it grows and cooks nothing. Nothing happens in a place that is not loaded, and nothing is made up for when it loads again. A campfire needs no fuel, and a furnace burns fuel only while it works. Fire spreads through wood and not through stone, and lava and lightning start it. This is the bed of D2, and the ground of D4, D21 and D23. Nothing falls except sand and gravel, which is why very large builds exist. Every wood has its own separately authored slab, stair, fence and door. Each is carried as its own item, which is the decision made here. Nine slots then fill with the forms of one material, and builders lean on picking the aimed block. A later station turns one block into any one form without waste, because the older recipes left odd amounts over. This supports the step key in D9. Right click both uses and places, so a player must sneak to place a block against a chest, and raising a shield in front of a door opens the door. These are the two known costs of D8, and players live with them. A broken block drops an item that is gathered by walking near it, and a player who dies drops everything, which is why a chest is the first thing built after a shelter. This supports D20. A horse stays where it was left, which is the decision of D5. This supports D6 and D7.
- **The Create mod.** A saved plan is built by a machine from stores of pieces set beside it, and other components place and break blocks. Pumps move a fluid through pipes into tanks. Hannah decided against plans (H11). The components that place and break blocks (E3) and the pipes and tanks (E10) are decided. From general knowledge, not looked up.
- **Valheim.** Pieces need a route to the ground, with spans by material. A workbench needs a roof, a bed needs a roof and a fire beside it, and a covered, furnished place gives a rested bonus. Food never spoils and its absence never kills. Building has its own mode, entered by holding a hammer, and use sits on its own key. Integrity caps height, and players hide iron inside wooden towers to cheat it. Tamed creatures in pens are killed in raids, so players wall them in stone. This supports D1, D4, D6, D8 and D17.
- **Terraria.** A house is valid when it is enclosed, within a size range, lit and furnished. Players need a query tool to learn why a room fails, and they build the smallest box that passes. This is the main case against detected rooms in D1 and against a detected stable in D5.
- **Vintage Story.** Food spoils, and a cellar slows it. The cellar depends on a detected room, and finding the one leak is a known chore. Chiselling keeps a material through any cut at the price of stored detail per block. This supports D4 and shared cuts over free carving in D7.

## Open questions (not asked)

Not asked in this meeting. Each has this team's default, and is asked when the feature is about to be built. The first eight are readings in this study that Hannah has not confirmed.

| Question | Default | Waits for |
| --- | --- | --- |
| Does a cold hearth hold the camp, and can it be slept at cold? | Yes to both. A hearth burns fuel only while it cooks, so it is cold most of the time. | The first hearth. collect-carry-make 32. |
| How does a dwarf choose to sleep at a hearth, whose use opens the station? | The hearth's screen offers the sleep. | The first hearth. blocks-that-do-things. |
| Is a bed two places long? | Yes, as two linked halves, as Minecraft's bed, by the rule of the door (K5). | The first bed. blocks-that-do-things. |
| What is a bed made of? | Common plant material, by hand, with no station, no creature and no rare find. | The first bed. collect-carry-make. |
| Do the step key and the pick count as setting a shortcut by hand (C7)? | Yes. Both are a press by the player, and neither happens by itself. collect-carry-make reads it the same way (its 38). | The hotbar work. |
| Does a broken placed piece always drop itself, though a drop may be by chance (C4)? | Yes. A cut or a made piece that a dwarf placed drops the same piece. | collect-carry-make 11. |
| Does a bolt land, or rain fall, where the world is not running? | No. Both depend on ticks (X1). | changing-world. |
| Which keys step and pick? | G steps and the middle button picks. Both are free today, and a plugin only suggests keys (L4). | The hotbar work. |
| Does glass keep rain, weather's cover and a bolt out, though it lets the sky through to a plant (W10)? | Yes, as in Minecraft. A glasshouse is dry inside and grows food. changing-world has the same default. body-danger-failure reads W10 the other way for rain on a body. | The first rule that needs the roof test. changing-world. |
| What does cover land on, and how deep can it get? | Only on a full top face, as snow in Minecraft. It never stops a door, a bed, a hearth or a store from working. It has a greatest depth. | The first weather that lays cover. changing-world. |
| Do a bed and a store burn? | As in Minecraft, which this team could not confirm. If they burn, a careful dwarf keeps both behind stone. | The list of blocks that burn. blocks-that-do-things. |
| Do weathered bone and ancient wood burn? | Bone does not. Ancient wood burns as wood does. | The list of blocks that burn. |
| Is there a piece that draws bolts away from a wooden roof? | Yes, as Minecraft's lightning rod. | The first bolt that lights a fire. changing-world. |
| Can a creature appear inside a home that stands in its territory (L10 against H8)? | No. A new member never appears within a set distance of a camp. The camp is the one place of a home that the game knows. | The first territory. life. |
| Which creatures can use a door? | None at first. | The first creature that attacks. life. |
| Which stations test their place, and which test comes first (H10)? | None in the first slice of stations. The first test is open sky, which plants already use. | The first stations. collect-carry-make. |
| Does a dwarf drink at a tank (E10)? | Yes, with an empty or greyed shortcut, as at water (H4). | Pipes and tanks. engineering. |
| How far does a rider reach when it breaks and places from the seat (L12)? | The same 6 blocks, measured from the rider. | The first mount. life. |
| What gate lets a wide or tall mount into a building? | An open arch at first. Later a gate that a machine moves step by step (E8). | The first mount. engineering. |
| Is old bone a building material that takes every cut (D14)? | Yes. Weathered first-generation bone builds, and bright third-generation bone is kept for making. | The materials of collect-carry-make. |
| Is there a scaffold piece (D15)? | Yes: cheap, climbable and quick to break, as Minecraft's. | The first tall build. |
| How much room does a first store hold? | Less than the pack, and cheap to build. | The first store. collect-carry-make. |
| Does the distance the world runs cover a home with its garden and workshop (X1, W1)? | Yes. The least value of the setting should cover a home and the ground a dwarf works around it. | The setting of W1. changing-world. |
| Which word does the glossary keep: the bed that is slept in, or the "soft bed" that a body sinks into (Q26)? | The bed is the piece slept in. The sinking ground gets another word. | The glossary. blocks-that-do-things. |
| What happens to Ctrl+X while Left Ctrl is held to run? | Run does not count as the modifier while the dwarf is moving. | The drop key. collect-carry-make. |
| Does a roof give a body anything, now that a sleep needs none (H9)? | No. A roof serves the floor, the store and the look of a home. This team proposes nothing, and body-danger-failure proposes nothing either. | A reason to raise it. This team. |
| Does a working of magic test its place from the same list as a station (H10)? | Yes. One list of tests serves both. | The first working. magic. |
