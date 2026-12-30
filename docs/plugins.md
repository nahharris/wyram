# Declarative plugin packages

Wyram plugins declare content through the public `wyram_plugin_api`. The compiler validates declarations and dependencies, expands templates, validates capability configurations, and lowers supported content into compiled catalogs. The engine consumes those catalogs at startup. It does not execute block, terrain, or character catalog callbacks.

## Package identity and composition

`mix.exs` is the single source of package identity and dependencies:

```elixir
[
  app: :forest,
  version: "0.1.0",
  compilers: [:wyram_prepare] ++ Mix.compilers() ++ [:wyram],
  wyram_plugin: Forest,
  deps: [
    {:wyram_plugin_api, path: "../../apps/wyram_plugin_api"},
    {:wyram, path: "../wyram", env: Mix.env()}
  ]
]
```

The compiler derives ID `"forest"` from `:app` and the release version from `:version`. Renaming the application changes persistent content identity. Direct Mix dependencies with compiled Wyram catalogs become required plugin dependencies; ordinary libraries do not. A plugin dependency without its catalog fails compilation. References through a transitive dependency require adding that plugin as a direct Mix dependency. The official base game is application `:wyram`; the engine and public API are `:wyram_engine` and `:wyram_plugin_api`. The repository examples use local path dependencies; registry publication is a separate delivery step.

```elixir
defmodule Forest do
  use Wyram.Plugin

  catalog Forest.Blocks
  catalog Forest.Biomes
  catalog Forest.Shaping
  catalog Forest.Models
  catalog Forest.Poses
  catalog Forest.Characters
  catalog Forest.WorldGen

  game Forest.Game
end

defmodule Forest.Blocks do
  use Wyram.Plugin.Catalog, kind: :block
  include Forest.Blocks.Ground
  include Forest.Blocks.Wooden
end

defmodule Forest.Blocks.Ground do
  use Wyram.Plugin.Catalog, kind: :block
  defblock Moss do
    capability %Wyram.Capability.Material{color: {75, 120, 60}}
  end
end
```

Each catalog is optional. `catalog Module` reads the kind from the compiled catalog; the kind is declared once with `use Wyram.Plugin.Catalog, kind: :block`. Mix supplies the plugin owner to catalogs and game composition, so these modules need no `plugin:` option. They may live under any namespace. Catalogs may contain declarations, includes, or both, and may nest includes. Duplicate inclusion, cycles, foreign ownership, missing modules, unsupported kinds, and incompatible included kinds are build errors. `provider Module` explicitly registers extension capability providers. Small plugins can also declare blocks directly in the entrypoint.

Developers choose their own module names. All owned modules must have valid Elixir names and must not collide with another package or an existing VM module, including an available but unloaded module. There is no `WyramMods` prefix requirement. Generated declarations stay under the plugin entry namespace, so `Moss` above becomes `Forest.Blocks.Moss` even when its family or source file changes. Helpers and catalog names must avoid generated declaration names.

Content can live directly under `lib/`, as it does in the official game:

```text
mix.exs
lib/
  forest.ex
  blocks.ex
  blocks/
    ground.ex
    wooden.ex
    machines/
      furnace.ex
  biomes.ex
  biomes/
    woodland.ex
  shaping.ex
  models.ex
  models/
    dwarf_builder.ex
  characters.ex
  world_gen.ex
  game.ex
priv/
  assets/
```

File paths are conventions, not registration rules. A `lib/forest/` namespace directory is equally valid. The compiler follows explicit module references and never discovers content by scanning a content folder. The official entrypoint is `Wyram`; its composition is `Wyram.GameSetup`, because `Wyram.Game` is the public DSL module.

The API exports formatter rules. A plugin's `.formatter.exs` can use them with:

```elixir
[
  import_deps: [:wyram_plugin_api],
  inputs: ["{mix,.formatter}.exs", "lib/**/*.{ex,exs}"]
]
```

## Shared content declarations

