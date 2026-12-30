# Blocks that do things

Status: Proposals for review. Nothing here is agreed until the Agreed section says so.

**Changed since, by the [combat session](decisions.md#combat-design-session-2026-12-26):** gear wears out (G10), and a piece can carry data and stacks with pieces whose data is equal (G11). Text below that says otherwise is older.

**Changed since, by the [survival mechanics session](decisions.md#survival-mechanics-session-2026-12-29):** a block names the kind of tool that it needs instead of techniques (SV2). A holder has slots and not a room counted in parts (SV12). Text below that says otherwise is older.

This study covers the generic rules and plugin contracts for blocks that are more than a cube: states, shapes, custom models, orientation, use, time, random ticks, support, falling, contact, what a block gives a body, stored pieces and data, fire, and liquids that push, react or are kept in and out. The Surface design thread owns how these blocks look and which ones each biome needs. Building, engineering and collect-carry-make build on what is decided here.

Claims about Minecraft are from memory. Each is marked "sure" or "to check".

## What exists

Read at commit e3cf0d69.

- **One place holds one number.** A place is one 16-bit block handle. A chunk is 16 x 16 x 16 places, dense, 8,192 bytes, with no palette and no spare bits. `native/crates/wyram_core/src/chunk_data.rs`, `apps/wyram_engine/lib/wyram/engine/chunk_data.ex`. Regions of 4 x 4 chunk columns own the live chunks. `apps/wyram_engine/lib/wyram/engine/region.ex`.
- **65,535 handles** are shared by all blocks and all derived states. `apps/wyram_engine/lib/wyram/engine/plugin_catalog.ex`. Saved names keep their handles. `apps/wyram_engine/lib/wyram/engine/block_registry.ex`.
- **The engine already gives states their own handles.** Each liquid level is a handle (`wyram:water#flow_3`, `#falling`). Each pair of a thin block and a liquid is a handle (`example:amber_rail#in_wyram:water`). `block_registry.ex`, `apps/wyram_engine/lib/wyram/engine/submerged.ex`. A plugin cannot author a state.
- **The game has two liquids**, water and lava. `plugins/wyram/lib/blocks/liquids.ex`.
- **Six capabilities**: Material, Geometry, Collision, Liquid, Surface, Tags. `apps/wyram_plugin_api/lib/wyram/capability/`. Geometry is Cube or Connecting. Collision is Cube or none. The capability Material says how a block is drawn. It is to be renamed Look.
- **Connecting blocks** are one box per place: a centred core that reaches toward neighbours with a named tag. Its width is in pixels, 4 by default, and a block is 8 pixels wide. The box is worked out from the six neighbours when meshing and colliding. It is never stored. `native/crates/wyram_core/src/shape.rs`, `apps/wyram_plugin_api/lib/wyram/shape/connecting.ex`.
- **Meshing** merges cube faces greedily. Each connecting block emits its own box, up to six quads, unmerged. A chunk with no connecting block takes a faster loop. `native/crates/wyram_client/src/chunk_mesh.rs`.
- **Surface** has slipperiness and bounciness per side, and `hooks` for the whole block. Abilities read them through `Wyram.Character.Touch`. `apps/wyram_plugin_api/lib/wyram/capability/surface.ex`, `apps/wyram_engine/lib/wyram/engine/surfaces.ex`, and the abilities `walk.ex`, `slide.ex`, `wall_slide.ex`, `scramble.ex`, `bounce.ex`.
- **A step knows what a body touched and which liquid it is in.** It does not know a block that the body overlaps without being stopped by it. `apps/wyram_plugin_api/lib/wyram/character/contact.ex`, `touch.ex`, `immersion.ex`.
- **Scheduling exists for liquids only.** A region keeps pending places with a due time, saved with the region. One coordinator ticks every 100 ms and handles at most 8 regions and 64 places per region. `apps/wyram_engine/lib/wyram/engine/liquid_simulation.ex`, `region.ex`.
- **A region with pending liquids does not unload.** It unloads only without recent use, unsaved edits and pending liquids. `region.ex`, the module text and the idle check.
- **The flow never takes or makes a source.** Only air and flowing liquid come and go. A flowing place drains when nothing feeds it. `apps/wyram_engine/lib/wyram/engine/liquid_flow.ex`, `may_write?/3`. A block that fills its place replaces the liquid there. `docs/plugins.md`, "Blocks in liquids".
- **An edit wakes only liquids.** Placing and breaking check reach, occupancy and overlap with a body. `apps/wyram_engine/lib/wyram/engine/player_edit.ex`. A hook lets go when its anchor changes.
- **Liquids.** Any block stops a stream. A thin block shares its place only with a source. Liquids do not react and do not push.
- **Movement has no step-up.** A creature must jump every rise. Hang and Scramble need whole blocks.
- **Input is a fixed list of fields.** A plugin cannot declare an input. `apps/wyram_plugin_api/lib/wyram/character/input.ex`.
- **Absent:** authored states, orientation, custom models, data per place, general timers, random ticks, reactions to neighbours, use, support, falling, sticky, climbable, fragile, fire, anything a block gives a body.

## Settled before this study

| Constraint | Source |
| --- | --- |
| Hunger and thirst exist. Warmth is not a need for now. | [decisions](decisions.md), Round 0, 1 |
| One human player per world. Rules are written per character and never per "the player". | Round 0, 2 |
| A glider and mounts will exist. | Round 0, 3 |
| The world runs only near the player. | Round 0, 4 |
| A piece is a material in a form. Each cut is its own worked form, made by crafting and carried as its own kind. | Meeting 1, 2. Round 2, 1. Round 3, 1 |
| A piece holds a whole number of parts, eight to a full block: a slab four, a stair six, a thin cover one. | Meeting 1, round 2, 4 |
| A cut loses the parts it does not need. One block gives one stair. Cutting goes only toward smaller forms. | Q17 |
| The words material, form, cut, piece, part and pack are agreed. The `Material` capability becomes `Look`. | Meeting 1, round 2, 5 |
| A store and a station are each a holder with its own room, counted like the pack and without slots. | Meeting 1, round 2, 8 |
| Items lie in the world as in Minecraft. Breaking something drops it. A dropped item is a pile that its region holds as data. It falls straight down, rests and never slides. Piles of one kind merge. Picking up, the five minutes, waiting where the world is not running and being carried by flowing water stay as in Minecraft. | Correction on dropped items. Q14, Q15 |
| Where Hannah says "like Minecraft", the Minecraft behaviour is taken whole. Only a project rule may force a difference, and then the study says so plainly. | Correction on dropped items, 3 |
| A block is never destroyed for nothing. Nothing made wears out. A piece leaves the world only by a named exit, and fire is one. | Meeting 1, 4. Q21 |
| Nothing kept gets worse, except that a hearth or furnace burns fuel. | Q2 |
| Every change of substance happens at a station placed in the world. No deposit refills on a timer. Both yield where lava meets water (K7) and for what weather lays (C5 / W8). | Meeting 1, 6 and 7 |
| The kind of tool decides what it can break. A better head only works faster. | Q20 |
| An ability is one thing a creature does or undergoes. | Q1 |
| A dwarf never picks up and places a water source in progression play. Water at home comes from building beside water, a channel, a rain catcher, a pump, or a vessel filled by hand. | Q3 |
| Any water quenches thirst, the sea too. Thirst is answered by drinking with bare hands. | Q4. Meeting 2, 4 |
| Rising air is one thing with no ceiling. Slopes facing the wind, a vent block and a magic lift all feed it. | Q5 |
| Everything that depends on ticks happens only where the world runs. Nothing catches up after an absence or a sleep. | X1 |
| A sleep moves the clock and the weather and nothing else, as in Minecraft. The clock stops while the pause menu is open. | X4, Q6 |
| Every harm is proposed with a kind and an amount, seen by the harmed creature's abilities, then taken by health. | Q10 |
| How far the world runs is a setting apart from how far it is shown. | W1 |
| Weather lays real layers of snow, ash or sand and takes them away again. A laid layer is a block like any other and gives its material. | W3, C5 / W8 |
| Rain leaves thin puddles in hollows open to the sky. They quench thirst and dry up after. | W9 |
| Grass creeps onto bare earth beside it. Surface food plants grow only with nothing overhead, and only solid blocks count as overhead: leaves and glass let the sky through. Sheltered means something overhead and something solid upwind. | W4, W5, W10, W7 |
| Machines run on a summed budget, as in the Create mod. Their components break and place blocks. A hopper takes in items lying on it and passes them to the next holder. | E1, E3, E4 |
| The signal is Minecraft's redstone wire: a strength of 0 to 15 that fades by one per block, with levers, plates, repeaters and torches. | E7 |
| A structure of blocks moves step by step, as Minecraft's pistons do: one whole place per step, and the client draws the glide. | E8 |
| A pump moves counted water through pipes into tanks, as in the Create mod. | E10 |
| Each kind of station declares how it is worked: driven, at once from a list, or alone over time. A station may name plain tests of its place. No single piece carries data: a full and an empty waterskin are two kinds. | C1, H10, C3 |
| A drop may be by chance, as in Minecraft. | C4 |
| A dwarf may sleep at any time, at a bed or a hearth, wherever it stands. | B4, H1, H9 |
| A body that touched fire burns on for 8 seconds unless water or rain puts it out. Lava stays as decided. | B5 |
| The right button uses the aimed block, and places while sneaking. It drinks from aimed water only when the selected shortcut is empty or greyed. | H2, H4 |
| A beam set upright is a post and a panel laid flat is a board: one kind each, and the aim decides how it lies. A ghost shows the piece before the click. | H5, H6 |
| Among creatures, only dwarves break and place blocks at first. A rider breaks, places and uses from the seat. A plugin declares named actions with a suggested key. | H7, L12, L4 |
| Every hazard gives a clue before contact, a moment to retreat and a way out that works without a tool. Lava harms by depth, and nothing keeps burning once the dwarf is out. | Meeting 2, round 2, 4 and 7 |
| Health, harm and needs are generic pieces that any creature can declare. | Meeting 2, 5 |
| Chunks stay dense packed data owned by regions. No process per block or entity. Native calls are batched. Gameplay authority stays in Elixir. | `AGENTS.md` |
| Finite states get compact handles in dense chunks. Instance data is sparse and owner-managed and is never multiplied into states. | `docs/plugin-framework-plan.md`, "Definitions, states and instance data" |
| The 16-bit handle is "an implementation constraint to reassess in the state phase, not a plugin contract". | Same, and issue #51 |
| Geometry covers "cube/slab/stairs and bounded custom model assets; separate visual mesh, collision proxy and selection volume". | Same, the table of capabilities |
| A falling block moves exactly once, also across region borders. | Same, and issue #54 |
| A full block plus a half block gives a 12-pixel passage for the 11-pixel dwarf. | Issue #40 |
| Material and shape are separate. Birch stays birch through every cut. Shapes follow shared rules. | ADR 0010 (Surface branch) |
| Contact is the same at every graphics quality. | ADR 0012 (Surface branch) |
| Separate what is seen, what is reached and what resists passage. Draw in eighths. | `surface-palettes.md`, "Form and contact" |
| Mud gives 1/8 to 1/4 and holds. Quicksand sinks slowly and can always be left. Nothing may become a permanent trap. | `surface-palettes.md`, "Ground a player can learn" |
| A small plant is two crossed cutout sheets, four quads. No process, loop, message or draw call per stem. | `woodland-details.md` |
| Non-full models must not get heavy enough to hurt performance. | Hannah's standing warning |
| Light is only presentation. No stored light, no rule that depends on light. | Brief, rule 5 |
| Nothing decays, shrinks or dies as a process while the player watches. | Brief, rule 4, and `GLOSSARY.md`, Decline |
| No source is ever created automatically. | `docs/plugins.md`, "How liquids look and flow" |

## Agreed

Hannah answered this study's first round by question dialog on 2026-12-25. The numbers are the ones she saw.

- **Q22. A block per shape.** Every shaped block is declared by hand as its own block, as Minecraft does. The engine derives no block from a material and a form. A cut is still its own worked form and its own kind in the pack. See D2.
- **Q23. Shapes.** The layer, the stair and the cross, plus custom models from the start. See D3.
- **Q24 and point 30. Time.** Taken back by X1, below. What stands of them: random ticks happen where the world runs, as in Minecraft, and liquids finish before their region unloads. See D6 and D7.
- **Q25. Support and falling.** A block that loses its support breaks and drops its item. There is no structural strength. Loose material falls by opt-in, one whole place per step, rests as a block, and drops as an item only where it cannot rest. It is never a body in flight. See D10 and D11.
- **Q26. Sides and beds.** Sticky and climbable are settings per side that abilities read. A soft bed is its own capability, always with a firm floor. See D12.
- **Q27. Holders and abilities.** A block may keep a sparse record in its region and answer a use. A broken holder drops what it held. Use, breaking and placing are abilities, so any creature a plugin gives them to can do them. See D8 and D14.
- **Q28. A capability per effect.** Each effect a block gives a body (harm, drink, air) gets its own block capability, designed by its own team. Harm still goes the one path of Q10 once it reaches a body. See D13.
- **Q29. Fire.** Fire spreads and burns blocks, as in Minecraft. A hearth burns fuel (Q2). See D15.

She answered the second round on 2026-12-26.

- **K1. A fire left behind.** As in Minecraft, a fire stops with its place and burns on from where it was when a character comes back. See D7 and D15.
- **K2 and W2. What starts a fire.** As in Minecraft, lava lights what burns beside it, and a lightning bolt lights what burns where it lands. Rain puts most such fires out. See D15.
- **K3. The size of a custom model.** At most 4 drawn boxes, 2 sheets and 2 boxes that collide. A heavier model is refused when the plugin is built. The recommendation of 8, 4 and 4 was rejected. See D3.
- **K4. Walking up half a block.** As in Minecraft, stairs and slabs are walked without a jump, as a setting of each creature's walk. See D4.
- **K5. Doors.** Minecraft's door: one item that stands two places tall as two linked halves, and each door of a double door opens by itself. The recommendation, joined panels that open as one, was rejected. See D9.
- **K6. Currents.** As in Minecraft, a flowing liquid carries every body along with a strength set per liquid, and still water never pushes. See D18.

She answered the third round on 2026-12-26, and one question of the coordinator's that changes this study.

- **K7. Lava meets water.** As in Minecraft, flowing lava that water touches becomes stone too. A dwarf can cross lava anywhere and make stone without end. The recommendation, that the two only stop each other, was rejected. See D16.
- **K8. Edges to hang from.** The top edge of a box that reaches the side of its place and is at least a quarter block thick holds a dwarf. See D22.
- **X1. One rule for ticks.** Hannah's words: "Honestly let's simplify and all events that depends on ticks only happens in loaded terrain. Single rule for everything (sleeping also no longer catches up ticks)". Nothing that depends on ticks moves while its place does not run, and nothing catches up. K1 is now the rule for everything. See D7.
- **X4. A sleep.** As in Minecraft, a sleep moves the clock and the weather and nothing else. See D7.

## Open decisions

Every round is answered, and none is open. What is still open stands under "Open questions (not asked)" at the end.

```text
D1 a state is a number                        finding
 +- D2 a block per shape                      decided (Q22)
 |   +- D3 shapes and custom models           decided (Q23, K3)
 |   |   +- D4 walking up a half step         decided (K4)
 |   |   +- D22 edges of half blocks          decided (K8)
 |   |   +- D21 layers that stack             decided for cover (W3, C5 / W8), rest open
 |   |   +- D17 holding water in a rim        open
 |   |       +- D20 dry rooms under water     open
 |   +- D5 orientation at placement           decided (H5)
 +- D6 how a block changes                    decided (X1, E7)
     +- D7 time away, and a sleep             decided (X1, X4)
     +- D8 use, breaking and placing          decided (Q27, H2, H4)
     |   +- D9 things larger than one place   decided (K5)
     +- D10 support means attachment          decided (Q25)
     |   +- D11 loose material falls          decided (Q25)
     +- D15 fire                              decided (Q29, K1, K2, W2)
     +- D16 liquids that react                decided (K7)
D12 sides and soft beds                       decided (Q26)
D13 what a block gives a body                 decided (Q28)
D14 a block that holds pieces and data        decided (Q27)
D18 currents and rising air                   decided (K6, Q5)
D19 order of play                             open
```

The names in the sketches of this study are placeholders.

### D1. A state is a number

The plugin plan and #51 settle the direction: states are compact handles in dense chunks. What they leave open is the width of a place.

- **A.** Every state of a block gets its own handle, as liquid levels and submerged blocks do today. A place stays 16 bits.
- **B.** A second byte per place, whose meaning each block chooses.
- **C.** Wider places with bit fields.

**Recommendation: A.** This is a finding more than a choice. Chunk code keeps its form and native code reads one table per handle. Four rules go with it.

- A block declares its states as named axes with finite values, at most 64 states per block.
- Each state has its own complete description: shape, collision, side settings, glow, and the capabilities that act on a body. A gate is solid in one state and open in the next. A trap harms in one state and is safe in the other.
- Running out of handles is a link error.
- What can be worked out from neighbours is worked out and never stored, as connecting blocks do. The engine may also derive states by a rule, as it derives liquid levels.

This is what Minecraft does too: it moved from four bits of data per block to one number per state (sure).

### D2. A block per shape

Decided (Q22). Every shaped block is declared by hand as its own block, as Minecraft does. The engine derives no block from a material and a form. The shared sketch with collect-carry-make (`defmaterial`, `defform`, `sits`, `of`) is withdrawn.

What a plugin writes for a new stone and its slab:

```elixir
defblock Slate do
  capability %Look{all: "slate"}
  capability %Tags{tags: ["wyram:stone"]}
end

defblock SlateSlab do
  capability %Look{all: "slate"}
  capability %Layer{thickness: 4, turns: :face, doubles: true}
  capability %Tags{tags: ["wyram:stone", "wyram:slab"]}
end
```

- One declaration per shaped block. A stone with a slab, a panel and a stair is four declarations.
- The shape is shared. The block names a layer, a stair, a cross or a custom model (D3). Its states come with the shape: the engine gives the block one number for each way it turns. A slab or a stair in Minecraft gets its states from its kind of block in the same way (sure).
- Nothing carries over from `Slate`. Look, side settings, tags, toughness and the numbers for fire are written on each block. A plugin may write a helper of its own that stamps several blocks, as mod authors do. The engine sees only blocks.
- The block and the piece are two declarations, as block and item are in Minecraft (sure). The piece, with its material, form and parts, is collect-carry-make's. A block names the piece it drops, and a piece names the block it places. A drop may be by chance (C4). The region makes that draw, and what drops is collect-carry-make's.
- ADR 0010 now holds in the catalog and not in the engine. Birch stays birch by its tags and by the material of its pieces. Nothing checks that a birch stair looks like birch planks.

The count of block numbers, for a building material with a slab, a panel and a stair:

| Block written by hand | States | Also in each of 2 liquids | Numbers |
| --- | ---: | ---: | ---: |
| Slate | 1 | 0 | 1 |
| Slate slab: six faces, and doubled | 7 | 12 | 19 |
| Slate panel: six faces | 6 | 12 | 18 |
| Slate stair: four facings, upright or inverted | 8 | 16 | 24 |
| Total | 22 | 40 | 62 |

- With a third liquid the total is 82.
- A hundred such materials are 400 declarations and 6,200 of 65,535 numbers. Three hundred with a third liquid are 24,600. Reassess the width if a real game passes half.
- A beam is a bar that turns by axis: 3 states and 9 numbers. A custom model is one state for each way it turns, times one plus the liquids it leaves room for.
- A doubled slab fills its place, so it has no state in a liquid.
- A door is 32 states, and 96 numbers with two liquids (D9).

### D3. Shapes and custom models

Decided (Q23): the layer, the stair and the cross, plus custom models from the start. Decided (K3): a custom model holds at most 4 drawn boxes, 2 sheets and 2 boxes that collide.

| Shape | What it is | What it covers |
| --- | --- | --- |
| Layer | One box against one face, 1/8 to 7/8 thick | Litter, moss, turf, snow, flags, half blocks in all six directions, panels, door leaves, shelves |
| Stair | Two boxes, four facings, upright or inverted | Steps and eaves. Corners are worked out from neighbours later and never stored. |
| Cross | Two crossed cutout sheets, no collision | Bluebells, bracken, reeds. Bodies and hooks pass. One target at the rooted centre. |
| Custom model | Boxes and sheets that the plugin lists | Benches, anvils, railings, a bar that keeps its direction |

A beam keeps the direction it was aimed in (H5). So it is a bar: a custom model of one box that turns by axis. The connecting block stays for fences and rails, which follow their neighbours. Cross needs a cutout drawing mode, which the Surface thread owns.

**What a custom model declares.**

- **What collides:** a list of boxes. A model with none lets bodies pass.
- **What is drawn:** a list of boxes with a look for each face, and flat cutout sheets. The two lists are separate, as the plugin plan asks. A bench is drawn as a seat and two legs and collides as one box.
- **How it turns:** not at all, by facing (4 ways), by axis (3) or by face (6). The engine turns the boxes by quarter turns when the plugin is built. Each way is a state.
- **What is aimed at** is worked out: the hull of what collides, or of what is drawn when nothing collides.
- A block may name another model for another state, such as a leaf that stands open.

```elixir
defblock BirchBench do
  capability %Look{all: "birch_planks"}
  capability %Model{
    turns: :facing,
    collides: [box({0, 0, 0}, {8, 4, 8})],
    draws: [
      box({0, 3, 0}, {8, 4, 8}),
      box({0, 0, 0}, {1, 3, 8}),
      box({7, 0, 0}, {8, 3, 8})
    ]
  }
end
```

**Limits, and the project rule behind each.**

- Every box lies on the grid of eighths and inside the block's own place. One place holds one number, and the collision and the hidden faces of a place follow from that number and its six neighbours. A box that reached into a neighbour's place would make every query read the neighbours too. Minecraft lets a fence collide one and a half blocks high (sure). Here a taller thing is two blocks.
- A model is fixed data. It is read when the plugin is built, turned into tables and sent to native code once. No code runs for a model, no place has a model of its own, and nothing in a record changes a shape. That keeps authority in Elixir and the packed work in native code.
- A model has no moving part. A change of shape is a change of state.
- Faces between the boxes of one model are removed when the plugin is built. A face that lies flush with a side of the place is hidden by a neighbour that fills that side.
- The faces of a model are never merged across places. A chunk of cubes alone keeps today's fast loop.
- Contact is the same at every graphics quality (ADR 0012). Whether far models are drawn simpler is the Surface thread's.
- Decided (K3): at most 4 drawn boxes, 2 sheets and 2 boxes that collide. A heavier model is an error when the plugin is built. A table with four legs is one box too many, so it is drawn with two trestles.
- The cap bounds one place and not a chunk. The heaviest model has 28 faces, where an unmerged cube has 6. A chunk filled with it has about five times the faces of a chunk of unmerged cubes. The shapes slice measures meshing and collision queries against cubes, as phase 5 of the plugin plan asks.

**Parts.** Decided: a piece holds a whole number of parts, eight to a full block. The rule for any shape: the volume of what collides, or of what is drawn when nothing collides, in eighths of a block, rounded up, never less than 1 and never more than 8.

| Piece | Shape | Parts | One block gives (Q17) |
| --- | --- | ---: | --- |
| Full block | Cube | 8 | |
| Slab | Layer, 4/8 thick | 4 | 2 |
| Stair | Two boxes | 6 | 1, and 2 parts are lost |
| Panel, or board when it lies flat | Layer, 2/8 thick | 2 | 4 |
| Thin cover | Layer, 1/8 thick | 1 | 8 |
| Beam, or post when it stands | A bar 4/8 by 4/8 | 2 | 4 |
| Door | Two leaves 2/8 thick, one item (D9) | 4 | 2 |
| Custom model | Its boxes | By the rule | By the rule |

A slab, a stair and a thin cover are decided. The panel, the beam and the door are this study's and are what collect-carry-make 41 and building-and-habitation D7 waited for. A beam set upright is a post and a panel laid flat is a board: one kind each (H5). The batches are collect-carry-make's.

### D4. Walking up a half step

Decided (K4): stairs and slabs are walked without a jump, as in Minecraft, where a rise of up to 0.6 of a block is walked (sure).

- `Wyram.Ability.Walk` gets a `step` setting, 4/8 by default. A rise up to it is walked.
- It is a setting of each creature's walk. A small creature can be stopped by a half block and a mount can take a higher one.
- The step is refused where the body has no headroom, as in the 1.5-block passage.
- Stairs stay boxes. A slope would be a new kind of collision.

### D5. Orientation at placement

Depends on D1 and D2.

- **A.** The engine works it out from the face aimed at. A layer goes against that face. A log lies along its normal. A stair faces the builder and inverts under a ceiling or on the upper half of a wall.
- **B.** A key turns the piece before placing.
- **C.** Both.

**Decided: A.** H5 says that the aim decides how a piece lies, as in Minecraft. The shape of a block declares `turns: :face`, `:axis` or `:facing`. A generator or a machine names the orientation outright. Drawings marked `upright` turn with the axis. Minecraft places stairs and logs this way (sure). Its slabs lie flat only, and the layer against a wall is the one thing added here.

The ghost of H6 shows the piece before the click. The client works it out by the same rule, and the engine still decides. The key of H6 steps through the carried cuts and turns nothing.

### D6. How a block changes

Decided. A block changes in six ways and in no other. Each of them happens only where the world runs (X1).

| What happens | Example |
| --- | --- |
| A creature uses it | A door opens |
| Something hits it | Thin ice cracks |
| A neighbour changes | A reed loses its ground |
| Its own timer comes due | A fire takes its turn, a station finishes |
| A signal arrives | A gate is driven |
| A random tick falls on it | A plant grows a stage |

Reactions are data: what happens, a test, and what follows. A handler is allowed only when a real case cannot be said as data.

- One bounded queue per region serves timers and chains between neighbours. It is today's liquid queue made general: a place and a due time, saved with the region, with a budget per kind of work.
- Rules about neighbours are pure rules of the engine over declared data, as liquid flow is. Support, falling and engineering's motion join the same queue, as engineering's study recommends too.
- No change may put a box inside a body. It is refused, as placing is today. A door does not close on a dwarf. engineering's study asks for the same.
- **The signal** is decided (E7): Minecraft's redstone wire. A wire carries a strength of 0 to 15 that fades by one per block, with levers, plates, repeaters and torches (sure). Machines run on their own summed budget (E1). The components are engineering's. The `signal` event of a block is this: the block is told that the strength reaching it changed, with the new strength.
- A wire fits the rule of D1. Its strength is 16 states. Which way it joins is worked out from its neighbours and never stored. Minecraft stores the joins, and its wire has 1,296 states (sure). A repeater there has 4 facings, 4 delays, on or off, and locked or not (sure). That is 64 states, exactly the limit of D1.
- A signal spreads through the region's queue, as a chain between neighbours. It stops where the world stops running.
- **Who else writes blocks.** Weather lays and removes layers (W3) and puddles (W9), and a bolt lights fire (W2). A component of a machine breaks and places (E3). A structure moves its blocks one whole place per step (E8). Each goes through the same checks as the edit of a creature: support, falling, records, and no box inside a body.
- **Tests of a place.** A reaction may ask for the ground under it by tag, a neighbour by tag, a liquid beside it, nothing overhead (W5) and shelter (W7). It never asks for light. A station may name the same tests (H10).
- **Overhead.** Decided (W10): only solid blocks count as overhead. Leaves and glass let the sky through, as in Minecraft. So a block declares whether it lets the sky through. The region keeps, for each column, the height of its highest block that does not, and updates it at each edit. Whether leaves and glass also let rain through is changing-world's to say. If they do not, the region keeps a second height for rain.

**Random ticks, as in Minecraft.** There, on every tick of the game, three places are picked at random in every section of 16 x 16 x 16 places near a player, and a block that reacts gets a random tick (sure). There are 20 ticks a second, so a place waits about 68 seconds on average between two random ticks. Plants, spreading grass and melting ice run on them (sure).

Here it is the same, built under the project rules:

- A block declares its reaction to a random tick as data: a chance, tests of its place, and what follows.
- A reaction has one of two forms. An **own change** moves the block itself to another state, such as a plant that grows a stage. A **change to a neighbour** writes another place, such as grass that creeps onto earth.
- The region asks native code once per step for all its chunks. Native code picks the places, reads their numbers and returns only the hits on blocks that react. The region then applies each reaction. So the chance and the change stay in Elixir, the call is batched, and nothing runs per block.
- A chunk that holds no block that reacts is skipped. A count per chunk says so, as Minecraft keeps one per section (sure).
- The rate is a world setting, three picks per section and tick as in Minecraft. The engine's step is longer than a tick of Minecraft, so each step makes the picks for the time it covers.
- The picks follow from the world's seed, the chunk and the count of steps the region has run. A save and a reload then give the same picks.
- Random ticks run only where the world runs (X1). How far that is, is a world setting apart from how far the world is shown (W1). changing-world owns it. A region kept loaded only by its liquids gets none.
- Nothing is made up for afterwards. A place that did not run got no ticks, and gets none for that time later.
- The picks are packed work in native code. What the region applies is bounded: at most 64 hits per region and step to start with, as for liquids. A hit over the budget is dropped. That only slows growth in a region packed with blocks that react.

```elixir
defblock Lever do
  capability %States{on: [false, true]}
  capability %Reacts{to: :use, set: [on: :toggle]}
end

defblock Flax do
  capability %States{stage: 0..3}
  capability %Reacts{to: :random_tick, chance: 0.2,
                     if: [below: "wyram:soil", overhead: :nothing], set: [stage: :next]}
end
```

### D7. Time away from the player, and a sleep

Decided (X1). Hannah's words: "Honestly let's simplify and all events that depends on ticks only happens in loaded terrain. Single rule for everything (sleeping also no longer catches up ticks)". This takes back Q24 and point 30. It is the one rule for every team, and it is Minecraft's (sure).

"Loaded terrain" is read as where the world runs. Since W1 that is a setting apart from how far the world is shown, so a place can stand still in sight. A place that does not run stands exactly as it was left, and goes on from there when it runs again. Nothing is made up for.

| Kind | What | Where the world does not run | Over a sleep |
| --- | --- | --- | --- |
| Runs on ticks | Random ticks: growth, grass that creeps, lava that lights. Timers: a fire's turn, a station that works alone, a hearth's fuel, a hopper's turn, a vessel that fills. Signals and what they turn. Machines. The cover and the puddles that weather lays and takes away. The five minutes of a lying item. | Stops, and goes on from where it stopped. | Not touched |
| Finishes, then rests | Liquids, as today, with what they harden into (D16). Falling. | The region stays loaded until the work is done. | Not touched |
| Follows the clock | The sky, the hour, and which weather a place has. changing-world's. | Goes on everywhere. | Moves with the clock |

**Timers.**

- Each region counts the steps it has run. That count is the region's own time. It is saved with the region and moves only while the region runs.
- A timer is a due time in its region's own time, kept in the region's queue. So a timer cannot come due while its place is away, and a sleep fires none.
- A timer fires when due, within the budget of the step. It may be a little late and is never early. It sees the neighbours of the moment it fires.
- Work over time is a timer. A station that works alone sets one for the end of its work, and a hearth sets one for the end of the piece of fuel that burns. Nothing ticks per piece, and nothing is worked out afterwards.
- The five minutes of a lying item count in the same time, as in Minecraft, where an item waits while its land is not loaded (sure).

**What this means in play.**

- A home works only while a dwarf is within the distance the world runs. A dwarf that leaves finds the station, the garden, the fire and the machine as it left them.
- A fire left burning is still burning on the return, and no further along (K1).
- A scar in the grass far from home stays bare until a dwarf spends time there.
- Cover that weather laid stays as it was while its place is away. A dwarf can arrive in fair weather at snow from the last front, and it goes by ticks from then on (D21).

**Liquids.**

- A region that finishes its liquids before it unloads is an exception to "runs only near the player". The code makes it today. It is bounded, because flow and falling always come to rest.
- Flow and falling keep the due times they have today, apart from the region's own time. They must finish while the region only waits to unload.
- Such a region does not count as running. Only flow and falling go on there, with the hardening that is part of the flow (D16). It gets no random ticks, its own time stands still, and lying items wait. The same holds for a region that is shown but lies beyond the distance the world runs.

**A sleep.** Decided (X4): as in Minecraft, a sleep moves the clock and the weather and nothing else. That takes back Q6 as far as growth, stations, hunger and thirst went.

- The clock is changing-world's. A sleep adds its span to the clock. It adds nothing to the own time of any region.
- So no plant grows over a sleep, no station works, no fuel burns, no fire spreads, no machine turns and no lying item loses any of its five minutes.
- The weather may be another one in the morning. Its cover is then laid or taken away by ticks from the morning on, and not at once.
- Hunger, thirst and health stay as they were (X4). They are body-danger-failure's.
- A dwarf sleeps at a bed or at a hearth, at any time and wherever it stands (H1, B4, H9).

The list of what a sleep jumps, which this study owned, is gone. Nothing on it is left.

### D8. Use, breaking and placing are abilities

Decided (Q27). Any creature a plugin gives them to can use, break and place. The word is settled too: an ability is one thing a creature does or undergoes (Q1).

A use has two forms: a press, and a hold that lasts while the creature keeps aiming within reach. The hold is what engineering calls working a block. A use can lead to four things, and to nothing else:

| What follows | Example | Whose meaning |
| --- | --- | --- |
| The block changes state | A door opens, a hearth is lit | This study |
| Pieces move between the creature and the block | A store, a station | collect-carry-make |
| A capability of the block acts on the creature | Rest, drink (D13) | The team that owns the capability |
| The block's timer starts or stops | A station begins its work | This study |

A liquid can answer a use too. Drinking from any water with bare hands is decided, so this is the first use that gets built.

- **Breaking and placing.** Today only the character with the id `"player"` may edit. The rules of this study, such as support, falling and records, are checked for the edit of any creature that has the ability. In the Wyram game only dwarves have it at first (H7). A rider breaks, places and uses from the seat, as in Minecraft (L12).
- **Machines.** A component of a machine breaks and places blocks, as in the Create mod (E3). It is no creature. Its edits pass the same checks, and what it breaks drops its item like any break. A structure that moves (E8) rewrites the places of its blocks in one staged command, one whole place per step. What it may carry along is engineering's to write.
- **The input.** Use needs one input beyond movement. Decided (L4): a plugin declares a named action with a suggested key, and an ability reads it by name.
- **The hand.** Decided (H2), as in Minecraft: the right button uses the aimed block, and while sneaking it places instead. The left button breaks the aimed block, whatever is held (H3).
- **A use may ask something of the hand.** A use names what the hand must hold: anything, nothing, or a piece with a named tag. A use whose condition fails counts as no use, and the act of the shortcut follows. A liquid is aimed at only while some use of it fits the hand. Decided (H4): water gives drink only when the selected shortcut is empty or greyed. A vessel is filled at water, and a dwarf that holds a block builds into water as today.

### D9. Things larger than one place

Decided (K5): Minecraft's door. A door is one item that stands two places tall as two linked halves, and each door of a double door opens by itself. The recommendation, joined panels that open as one, was rejected.

One place still holds one number. So a door is no block that owns two places. It is two places that each hold a state of the same block, linked by a rule. Minecraft builds it the same way (sure).

**The contract, for any plugin.** A block may declare that it stands in linked places.

- The block names its places relative to the one it is placed at. A door names the place above. Which place it is, is a state: `half: [:lower, :upper]`.
- **Placing** sets all its places in one step, or none. Every place must be free, and no box may end inside a body.
- **A use** on any of its places changes all of them in the same step. Both halves of a door swing together.
- **Breaking** any of its places breaks all of them, whatever the cause: a hand, a lost support, fire or a machine. The thing drops one item, as a door does in Minecraft (sure).
- **Support** is declared on the place that needs it. A door needs a full top under its lower half (sure).
- A place whose partner is missing breaks at the next change beside it. Generators must place whole things, and tests check that.
- Each place has its own shape for each state. A door leaf is a layer 2/8 thick against one side of its place when shut and against the next side when open. It never leaves its place, so the limits of D3 hold.
- A thing that crosses the border between two regions is placed and broken by the staged commands that the plugin plan asks for across regions. It is never half there.
- The bound is the limit of states (D1): the places times the other states are at most 64. A door has 2 halves, 4 facings, 2 hinge sides and open or shut. That is 32 states.
- Minecraft uses two linked places for a door, a bed and a tall plant (sure). The same contract serves a bed two places long and a reed two places tall. Whether a machine needs a component of more places is engineering's to say.

**Minecraft's door, taken whole.**

- It is placed from one item onto a full top, and faces the builder (sure).
- The hinge side follows what stands beside it, so two doors side by side mirror each other (sure).
- A use opens or shuts one door. Each door of a double door is used by itself (decided).
- A signal opens it too: a door is open while the strength reaching it is above 0 (sure). The signal is the wire of E7 (D6).
- Wooden doors do not burn (to check).

**One difference.** A door does not shut on a dwarf that stands in it. The use is refused, because the engine never lets a box appear inside a body, as for placing today (D6). Minecraft lets a door shut on a player (to check).

### D10. Support means attachment

Decided (Q25). A block names faces that must touch named tags. It is checked at placement and when a neighbour changes. There is no structural strength.

- Placing on the wrong ground is refused with a reason.
- Support is checked when a neighbour changes, never on load. Generators must place supported pieces, and tests check that.
- A block that loses its support breaks and drops its item where it stood, as in Minecraft. It makes no difference what took the support away: a creature, a fall, a fire or a machine.
- A chain breaks in bounded batches per tick. Breaking the lowest kelp drops the column, a few places at a time.
- The pile belongs to the region (Q14). How a dwarf picks it up is collect-carry-make's.

### D11. Loose material falls

Decided (Q25). A block opts in as loose. With nothing under it, it moves down one whole place per step.

- Whole places only. The client may smooth the picture.
- A falling block comes to rest as a block. It stops in the last empty place above whatever lies under it, and it never replaces a solid block.
- Where it cannot rest, it breaks and drops its item, as in Minecraft. That is the case when what lies under it has no full top, such as a torch or a low half block. A loose block placed there by hand stays, also as in Minecraft.
- This is the one point that leaves Minecraft, where a falling block is a body in flight. Here it is never a body. The framework plan builds discrete falling first: "Discrete falling must move a block exactly once, including at region boundaries." A block that changes between a place and a body is also where Minecraft duplicates sand.
- What hangs on a falling block loses its support and drops, as in D10.
- A falling block passes through liquid and leaves it as it was. Only the place where it comes to rest loses its liquid, as in Minecraft. The entry in the region's queue remembers the liquid of the place the block is passing.
- A column falls from the bottom up within a budget per tick. One place per step leaves a dwarf under it a moment to step away, as the rule for hazards asks.
- A loose block holds no record. Generated loose material always rests on something.
- The same move, one block by one place and exactly once, is what a machine may ask for later.

Which materials are loose is for the Surface thread and the game plugin. What a falling block does to a body under it is for body-danger-failure.

### D12. Sides and soft beds

Decided (Q26). A bed is now also what a dwarf sleeps in (H1). This study writes "soft bed" for ground that a body sinks into, and proposes `Soft` as the name of the capability.

*Sides.* `stickiness` per side, 0 to 1, scales walking speed and jump height and stops a wall slide. `climbable` per side is read by a climbing ability. The engine never knows a ladder. A creature without the ability feels an ordinary side.

*Soft beds.* Three numbers and a firm floor:

| Setting | Meaning | Mud | Quicksand | Dense thorns |
| --- | --- | --- | --- | --- |
| `depth` | How far a body sinks from the top, in eighths | 1 to 2 | 5 | 8 |
| `thickness` | How much it slows, as for liquids | Some | Rises with depth | High |
| `sink` | How fast it yields | At once | Slowly | At once |

A side changes grip on a surface the body stays on top of. A bed changes how deep the body is and how fast it moves inside. They compose: the floor of a bed has its own side settings. The engine guarantees a least walking speed in any bed, so a body can always leave.

A bed needs one widening of the engine: the batched query that today tells a step which liquid a body is in also names a block the body is inside, and how deep. The capabilities of D13 use the same answer.

*Fragile* is still a proposal. It is a reaction and no contact number: `to: :impact, above: speed`. It either sets a state of the same block, such as cracked ice, or breaks the block. A break drops the block's item like any other break. Only the downward part of an impact counts, as for harm.

### D13. What a block gives a body

Decided (Q28): each effect gets its own block capability, designed by its own team. The one shared path that this study recommended is withdrawn. Harm still goes the one path of Q10 once it reaches a body.

What this study owns is the ground that every such capability stands on:

- **Where.** A capability may act on a body that uses the block (D8), that touches a named side, or that is inside the block's place. A step already knows the sides a body touched and the liquid it is in. The one widening is that of D12: the same batched query names a block the body overlaps and how deep the body is in it.
- **By state.** A capability is part of the description of a state (D1). A brazier harms while lit and not otherwise.
- **How.** It is delivered in the 20 ms step of the creatures, batched with contact and immersion. No process per block, and no code of a plugin runs in the step.
- **How far.** A block acts on bodies in its own place or at its sides. Acting at a distance belongs to the working or machine that needs it.
- **From the record.** A capability may read and spend from the block's record (D14). A vessel with ten measures of water gives ten drinks.
- **For whom.** A creature without the matching ability ignores it. A creature with no health cannot be harmed.

| Capability | What it says | Who designs it |
| --- | --- | --- |
| Harm | A kind and an amount, for a body that touches named sides or is inside, by depth. At the body it becomes a proposed harm on the one path (Q10). Lava is its first user, fire the second. A body that touched fire burns on for 8 seconds (B5). That is a state of the body and no block's. | body-danger-failure |
| Drink | Which liquid, vessel or block quenches thirst on use. Any water does, the sea too (Q4). A puddle that rain left does (W9). | body-danger-failure, with collect-carry-make for a vessel and changing-world for a puddle |
| Air | A place that gives breath | body-danger-failure, with reaching-the-realms |
| Rest and sleep | A bed and a hearth can both be slept at, wherever they stand, and the one slept at last holds the camp (H1, H9). A sleep moves the clock and the weather only (X4). | body-danger-failure, with building-and-habitation |
| Feed, and tying a mount | A trough, a post | life |
| Rising air | How strongly a vent feeds the one air (Q5) | changing-world |
| Burns | How fire treats the block (D15) | This study |
| Bed, and side settings | D12 | This study |

What the answer costs: about seven capabilities with a delivery each, where one path would have had one. The ground above keeps them alike.

```elixir
defblock Brazier do
  capability %States{lit: [false, true]}
  capability %Reacts{to: :use, set: [lit: :toggle]}
  # Harm is body-danger-failure's capability. The form here is a guess.
  capability %Harm{when: [lit: true], on: {:touch, [:top]}, kind: :heat, amount: 2.0}
end
```

### D14. A block that holds pieces and data

Decided (Q27). A block may keep a sparse record in its region, keyed by place, when it declares one with typed fields: a holder for pieces, numbers, text, a time, one named creature. A record never ticks, carries no shape and has a size limit.

| Block | Record | States | Use |
| --- | --- | --- | --- |
| Store | A holder | None | Pieces move in and out |
| Hearth or furnace | A holder for what is worked, a holder for fuel | `lit` | Pieces move, the work starts, the result waits inside |
| Vessel where water is kept | A liquid and an amount | Empty, filled | Gives drink and spends a measure |
| Tank | A liquid and an amount | Empty, filled | A pump and pipes move counted water in and out (E10) |
| Trough | A holder | Empty, filled | Gives feed to a creature |
| Post | A named creature | Free, taken | Ties and frees a mount |
| Hopper | A holder, a time | None | Pieces move in and out |
| Marker | Text | None | Shows the text |

- A store and a station are each a holder with its own room, counted like the pack and without slots. The record is where such a holder lives. The one step that moves pieces is collect-carry-make's.
- Each kind of station declares how it is worked (C1): only while driven, at once from a list, or alone over time. Only the last needs a timer (D7). A station may also name plain tests of its place (H10), which are the tests of D6.
- A hopper is decided (E4), as in Minecraft. At each turn it takes a piece from a pile that lies on it or from a holder above it, and passes a piece to the holder it points at (sure). A turn is 0.4 seconds there (to check). Here it is data: a timer and the one step that moves pieces. It stops where the world does not run, like everything on ticks (X1). The component is engineering's.
- A tank is decided (E10): as in the Create mod, a pump moves counted water through pipes into tanks. For this study a tank is a vessel: a liquid and an amount in a record. Q3 stands, so no dwarf carries a water source. How a tank's amount meets the flowing water of the world is open (D17).
- The amount in a vessel is a number in the record and no piece. No single piece carries data (C3). So a broken vessel drops as one of its kinds, full or empty. What a part-filled one drops is collect-carry-make's.
- A state shows what the record holds. "The result waits inside and shows on the block" is one state change at the timer that marks the end.
- A hearth burns fuel (Q2). Its `lit` state follows from its record: it is lit while fuel burns. Each piece of fuel is a timer (D7), so no fuel burns while the hearth's place is away or over a sleep.
- An amount may also grow by ticks. A rain catcher is a vessel that fills while rain falls on it and its place runs. It is one of the decided ways water comes home (Q3).
- A block that is broken while it holds pieces drops its own item and every piece it held, where it stood, as a chest does in Minecraft. It is the same when it breaks by losing its support or by burning. The record ends. The break is never refused.
- A record moves with its block or the move is refused. A loose block holds no record.
- A record travels to the client on use and never with the chunk.
- The first one built is a store, once a pack exists. A marker with text can prove the record earlier, since it needs no other team.

### D15. Fire

Decided (Q29): fire spreads and burns blocks, as in Minecraft. The recommendation, a lit state that never spreads, was rejected. Minecraft's fire is taken whole and written down here.

**What fire is in Minecraft.**

- Fire is a block of its own. It fills an empty place (sure). It stands on the top of any block with a full top, or beside or under a block that burns (sure).
- It has an age from 0 to 15 (sure). Bodies pass through it (sure).

**What burns.**

- A block burns only if it is listed, with two numbers: how easily fire catches beside it, and how easily it burns away (sure).
- From memory, to check: planks 5 and 20, logs 5 and 5, leaves 30 and 60, wool 30 and 60, grass and flowers 60 and 100, a bookshelf 30 and 20, a bale of hay 60 and 20, a block of coal 5 and 5.
- Wood burns in every cut: planks, slabs, stairs and fences (sure). Wooden doors, trapdoors, chests, crafting tables and signs do not (to check). Stone, earth, glass and metal never burn (sure).
- A block that burns away is gone and drops nothing (sure).

**What lights it.**

- A creature, with a flint and steel or a fire charge (sure).
- Fire itself, by spreading (sure).
- Lava, which lights blocks that burn near it (sure). How far it reaches is to check.
- Lightning, where it strikes (sure). Rain puts most of these fires out (sure).
- Explosions and the fireballs of some creatures (sure).
- Not a torch, a campfire or a furnace. Those never spread (sure).

**How it runs.**

- Each fire takes a turn about every one and a half to two seconds, on a timer of its own with a random delay (to check: 30 ticks plus up to 9). Lava lights fires on random ticks (to check).
- On a block that burns forever, the fire never goes out. In Minecraft that is netherrack (sure).
- Rain that falls on the fire or beside it may put it out at each turn (sure). The chance grows with age (to check: 20 in 100, plus 3 for each step of age).
- The age rises by 0 or 1 at each turn (to check).
- With nothing that burns beside it, the fire goes out: at once when it has no full top under it, and after age 3 when it has (to check).
- At age 15 on a block that does not burn, it goes out one time in four (to check).
- It tries to burn away each of its six neighbours, by that block's second number (to check: out of 300 at the sides, out of 250 above and below). Fire takes the place of the burnt block while the fire is young, and air later.
- It tries to light the empty places around it: one place to each side, one below and up to four above (to check). The chance follows the first numbers of the blocks beside that place and falls with age. A wet biome halves it (to check).
- So fire climbs fast, creeps sideways and dies down as it ages.

**What puts it out.** Rain. A liquid that enters its place (sure). A creature that strikes it (sure). Losing the block it clings to (sure). Burning out.

**What it does to things.**

- It harms a body inside it and sets the body alight, which goes on burning after the body leaves (sure). Decided (B5): a body that touched fire burns on for 8 seconds unless water or rain puts it out. Lava stays as decided: harm by depth, and nothing burns on. The harm is body-danger-failure's capability.
- It destroys lying items (sure). That is one of the named exits of Q21.

**Where it runs.** Only where the world runs (sure). It does not spread into land that does not run (to check). Decided (K1): a fire stops with its place and burns on from where it was when a character comes back. Since X1 that is the rule for everything on ticks. Since W1 a fire can stand still in sight, beyond the distance the world runs. A sleep does not move a fire either (X4).

**A switch.** Minecraft has a world rule that stops fire from spreading and burning (sure). It is kept here as a world setting.

**What the project rules change.**

- *No process per block.* A fire is one entry in the region's queue, a place and a due time. The budget per tick bounds the work, so a very large fire burns a little slower and never stalls the game.
- *Authority in Elixir.* The region draws every chance. The draws are seeded by the place and the time of the turn, so a reload gives the same fire.
- *Weather.* A bolt lights what burns where it lands (W2). That is weather writing a block, through the same placing rule as any other fire. Rain writes nothing: the fire asks the weather at its turn whether rain falls on it.
- *Nothing declines by itself.* Decided as in Minecraft all the same: lava lights what burns beside it (K2) and a bolt lights what burns where it lands (W2). So a wood can burn with no creature's doing, once a dwarf is near.
- *The dying world is told by design.* Minecraft's generators set woods beside lava, which then burn when a player first comes near (sure). Here one reading keeps both K2 and that rule: generators keep what burns out of lava's reach, and a test checks it. Burnt ground beside lava is drawn by design. So found land never burns before a dwarf does something or a storm passes. This is the study's reading and not Hannah's words, so it stands under "Open questions (not asked)". The gap is the Surface thread's to build.
- *A block is never destroyed for nothing.* Fire is the exception Hannah chose. A burnt block drops nothing, as in Minecraft.

**What follows for the rules of this study.**

- A block burns only if it declares `Burns`, with the two numbers of Minecraft. Each shaped block declares it by hand (D2). Which blocks burn is for the Surface thread and the game plugin.
- A block may declare that fire on it never goes out.
- When a block burns away, what hung on it loses its support and drops (D10), and loose material above it falls (D11). The fire may then destroy the piles.
- A holder that burns drops what it held (D14).
- A creature lights a fire by a use with a piece that lights. Which piece that is, and its recipe, is collect-carry-make's. A working or a machine places fire by the same rule.

```elixir
defblock BirchPlanks do
  capability %Look{all: "birch_planks"}
  capability %Burns{catches: 5, burns_away: 20}
end
```

**Contained fire.** A hearth, a torch, a brazier and a forge are no fire block. Each is its own block with a `lit` state. It glows, may harm through its Harm capability, and is a condition for preparing food and making things. It never spreads, like the torch, the campfire and the furnace of Minecraft (sure).

**Fuel.** Decided (Q2): a hearth or furnace burns fuel, and nothing else kept gets worse. In Minecraft a furnace burns fuel only while it has something to work on, and one piece of fuel burns for a set time (sure). A campfire and a torch need none (sure). Whether a hearth here burns fuel only while it works or also to stay lit is collect-carry-make's to say. This study gives both the same record and the same timer (D14, D7).

### D16. Liquids that react

Decided (K7): as in Minecraft, flowing lava that water touches becomes stone too. A dwarf can cross lava anywhere and make stone without end. The recommendation, that the two only stop each other, was rejected. "A substance changes only at a station" and "no deposit refills" yield here.

**Minecraft's rule, taken whole.** Which meeting gives which rock:

| What meets | What forms | Where | The lava |
| --- | --- | --- | --- |
| Water beside or above a lava source | Obsidian (sure) | In the place of the lava | The source is used up (sure) |
| Water beside or above flowing lava | Cobblestone (sure) | In the place of the flowing lava | Its source stays and flows again (sure) |
| Lava that flows down into a place of water | Stone (sure) | In the place of the water | Its source stays (sure) |

- Which sides count in the first two rows is to check: above and the four sides, and not below.
- Water is never used up. A source of water stays a source (sure).
- Rain does not harden lava (sure).
- The second row is the stone without end: a stream of lava beside a stream of water gives a new block each time one is broken (sure).
- Minecraft has a fourth meeting, lava over soul soil beside blue ice, which gives basalt (sure). It needs blocks this world does not have, and is left out.
- Hardening makes a hiss and smoke there (sure). Sound and picture are changing-world's and the Surface thread's.

**Here.**

- It is data. A liquid declares, for another liquid named by tag, three blocks: what its source becomes, what its flowing place becomes, and what forms where it falls into the other. The engine knows no lava and no water.
- It is part of the flow rule. It happens in the liquid queue when a place of liquid is written or a neighbour changes, as in Minecraft. So it finishes with the flow, also in a region that only waits to unload (D7).
- The block that forms is an ordinary block. It drops its piece when broken, and collect-carry-make owns that piece.
- Which three rocks of this world they are is the Surface thread's and the game plugin's. The names above are Minecraft's.
- Lava can be crossed wherever water can be led. Q3 stands: a dwarf carries no water source. So the water comes by a channel, or from a tank if D17 allows it.
- One difference, by the rule of D6: no change may put a box inside a body. A place does not harden while a body is in it, and hardens once the body has left. Minecraft lets the block form around a body (to check).

A pond that freezes is a state of water set by the weather, and no reaction of this kind.

### D17. Holding water in a built rim

Depends on D1 and D3. Open, and not asked. Today any block, however thin, stops a stream, and a thin block shares its place only with a source.

- **A.** Keep the rule by place. A rim holds when every place around the liquid has a block. A gap is an empty place and the liquid runs out there.
- **B.** A rule by face. A shape seals only the faces it covers, and a stream may share the place on the open side.
- **C.** Partly filled places with counted volumes.

**Default: A.** It is built and costs nothing. B multiplies every state that leaves room by every liquid and every level. A building material would go from 62 numbers to about 300. C is another liquid engine. The cost of A is visual: a thin lip can stand one place away from its water. Placing the layer against the face nearest the liquid closes that gap, and the waterline is the Surface thread's drawing.

How water is kept at home follows from Q3. A source is never made and never carried. So a built basin holds a stream for as long as a channel feeds it, and drains when the channel is cut. A vessel is one block with a counted amount (D14), filled by hand or by rain. Liquids do not rise or fall by themselves.

**Tanks and pipes.** Decided (E10): a pump moves counted water through pipes into tanks, as in the Create mod. The endless spout that engineering recommended was rejected. So there are two kinds of water. The water of the world is places of liquid with endless sources. The water of machines is an amount in a record (D14). Where the two meet is open, for engineering, collect-carry-make and this study:

- *Taking in.* A pump beside a source fills by count and leaves the source, because the flow never takes a source away. That is this study's default. The Create mod drains a small pool and treats a large one as endless (to check).
- *Letting out.* This study's default: an open outlet runs a stream for as long as its tank holds water, and spends the amount by time. A state of the outlet counts as a source for the flow rule while that holds. When the tank is empty the stream drains. No stored source is ever made, so Q3 and "no source is created automatically" stand.
- *Drinking.* This study's default: a tank answers a use as a vessel does and spends a measure.

### D18. Currents and rising air

Decided (K6): as in Minecraft, a flowing liquid carries every body along, with a strength set per liquid, and still water never pushes.

- A flowing place pushes bodies down the fall of its levels, and a falling column pushes down. Sources are still.
- Flow levels already say which way a stream runs, so nothing is stored and it costs no numbers. It acts on every body in the creatures' step, as buoyancy does.
- Authored streams, with a direction as a state of the liquid, wait for a generated river or a route between realms.

**Lying items.** Decided (Q14): flowing water carries a lying item, as in Minecraft. A pile is region data and no body. It moves one place at a time down the fall of the levels, on the region's step, as collect-carry-make 42 says. So a channel carries items to a spot. There a hand picks them up, or a hopper takes them in (E4).

**Rising air.** Decided (Q5): one air with no ceiling, fed by slopes that face the wind, a vent block and a magic lift. This study is one source of it. A vent is a block that is no obstacle and declares how strongly it feeds the air in its own place. That capability is changing-world's (D13).

### D19. Order of play

Open, and not asked. This is the study's default. Each step can be walked and judged alone. Engineering's first machine is the mill (E12), so a water wheel may pull currents forward.

1. Harm in lava, with body-danger-failure's first slice. It needs the ground of D13 for a body inside a liquid and nothing else of this study.
2. Use, and drinking from water, with their second slice.
3. States, and the first shaped block written by hand: a slab. Walk the 1.5-block passage of #40.
4. Stairs and the half step.
5. A first custom model, with the measurement against cubes.
6. Logs and beams along the span.
7. A lever and a lamp that a state lights. Then a door, with the linked places of D9. The wire between them is engineering's (E7).
8. Attachment: turf, reeds, a panel that needs backing. It needs dropped items, which are collect-carry-make's.
9. Random ticks and the region's own time, with one plant of changing-world as the first user. Then weather's cover as a layer.
10. Fire, with a way to light it and a way to put it out.
11. Lava that hardens where water touches it.
12. Soft beds: mud and quicksand.
13. A store, then a hearth with fuel and a vessel, once stations exist.
14. Sticky and climbable sides.
15. Loose material.
16. Currents.

### D20. Dry rooms under water

Depends on D17. Open, and not asked. The first review gave this study the fact and any rule. building-and-habitation and reaching-the-realms wait for it.

The facts, from the flow rule as it is built:

- The sea is made of sources. The flow never takes a source away.
- A block that fills its place replaces the liquid there. Taking that block back leaves an empty place.
- Water that flows into an empty place from a source beside it is a stream. A stream drains by itself when nothing feeds it.
- Any block stops a stream, also a thin one and also an open door.

So a room under water can be made dry today. Close the walls. Fill every place of water inside with a full block and take the blocks out again. A leak lets in a stream and no source, and the stream drains once the gap is closed. An open door in the wall keeps the sea out, because its place is taken. A thin piece set into the wall while the place is still wet keeps its source and leaks.

- **A.** No new rule. Sources inside go one by one.
- **B.** A drain. One use empties a closed space of its sources, up to a bound of 512 places. In an open space it is refused and the leak is shown.
- **C.** A source that is shut in drains by itself.

**Default: A now, B when the first home under water is scoped.** B is one bounded search. C needs a search at every edit near water, and it would empty a pool that a builder wants to keep.

### D21. Layers that stack

Depends on D2 and D3.

- **A.** One layer per place. A second one goes into the next place.
- **B.** A layer placed onto a layer of the same block against the same face makes it thicker, when the block declares it. Two slabs fill the place. A cover grows by eighths.

**Default: B.** It is what Minecraft does with slabs and snow (sure). For weather's cover it is decided (W3). For slabs it is open and not asked.

- The doubled slab stays the slab block, in its doubled state. It never becomes the full block.
- Broken, a thicker layer drops the layers it was made of. A doubled slab drops two slabs, as in Minecraft (sure). A cover three eighths thick drops three covers.
- So nothing is joined back up into a block, which is what collect-carry-make 41 and Q17 say.
- Two different blocks never share a place.
**Weather's cover.** Decided (W3, C5 / W8): weather lays real layers of snow, ash or sand and takes them away again, and each gives its material.

- The cover is a block like any other: a layer of this kind, saved with its region. This is the coordinator's reading, and this study takes it. The earlier proposal, that cover is never saved and is set straight when a place loads, rested on the catch-up and is gone with it.
- Weather lays it and takes it away by ticks, where the world runs (X1). It lies in an empty place on a full top, never in a place where a body stands, and it grows and shrinks by eighths. When, where and how thick is changing-world's.
- A place that is away keeps the cover it had. It changes again by ticks once the place runs.
- A dwarf that breaks a layer gets its material, a piece for each eighth, as a thicker layer drops the layers it was made of. The place is then empty and saved so. Leaving and coming back gives nothing back. Only weather that lays cover there again does. So no layer is collected twice.
- Snow, ash and sand never run out where weather lays them. "No deposit refills" holds for the ground and not for what the sky lays.

**Puddles.** Decided (W9): rain leaves thin puddles in hollows open to the sky, which quench thirst and dry up after. This study's default: a puddle is a thin block with the Drink capability (D13), laid and dried by ticks like cover. It is no liquid, so no source is made and nothing flows. Whether it is that or a liquid is changing-world's to say.

### D22. Edges of half blocks

Decided (K8): the top edge of a box that reaches the side of its place and is at least a quarter block thick holds a hanging dwarf. Minecraft has no hanging, so it gave no answer.

- The edge is read from the boxes that collide, in any state. So a slab, a stair, a beam, a panel and a custom model give edges, and a thin cover, 1/8 thick, gives none.
- A door leaf is 2/8 thick and reaches the side of its place, so its top holds.
- A scramble still needs a wall to kick. The numbers of Hang stay as they are.
- No block declares anything for it. A builder who wants a wall that cannot be climbed caps it with something thinner than a quarter block.

### What other teams asked

| Team | Question | Answer here |
| --- | --- | --- |
| collect-carry-make | Can a placed block hold pieces, keep a timer and answer a use? | Yes, decided: D14, D7, D8. |
| collect-carry-make | One declaration for material, form and block. | No, decided: a block per shape, D2. |
| collect-carry-make, building-and-habitation | The parts of a beam and of a panel. | Two each: D3. |
| collect-carry-make | Do two slabs go back into a block? | No. A doubled slab drops two slabs: D21. |
| body-danger-failure | A block to rest at. A block harmful in one state and safe in another. | Its own capabilities on the ground of D13, by state: D1. |
| building-and-habitation | How water leaves a closed space. | D20. |
| building-and-habitation | May a use ask for an empty hand? What does a piece do that loses its support? | Yes: D8. It breaks and drops its item: D10. |
| building-and-habitation | Can a wooden home burn? | Yes: D15. A creature, lava or a bolt can light it (Q29, K2, W2). |
| building-and-habitation | A door. | Minecraft's door, as linked places: D9. |
| engineering | Authored and derived states, descriptions that differ by state, use by any creature, one shared queue, a stored time, a block that would close on a body, a discrete move, a state that counts as a source. | Yes: D1, D6, D7, D8, D11, D14, D17. |
| engineering | Does a current move a lying item? | Yes, to a spot, one place at a time: D18. A hopper takes it in there (E4). |
| engineering | What does a block need from a signal? | To be told that the strength reaching it changed, 0 to 15: D6. The signal is redstone wire (E7), and a wire is 16 states. |
| engineering | May a component break and place blocks? What is a hopper as a block? What is a tank? | Yes, through the same checks: D8. A holder with a timer: D14. A vessel with a counted amount: D14, D17. |
| engineering | Which drives work while away? | None. Nothing on ticks moves where the world does not run (X1): D7. |
| changing-world | Can a bolt start fire? Do liquids rise and fall? Do plugins get states? How does growth advance? | Yes (W2). No. Yes. By random ticks, only where the world runs: D6, D7. |
| changing-world | May weather write blocks? Is its cover saved? What does grass do while its place is away? | Yes, a layer like any other, saved, that gives its material: D21. It waits, like everything on ticks: D7. |
| changing-world, collect-carry-make, life, body-danger-failure | What a sleep jumps. | Nothing but the clock and the weather (X4): D7. |
| collect-carry-make, reaching-the-realms, body-danger-failure | What forms where lava meets water? | Minecraft's three rocks, by declared pairs: D16. |
| reaching-the-realms | A block that lifts bodies. A place that gives air. | A vent and air are capabilities of their own teams: D13, D18. |
| magic | A block that is on or off. A block that acts on a space near it. | D1. Only its own place and sides: D13. |
| combat | A block that hurts proposes the same hit as an ability. | Yes, by Q10 and Q28: D13. |
| life | Who owns named inputs? | Decided (L4): a plugin declares a named action. Use reads it by name: D8. |

## Round 3 (answered)

Answered on 2026-12-26. The answers are under Agreed. The questions stand here as they were asked.

**K7. Header:** `K7 lava rock`

Question: Lava and water both flow, and liquids do not react today. In Minecraft, lava that meets water hardens into stone, which also gives stone without end. Decided so far: a substance changes only at a station, and no deposit refills. What should happen where lava and water meet?

- **They stop each other (Recommended).** Neither turns into anything and each blocks the other's flow, so lava stays a barrier that only building crosses.
- **Only sources harden.** A lava source that water touches becomes rock once and is gone, while flowing lava does not, so there is no stone without end.
- **Stone forms.** As in Minecraft: flowing lava that water touches becomes stone too, so a dwarf can cross lava anywhere and make stone without end.

**K8. Header:** `K8 edges`

Question: A dwarf can hang from the top edge of a whole block and pull up. Half blocks, stairs and custom models are decided, and walking takes a rise of half a block. Should the top edge of such a shape also be an edge to hang from?

- **Any solid edge (Recommended).** The top edge of a box that reaches the side of its place and is at least a quarter block thick holds a dwarf, so what looks like a ledge is one.
- **Each block says.** A shaped block declares whether its edges hold, as it declares whether a hook holds, so a builder can cap a wall with something smooth.
- **Whole blocks only.** Only a full block gives an edge, as today, so slabs and stairs never hold a hanging dwarf.

The notes that stood under this round are overtaken. The study had read point 30 as "grass catches up", and changing-world had read W4 as "grass waits". Hannah settled it with X1: grass waits, like everything on ticks. The other readings of that note now stand under "Open questions (not asked)".

## Round 2 (answered)

Answered on 2026-12-26. The answers are under Agreed. The questions stand here as they were asked.

**K1. Header:** `K1 fire away`

Question: Fire spreads and burns blocks, as in Minecraft, and only where the world runs. Other things catch up when a place loads again, but a spreading fire cannot be drawn block by block. What should a fire that is still burning become when its place goes away?

- **It waits (Recommended).** As in Minecraft: the fire stops with its place and burns on from where it was when a character comes back.
- **It burns to the end.** The region stays loaded until its fires are out, as it does for liquids, so you return to what the fire left, with a straight edge where the region ends.
- **Drawn by chance.** On return the engine draws how far the fire got: blocks that burn and are joined to it are gone by chance and the fire is out, which is cheap but only a likeness.
- **It goes out.** Every fire in a place that goes away is put out, so nothing burns while no one is near and walking away ends a fire.

**K2. Header:** `K2 ignition`

Question: Fire spreads and burns blocks, as in Minecraft (decided). There, lava and lightning also start fires, so a forest or a wooden home can burn with no creature's doing. Our rule that the world never declines by itself speaks against that. What may start a fire, besides a creature?

- **Lava only (Recommended).** Lava lights what burns beside it and lightning lights nothing, so every fire has a cause a builder can see, and generators keep wood out of lava's reach.
- **Lava and lightning.** As in Minecraft: a storm can also set a forest or a wooden home alight, and rain puts most such fires out.
- **Nothing else.** Only a creature, a working or a machine starts a fire; lava harms and destroys items but lights no block.

**K3. Header:** `K3 models`

Question: Custom models come from the start (decided), and you warned that they must not get heavy. A model lists boxes that collide and boxes and flat sheets that are drawn, all inside its own place. How much may one model hold?

- **Small fixed budget (Recommended).** At most 8 drawn boxes, 4 sheets and 4 boxes that collide; a heavier model is refused when the plugin is built, so the worst chunk has a known cost.
- **Tight budget.** At most 4 drawn boxes, 2 sheets and 2 boxes that collide, which covers benches, posts and steps but not fine furniture.
- **No fixed limit.** As in Minecraft: a model may hold any number of boxes, and keeping chunks light is left to whoever writes the plugin.

**K4. Header:** `K4 half step`

Question: Stairs and half blocks are decided. Today a creature must jump every rise, however small, so a staircase would be hopped. Should walking carry a creature up a rise of half a block without a jump?

- **Walk up half blocks (Recommended).** As in Minecraft: stairs and slabs are walked without a jump, as a setting of each creature's walk, so a mount may step higher and a small creature lower.
- **Stairs as ramps.** A stair collides as a slope, which is smoother but adds a new kind of collision beside boxes.
- **Keep jumping.** Every rise needs a jump, as today, and a staircase is hopped.

**K5. Header:** `K5 doors`

Question: No block is larger than one place, and a dwarf is taller than one. A door is then built from panels, each a block that swings on a use. Should a use on one panel also turn the panels joined to it?

- **Joined panels together (Recommended).** A use turns every panel of the same block joined in its plane, up to 8, so tall doors, double doors and gates open as one.
- **Minecraft's door.** As in Minecraft: a door is one item that stands two places tall as two linked halves, and each door of a double door opens by itself.
- **Each panel alone.** Every panel opens by itself, and wider doors wait for machines.

**K6. Header:** `K6 currents`

Question: Flowing water carries lying items, as in Minecraft (decided). Liquids do not push creatures today. Should a flowing liquid also push every body down its fall?

- **Pushes every body (Recommended).** As in Minecraft: a stream carries a swimmer along with a strength set per liquid, and still water never pushes.
- **Items only.** Creatures swim and wade in a stream as in still water, and only lying items drift.

Not asked then, because Minecraft or a decision answers it: that a burnt block drops nothing, that rain puts fire out, that a torch and a hearth never spread fire, that a sleep takes nothing off a lying item's five minutes, and that a doubled slab drops two slabs.

## Needs from other teams

| Team | What this study needs |
| --- | --- |
| collect-carry-make | The piece for each shaped block, and which of block and piece names the other. The batches for a panel and a beam at two parts each, and for a door at four. The piece each layer of cover gives (C5 / W8), and the pieces of the rocks that form where lava meets water (K7). Whether a hearth burns fuel only while it works. The piece that lights a fire. The one step that moves pieces into and out of a record, which a hopper uses too. How a vessel is filled by hand, how many measures it holds, what a part-filled one drops (C3), and whether it is filled at a tank. |
| body-danger-failure | The Harm, Drink, Air and Rest capabilities, on the ground of D13. The 8 seconds a body burns on (B5), as a state of the body. What a falling block does to a body under it. |
| engineering | The wire and its components as blocks, each within 64 states (E7). The hopper as a component (E4). What a structure that moves may carry: a block with a record, or a linked thing such as a door (E8). Whether a machine needs a component of more than two places. How a pump takes water in and how an outlet lets it out (E10, D17). What working a block does while it is held. |
| building-and-habitation | Which shapes and models buildings need first, under the budget of K3. Whether a bed is two places long, as a linked thing of D9. The ghost of H6, by the placing rule of D5. |
| changing-world | How far the world runs (W1). When weather lays cover and how thick (W3). Whether leaves and glass stop rain, since they let the sky through (W10). Whether a puddle is a block or a liquid (W9). The plants that grow by random tick, and the rule of grass (W4). The capability of a vent. Whether rain falls at a place, for a fire to ask. |
| reaching-the-realms | Whether climbable blocks and currents are routes between realms. |
| life | Whether creatures use doors and troughs. |
| magic | Whether a working may place fire. What reaches a block from a carrier that leads magic (E5, M13): the strength of the wire, or something of its own. |
| Surface design thread | Which blocks burn, and their two numbers. Which three rocks form where lava meets water (D16). A gap between lava and what burns in generated land, with a test (D15). Which materials are loose. Which soft beds exist and their numbers. The cutout drawing mode. Whether far models are drawn simpler. How a waterline meets a thin lip. |

## Prior art

**Minecraft.** It moved from four bits of data per block to one number per state. That works, but independent axes multiply: one wire block has 1,296 states. A stair has 80 because its corner form and its water are stored. Here corners are worked out from neighbours and a stair has 8. Every shaped block is written by hand there, which Hannah chose here too. Sharing a place with water was added block by block and for water only. Wyram already does it for any thin block and any liquid. Blocks that hold data and tick became a known cause of lag, so records here never tick. Everything stops in land that is not loaded, so players build machines whose only purpose is to keep land loaded. Hannah chose the same single rule here (X1), so the same wish will come up. It stands under the open questions. Falling blocks turn into bodies, which is the source of its duplication bugs, and generated sand hangs in the air until touched. Spreading fire burned so many homes that a switch to turn it off was added. Hannah chose spreading fire, and the switch is kept. Lava beside water gives stone without end, which Hannah chose here too (K7). A door is two linked blocks, as here (K5). Half blocks never got an upright form, which players still ask for. The layer has it from the start. Its models have no limit on their boxes, and heavy models are a known cost in modded play.

**Luanti (Minetest).** The closest to a plugin-first engine. It keeps a second byte per place whose meaning each block chooses. One meaning per block was not enough, so the engine grew fused meanings such as colour with facing, one at a time. That is the case against option B of D1. Its `attached_node` and `falling_node` groups are D10 and D11 as data, and they work. `climbable` and a movement resistance for blocks that are no liquids are plain block settings there, as in D12. Its random block modifiers are a regular source of server lag. That is why D6 skips chunks with nothing that reacts and returns only the hits.

**Terraria.** Any solid tile can be hammered into a half block or a slope, so shape is separate from material everywhere. Players like it. Sand falls and large collapses are slow and can bury the player. Liquids are counted volumes that mix into blocks, and both the settling and the mixing have long been used to duplicate liquid. That supports keeping sources endless, and keeping the water of machines a plain count in a record (D17).

**Vintage Story and 7 Days to Die.** Vintage Story stores chiselled blocks as data-heavy records with their own shape. Large chiselled builds are known to slow chunks, which is why a record here carries no shape and a custom model is fixed data with a cap. It keeps the hour a block was last looked at and catches growth up when the land loads. Hannah decided against that here (X1). Its cave-ins are a world setting, because players split over them. 7 Days to Die computes structural strength for every build. Surprise collapses are a standing complaint and the upkeep is costly. Both support attachment over strength in D10.

## Open questions (not asked)

Hannah is done with questions for this meeting. Each of these is asked when its feature is about to be built. Until then the default holds.

| Question | Default | Waits for |
| --- | --- | --- |
| May anything keep a place running with no dwarf near, such as the camp or a block made for it? | Nothing does. A home works only while a dwarf is within the distance the world runs (X1). | The first home with a station or a machine. changing-world sets the distance. |
| What happens to a change that would write into a place that does not run, such as fire spreading over the border or a hopper passing a piece across it? | It is not made. The block tries again at its next turn. | The slice of random ticks and timers. |
| Are the picks of random ticks seeded, so that a reload gives the same world? | Yes: by the world's seed, the chunk and the steps its region has run. This is the coordinator's note and not Hannah's words. | The slice of random ticks. |
| How many random ticks, and what budget? | Three picks per section and tick, as in Minecraft, and at most 64 hits per region and step, with the rest dropped. | Measuring, in the slice of random ticks. |
| May any change put a box inside a body: a door that shuts, lava that hardens, cover that is laid, a structure that moves? | Never. The change is refused or waits until the body has left. Minecraft lets a door shut and stone form (to check). | The door slice, and engineering for structures that move. |
| Do generators keep what burns out of lava's reach? | Yes, with a test, so found land does not burn before a dwarf comes near. This is the study's reading of K2 beside "the dying world is told by design". | The fire slice, with the Surface thread. |
| Which three rocks of this world form where lava meets water? | The plain stone of the realm, its rubble, and a dark glass, for Minecraft's stone, cobblestone and obsidian. | The Surface thread and collect-carry-make. |
| How does the counted water of a tank meet the water of the world? | A pump leaves the source it draws from. An open outlet runs a stream while its tank holds water. A tank gives drink like a vessel. | Engineering's pump, after the mill (E12). |
| Is a puddle a block or a liquid? | A thin block that gives drink, laid and dried by ticks. No source is made. | changing-world. |
| Do leaves and glass stop rain, though they let the sky through (W10)? | Yes. The region keeps two heights per column, one for the sky and one for rain. | changing-world's weather slice. |
| Does a rim hold water by place or by face (D17)? | By place, as built. A thin lip can stand one place from its water. | The first basin or channel in a home. |
| How does a room under water get dry (D20)? | No new rule now. A drain block when the first home under water is scoped. | reaching-the-realms and building-and-habitation. |
| Do two slabs of one block share a place (D21)? | Yes, as in Minecraft. A doubled slab drops two slabs and never becomes the full block. | The slab slice. |
| What is linked beside a door (D9)? | A bed two places long and a plant two places tall, by the same contract. | building-and-habitation and changing-world. |
| What may a structure that moves carry along (E8)? | As Minecraft's pistons: no block that keeps a record, and a door breaks and drops (to check). | Engineering. |
| How does a block break on impact (fragile, D12)? | A reaction to an impact above a speed, which sets a state or breaks the block. A break drops its item. | The first fragile block, such as thin ice. |
| Are there authored streams, with a direction of their own (D18)? | Not yet. Currents follow the fall of the levels. | A generated river, or a route between realms. |
| In which order is this built (D19)? | The list in D19. | The first spec. |
| Is the place still wide enough at 16 bits (D2)? | Yes. Reassess when a real game passes half of the 65,535 numbers. | The state phase of the plugin plan. |
| Are the claims about Minecraft marked "to check" right? | Each is checked against the game when its feature is specified: fire's numbers, the hopper's turn, the sides that harden lava, the door that does not burn. | Each feature's spec. |
