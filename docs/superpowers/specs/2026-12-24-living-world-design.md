# The living world: design of steps 0 to 2

Status: approved on 2026-12-24. The spec for the work is [#114](https://github.com/nahharris/wyram/issues/114). The [drawings and anatomy of the Crownbacks](../../game-design/art/crownbacks/README.md) are approved too. Sentences that start with *Author's call* were proposed by the author and accepted with the rest. Words in bold on first use are defined in the [glossary](../../../GLOSSARY.md).

## Why

The player should feel tiny and amazed in front of a glorious past, and ask what could have ended such powerful beings. Nothing in the game ever answers. The world is decaying, but it is not dying: there is life everywhere, and it is worth living in.

Success is a walk. The project owner walks through each step and likes what they see and feel.

## Goals, non-goals, anti-goals

**Goals of the whole effort:** four **realms** of equal life and importance in one connected world without loading screens; **remains** of four **lineages** in three **generations**; ancient trees; **transition biomes**; **creatures** that make evolutionary sense.

**Not now:** cities and dwarf inhabitants. They become a project of their own once the world is mature. Also not here: bone as a material for crafting, swimming and water murkiness (the movement work covers the last two).

**It would be a failure if** the past looked like decoration, repeated often enough to become ordinary; if one realm felt like a side trip; if the world felt dead; or if anything explained the end of the colossi.

## Way of working

- Small steps. Each one can be played, and each unlocks the next.
- A step is done when it is merged, holds 120 FPS on the project owner's laptop (RTX 4050, 2240 by 1260), and the project owner has walked it and liked it. Rough art is fine if the feeling is right.
- Nobody plays the game yet. A step may break saved worlds and plugin contracts if that makes the game better in the long term. The game must still leave old worlds on disk unchanged and say why it does not open them.
- Mechanics are generic. The Wyram plugin uses only the public plugin API, and other plugins can use every new mechanic.

| Step | What one can play | What it unlocks |
| --- | --- | --- |
| 0. Tall world | Fly from the deepest rock to 1,000 blocks up without waiting | room for realms and colossi |
| 1. Four realms | One simple biome each for ocean, underworld and skies, two on the surface; thin blocks such as kelp | everything else |
| 2. First remains | Crownbacks in three generations, ancient trees, roots and branches | places worth traveling to |
| 3. Grand landscapes | Huge caverns, archipelagos, deep sea, mountains that reach the islands | the settings of the concept art |
| 4. More biomes | Swamps, beaches, snow, volcanoes with ash storms | homes for different life |
| 5. First life | A few creatures in each realm | danger, behavior, families of creatures |
| 6. Again | The other lineages and more creatures, one realm at a time | cities, later |

Steps 3 to 6 get their own short round of questions when they come up. This document only designs steps 0 to 2.

## Step 0: tall world

The world spans 2,048 blocks, from -1,024 to 1,023, with the sea at 0. It must not load slower than the 512 blocks of today.

### Approaches

| Approach | For | Against |
| --- | --- | --- |
| **A. A ball of near chunks, distant tiles for the rest** (chosen) | About 5,600 chunks at radius 11 instead of 12,064 today, at any world height. Keeps the distant terrain that exists. | Distant tiles have to appear above and below the ball too, not only around it. |
| B. Full columns, but skip air and plain rock | Least work | The number of chunks still grows with the height: 48,256 of them to track, store and visit. |
| C. One tree of cells that get coarser in all directions | Far caves for free | Replaces streaming, distant terrain, meshing and light at once. Too large for a first step. |

This was the author's call: the project owner asked for the height and for "very optimized world loading".

### Design

- **Near chunks** lie in a ball around the player. `ChunkStream.keys/3` gets a vertical distance.
- **Who draws a place.** Today a whole column belongs to either near chunks or a distant tile. Rings keep that rule per column. Near chunks instead mark each finished chunk in a small volume that repeats, and distant terrain leaves out exactly those places. Nothing is drawn twice, and nothing disappears before its replacement is ready.
- **Distant tiles** also cover the area of the ball itself, so that someone high up sees the land below. They already store columns as runs, so height costs them little once the generator produces runs directly instead of visiting each block.
- **Without rings** the land would vanish as soon as one is above the ball. *Author's call:* at least one ring is always on, the default becomes three, and all goals about speed are measured with three. Games without a native generator keep loading full columns.
- **Caves at the edge of the ball.** Distant tiles leave out caves that do not open to the sky, so nothing would be there. *Author's call:* until step 3, darkness closes in before that edge when one is underground. Step 3 needs far caverns, and gets them by keeping large caverns in the runs of distant tiles, which can already hold several gaps.
- **Plain chunks** (only air, or only one kind of rock) are recognized before any block is computed, kept as a single value, and sent as one.
- **Everything that knows the old height** follows: the clouds at Y=420, the start of the map from above, fog, spawning, control commands and the documentation.

### Done when

- Flying straight up, down and sideways at full speed shows no holes and stays at 120 FPS.
- The time until everything around the player is drawn is no longer than on main, measured in the same place before and after.
- Memory of engine and client is no higher than on main in the same place.
- The generator gives the same blocks for a chunk whether it is recognized as plain or computed block by block.

## Step 1: four realms

| Height | Realm |
| --- | --- |
| 500 to 1,000 | skies |
| 0 to 500 | surface and mountains |
| 0 to -300 | ocean |
| -100 to -1,000 | underworld, deeper below the ocean |

The numbers may move once we have walked them. The underworld runs below everything, also the ocean.

### Approaches

| Approach | For | Against |
| --- | --- | --- |
| **A. Each realm picks its own biome for a place** (chosen) | A forest no longer decides the caves below and the islands above. Every realm can have its own climate and size of biomes. | Biomes in the plugin API name their realm, so existing ones change. |
| B. Biomes with height limits in one list | Small change | Realms compete with each other for weight, and one more surface biome changes the caves. |
| C. A separate world for each realm | Simple generators | Breaks the rule of one connected world. |

### Design

- A world lists biomes per realm. For each column the generator picks one biome of the surface or the ocean, one of the underworld and one of the skies, from separate fields.
- Everything that belongs to a biome follows its realm: layers of ground, features, remains, weather and fog.
- First biomes:

| Realm | Biome | Look |
| --- | --- | --- |
| Surface | Green woodland | what "wilds" is today |
| Surface | Red desert | sand, mesas of red rock in bands, cacti |
| Ocean | Kelp forest | tall kelp, corals that glow |
| Underworld | Crystal dark | dark rock, blue crystals that glow, rooms up to 60 blocks high |
| Skies | High meadows | thin grassy islands, waterfalls that end in mist |

- **Submerged blocks.** Every block that does not fill its place, such as kelp, can stand in any liquid. Placing one into a liquid source submerges it, and removing it leaves the liquid. The liquid keeps flowing out of that place, and drawing, light and swimming treat the place as liquid too. *Author's call:* the engine derives one variant of the block for each liquid, as it already derives the levels of flowing water. One place still holds one block number, so chunks and saves stay as they are. That lava sets such blocks on fire may come later.
- **The underworld is not one connected maze,** just as land is not. Some caves join up through passages. Many caverns are sealed, and the largest are worth digging for. *Author's call:* the rock gives hints near a sealed cavern, such as crystals that become more frequent toward it, so that digging follows a trail and not only luck.
- Wide chasms and cave mouths lead from the surface into the underworld on foot. The skies can only be reached by flying until step 3.
- **Clouds have several heights**, as in real life, and islands float below, between and above them. *Author's call:* three to start with: heavy rain clouds near 600, scattered ones near 750, thin veils near 950. The lowest islands lie below the rain clouds and get wet. The weather decides how much of each there is, so that a cloudy day gives the islands a sea of clouds below them. Clouds cover what lies behind them, whether one looks up or down, and passing through one is like fog.
- **It only rains below the rain clouds.** Above them the sky is dry while a storm goes on underneath. Lightning sometimes strikes upward from the top of a storm.
- The player starts on dry land in any surface biome. No remains are placed on purpose.

### Done when

One can walk from woodland to desert, down a chasm into the crystal dark, dig along a trail of crystals into a sealed cavern, look into the kelp forest, and fly up through the clouds to the islands while it rains below, and each looks like a place of its own.

## Step 2: roots, branches and first remains

### Tags and connecting blocks

This part is built in step 1, because kelp and corals are the first to use it. It is described here because trees need all of it. Logs, leaves, roots, branches and ground have to find each other without knowing each other.

- A block says **what it is** with **tags**, such as `log`, `leaves`, `soil` or `bone`.
- A connecting shape says **what it holds on to**: a list of tags.

| Approach | For | Against |
| --- | --- | --- |
| **A. Tags on blocks, a list of tags on the shape** (chosen) | A new kind of ground works with every root as soon as it is tagged. A new kind of root needs no change in any ground. | One more concept in the plugin API |
| B. A property like `roots_attach: true` on each block | Obvious to read | Every block has to know every plant, pipe and fence that will ever exist. |
| C. A list of blocks on the shape | No new concept | Plugins cannot work with blocks that they have never heard of. |

The project owner asked for data like Minecraft's tags, or something better. Tags belong to the plugin that declares them, like block names, and other plugins may use them on their own blocks.

**Shape.** A connecting block has a core of 4 by 4 by 4 pixels in the middle of its 8 by 8 by 8 pixels. It reaches out to each of the six neighbors that it holds on to. Where it reaches two neighbors around a corner, the corner between them is filled, and where it reaches three, so is the space between all three:

```
log │ . . . .
log │ R R R .
log │ R R R .
log │ R R R .   <- lower left: the filled corner
    └─────────
      s o i l
```

In other words: cut the block at 2 and 6 pixels in each direction. Each of the 27 pieces is filled if the block reaches out in every direction in which the piece lies off the middle.

- The width of the core is a setting, so that plugins can make pipes, fences and stalks.
- Connections follow from the neighbors. They are never stored, so nothing can get out of date.
- Characters bump into the real shape. They can stand on a branch and squeeze between roots.
- Roots hold on to logs, roots, soil and bone. Branches hold on to logs, branches and leaves. `soil` covers dirt, grass, sand and stone.
- In the distance, connecting blocks may be left out or drawn as whole blocks, whichever looks calmer.

### Generations

The Crownback revision supersedes the original whole G2 poses and underworld
home. Keep the anatomy, scale and materials. A find tells its age through
which bones survived, their wear and the depth of the overlying ground.

| | Colossi | Trees |
| --- | --- | --- |
| G1 | Single pieces up to 500 blocks across: a skull, a ribcage, a bone. Gray, pitted, crumbling, half buried. | Trunks up to 60 blocks wide. Turned to stone, broken off, many still standing, with bark and rings one can recognize. |
| G2 | Large broken sections of 150 to 300 block animals. Skull and spine, ribcage or limbs in cracked ivory. | Hollow giants, mostly dead, with small forests growing on them. A few carry one last green branch. |
| G3 | Whole skeletons of 30 to 60 blocks, some half used up. Smooth, bright, with a hint of the color of the lineage. | Alive, and clearly bigger than the trees of today. |

Trees live longer than animals, so those of a generation are half a step better preserved than its colossi.

- Each lineage has one bone material per generation. G3 uses several block shapes of that material to keep ribs and small shafts distinct. Newer means less material of better quality, which crafting will use later.
- Remains in the generator get a setting for **wear**, which eats into the surface and breaks off thin ends. G1 has much, G3 none.
- Average distances to start with: 3,000 blocks between G1 pieces, 1,300 between G2 sections, 500 between G3 finds. *Author's call:* these are typical distances between neighbors on the map, counted for each realm on its own, so remains deep below do not use up those on the surface. All lineages share them, so later lineages make remains more varied and not more frequent. Trees have distances of their own. Homes of a lineage have more of its remains, other places a few strays.
- Remains may stand on land, on the floor of the sea and of caverns, on islands, or lie inside rock.
- **Burial.** Most finds lie under the land or seabed. Some show through, from massive G1 fragments embedded in slopes to shallow G3 skeletons. In the underworld a hall can expose a section or the whole find. Most stay in rock.
- **Overgrowth.** Exposed G1 and G2 bones can carry patches of local soil and plants. Leave bare bone between patches and keep land plants off the sea floor.
- **Petrified groves.** G1 trees share the burial and overgrowth rules of G1 bones. Sink the whole grove together. Leave gaps in the soil on broken faces so the rings remain visible and keep the hollows open. G2 and G3 trees retain their existing growth and placement.
- Ordinary trees also get roots and branches.

### Crownbacks

Tough, dense bone. Each lineage has one main realm. Crownbacks dominated the surface, especially deserts. Strays reach coastal waters, the underworld and, for the youngest, islands. Marks of the whole lineage:

- four legs and a broad skull,
- small horns that point backward, like a crown at the back of the head, which gives them their name,
- plates of bone on shoulders and back,
- bare hide without fur.

A lineage has many **breeds**, which gives the game diversity. The Crownbacks start with three: a grazer with towering shoulders, a low digger with claws and a heavy tail, and a tall browser with a long neck. Step 2 starts with the grazer in all three generations. The other two follow within the step once that one looks right.

The breeds are called Sixpeak, Furrowhorn and Windcomb. The [approved drawings and tables](../../game-design/art/crownbacks/README.md) set the anatomy and proportions so that a single G1 bone, horn or plate can be recognized. Loose plates lie around the remains. At G3 scale, draw fewer ribs and spines where adjacent bones would fuse. A canal narrower than a block can close in a small Windcomb neck.

The horned test skeleton is removed.

### Done when

One can recognize a lone bone as a Crownback's after having seen a whole one, tell the generation of bone up close, stand on a branch, and meet remains about as often as the distances above say.

## Left to the builder

Names of blocks and biomes, all numbers that are not in this document, the textures, the exact fields and seeds, how waterfalls of islands end, how the generator builds trunks and crowns, and in which pull requests each step arrives.