| Kind | Declaration | Public data contract |
| --- | --- | --- |
| `:block` | `defblock` | Capability descriptors and block references |
| `:biome` | `defbiome` | `Wyram.WorldGen.Biome` |
| `:shaping` | `defshaping` | `Wyram.WorldGen.Terrain` landscape tuning |
| `:model` | `defmodel` | `Wyram.Character.Model` |
| `:pose` | `defpose` | `Wyram.Character.Pose` |
| `:style` | `defstyle` | `Wyram.Character.Style`, a [way to fight](#weapons-and-fighting-styles) |
| `:weapon` | `defweapon` | `Wyram.Character.Weapon`, its [style](#weapons-and-fighting-styles) and its look |
| `:gadget` | `defgadget` | `Wyram.Character.Gadget`, the [abilities](#gadgets) that it gives and its look |
| `:item` | `defitem` | `Wyram.Item`, something to [carry](#items) and its traits |
| `:tab` | `deftab` | `Wyram.Item.Tab`, a [tab](#tabs-of-the-item-picker) of the item picker |
| `:projectile` | `defprojectile` | `Wyram.Entity.Projectile`, something to [shoot or throw](#projectiles) |
| `:character` | `defcharacter` | A model with a [body and abilities](#bodies-and-abilities) |
| `:worldgen` | `defworldgen` | `Wyram.WorldGen.Config` |

Declarations take a symbol and optional options. The local ID defaults to its snake_case name: `defblock MossStone` has ID `"moss_stone"`. Set `id: "stable_name"` to choose a different identity or preserve it when renaming the symbol. Explicit IDs must be literal strings. Templates have no persistent ID. Non-block bodies are literal maps of domain fields; bodies may be omitted to use schema defaults. Unknown fields, invalid values, unsupported nested structs, and invalid references fail the build, including for unselected content. Refer to other declarations using module aliases inside the DSL; do not call `ref/0`. References are checked against their expected kind and direct dependency ownership. Declaration modules expose `ref/0` returning a kind-tagged `Wyram.Plugin.ContentRef`; blocks retain `Wyram.Block.Ref`. Numeric handles remain engine-owned.

```elixir
defmodule Forest.Characters do
  use Wyram.Plugin.Catalog, kind: :character
  defcharacter Hero do
    %{
      model: Forest.Models.Dwarf,
      body: %Wyram.Character.Body{radius: Wyram.Units.pixels(3)},
      abilities: [%Wyram.Ability.Jump{}, %Wyram.Ability.Walk{}]
    }
  end
end

defmodule Forest.WorldGen do
  use Wyram.Plugin.Catalog, kind: :worldgen
  defworldgen Wilderness do
    %{shaping: Forest.Shaping.Wilderness, biomes: [Forest.Biomes.Woodland]}
  end
end
```

Supported nested world-generation structs are `Feature`, `Structure`, `Part`, `Hall`, `Weather`, `Air`, `Field`, `Carver`, `Caverns`, `Rooms`, `Sealed`, `Cover`, `Islands`, `Realms`, `Clouds`, and `Terrain`. Literal `Wyram.Units.pixels/1` and `blocks/1,2` computations are allowed. Arbitrary calls, variables, and anonymous functions are rejected in data bodies.

Every biome names its realm with `realm: :surface`, `:ocean`, `:underworld` or `:skies`. It brings the ground, plants, structures, weather and air of that realm, and never changes another one, except for the [ways down](world-generation.md#realms) between the surface and the underworld. A world needs at least one biome of the surface. See [realms](world-generation.md#realms) for what each realm needs and for its heights. Large remains, in generations, come from a builder: `structures: {MyGame.Coilbacks, :desert}`. See [remains of your own](world-generation.md#remains-of-your-own).

`shaping:` selects landscape tuning; biomes select surface, soil, rock, and water blocks. Named shaping declarations are useful for reusable custom settings. Omit `shaping:` to use defaults. The compiler lowers this field to the existing generation contract's `terrain` field, preserving generation settings.

Procedural models use an explicit build-time extension:

```elixir
defmodel Dwarf, build: {Forest.Models.DwarfBuilder, :build}
```

The builder must belong to the same compiled application and export `build/1`. It receives the canonical ID, such as `"forest:dwarf"`, and returns a valid `Wyram.Character.Model` with that ID. Every model is checked, including nested bone/cuboid fields and budgets. The compiler executes this trusted Elixir code and validates its output; it does not prove arbitrary builder behavior or determinism. Runtime consumes the resulting model data without calling the builder. Helper BEAM hashes and compiled output participate in dependency fingerprints.

### Bodies and abilities

A creature is a body plus a list of abilities. Each ability is one way to move, with its own settings:

```elixir
defcharacter Hero do
  %{
    model: Forest.Models.Dwarf,
    body: %Wyram.Character.Body{
      radius: Wyram.Units.pixels(3),
      postures: %{stand: {1.375, 1.125}, crouch: {1.25, 0.875}}
    },
    abilities: [
      %Wyram.Ability.Jump{},
      %Wyram.Ability.Walk{walk_speed: 3.2, run_speed: 6.5}
    ]
  }
end
```

`defcharacter` also accepts an optional `poses` map from ability pose names to pose declarations. For Survival, three optional block references define what the character can gather and eat (`food`), which liquid it can drink (`drink`) and which liquid burns it on contact (`burn`). The Wyram dwarf declares Hookberry, Water and Lava respectively. An omitted role has no effect. Creatures other than the player lose health in Survival too, but have no hunger, thirst or breath. `dies: false` keeps one from being harmed at all. `inventory: true` gives the player an [inventory](#items). `style` is how it [fights with empty hands](#weapons-and-fighting-styles), and `weapon` is what a creature other than the player holds.

The body says how big and heavy the creature is and how fast it can ever be. A creature can only do what its abilities allow.

Every setting has a default, so write only what differs. `%Wyram.Ability.Jump{}` is a normal jump. Lengths are in blocks, times in seconds and speeds in blocks per second. Accelerations and friction are in blocks per second squared.

`Wyram.Character.Body` has these settings:

| Setting | Default | Meaning |
| --- | --- | --- |
| `radius` | 0.28 | Half the width of the body |
| `postures` | `stand: {1.8, 1.62}`, `crouch: {1.0, 0.85}`, `prone: {0.6, 0.45}` | Height and eye height of each posture. `:stand` is required. If you set `postures`, the ones you leave out don't exist |
| `gravity` | 36.0 | How fast a fall speeds up |
| `max_speed` | 30.0 | Limit of the speed sideways and up |
| `max_fall_speed` | 40.0 | Limit of the speed of a fall |
| `weight` | 1.0 | How hard others push it around, from 0.1 to 100. A push is divided by it. It never changes how the creature itself moves. A dwarf weighs 1 |
| `parts` | `%{legs: {0.0, 1.0}, body: {0.35, 1.0}, head: {0.7, 2.0}}` | The parts of the body from bottom to top, as `{begins, weak}`: where it begins as a part of the height, and how many times the harm of a [strike](#striking) counts there. Up to 8, and one begins at 0 |
| `buoyancy` | 1.06 | How well a liquid carries it. At 1.0 it hovers in water, below that it sinks and above it floats up. See [liquids](#bodies-in-liquids) |

These are the built-in abilities:

| Ability | What it does | Settings and defaults |
| --- | --- | --- |
| `Wyram.Ability.Walk` | Walking, running and steering in the air | `walk_speed` 5.0, `run_speed` 9.0, `landing_duration` 0.08, and the [settings for momentum](#momentum) |
| `Wyram.Ability.Jump` | A jump from the ground, and a lower hop for a short press | `height` 1.6 of a full jump, `hop` 0.7 as a part of that height, `late` 0.1 after leaving an edge, `early` 0.1 before landing |
| `Wyram.Ability.Land` | Heavy and rolling landings after a long fall | `heavy` 20.5 and `hardest` 40.0 as speeds of the impact, `kept` 0.6 and `kept_least` 0.2 as parts of the speed, `heavy_duration` 0.5, `early` 0.2 before landing, `duration` 0.4 and `rolling_speed` 5.0 of a roll |
| `Wyram.Ability.Sneak` | Moving crouched. Needs the posture `:crouch` | `speed` 2.0 |
| `Wyram.Ability.Crawl` | Moving flat on the ground. Needs the posture `:prone` | `speed` 0.65 |
| `Wyram.Ability.Slide` | A crouched slide out of a run or a landing | `entry_speed` 6.0 to start one, `friction` 6.0, `exit_speed` 2.0 where it ends |
| `Wyram.Ability.Roll` | A roll on the ground | `distance` 3.0, `duration` 0.35, `cooldown` 0.8 from one start to the next |
| `Wyram.Ability.WallSlide` | Slowing a fall against a wall | `speed` 2.0 |
| `Wyram.Ability.Hang` | Grabbing an edge, hanging from it and going over it | `reach` 4 blocks above the ground or the surface of a liquid, and the [settings for hanging](#hanging) |
| `Wyram.Ability.Scramble` | A few kicks up a wall, to an edge that a jump doesn't reach | `reach` 4 blocks above the ground, and the [settings for scrambling](#scrambling) |
| `Wyram.Ability.Swim` | Swimming at the surface of a liquid, diving along the look and leaping out | `speed` 3.5 and `fast_speed` 5.5 in water, `leap_speed` 12.0 in place of `fast_speed` for swimming up steeply, which says how high it leaps out, `waterline` 0.7 of its height that is in the water at the surface, `dive_angle` 35 degrees down from which on it dives, `bob` 0.04 blocks up and down at rest |
| `Wyram.Ability.Bounce` | Being thrown back by [bouncy sides](#surfaces) | `least` 4.0, the slowest bounce that still happens, `boost` 7.0 more for a jump at the contact, `highest` 20.0 that boosts lead up to, `late` 0.1 and `early` 0.1 seconds for the press after and before the contact |
| `Wyram.Ability.Fly` | Flying in all directions | `speed` 12.0, `acceleration` 40.0, `landing_speed` 5.0, `landing_duration` 0.08 |
| `Wyram.Ability.Punch` | A light strike at each press, a punch for a creature that stands. Punches that land in a row switch arms | `reach` 1.75, `harm` 0.05, `push` 2.5, `lift` 1.0, `width` 0.2, `arc` 0.0 degrees, `aim` `:look`, `kind` `:blunt`, `hand` `:either`, or `:main` for something held in one hand, which swings back and forth instead, `cooldown` 0.25 seconds in which the next one is weaker, down to `weakest` 0.2 of its strength, `miss` 0.0 seconds, `chain` 1.0 seconds in which the other arm goes on, and [`moves`](#an-attack-for-every-movement) |
| `Wyram.Ability.Kick` | A heavy strike that charges while the key is held and lands on release, a kick for a creature that stands | `reach` 2.0, `harm` 0.2, `push` 9.0 and `lift` 4.0 at full charge, `width` 0.25, `arc` 0.0 degrees, `aim` `:look`, `kind` `:blunt`, `hand` `:either` or `:main`, `leap` 0.0 blocks per second up, `charge` 0.8 seconds, `least` 0.4 of that without a charge, `cooldown` 0.6, `weakest` 0.2, `miss` 0.0 seconds, and [`moves`](#an-attack-for-every-movement) |
| `Wyram.Ability.Hook` | Shoot, swing and reel | See the [rope settings](#choosing-abilities) below |
| `Wyram.Ability.Block` | Holding a shield up against strikes and shots, for a [gadget](#gadgets) | `share` 0.75 of the harm and the push that it stops, `width` 120.0 degrees around the look, `raise` 0.2 seconds to come up, `pace` 2.0 on the ground behind it, `opened` 1.0 second down after a heavy hit. With a weapon for both hands it is on the back instead, where it stops `back` 0.4 of what comes from behind the body. A press of `punching` behind it is a bash: `bash` has its shape for `:stand`, by default `harm` 0.05 and `push` 9.0 at a `reach` of 2.0, and what differs for [other movements](#an-attack-for-every-movement), `cooldown` 0.7 seconds in which the next one is weaker, down to `weakest` 0.2 |

#### Momentum

Up to its `walk_speed` a creature is precise. Above it, `Wyram.Ability.Walk` gives it weight. These settings say how much, in blocks per second squared unless noted:

| Setting | Default | More of it means |
| --- | --- | --- |
| `ground_acceleration` | 40.0 | Walking starts quicker |
| `ground_deceleration` | 55.0 | Walking stops quicker |
| `run_acceleration` | 8.5 | Full running speed comes sooner |
| `run_deceleration` | 25.0 | Stopping and sharp turns bite harder, with less skidding |
| `extra_deceleration` | 8.0 | Speed above `run_speed` fades sooner on the ground |
| `turn_acceleration` | 40.0 | Tighter curves at speed |
| `sharp_turn` | 30.0 degrees | Turns can be sharper before they cost speed |
| `air_acceleration` | 12.0 | Stronger steering in the air. It never slows a creature that is faster than `run_speed` |

Slippery ground scales all of the ground's settings at once. On a side with a slipperiness of 0.8 they have a fifth of their strength, so starting, stopping and turning take five times as long. See [surfaces](#surfaces).

A light, nimble creature has high values for all of them. A heavy one that is hard to stop has a low `run_acceleration`, `run_deceleration` and `turn_acceleration`.

Your own ability can give a creature any speed up to the limits of its body. `Walk` then lets it fade on the ground and keeps it in the air.

#### Hanging

`Wyram.Ability.Hang` measures its creature: `arms` and `grip` are parts of its body, so the same settings fit a small and a large one. Speeds are in blocks per second.

| Setting | Default | More of it means |
| --- | --- | --- |
| `reach` | 4 | Higher edges, measured from the ground the jump started from, or from the surface of the liquid it came out of |
| `arms` | 1.05 | The hands grab earlier. How far they reach above the feet, as a part of the standing height |
| `grip` | 0.95 | The creature hangs lower. How far the edge is above the feet, as a part of the height of the standing eyes. Below 1 it sees over the edge |
| `side_speed` | 1.8 | Moving along the edge is quicker |
| `pull_speed` | 4.0 | Pulling up from a hang is quicker |
| `over_speed` | 6.0 | Going over without a stop is quicker |
| `keep` | 0.8 | Going over without a stop keeps more of the speed the creature came with, from 0 to 1 |
| `catch_speed` | 20.0 | Hands can stop a faster fall |
| `leap_speed` | 8.0 | A leap goes further |
| `leap_height` | 0.6 | A leap goes higher, in blocks, but the feet stay below the edge |
| `bank` | 1.25 | Climbing out of a liquid onto a higher bank, in blocks above the surface |
| `high_bank` | 3.0 | The same while jump is held. `reach` still limits it |

It asks for the [poses](#write-your-own-pose) `:hang`, `:hang_side`, `:pull_up` and `:go_over`. Its module says what each one shows. `plugins/wyram/lib/poses.ex` has them for a dwarf.

#### Scrambling

A creature with `Wyram.Ability.Hang` alone grabs what its jump reaches. `Wyram.Ability.Scramble` brings it higher. It goes up while the player holds toward the wall and jump, and ends when the hands are at an edge, so that the hang can grab it. Both need the same `reach` and `arms`, or the build fails.

| Setting | Default | More of it means |
| --- | --- | --- |
| `reach` | 4 | Higher edges, measured from the ground the jump started from. This limits which edge the hands may take. The feet can rise above it during a pull-up |
| `arms` | 1.05 | The hands get to an edge earlier. How far they reach above the feet, as a part of the standing height |
| `speed` | 5.0 blocks per second | The way up is quicker, and higher in the same time |
| `duration` | 0.3 seconds | More kicks between two times on the ground |
| `push` | 100.0 blocks per second squared | It gets going sooner and copes with more slippery walls. Gravity works against it |
| `catch_speed` | 6.0 blocks per second | The feet find hold in a faster fall |

For a higher `reach` the kicks have to last longer: the rise is about `speed` times `duration`. It asks for the [pose](#write-your-own-pose) `:scramble`.

Your own climbing ability can work with the hang in the same way. `Wyram.Ability.Edge` finds the wall and its edge, its `ground/4` keeps the height that both measure from, its `arms/1` says how far the hands reach, and its `afloat?/2` says whether a liquid carries the creature. End your action when the hands are at the edge.

#### Choosing abilities

Each module's documentation explains more. A creature that has them all lists them in this order: `Fly`, `Bounce`, `Hook`, `Roll`, `WallSlide`, `Hang`, `Scramble`, `Swim`, `Jump`, `Land`, `Crawl`, `Sneak`, `Walk`, `Slide`. Leave out what your creature can't do. `plugins/wyram/lib/characters.ex` declares the player and the companion this way.

A game built with `Wyram.Game.Provider` that lists no `characters` gets `Wyram.Character.Definition.player/1`: a standard body with all of these except `Fly`.

A slide flies off ledges with its speed. Sneaking, crawling and rolling stop there, and your own ability can do the same with `Wyram.Ability.Ledge`. It only holds back a step from solid ground to nowhere, so a creature still falls when the ground under it is removed.

The order of the list matters. Abilities run in that order, and an ability listed earlier can take over from one listed later. The build fails with a message that names the ability

- when a setting is wrong, for example `Wyram.Ability.Walk: walk_speed must be a number from 0.01 to 100.0, got -3.0`;
- when an order can't work, for example `Wyram.Ability.Hook must be listed before Wyram.Ability.Jump`;
- when two abilities disagree on a setting they share: `reach` and `arms` of `Hang` and `Scramble`, and `late` of `Hook` and `Jump`.

An ability is a module that says `use Wyram.Ability`. The built-in ones use the same contract as yours. Each 20 ms step runs these callbacks, all optional:

1. `queries/1` asks about terrain. The engine answers the questions of all creatures in one batch. Before it, `decide/1` runs for a creature that no player controls; see [below](#creatures-that-decide-for-themselves).
2. `update/1` reads the input and the answers, keeps private state, asks for a posture, and starts or ends an action.
3. `move/1` proposes a velocity. During an action only the ability that owns it moves the creature. Otherwise every ability changes the same proposal in turn.
4. `arrive/1` runs after collision and looks at where the creature would end up. It keeps that place, refuses it with `Turn.stay/1`, or corrects it with `Turn.redirect/2`. `arrival_queries/1` asks about the place first, also in one batch. A creature without `arrive/1` skips this.
5. `settle/1` sees what was touched and can change the speed that is left and the `mode` to show.

The engine applies gravity and the body's limits, resolves collision and decides the final position. A corrected place goes through the same collision and limits, and then the abilities look again. After two corrections that an ability still wants to change, the creature stays where it was. So an ability can rely on its own rule: a crouching creature never leaves its ledge, and a rope never gets longer than it is.

Three things to know about `arrive/1`:

- An action starts or ends only at the place that everybody accepts. While a place gets corrected or refused, changes to the action don't count.
- A correction that keeps the wall a creature hit also keeps how hard it hit, so a bounce still works.
- A refusal doesn't replace missing ground. Refuse a step from ground to no ground, not every place without ground: in the air, a refusal holds the creature up. `Wyram.Ability` shows such a guard.

The world ends 1 000 000 blocks from its origin in every direction. A creature stops there as at a wall, and questions about terrain past it are answered as missing.

The ability listed earlier wins:

- It can take over the action of a later one. While an action is in progress, only its owner moves the creature, corrects its place and changes its speed after contact.
- Without an action, the first ability that changes the speed, the mode or the cue in `settle/1` decides all three. `Bounce` stands before `Land` and `Walk` for this reason, because they show a landing.
- Without an action, the first ability that wants another place decides it. The others look at the result.

Some rules must hold during every action. A rope is no action, because its creature walks, jumps and climbs with it, but none of that may make it longer. Write such an ability with `use Wyram.Ability, guard: true`. Its `arrival_queries/1` and `arrive/1` then also run during the actions of others. It can refuse or correct a place there, but moving the creature is still up to the owner of the action. `Wyram.Ability.Hook` is written this way.

Something that carries the creature through the air, such as a rope or a balloon, says so with `Turn.move(turn, carried: true)` in every step. `Hang` and `Scramble` then measure their reach from there, as if it had stood on the ground. The next step reads it as `turn.creature.carried`.

A move that others may take over at any time can be an action for one step only. The swing on a rope is one: `Hook` starts it in `move/1` and ends it in `settle/1`, as long as the rope carries the creature. So nothing else steers within the step, and in the next one an edge, a wall or water can begin its own action as in a fall. `Wyram.Ability.Rope` has the rules of such a rope for your own abilities. It keeps the creature within its length, turns a fall sideways, and adds no energy unless you shorten it:

```elixir
@impl true
def move(%{motion: motion, creature: %{position: {x, y, z} = from}} = turn) do
  rope = %Rope{center: turn.state.branch, length: 6.0, gravity: motion.gravity, dt: turn.dt}
  swing = Rope.swing(rope, from, motion.velocity)
  {to_x, to_y, to_z} = swing.place
  velocity = {(to_x - x) / turn.dt, (to_y - y) / turn.dt, (to_z - z) / turn.dt}

  put_in(turn.state.swing, {rope, swing})
  |> Turn.start(:dangle)
  |> Turn.move(velocity: velocity, gravity: 0.0, mode: :swing, carried: true)
end

@impl true
def settle(%{state: %{swing: {rope, swing}}, contact: contact, motion: motion} = turn) do
  velocity = Rope.kept(rope, swing, contact.position, motion.velocity)
  turn |> Turn.move(velocity: velocity) |> Turn.stop()
end
```

The `center` is where the feet of the creature would be if its end of the rope were at the anchor. To pull the creature in, give the rope the shorter `length` of the end of the step and a negative `rate`. `Rope.take/3` and `Rope.wind/4` say how a reel gets there smoothly.

`Hook` has these settings. A creature's `Hook` and `Jump` need the same `late`:

| Setting | Standard | A higher value means |
| --- | --- | --- |
| `range` | 32.0 blocks | The hook goes further, and there is more rope |
| `speed` | 60.0 blocks per second | The hook gets there sooner |
| `let_out` | 6.0 blocks per second | Sneaking in the air lets out rope faster. The creature doesn't crouch then |
| `reel` | 14.0 blocks per second | Reeling pulls the creature in faster |
| `reel_acceleration` | 70.0 blocks per second squared | The reel starts and stops harder |
| `least` | 0.3 blocks | A reel stops further away from the hook |
| `spin` | 4.0 radians per second | Reeling makes a swing on a short rope faster |
| `pump` | 12.0 blocks per second squared | Moving speeds a swing up sooner |
| `brake` | 4.0 blocks per second squared | Moving against a swing stops it sooner |
| `pump_speed` | 20.0 blocks per second | Moving alone makes a swing faster at its lowest point |
| `turned` | 0.8 | A larger part of a fall turns sideways when the rope gets tight |
| `drag` | 0.15 per second | A swing dies down sooner |
| `kick` | 6.0 blocks per second | Letting go with jump throws the creature higher |
| `late` | 0.1 seconds | Jump still jumps longer after an edge, before it lets go |
| `hold` | 0.2 seconds | The key has to be held longer before it reels. A shorter press lets go |

An ability that raises or returns something invalid loses its own action, starts again with fresh state, and isn't called again in that step. Other abilities and creatures keep moving, and the log names the ability once. There is no time limit: a slow callback holds up every creature, so never wait or read files in one.

`Turn.show/3` publishes a small piece of plain data for the client, such as a rope and its anchor, with or without an action. It arrives in the snapshot under `shown`, as a list of `kind` and `data`. The client draws `:rope` from any ability that shows the fields listed in `Wyram.Ability.Hook`. It has no drawing for other kinds yet.

A `Wyram.Character.Contact` also says which block was touched. `Contact.ground/1` gives the ground and `Contact.wall/1` the wall, each as a `Wyram.Character.Touch` with the `block`, its `side`, its `slipperiness` and its `bounciness`. `Touch.grip/1` is the part of the grip that is left, from 1.0 to 0.0. Multiply by it whatever your ability does by holding on to the terrain:

```elixir
def move(turn) do
  grip = turn.contact |> Contact.ground() |> Touch.grip()
  brake(turn, turn.settings.friction * grip * turn.dt)
end
```

In `move/1`, `turn.contact` is what the creature touched in the step before. Answers of `Query.sweep/2` have the same fields, so an ability can ask about a wall before it uses it.

A body in a liquid has a `Wyram.Character.Immersion` in `contact.immersion`: the `liquid`, the `depth` of the body in it in blocks, the same as a `part` of its height, and the `thickness` and `buoyancy` of the liquid. It is nil for a dry body. `turn.contact`, `turn.arrival` and every answer have it, so an ability knows how deep a creature will land before it does. `Query.immersion/2` asks about another place or posture:

```elixir
def queries(turn) do
  {x, y, z} = turn.creature.position
  %{below: Query.immersion(turn, from: {x, y - 2.0, z})}
end
```

`Query.ray/3` looks for the first solid block on a straight line, by default from the eyes. `Query.block/2` asks for the block in one cell. Both answer with a `Wyram.Character.Ray`: the `touch`, the `cell` of the block, the `position` where the line ended, its `distance`, and `unavailable` when terrain was missing on the way. `touch` is nil if there was no block:

```elixir
def queries(turn), do: %{below: Query.ray(turn, {0.0, -6.0, 0.0}), anchor: Query.block(turn, turn.state.cell)}

def update(%{answers: %{below: below}} = turn) do
  if below.touch && below.touch.hooks, do: Turn.start(turn, :drop_a_line), else: turn
end
```

One question reaches 8 blocks along each axis at most. Something that flies further asks about the way of one step in each step. Blocks without collision don't stop a line.

The depth counts the level of flowing cells. Over a step in the surface it is the average below the body.

Later versions add kinds of queries and fields of contacts. Make queries with the functions of `Wyram.Character.Query` and read contact fields by name, and your ability keeps working. See `Wyram.Ability` for the full contract.

### Write your own ability

An ability is a module in your plugin. This one, from the test plugin `test/fixtures/plugins/test_creature`, lets a creature hold on to a ceiling while jump is held, and crawl along it. No built-in ability can do that.

```elixir
defmodule TestCreature.Cling do
  @moduledoc """
  Holds on to a ceiling while jump is held, and crawls along it.

  `speed` is in blocks per second. `at_edge` says what happens where the ceiling ends: `:stop`
  holds on, `:let_go` drops.
  """
  use Wyram.Ability,
    settings: [
      speed: {2.0, {:number, 0.1, 10.0}},
      at_edge: {:stop, {:one_of, [:stop, :let_go]}}
    ],
    before: [Wyram.Ability.Jump, Wyram.Ability.Walk]

  alias Wyram.Ability.Vector

  @reach 0.1

  # Is there a ceiling right above?
  @impl true
  def queries(turn), do: %{ceiling: Query.sweep(turn, {0.0, @reach, 0.0})}

  # Hold on while there is one and jump is held. Otherwise let go.
  @impl true
  def update(turn) do
    cond do
      not turn.input.jump_held or not ceiling?(turn.answers.ceiling) -> Turn.stop(turn)
      Turn.acting?(turn) or turn.creature.grounded -> turn
      true -> Turn.start(turn, :cling)
    end
  end

  # Crawl where the player steers, without gravity. Press against the ceiling, and let the engine
  # stop the body there. Show the pose the creature has for this.
  @impl true
  def move(turn) do
    if Turn.acting?(turn) do
      {x, z} = direction(turn.input)
      speed = turn.settings.speed

      turn
      |> Turn.move(velocity: {x * speed, 1.0, z * speed}, gravity: 0.0, mode: :cling)
      |> Turn.pose(:cling)
    else
      turn
    end
  end

  # Does the ceiling go on where this step would end?
  @impl true
  def arrival_queries(turn) do
    if Turn.acting?(turn),
      do: %{ceiling: Query.sweep(turn, {0.0, @reach, 0.0}, from: turn.arrival.position)},
      else: %{}
  end

  @impl true
  def arrive(%{answers: %{ceiling: ceiling}} = turn) do
    if turn.settings.at_edge == :stop and not ceiling?(ceiling),
      do: Turn.stay(turn),
      else: turn
  end

  def arrive(turn), do: turn

  defp ceiling?(contact), do: elem(contact.blocked, 1) and not contact.unavailable

  defp direction(%{forward: forward, right: right, yaw: yaw}) do
    length = max(1.0, :math.sqrt(forward * forward + right * right))
    {x, z} = Vector.level(yaw, forward, right)
    {x / length, z / length}
  end
end
```

Give it to a creature like any other ability, in the catalog that you link with `catalog TestCreature.Characters`:

```elixir
defcharacter Gecko do
  %{
    model: TestCreature.Models.Lizard,
    body: %Wyram.Character.Body{radius: 0.3, postures: %{stand: {0.6, 0.45}}},
    poses: %{cling: TestCreature.Poses.Cling},
    abilities: [
      %TestCreature.Cling{},
      %Wyram.Ability.Jump{height: 1.7},
      %Wyram.Ability.Walk{}
    ]
  }
end
```

The `poses` say how the gecko looks when an ability asks for one. [Write your own pose](#write-your-own-pose) explains them.

`Cling` comes first, so it can take over from the others. It says so with `before:`, and a creature that lists it after `Jump` or `Walk` fails the build. There is `after:` too, and `matches: [{Wyram.Ability.Jump, [:late]}]` for settings that must be equal in both. While it isn't acting, `Jump` and `Walk` move the gecko.

How it works, in the order you would write it:

1. **Settings.** Write each as `name: {default, rule}`. A rule is `{:number, min, max}`, `{:integer, min, max}`, `:boolean`, `{:one_of, values}`, `{:some, names, rules}` for a map with settings for some of these names, or `{:ability, module}` for nil or the settings of another ability that yours uses. A wrong value fails the build. For a rule about several settings together, write `check/1` and return `:ok` or `{:error, message}`. If this check crashes during installation, Wyram refuses the package and names the ability and the failed check.
2. **Ask.** `queries/1` returns a map of questions. `Query.sweep/2` asks how far the body can move, and `Query.support/1` whether it would stand on something. `size: {radius, height}` asks for a small body in place of its own, for example a hand that feels for an edge. Each answer is a `Wyram.Character.Contact` under the same key in `turn.answers`. Check `unavailable`: when it is true, the terrain there isn't loaded.
3. **Decide.** `update/1` reads `turn.input` and the answers. `Turn.start/3` starts the action and `Turn.stop/1` ends it. The engine can end it too, so ask `Turn.acting?/1` instead of remembering it. To remember something else, declare `state: %{...}` next to `settings:` and change `turn.state`.
4. **Move.** `move/1` proposes a velocity in blocks per second with `Turn.move/2`. Never compute a position. `Cling` presses upward and the engine stops the body at the ceiling, and at walls. `Turn.pose/3` names the pose to show; see [below](#write-your-own-pose).
5. **Look at the arrival.** You only need this for a rule about where the creature ends up. `arrival_queries/1` asks about `turn.arrival.position`, and `arrive/1` refuses the place with `Turn.stay/1` or corrects it with `Turn.redirect/2`. This is why a gecko never crawls off the end of its ceiling.
6. **React.** `settle/1` runs last. `turn.contact` says what the creature touched, for example to bounce. `Cling` doesn't need it.

Every callback is optional, and all except the two that ask questions return the turn they got, with changes.

`turn.input` has `forward` and `right` from -1 to 1, the look as `yaw` and `pitch` in radians, and `running`, `jump`, `jump_held`, `sneaking`, `crawling` and `rolling` as true or false. A yaw of 0 looks toward -z. `Wyram.Ability.Vector` turns these into directions in the world, so use it instead of sines and cosines of your own.

The client counts the presses of Space, Q, V and the keys of the gadget slots, so that none gets lost between two steps, however short. A new press of Space or Q makes `jump` or `rolling` true for at least one step, after at least one step in which it is false. So a change from false to true means one press; keep the last value in `state` to see it. Use `jump_held` for as long as Space is held. For V you get the count, `flight_request`; compare it with the last one in your `state`. The key of a [gadget](#gadgets) is `gadget`, with its count in `gadget_request`, which tells a tap from a hold, and with the look at its last press in `gadget_yaw` and `gadget_pitch`. Shift, E and Ctrl have no count: they say what is held in this step.

Things to know:

- A creature can use abilities of its own plugin, of a direct plugin dependency and of Wyram.
- The client doesn't know the action and mode of a new ability, so without a [pose](#write-your-own-pose) it uses its standard ones. A creature off the ground looks like it is jumping or falling.
- If the ability fails in the game, look for its name in the log. The creature goes on with its other abilities.
- An installed plugin is checked in two steps. Everything except the settings of its own abilities is checked before any of its code is loaded. Then its modules are loaded, and each ability checks its settings. If one is wrong, the modules are unloaded and the game doesn't start.

To try it, [build and package](#building-and-packaging) the plugin.

Positions, yaw, pitch, and instance IDs belong to game spawns:

```elixir
defmodule Forest.Game do
  use Wyram.Game
  worldgen Forest.WorldGen.Wilderness
  player Forest.Characters.Hero
  spawn Forest.Characters.Companion, id: "companion", position: {2.5, 71.38, -2.5}
  spawn_policy :surface
end
```

`game Forest.Game` selects this plugin's startup composition. Content-only plugins omit it. A composition selects its player and one generation source. `worldgen Module` uses its biome palettes. For the simple layered generator, use `palette surface: Blocks.Grass, soil: Blocks.Dirt, rock: Blocks.Stone`. Declaring both or neither is an error. Additional spawns are optional; repeated character spawns require distinct instance IDs. The player instance keeps ID `"player"`. The compiler gathers selected models automatically and produces `Wyram.Game.Config`. An owned `Wyram.Game.Provider.build/0` module remains an explicit procedural alternative; return either `worldgen:` data or a `palette:` map, along with any character settings. The output is validated and serialized at build time.

Installed catalogs are validated again as data, including unselected content, typed reference bindings, ownership, and domain budgets. Registration creates immutable lookup tables by content kind and persistent ID; declarations do not allocate processes. Items and broader entities remain unsupported until their runtime contracts exist.

### Creatures that decide for themselves

A creature that no player controls has `decide/1`. It presses the keys that a player has, so it moves and fights with the same abilities, by the same rules:

```elixir
defmodule Forest.Follow do
  use Wyram.Ability, settings: [near: {3.0, {:number, 1.0, 64.0}}]
  alias Wyram.Ability.Vector

  @impl true
  def decide(turn) do
    with %{position: at} <- Enum.find(turn.others, & &1.played),
         way = Vector.sub(at, turn.creature.position),
         true <- Vector.size(way) > turn.settings.near do
      {yaw, _} = Vector.facing(way)
      %{turn | input: %{turn.input | yaw: yaw, forward: 1.0}}
    else
      _ -> turn
    end
  end
end
```

- `turn.others` lists the creatures up to 64 blocks away on each axis, the nearest first. Each has an `id`, `position`, `velocity`, `radius` and `height`, and `played` says whether a player controls it. It is empty in every other callback.
- The input starts without any key and with the look the creature has. The first ability in the list that changes it decides it. `decide/1` can change only `input` and `state`.
- An input that a player couldn't give, such as a `forward` of 5, counts as a failure of the ability.
- `decide/1` runs before `queries/1`. To know whether a wall is in the way, ask for it with `Query.ray/3`, remember the answer in `update/1`, and use it in the next step.
- A bow shoots when its key comes up. Set `cancel_actions` to drop a draw without a shot.

The archer of the [playground](playground.md) is written this way, in `test/fixtures/plugins/test_playground/lib/archer.ex`.

### Striking

An ability strikes in `update/1` with a `Wyram.Character.Strike`:

```elixir
@impl true
def update(%{input: %{punching: true}} = turn),
  do: Turn.strike(turn, %Strike{reach: 2.5, width: 0.3, kind: :cut, harm: 0.2, push: 3.0})

def update(turn), do: turn
```

It goes from the eyes along the look for `reach` blocks, and `width` is how far beside that line it still touches a body. With `aim: :low` it goes from just above the feet straight ahead, as a sweep does, and with `aim: :down` from there straight down. With `aim: :level` it goes from the middle of the body straight ahead, wherever the look goes up or down, and pushes away from the striker instead of ahead. With `arc: 360.0` that is a spin that hits everybody around once. `arc` makes it a sweep, so many degrees wide with the look in the middle: each body in it is met by the line that comes closest to its middle, and one strike can hit several. At the end of the step, when everyone has moved, the engine gives a [hit](#taking-hits) to every other creature that the strike touches with a clear line through terrain. Liquids don't stop it. Nobody can strike through terrain that isn't loaded, and a strike never changes a block.

- The part that the line aims at decides the weak spot, from `parts` of the struck body. The head of a dwarf takes double.
- The faster the two close, the harder it hits, and the harder it pushes: nothing up to 5 blocks per second, then evenly up to double at 30. It doesn't matter who moves.
- In its next step the ability learns from `Turn.landed/1` how many creatures it struck.

An ability strikes at most once in a step. A step that doesn't happen, because terrain is missing, strikes nobody, and the press that caused it counts in the next one. `Wyram.Ability.Blow` has what the punch and the kick share, such as when hands are free, and `Strike.strength/3` gives the weakness of an early strike.

An action shows only the poses of its owner. An ability that uses a free arm or leg meanwhile, such as a punch during a swing, says `use Wyram.Ability, gesture: true` and is listed before the others. Its poses then show during any action.

`punching` and `kicking` in the input go from false to true once for each press. `left_handed` says which hand is the main one.

#### An attack for every movement

`Punch` and `Kick` give another attack for each movement of the body. Both ask `Wyram.Ability.Blow.movement/2`, and your ability can too:

| Movement | When | Punch | Kick |
| --- | --- | --- | --- |
| `:slide` | During a slide | A sweep at the legs that lifts | Both feet, with a long push |
| `:rope` | Something carries it through the air, such as a rope | A quick kick | Both feet, with the longest push |
| `:air` | In the air otherwise | A kick ahead | A stomp straight down |
| `:crawl` | Flat on the ground | A low punch | The other arm pushes the chest up, and the fist goes up with it |
| `:roll` | On the ground, up to `after_roll` seconds after a roll | An uppercut | A kick that throws up |
| `:run` | On the ground, at least `run_speed` fast to where it looks | The shoulder | A flying kick with a small leap |
| `:stand` | Anything else, also swimming and flying | A punch | A kick |

The first row that fits decides. For a kick that is the movement at the release. A press during a roll waits for its end. A stomp stays ready until it lands on someone or the creature leaves the air.

The setting `moves` has what differs from standing, for each movement that has an attack of its own. This creature runs slowly and butts with a hard push. In any other movement it strikes as if it stood:

```elixir
%Punch{run_speed: 4.0, moves: %{run: %{push: 12.0, harm: 0.1}}}
```

With `miss: 0.5` a strike that lands on nobody leaves its creature open for half a second. Until then every `Punch` and `Kick` is at its weakest and doesn't recover, with whatever weapon. It can stand in `moves` for one movement too. A strike straight down never costs that. For a strike of your own ability, set `miss` of the `Wyram.Character.Strike` and use `Wyram.Ability.Blow.rest/2` and `strength/2` for its recovery.

The engine stretches the pose of a strike to a time that suits a fist or a foot, about 0.4 and 0.6 seconds. With `weight: 1.8` it takes 1.8 times as long, as for a sword for both hands. The strike still lands at once, so choose a `cooldown` that is longer than the pose.

Without `moves` a creature gets the attacks of the dwarf. The poses have fixed names, which the documentation of both abilities lists. Each has another one with `_left` at the end for the left side, and both can name the same pose. A creature without one of them shows a standard pose.

#### Weapons and fighting styles

A fighting style is a list of up to 4 abilities that a creature has only with some weapons, or only with empty hands, and the poses for them. A weapon has a style and up to 16 boxes for its look:

```elixir
defmodule Forest.Styles do
  use Wyram.Plugin.Catalog, kind: :style
  alias Wyram.Ability.{Kick, Punch}

  defstyle Claws do
    %{
      abilities: [
        %Punch{hand: :main, reach: 2.5, arc: 90.0, kind: :cut, harm: 0.2, moves: %{}},
        %Kick{hand: :main, reach: 2.5, arc: 120.0, kind: :cut, harm: 0.4, moves: %{}}
      ],
      poses: %{punch: Forest.Poses.Swipe}
    }
  end
end

defmodule Forest.Weapons do
  use Wyram.Plugin.Catalog, kind: :weapon

  defweapon Sickle do
    %{
      style: Forest.Styles.Claws,
      boxes: [%{center: [0.0, 0.3, 0.0], size: [0.05, 0.8, 0.1], color: [180, 190, 200]}]
    }
  end
end
```

The hand is at the origin of the boxes. The weapon points up, to positive Y, and its edge looks ahead, to negative Z. The lengths are those of the model that holds it.

A weapon for both hands also says where the other one holds it, for example `second_grip: [0.0, -0.2, 0.0]`. That arm then follows the weapon by itself, so your poses turn only the main one. The body carries such a weapon upright ahead of its chest, or as its `carried` says: `%{arm: [arm, lower_arm, hand], raise: 12}`, with the angles of a pose for each and the `raise` of an `own_view`. The other hand lets go for a rope, and while an action that isn't a strike is shown, such as climbing or swimming. In `own_view`, name both arms to show both.

- A strike of a full charge is `heavy`, which knocks a raised shield open. A strike of your own says it with `heavy: true` in `Wyram.Character.Strike`. With `opens: 2.0` in the `Kick`, also for one movement, or in that strike, the shield stays down for two seconds, or as long as the shield itself says if that is longer. No later hit makes it shorter, and neither does taking the shield off and on again.
- Weapons of every installed plugin are in the inventory of Creative, beside the blocks. A player holds the one in the selected slot. With a weapon in the hand a player changes no block, and a tap on the right button uses nothing.
- The abilities of the style run before all others of the creature, and its poses come before those of the creature. The same ability can't be in both.
- Whoever takes a weapon in the hand or puts it away starts with new abilities of that style. `Punch` and `Kick` then begin on their cooldown and forget a charge. Your own ability says with `drawn: %{...}` what of its `state` is different at that moment.
- `style:` in `defcharacter` names the style of empty hands. The dwarf's punches and kicks are one, `Wyram.Styles.BareHands`.

#### Gadgets

A gadget gives its abilities to a player who wears it in one of the three gadget slots. The keys Z, X and C belong to one slot each:

```elixir
defmodule Forest.Gadgets do
  use Wyram.Plugin.Catalog, kind: :gadget
  alias Wyram.Ability.Hook

  defgadget Vine do
    %{
      abilities: [%Hook{range: 12.0}],
      poses: %{swing: Forest.Poses.Spread},
      boxes: [%{center: [0.0, 0.2, 0.0], size: [0.1, 0.4, 0.1], color: [84, 140, 60]}]
    }
  end
end
```

- It has 1 to 4 abilities, up to 16 boxes for its picture in the inventory and on the bar, and optional `poses` that its abilities name.
- Your ability finds the key of its own slot in the input, whichever slot that is: `gadget` is true while the key is down, `gadget_request` counts its presses, and `gadget_yaw` and `gadget_pitch` are the look at the last press, or nil when it is that of now. It never sees the keys of the other slots there.
- Compare `gadget_request` with the last count in your `state`. Begin with `drawn: %{request: nil}`, or presses from before the gadget was put on count too.
- The abilities of a gadget run as early as the `before` and `after` of the others allow. They start anew in each slot, and end when the gadget is taken off.
- A creature has each ability once. A player that already has one of a gadget can't work with it, and the game doesn't start. Of two worn gadgets with the same ability only the one in the first slot works.

A shield is a gadget with `Wyram.Ability.Block`:

```elixir
defgadget Plank do
  %{
    place: :arm,
    abilities: [%Wyram.Ability.Block{width: 90.0, raise: 0.3}],
    poses: %{block: Forest.Poses.Brace, block_open: Forest.Poses.Stagger},
    boxes: [%{center: [0.14, 0.0, 0.0], size: [0.06, 0.5, 0.8], color: [150, 108, 66]}]
  }
end
```

- Its poses are `block`, `block_run`, `block_air`, `block_slide`, `block_crawl`, `block_rope` and `block_open`, and the same with `bash` in place of `block` for a bash, which has no `bash_open`. Each has one with `_left` at the end for a main hand on the left. For those that you leave out the client shows a standard pose.
- Gadgets of every installed plugin are in the inventory of Creative, and nobody wears one at the start. What a player wears in Creative stays on in Survival.
- `place: :arm` straps it to the lower arm without the weapon, where everybody sees it. Its boxes then have their origin at the middle of that arm, X out of its outer side, Y towards the elbow and -Z up while the arm carries it. The arm holds it upright at the side by itself. Next to a weapon for both hands it hangs on the back, with X behind and -Z up. Its player sees it just below the crosshair at most.
- `gadget:` in `defcharacter` names one that a creature other than the player wears in its first slot. It uses it with `gadget_1` in `decide/1`.
- Strikes, shots and gadgets take turns with the arms. An ability of your own asks `turn.creature.combat.arms`, which says whether a `:weapon` or a `:gadget` used them in the last step.
- A creature that decides for itself needs no gadget: list the ability in its `abilities`, and set `gadget` and `gadget_request` in `decide/1`.

#### Items

An item is a kind of thing that a player carries. It has a look, a stack size and traits, which say what it can do. Every block, weapon and gadget is an item already, so you only declare one for something else, or to change it:

```elixir
defmodule Forest.Items do
  use Wyram.Plugin.Catalog, kind: :item
  alias Wyram.Item.{Places, Worn}

  # In a gadget slot it is a vine to swing on. In the hand it is planted.
  defitem Creeper do
    %{stack: 16, traits: [%Places{block: Forest.Blocks.Moss}, %Worn{gadget: Forest.Gadgets.Vine}]}
  end
end
```

| Trait | Setting | Says |
| --- | --- | --- |
| `Wyram.Item.Places` | `block:` | Which block it becomes |
| `Wyram.Item.Strikes` | `weapon:` | Which [weapon](#weapons-and-fighting-styles) it is in the hand |
| `Wyram.Item.Worn` | `gadget:` | Which [gadget](#gadgets) it is in a gadget slot |

- `name` is what players read, up to 48 characters. Without one it is made of the ID, so `tall_fern` is Tall Fern. Declare an item for a block only to give it a better name: `%{name: "Bird's Nest", traits: [%Places{block: Forest.Blocks.NestFern}]}`. `name:` in `defbiome` does the same for a biome, which shows on the map. Saves, tabs and references use the ID, so you can change a name at any time.
- `stack` is how many pieces fit in one slot, from 1 to 128. Without it that is 128, or 1 for an item that strikes or is worn.
- `look` is a `Wyram.Block.Icon`, drawn like the [icon of a block](#textures). Without it the item looks like its weapon, its gadget or its block, in this order. An item without a trait needs a look.
- An item has each trait at most once. `Places` and `Strikes` don't go together, because both use the right button.
- An item with the ID of a block, a weapon or a gadget of your plugin takes the place of the one that it has by itself. It then needs the trait that names it. A block and a weapon with the same ID don't compile, because they would be two items of one name.
- Any item can lie in the hotbar and the pack. A gadget slot takes only one that is worn.
- `Wyram.Inventory` is what a creature carries: nine slots of the hotbar, 27 of the pack and three for gadgets. The engine owns the one of the player and saves it with the world, and Creative and Survival share it. In Survival a placed block costs one piece. In Creative it costs none, and any item can be taken.

##### Tabs of the item picker

In Creative the item picker sorts all items into tabs. A plugin can add its own:

```elixir
defmodule Forest.Tabs do
  use Wyram.Plugin.Catalog, kind: :tab

  deftab Undergrowth do
    %{title: "Undergrowth", items: ["moss", "*_fern", "wyram:bracken"], shows: "moss"}
  end
end
```

- `items` are names, and the tab has them in this order. A `*` stands for anything. A name without a plugin is of your own. Names that nothing has are left out, and so is a tab without items.
- `shows` names the item whose picture is on the tab. Without it that is the first one.
- `order` is a whole number, 0 by default. Tabs with a smaller one come first.
- An item can be in several tabs. One that is in none goes to Combat, Gadgets, Blocks or Other, depending on its traits, so you don't need tabs at all.

#### Projectiles

A projectile is what flies, and a weapon names the one that it shoots:

```elixir
defmodule Forest.Projectiles do
  use Wyram.Plugin.Catalog, kind: :projectile

  defprojectile Dart do
    %{
      boxes: [%{center: [0.0, 0.0, 0.0], size: [0.04, 0.5, 0.04], color: [120, 90, 60]}],
      kind: :pierce,
      gravity: 12.0,
      survives_hit: 0.5
    }
  end
end

defmodule Forest.Throws do
  use Wyram.Plugin.Catalog, kind: :style
  alias Wyram.Ability.Draw

  defstyle Darts do
    %{
      abilities: [%Draw{seconds: 0.5, speed: 30.0, harm: 0.2, thrown: true}],
      poses: %{draw: Forest.Poses.Swipe, release: Forest.Poses.Swipe}
    }
  end
end

defmodule Forest.Launchers do
  use Wyram.Plugin.Catalog, kind: :weapon

  defweapon HandDart do
    %{
      style: Forest.Styles.Darts,
      projectile: Forest.Projectiles.Dart,
      boxes: [%{center: [0.0, 0.2, 0.0], size: [0.04, 0.5, 0.04], color: [120, 90, 60]}]
    }
  end
end
```

A second catalog of a kind can have any name. Its declarations are still in the namespace of the kind, here `Forest.Styles`.

The boxes of a projectile point up, to positive Y, with the middle at the origin. In flight that end goes first, or the whole turns over `spin` times a second. `Wyram.Entity.Projectile` lists every number, such as `drag`, `bounce` and how long it `clings` to a creature.

- `Wyram.Ability.Draw` draws while the right button is held and shoots when it is let go. With `thrown: true` the weapon itself flies, and the hand is empty until the cooldown is over. `swing` is how long the arm comes forward before the weapon leaves it. Its documentation lists the names of the poses, one for each movement.
- `Wyram.Ability.Load` is for a crossbow: the right button loads it, and one click on the left button shoots it. It stays loaded in every movement. Its `blow` is a `Punch` for a click without a load. Its poses are `:load` and `:release` with the same endings, and `:aim` while it is loaded.
- Both slow a creature on the ground down to their `pace` while it aims: during a draw, and from the first pull until the shot.
- Your own ability shoots with `Turn.shoot(turn, %Wyram.Entity.Shot{speed: 40.0, harm: 0.3})`. The shot leaves the eyes along the look at the end of that step. Without a `projectile` in the shot it is that of the weapon in the hand. Any creature can shoot this way.
- The speed of the shooter counts only along the aim. The engine does the rest: the flight, the hit with its weak spots, sticking, bouncing, and how it breaks.
- A shot takes one chance when its flight ends, `survives_hit` at a creature or `survives_miss` at a block. What survives lies around for up to five minutes. At most 256 projectiles are in the world, and the oldest one makes room.

A bow gives its weapon a string. The client draws it, bends it back with the draw, and keeps the other hand and the next projectile on it:

```elixir
string: %{
  ends: [[0.0, 0.6, 0.15], [0.0, -0.6, 0.15]],
  rest: [0.0, 0.0, 0.15],
  drawn: [0.0, 0.0, 0.7],
  color: [226, 218, 200]
}
```

`rest` and `drawn` are the middle of the string without a draw and with a full one, in the lengths of the weapon's boxes. The poses turn only the arm with the bow. For a full draw they have to hold the bow so far out that the other arm still reaches `drawn`.

### Taking hits

Whatever strikes a creature gives it a `Wyram.Character.Hit`:

```elixir
%Hit{part: :head, kind: :cut, harm: 0.4, speed: 1.5, push: {0.0, 2.0, -6.0}}
```

- `part` is the part of the body it met, and `kind` is `:cut`, `:pierce` or `:blunt`.
- `harm` is a fraction of full health. Weak spots and speed are already counted.
- `speed` says how much the closing speed added, from 1.0 for none to 2.0.
- `push` is the velocity that it gives to a body of weight 1, in blocks per second.

`State.hit/2` hands it over. It counts exactly once, in the creature's next step. While the terrain around the creature isn't loaded, it waits.

The abilities of the struck creature see it in `turn.hits`, one after the other, in each phase of that step. In `update/1` they can lower it. Armor is an ability that does this:

```elixir
@impl true
def update(turn),
  do: %{turn | hits: Enum.map(turn.hits, &Hit.lower(&1, harm: 0.5, push: 0.8))}
```

`Hit.lower/2` keeps that part of the harm and of the push. An ability can lower a hit to nothing, but it can't remove it, add one, make one worse or turn a push around. The engine refuses an update that does. After `move/1` the pushes are added to the velocity, also during an action, and `settle/1` sees the hits as they are after all abilities had their say. Use it to show a hit, or to end an action.

In a world in Survival, health takes the harm that is left, together with that of a fall in the same step. A creature without health comes back where it started. A creature with `dies: false` in its definition takes only the push, as the dummies of the [playground](playground.md) do. In Creative nobody is harmed.

## Authoring blocks

```elixir
defmodule MyPlugin do
  use Wyram.Plugin
  alias Wyram.Capability.Material

  defblock Solid, template: true do
    capability %Material{color: {160, 160, 160}}
  end

  defblock Amber do
    template MyPlugin.Blocks.Solid
    capability %Material{color: {232, 154, 44}}, override: true
  end
end
```

This creates `MyPlugin.Blocks.Amber`. Ordinary Elixir code calls `Amber.ref/0` to obtain a validated `Wyram.Block.Ref`; the persistent identity is `my_plugin:amber`. Numeric handles are assigned only by the engine. Templates have no persistent ID or placement reference. Registered blocks can also serve as templates.

Duplicate capabilities fail compilation. `override: true` requires an existing capability from the same provider and replaces its complete configuration. Defaults fill missing geometry, collision, and material after authored composition; defaults are not override targets. The backend supports cubes with or without collision, [connecting blocks](#tags-and-connecting-blocks), [sprays, ground cover and layers](#sprays-ground-cover-and-layers), opaque/blended/emissive materials with a color or [drawings](#textures), finite liquid states, and [slippery and bouncy sides](#surfaces). Other shapes, general authored state schemas, and other movement effects remain unsupported.

## Tags and connecting blocks

Declare tag names on the plugin that owns them. Refer to each tag by its full name, even in the same plugin. A direct Mix dependency makes its tags available too.

```elixir
defmodule Grove do
  use Wyram.Plugin, tags: ["log", "branch"]
  alias Wyram.Capability.{Geometry, Tags}
  alias Wyram.Shape.Connecting

  defblock Trunk do
    capability %Tags{names: ["grove:log"]}
  end

  defblock Branch do
    capability %Tags{names: ["grove:branch"]}
    capability %Geometry{shape: %Connecting{holds: ["grove:log", "grove:branch"], width: 4}}
  end
end
```

In this example the Mix app is `:grove`. An add-on that depends on it can put
`capability %Wyram.Capability.Tags{names: ["grove:log"]}` on its own log.
The branch reaches that log without knowing which plugin made it. The compiler
rejects unknown tags and widths outside the integer range 1 to 7.

A block is eight pixels wide. The core sits in the center and defaults to four
pixels across. Each side extends to the cell boundary when the neighbor on
that side carries any tag in `holds`. Two sides fill the corner between them.
Three fill the space between all three. Each block decides independently.
Changing a neighbor changes the box immediately, even across chunk borders.

The box sets the visible shape, aim, hook target and solid collision. Leave
collision at its default. A creature can stand on the box or walk beside it.
Hang and Scramble need whole blocks for handholds and kicks. Distant terrain
draws placed blocks whole. See `Example.Blocks.AmberRail` for a textured rail that
joins other rails and amber blocks.

A connecting block leaves room in its place, so [a liquid can share it](#blocks-in-liquids).

### Roots and branches

An add-on that depends on `:wyram` can use its six tags. Put `wyram:log` on
a trunk and `wyram:leaves` on its leaves. Put `wyram:soil` on ground that
roots can hold, as Wyram does for grass, forest loam, granite, dirt, sand and stone.

| Block | Tag | Holds |
| --- | --- | --- |
| Root | `wyram:root` | `wyram:log`, `wyram:root`, `wyram:soil`, `wyram:bone` |
| Branch | `wyram:branch` | `wyram:log`, `wyram:branch`, `wyram:leaves` |

All three generations of bone carry `wyram:bone`. Each root and branch has
a four-pixel core. The bright bone shapes for shafts, slender bones and
tips have cores of six, four and two pixels. They join bone and soil, even
under water. A game can define its own tags, blocks and widths too.
Give a biome of the surface or the skies a [tree with roots](world-generation.md#trees-with-roots)
with those blocks. The generator chooses the paths. The tags decide which
faces meet, including after someone builds or digs.

## Sprays, ground cover and layers

Each of these shapes occupies one cell and connects to nothing.

```elixir
alias Wyram.Block.Texture
alias Wyram.Capability.{Collision, Geometry, Material}
alias Wyram.Shape.{Layer, Spray}

defblock Reed do
  capability %Geometry{shape: %Spray{}}
  capability %Collision{shape: :none}

  capability %Material{
    texture: %Texture{
      palette: %{x: {255, 0, 255}, g: {70, 110, 52}},
      side: """
      xxgxxxxx
      xxgxxgxx
      xxgxxgxx
      gxgxxgxx
      gxgxxgxg
      gxgxgxxg
      xggxgxgx
      xxgxgxgx
      """
    }
  }
end

defblock Mud do
  capability %Geometry{shape: %Layer{height: 7}}
  capability %Material{color: {82, 62, 44}}
end
```

- A `Spray` is two upright sheets that cross. They show the `side` drawings. Aim at the
  middle of the spray, half a block wide and three quarters high.
- A `%Wyram.Shape.GroundCover{}` shows the `top` drawing on one horizontal face at the foot
  of the cell. Aim down at its footprint to lift the whole patch, including where the
  drawing has gaps. Woodland uses this for leaf litter.
- Both cutouts need a collision of `:none` and an opaque or emissive material. Pixels of
  color `{255, 0, 255}` are empty on cutouts. They cast no shadow and let bodies, hooks and
  the camera pass through. Other shapes treat that color as ordinary paint.
- A `Layer` covers the floor of its place up to `height`, from 1 to 7 eighths of a block. It is as
  solid as a cube up to there. Leave its collision at the default. On dry ground a walker steps up
  half a block or less without jumping, given headroom. A layer of 4 lets the player walk
  from the floor to a full block in two steps. A single rise of 5 eighths takes a jump.
- The player must take a block out before putting another in its place.
- Sprays and ground cover stay in their cell if the support is removed. Their bases sit at the
  cell boundary, so a gap remains above a partial layer.
- Distant terrain draws layers as whole blocks.

## Textures

```elixir
alias Wyram.Block.Texture
alias Wyram.Capability.Material

defblock Stone do
  capability %Material{
    texture: %Texture{
      palette: %{k: {126, 128, 134}, n: {80, 82, 92}},
      side: [
        {7, """
        kkkkkkkk
        kkkkkkkk
        kkkkkkkk
        kkkkkkkk
        kkkkkkkk
        kkkkkkkk
        kkkkkkkk
        kkkkkkkk
        """},
        {1, """
        kknkkkkk
        kkknkkkk
        kkknnkkk
        kkkkknnk
        kkknkkkn
        kknkkkkk
        knkkkkkk
        nkkkkkkk
        """}
      ]
    }
  }
end
```

A drawing is eight lines of eight letters, and the palette gives each letter from `a` to `z` and `A` to `Z` a color. A face takes one drawing or a list of `{weight, drawing}` pairs whose weights add up to 16 at most. Each block shows one of them, chosen by its place in the world, so one block in eight is cracked in this example. `top` falls back to `side`, and `bottom` to `top`.

Blocks turn and mirror their drawings at random. Set `upright: true` for sides that must keep their direction, such as bark; whole columns then mirror together, so lines continue from block to block. `color` is optional for textured blocks and defaults to the average of the top. Blocks smaller than a screen pixel show the average of the face instead of its drawings.

Set `motion` to let drawings move, as those of liquids do. It is their speed in blocks per second, up to 3.875 in steps of an eighth. They fall down the sides, and churn on the top and the bottom. Liquid that stands still churns at a sixth of the speed. They move by whole pixels of the drawing and across the borders of blocks.

List letters of the palette in `afterglow`, such as `afterglow: [:a]`, and their pixels give back the last sunlight of the day for about an hour of the game after dusk. They do so only on faces that the low sun in the west reached, so a shadow leaves a dark stripe, and clouds in the evening leave less light. They keep the color of the drawing and [light nothing around them](lighting.md#afterglow). Colors are what counts, so another letter with the same color glows too. Emissive blocks and cutouts ignore it.

A material can also have an `icon: %Wyram.Block.Icon{palette: ..., drawing: ...}`, the picture of the block in the inventory and the hotbar. Its drawing is sixteen lines of sixteen letters, and a dot leaves a pixel empty. Blocks without an icon show the drawing of their side.

## Surfaces

`Wyram.Capability.Surface` says how the sides of a block feel to a character that stands on them or slides along them.

```elixir
alias Wyram.Capability.Surface

defblock Ice do
  template MyPlugin.Blocks.Solid
  capability %Surface{slipperiness: 0.8}
end

defblock WetStone do
  template MyPlugin.Blocks.Solid
  capability %Surface{slipperiness: %{top: 0.5, side: 0.2}}
end
```

`slipperiness` goes from 0.0, full grip, to 1.0, no grip at all. Write one number for the whole block, or a map with the sides `top`, `bottom`, `north`, `south`, `east` and `west`. `side` stands for the four upright ones, and a single one of them wins over it. Sides you leave out have full grip, and so does a block without this capability.

What a slippery side does:

- On the ground, starting, stopping and turning take longer. With 0.8 they take five times as long.
- A floor slide loses less speed, so it goes further. It still ends at its `exit_speed`.
- A wall slide goes down faster. With 0.8 it is five times as fast, and with 1.0 the wall doesn't hold at all.
- A scramble gets shorter. With 0.4 it no longer reaches an edge 4 blocks up, and from about 0.64 on it doesn't rise at all.

Above about 0.9 a character can hardly start or stop. At 1.0 it can't walk at all, only jump.

A character that touches several blocks at once feels the one it covers the most of. Of equal ones it is the one with the lowest x, then y, then z. So the edge of a rink changes the feel at one clear point.

`bounciness` is the part of the impact speed that a side gives back, from 0.0, none, to 0.9. It takes a number or a map of sides in the same way:

```elixir
defblock Trampoline do
  template MyPlugin.Blocks.Solid
  capability %Surface{bounciness: %{top: 0.75}}
end
```

What a bouncy side does:

- It throws back a character that has `Wyram.Ability.Bounce`, whether it is a floor, a wall or a ceiling. For every other character it is an ordinary side.
- A harder impact gives a stronger bounce, and always less than it brought. So a character comes to rest.
- Jumping at the contact makes a bounce off a floor or a wall stronger. Sneaking cancels it.

With 0.75, a fall gives back a bit more than half of its height, and with 0.6 about a third. Slipperiness and bounciness go together on one side.

`hooks: false` makes a block that grappling hooks don't hold on. It counts for the whole block, not for one side. Hooks hold on all others:

```elixir
defblock Glass do
  template MyPlugin.Blocks.Solid
  capability %Surface{slipperiness: 0.3, hooks: false}
end
```

`slowing` is the part of its walking speed that a character loses, from 0.0, none, to 0.9. It counts for the whole block:

```elixir
defblock Mud do
  template MyPlugin.Blocks.Solid
  capability %Surface{slowing: 0.3}
end

defblock Thicket do
  capability %Collision{shape: :none}
  capability %Surface{slowing: 0.5}
  # its material
end
```

- A solid block slows whoever stands on it. A jump from it goes as high as ever.
- A block without collision slows whoever passes through it, on the ground and when steering in the air. The effect grows with how much of the body is inside, up to one block of its height.
- It scales walking, running, sneaking and crawling in `Wyram.Ability.Walk`. Both kinds together take more than each alone. Slides, swimming and flying don't feel it, and speed above running fades as on other ground.
- Liquids don't use it. They have a [thickness](#bodies-in-liquids).

An ability of your own finds the first in `Contact.ground(turn.contact).slowing` and the second in `turn.contact.slowing`.

`override: true` replaces the whole capability, as with every other: sides of the template that the new one leaves out have full grip and don't bounce, hooks hold again and nothing slows.


## Liquids

```elixir
alias Wyram.Capability.{Collision, Liquid, Material}

defblock Water, id: "water" do
  capability %Collision{shape: :none}
  capability %Liquid{flow_ms: 200, max_level: 7, thickness: 1.0, buoyancy: 1.0}
  capability %Material{color: {24, 101, 140}, mode: :blended, opacity: 180}
end
```

`Liquid` requires explicitly noncolliding cube geometry. `flow_ms` is an integer in 100..5000; `max_level` is in 1..7. These settings are data consumed by the core flow system, so third-party liquids use the same machinery as the official plugin. Material opacity is 1..254 for `:blended`; `:opaque` and `:emissive` require the default 255. Emissive surfaces retain their color without directional shading, and [light what is near](lighting.md#light-from-blocks). Clear liquids [color the light](lighting.md#water) that crosses them.

### Bodies in liquids

Two settings say how a liquid treats a body in it. Both are 1.0 for water, which is also the default.

| Setting | Range | More of it means |
| --- | --- | --- |
| `thickness` | 0.1 to 20 | Slower swimming and wading. Speed also fades sooner, so a fall ends higher up |
| `buoyancy` | 0 to 10 | Bodies are carried better. It is multiplied by the `buoyancy` of the body |

Lava has a thickness of 3.0 and a buoyancy of 1.1. Everybody moves through it at a third of the speed, and creatures that only drift float a little higher.

This works for every creature, with or without abilities:

- The liquid takes speed gradually. In water a body that is all under loses half of it in 0.17 seconds.
- It carries weight. A body whose own buoyancy times that of the liquid is more than 1.0 floats up, slowly. At 1.0 it hovers, and below that it sinks.
- Wading is slower than walking, the more so the deeper and the thicker the liquid.
- A liquid softens a fall only by slowing it. The speed that is left at the floor decides about the landing, so shallow water doesn't help.

A creature without `Wyram.Ability.Swim` drifts at the surface of deep water. It can steer a little, but not dive. With `Wyram.Ability.Hang` it climbs out over a bank, up to the same height as a creature that swims. Only a leap goes higher, and that needs `Swim`. A creature with `Swim` swims as soon as the water is too deep to stand with the head well above it. A [pose](#write-your-own-pose) for each way of swimming goes under the names `:swim`, `:tread`, `:dive`, `:hover`, `:rise` and `:sink`. In the air there are `:leap` for leaping out and `:plunge` for diving in head first.

### Blocks in liquids

A block that doesn't fill its place can share it with a liquid. Today those are the
[connecting blocks](#tags-and-connecting-blocks) and [sprays, ground cover and layers](#sprays-ground-cover-and-layers). The engine does this for every such block and
every liquid, also when their plugins don't know each other. A plugin declares nothing.

- Put such a block into still liquid, which is a source, and the liquid stays around it. Take the
  block out, and the source is still there. The next edit can take that too.
- **Only a source stays.** In flowing liquid the block takes the whole place, as every block does,
  and stops the stream there. Otherwise taking it out would leave a source where none was.
- A block that fills its place replaces the liquid, and so does another liquid.
- Liquid flows out of the place as out of the source alone. No stream takes the place.
- The block connects, stops bodies, holds hooks and feels as it does in air. Its name in a
  `Wyram.Character.Touch` is the same too. Swimming, the view, the fog and the light treat the
  whole place as liquid. Distant terrain shows only the liquid.
- Pouring a liquid over a block that already stands there is not possible. The liquid goes beside
  it.

The mouse follows from this. A thin block goes into the still liquid that the player aims at, and
every other block goes in front of it. Under water the player aims through the water at what is
in it. The liquid around a block is never selected.

World generation names both blocks, wherever a feature or a part of a structure takes one:

```elixir
alias Wyram.Block.Submerged

%Wyram.WorldGen.Feature{
  kind: :cactus,
  block: %Submerged{block: Blocks.Reed, liquid: Blocks.Water},
  accent: %Submerged{block: Blocks.Reed, liquid: Blocks.Water}
}
```

In an ocean biome such a feature ends at the surface of the sea, however tall it is. Everywhere
else the liquid comes along with the block, also into the air. Use it there only inside a pool.
A game that names a block without room, or something that is no liquid, is refused with
`:invalid_submerged_block` and a message that names the plugin, the biome, the feature and the block.

The registry allocates one more handle for each pair of a thin block and a liquid. Ten thin blocks
and three liquids need 30 of the 65,535 handles. Saves keep them under names such as
`example:amber_rail#in_wyram:water`. Like flow levels, they can't be chosen or placed directly, and
a world is left unopened if they are gone, for example because a block now fills its place.

### How liquids look and flow

When the camera dips below the drawn surface, the fog takes the liquid's average color. You can see about 24 blocks in ordinary liquids. Emissive liquids glow from within and hide almost everything beyond three blocks.

Placement creates a persistent source. Supply falls downward at full height; supported cells spread horizontally with diminishing levels up to `max_level`. Horizontal level `n` has height `(max_level + 1 - n) / (max_level + 1)` blocks. Flowing cells drain without supply. Sources remain until edited; there is no automatic source creation. Solid blocks and other liquid sources cannot be replaced by flow. Different liquids do not react in this foundation.

The registry allocates one source handle plus `max_level` horizontal handles and one falling handle per liquid. Saves retain logical names such as `wyram:water`, `wyram:water#flow_1`, and `wyram:water#falling`; numeric handles remain engine-owned. Only declared sources appear in placement selection. Internal variants cannot be placed through ordinary world edits. Existing saved mappings retain their handles; a world whose variants were removed is left unopened, and exhausted capacity fails startup.

Region actors own packed cells and deduplicated pending positions. A coordinator samples immutable neighborhoods and requests conditional chunk batches, processing at most eight regions and 64 cells per region per 100 ms tick. Regions validate expected cell handles, record each changed chunk for the next save, and publish one revisioned chunk message. Pending work is saved with the region; after a crash or coordinator restart it is found again by scanning liquid cells. Cross-region flow uses snapshots and conditional writes without cyclic owner calls; conflicting player edits win and cause reevaluation. Busy worlds may advance flow more slowly than the configured minimum interval.

Water uses seven levels and a 200 ms interval with transparent blue surfaces. Lava uses three levels and an 800 ms interval with emissive orange surfaces. Both remain selectable and noncolliding. Damage and mixing reactions are later systems. World generation [fills the sea with the source block of its biome](world-generation.md#bounds-streaming-and-spawning) and can place a thin block together with its liquid.

Block bodies accept only `template` and `capability` entries. Configuration expressions are constrained literals and named structs, with the supported literal unit helpers. The linker resolves module symbols after all source modules compile, including local forward references. Separate block catalogs use `use Wyram.Plugin.Catalog, kind: :block` and are linked with `catalog Module` and explicit `include Module` declarations.

Extension providers implement `Wyram.Plugin.Provider` and register through explicit `provider Module` declarations. They declare their named configuration struct, supported kinds, configuration schema, and owned descriptor fields, then validate and lower configurations. All registered declarations, templates, and providers are public automatically; there is no export list or visibility option. A reference to another plugin requires its application as a direct Mix dependency.

## Building and packaging

**Rebuild plugins packaged before the [ability contract (#93)](https://github.com/nahharris/wyram/issues/93).** Replace flat movement profiles with a body and a list of abilities, rebuild dependencies first, then package each plugin against the current API. Existing worlds keep their block IDs.

Mix names the entry module with `wyram_plugin: MyPlugin`. The build compiler derives identity and direct plugin dependencies from the Mix project. See the game and example projects for local compiler and path-dependency configuration.

A package can hold up to 2,048 files, including the manifest and catalog. Each declaration adds a BEAM file. The compressed package and its combined expanded files must each fit within 32 MiB, and the catalog within 16 MiB.

A `.wyrplug` is a ZIP containing generated `manifest.json`, `catalog.term`, and exactly the manifest-listed owned `ebin/Elixir.*.beam` files. The manifest records the plugin ID, release version, dependencies, entry, owned module names, catalog SHA256, OTP major, and Elixir minor. The catalog contains descriptors, declaration identity summaries, BEAM hashes, and required dependency fingerprints. Before hashing and packaging, the compiler normalizes only the serialization order of Elixir checker metadata; executable and literal chunks remain unchanged. Runtime verifies the exact packaged BEAM bytes. The file stores each list of structure parts once, however many biomes, worlds and copies of the interface hold it, and readers put the lists back before they check anything (`Wyram.Plugin.SharedParts`). The limit of 16 MiB holds for the file. The full authoring IR is stored as an opaque compiler payload: dependency builds decode it after validating the interface, while runtime consumes only the summaries and lowered data. Fingerprints bind both the compiler payload and the compiled block/content/game output. Rebuilding a dependency's plugin-owned implementation invalidates downstream catalogs, including changes to provider lowering or helper code. Changes to the shared core compiler or built-in providers require rebuilding all packages; dependency fingerprints do not provide cross-version compatibility for those semantics.

The loader checks archive budgets and paths, runtime compatibility, ownership, BEAM identity/hashes, dependency order/fingerprints, descriptor support, and game configuration before it loads any plugin code. The settings of a plugin's own abilities are checked right after that, because only their modules know the rules. A package that fails there is unloaded again. Plugin BEAM code is trusted and runs with the engine's OS permissions. Install only plugins you trust.

The default development pack writes `dist\<name>.wyrplug`. Use `-Profile prod`
for a fresh production build and archive under `dist\prod`. Put development
contributions in sources excluded by the production project's `elixirc_paths`.
Declare path dependencies on other plugins with `env: Mix.env()` so that each
addon records the interface fingerprint of the matching build. Rebuild both
sides after changing a dependency or the shared compiler.

Run `scripts/pack-plugin.ps1` through `mise exec` to compile and package the provided projects. For your own, put it in `plugins/<name>` and add the name to the list at the top of the script. Install the `.wyrplug` in `%LOCALAPPDATA%\Wyram\plugins` or `WYRAM_DATA_DIR\plugins`, then restart. Rebuild all pre-alpha packages after this API replacement. Use `wyram_plugin: Entry` in Mix, `catalog Module` in the entrypoint, and a single `kind:` option in each catalog. Remove repeated `plugin:` options. Procedural game configurations replace the old `terrain:` palette with `palette:` and supply either that palette or `worldgen:`. Previous authoring syntax and compiled packages are incompatible; there are no compatibility adapters or schema-version migrations.

## Compiled game setup and characters

A game plugin names an explicit `game Module` composition or procedural `Wyram.Game.Provider.build/0` module. The compiler validates the generation source and character data. All referenced blocks must be registered by the game or a direct dependency. Procedural builders run at build time; runtime reads the resulting data.

Select the active game with `WYRAM_GAME_PLUGIN` (or the engine's `game:` startup option). Without explicit selection, exactly one installed plugin must provide game configuration. Zero or multiple candidates fail instead of relying on package filename ordering.

Game configurations allow at most 16 models and 16 character instances; each model has at most 32 bones and 64 cuboids. Definitions bind unique character IDs to a model and to a body with at most 16 abilities, with one `player`. Ordered bone parents, semantic roles, pivots, cuboids, and attachments remain reusable through the public character API. See `plugins/wyram/lib/models/dwarf_builder.ex` for the original editable dwarf rigs.

Flight is the `Wyram.Ability.Fly` ability, 12 blocks/s with an acceleration of 40 blocks/s^2 by default. Wyram gives it to the player and leaves the companion grounded. The player sets `run_multiplier: 2.5` to fly at 30 blocks/s while holding Run. This scales speed and acceleration together, including braking above cruise speed. The multiplier defaults to 1, so other flyers keep their usual pace. V switches it on and off. The client counts the presses in `flight_request` and sends the count with every packet, also when controls are released, so a short press can't get lost. The shared Elixir owner uses each request once within the current teleport epoch and approves flight only for creatures with the ability. Switching it off in the air keeps the speed and lets the character fall. Presses of F are counted the same way in `hook_request`, those of Space in `jump_request` and those of Q in `roll_request`. While the terrain around a creature isn't loaded, its presses wait. For one action per press, watch `input.jump` or `input.rolling` change from false to true. For continuous movement, use `input.jump_held`. It resumes after a menu, a pause in packets or a teleport without starting another press. Space rises, Left Shift descends, and the combined direction is normalized to the configured speed. Flight uses the normal batched voxel collision sweeps; downward contact or a stationary foot support probe restores walking. Walls and ceilings keep the character flying. Flight goes on while controls are released or terrain is missing. Teleports reset flight and the request counter.

The engine sends models and poses in a client initialization batch and character snapshots carry model IDs and approved movement state. Native animation retargets semantic roles. Character physics remains independent of presentation, and no game plugin imports engine internals.

Valid saved logical IDs retain their numeric handles when new content is added. Invalid, duplicate, unknown, or exhausted mappings are never reinterpreted. Saves also retain the plugin release versions they need; see [world compatibility](world-generation.md#persistence-and-inspection). The remaining capability phases are tracked in [plugin-framework-plan.md](plugin-framework-plan.md).

### Body roles

A bone's role tells the client which part of the body it is, so one set of animations fits every creature. The name of the bone is up to you. A role can be used once per model.

| Role | Part | Hangs from |
| --- | --- | --- |
| `root` | The whole body; its pivot is between the feet | |
| `hips` | Belt or pelvis | `root` |
| `torso` | Chest | `hips` |
| `head` | Head; its pivot is the neck | `torso` |
| `left_arm`, `right_arm` | Upper arm, or the whole arm | `torso` |
| `left_lower_arm`, `right_lower_arm` | Forearm and hand; the pivot is the elbow | The arm of that side |
| `left_hand`, `right_hand` | Hand; the pivot is the wrist. Poses turn what it holds with it | The lower arm of that side |
| `left_leg`, `right_leg` | Thigh, or the whole leg | `hips` |
| `left_lower_leg`, `right_lower_leg` | Shin; the pivot is the knee | The leg of that side |
| `left_foot`, `right_foot` | Foot; the pivot is the ankle | The lower leg of that side |

Every role is optional, and a bone without a role has `role: ""`. A missing part is left alone while the rest moves:

- Without lower legs, the legs swing as straight pieces. If only one leg has a knee, both stay straight.
- Without feet, the character walks on the ends of its lower legs.
- Without lower arms, the arms stay straight.
- A lower part must hang from its upper part, directly or through bones without a role. Otherwise the client ignores the joint.

Characters look toward negative Z, so the left arm and leg are at negative X. Build the model standing upright with straight arms and legs, and let the boxes overlap a little at each joint, so that no gap opens when it bends. The length of the whole leg sets the length of a step. Give the model the `"humanoid"` capability, or it stays in its resting pose.

### Write your own pose

A pose says how the joints of a body turn over time. It is data: the client draws it, and it never changes what a creature can do. This one belongs to the ability [above](#write-your-own-ability). It lets a gecko walk upside down below a ceiling:

```elixir
defmodule TestCreature.Poses do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :pose

  # Upside down below a ceiling. The legs that hold on move back as evenly as the body moves
  # forward, and the other two reach ahead meanwhile.
  defpose Cling do
    %{
      loop: :blocks_forward,
      length: 0.46,
      touching: :ceiling,
      look: :none,
      frames: [
        {0.0, %{root: {0, 180}, left_arm: {30, 30}, right_leg: {30, 30}, head: {15, 0, -8}}},
        {0.1,
         %{left_arm: {20, 30}, right_leg: {20, 30}, right_arm: {-30, 30}, left_leg: {-30, 30}}},
        {0.3, %{right_arm: {0, 60}, left_leg: {0, 60}}},
        {0.5,
         %{
           left_arm: {-20, 30},
           right_leg: {-20, 30},
           right_arm: {30, 30},
           left_leg: {30, 30},
           head: {15, 0, 8}
         }},
        {0.6,
         %{left_arm: {-30, 30}, right_leg: {-30, 30}, right_arm: {20, 30}, left_leg: {20, 30}}},
        {0.8, %{left_arm: {0, 60}, right_leg: {0, 60}}}
      ]
    }
  end
end
```

Three things connect it:

1. `catalog TestCreature.Poses` in the plugin's entrypoint.
2. The ability asks for a name in every step in which it wants the pose: `Turn.pose(turn, :cling)`.
3. The creature says which pose it has for that name: `poses: %{cling: TestCreature.Poses.Cling}`.

So one ability works for every creature, and each creature can look different. If a creature has no pose for a name, or its body has none of the joints in it, the client shows the standard pose for its movement. Joints that a body doesn't have are left out. An arm or leg in one piece points halfway between its upper and its lower part, so write a pose for a body with elbows and knees and it works for simple bodies too.

**Frames.** A frame is `{part, joints}`. `part` goes from 0 at the start to 1 at the end. The joints are the [roles](#body-roles) of the model, and each goes smoothly from one frame that lists it to the next one that does. List a joint only where it matters. It never goes past an angle you wrote. Two equal angles in a row hold it still, and evenly spaced ones move it evenly. A joint that no frame lists rests, unless `others` says something else. A single frame is a pose that holds still. In a loop the last frame leads back to the first, so there is no frame at 1.

**Angles.** They are `{forward, out, turn}` in degrees, from -360 to 360, and start at the standing body with its arms down. `{forward, out}` or only `forward` will do. Each is seen from the part the joint hangs from: when the torso leans, the arms and the head lean along.

| Angle | Arms and legs | `root`, `hips`, `torso`, `head` |
| --- | --- | --- |
| `forward` | Forward and up. 90 points ahead, 180 straight up | Lean forward |
| `out` | Away from the body, on both sides | Lean to the right |
| `turn` | Around its own length, outward | Turn to the right |

An elbow bends with a positive `forward`, and a knee with a negative one. A positive foot lifts its toes. `root` turns the whole body around its middle: `root: 90` lies on its front with the head ahead, and `root: {0, 180}` is upside down.

**Fields.** Only `frames` is required.

| Field | Default | Meaning |
| --- | --- | --- |
| `loop` | `nil` | `nil` plays once and holds the end. `:seconds` repeats over time. `:blocks` repeats over the way the creature moves, in any direction. `:blocks_forward` and `:blocks_right` count only that direction, and run backward when the creature goes the other way |
| `length` | 1.0 | How long it takes once in seconds, or for the `:blocks` loops how far the creature moves in it. From 0.02 to 60. Blocks count at the size of the model: a creature twice as tall as its model takes steps twice as long |
| `touching` | `:ground` | Where the body is held. `:ground` puts its lowest part on the ground. `:feet` does too, and keeps the feet where they stand while the body moves over them. `:ceiling` puts the highest part at the top of the creature's height, for a ceiling or for hanging by the hands. `:nothing` keeps the middle of the body in the middle of its height, for the air and for water |
| `look` | `:head` | What follows the player's look up and down, on top of the angles: the `:head`, as far as its neck turns, the whole `:body`, or `:none` |
| `others` | `:rest` | What the joints do that no frame lists. `:rest` keeps them still. `:move` lets them go on as without the pose, so an arm can throw something while the legs run |
| `blend` | 0.12 | Seconds in which the body changes into this pose and out of it, from 0.05 to 2 |
| `own_view` | `nil` | What players see of it on their own body in first person, where the rest is hidden. `%{parts: [:right_arm], raise: 12}` shows the right arm with all that hangs from it. It follows the look, and `raise` turns it up around the eyes by so many degrees, from -90 to 90, which brings a leg into view. A block in the hand on that side is hidden meanwhile |

**Time.** `Turn.pose/3` starts a pose when its name is new, and the pose goes on while the ability asks for the same name. There are four ways to use it:

```elixir
# As long as it hangs. A held pose or a loop; ask in every step.
Turn.pose(turn, :hang)

# Once, for this long, also after the action is over. Ask in one step. A pose without a loop is
# stretched to fill the time. Asking like this again starts it from the beginning.
Turn.pose(turn, :pull_up, seconds: 0.4)

# As far as something else than time says, from 0 to 1. Ask in every step.
Turn.pose(turn, :lift, part: lifted)

# Another pose for each part of an action. The client blends between them.
Turn.pose(turn, if(elem(turn.creature.velocity, 1) > 0, do: :leap, else: :dive))
```

`Turn.pose(turn, nil)` ends one early. During an action only the ability that owns it chooses the pose. Otherwise the first ability in the creature's list that asks for one does.

**Facing.** A body faces where its creature looks. `Turn.face(turn, yaw)` turns it another way as long as the ability asks for it in every step, for example toward the wall it holds on to. The look stays free, and the head follows it as far as the neck turns.

**Feet that don't slip.** A foot or hand that holds on has to move back as fast as the body moves forward.

- Use a loop over blocks, so that the pose stops when the creature stops.
- Turn the leg evenly while it holds: the frames at which it touches and lifts, and one shortly after and before with evenly spaced angles. In `Cling` the left arm holds from 0.0 to 0.6 with 30, 20, -20 and -30 degrees, which is 100 degrees for each whole round. Then it swings back with `out` at 60, clear of the ceiling.
- Find the `length` from the step. The gecko's paw is 0.28 blocks from its shoulder, seen from the side. From 30 to -30 degrees it goes 0.28 blocks. It does that in 0.6 of the loop, so the loop is 0.28 / 0.6 = 0.46 blocks long.

**Other examples.** A soft landing plays once: `touching: :feet`, `length: 0.45`, legs at `{0.3, %{left_leg: 75, left_lower_leg: -115, left_foot: 40, ...}}`, and everything back to 0 at 1.0. A foot stays flat when the angles of its leg add up to 0. A dive along the look is one frame with `root: 90` and both arms at 172, with `look: :body` and `touching: :nothing`.

**Poses for Wyram's abilities.** These abilities ask for poses too, so your creature can have its own. Without them it shows standard ones.

| Ability | Names |
| --- | --- |
| `Walk` | `skid`, `skid_back`, `skid_left` and `skid_right`, for the way it slides when it stops or turns hard at a run, as it sees it itself |
| `Land` | `heavy_landing`, and `rolling_landing`, `rolling_landing_back`, `rolling_landing_left` and `rolling_landing_right` for the way it rolls |

**Limits.** A pose has 1 to 24 frames, a creature up to 64 names, and a game up to 1024 poses. The build checks all fields and names the frame and the joint that are wrong. The client checks them again; it leaves out a pose it can't use and says why in its output. The standard animations of Wyram are not poses, and can't be changed from a plugin. A creature whose model doesn't have the `"humanoid"` capability gets no standard animation, but it shows its poses.

To look at your poses without starting the game, [draw them](testing.md#animation-coverage). `Wyram.Character.Pose` has the same reference in short.
