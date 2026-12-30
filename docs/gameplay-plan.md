# Gameplay and reusable characters

This plan tracks the reusable character foundation. The [game design roadmap](game-design/roadmap.md) places it within the wider world, resource and frontier delivery plan; the [world vision](game-design/world-vision.md) defines Wyram's intended experience.

[Roadmap #9](https://github.com/nahharris/wyram/issues/9) tracks richer voxel movement and character presentation. Each slice ships from an isolated worktree through a PR to `main`, with `mise run check`, `mise run test` and Windows CI. Existing work in another checkout must stay separate.

Try movement in the [playground](playground.md): `mise run playground` opens a separate world with a course for each move.

## Feasibility and delivery order

The Elixir simulation moves the player and companion in fixed steps. Native sweeps check their whole bodies against packed terrain. Both dwarves have jointed rigs. Their animations follow the simulation, including movement through liquids.

| Work | Readiness and dependency | Issue |
| --- | --- | --- |
| Public movement tuning and Elixir walk/run policy | Implemented; now part of each creature's body and abilities | [#10](https://github.com/nahharris/wyram/issues/10) |
| Fixed-step character authority and batched swept collision | Implemented foundation; explicit unknown-terrain handling | [#11](https://github.com/nahharris/wyram/issues/11) |
| Sneaking | Implemented; reduced height, slow movement, safe ledges | [#12](https://github.com/nahharris/wyram/issues/12) |
| Prone crawling | Implemented through shared posture clearance | [#13](https://github.com/nahharris/wyram/issues/13) |
| Guaranteed one-block jumping | Collision-backed clearance and landing verified across render schedules | [#14](https://github.com/nahharris/wyram/issues/14) |
| Hanging from edges and going over them, up to four blocks with a scramble | Implemented; see [Hanging from edges](#hanging-from-edges) and [Scrambling](#scrambling) | [#15](https://github.com/nahharris/wyram/issues/15) |
| Floor sliding | Implemented with crouched momentum and swept interruption | [#16](https://github.com/nahharris/wyram/issues/16) |
| Wall sliding | Implemented with fresh deliberate contact and a descent cap | [#17](https://github.com/nahharris/wyram/issues/17) |
| Swimming and diving | [Implemented](#swimming-and-diving) as an ability, for every liquid. The [view inside liquids](lighting.md#water) follows the camera in every mode. So does [diving in, leaping out and climbing out](#into-and-out-of-the-water). | [#18](https://github.com/nahharris/wyram/issues/18), [#110](https://github.com/nahharris/wyram/issues/110), [#109](https://github.com/nahharris/wyram/issues/109) |
| Grappling hook | Implemented: [shooting, attaching](#grappling-hook), [swinging](#swinging) and [reeling in](#reeling-in). | [#105](https://github.com/nahharris/wyram/issues/105), [#106](https://github.com/nahharris/wyram/issues/106), [#107](https://github.com/nahharris/wyram/issues/107) |
| Four-direction rolling | Implemented as a timed four-direction swept action | [#19](https://github.com/nahharris/wyram/issues/19) |
| Reusable body, rig and models | Implemented; original role-based rigs and a second character | [#20](https://github.com/nahharris/wyram/issues/20) |
| Reusable animations | Implemented; original procedural clips retarget by semantic roles | [#21](https://github.com/nahharris/wyram/issues/21) |
| Third-person and front-facing cameras | Implemented; bounded collision-aware external views | [#22](https://github.com/nahharris/wyram/issues/22) |

The second-person camera is implemented as a front-facing external view looking back at the character. Character facing still controls movement and the head-origin edit ray in every view.

## Bodies and abilities

Creatures are made of a body plus abilities ([ADR 0001](adr/0001-creatures-are-bodies-plus-abilities.md)). `Wyram.Ability` is the public contract. Every move is an ability on it: walking with running, jumping, sneaking, crawling, sliding, rolling, wall sliding, scrambling, hanging from edges, swimming, flying, landing, bouncing, shooting a grappling hook, swinging and reeling. The engine knows none of them by name, and a creature can only do what it has an ability for. `Wyram.Character.Step` batches the terrain questions of all creatures by phase, runs the abilities and sweeps the bodies. Each batch holds up to 256 queries. Abilities that need it can then look at where their creature would end up and refuse or correct that; the engine sweeps every correction. An ability listed earlier wins over a later one, and only the owner moves a creature during an action. Guards such as the hook can still refuse or correct the destination.

## Shared locomotion policy

A plugin declares each creature with `defcharacter`: a model, a body and a list of abilities. Every ability carries its own settings with defaults, and a wrong setting fails the build with a message that names it. [plugins.md](plugins.md#bodies-and-abilities) lists the settings. The player and the companion are in `plugins/wyram/lib/characters.ex`.

The native client sends bounded key and look intent. Elixir chooses walk/run/sneak speed, posture, jump eligibility and displacement. When a key has more than one meaning, only their shared effect starts immediately. The first W starts walking. With a hook out, a press of its key does nothing until it is clear whether it is a tap, which lets go, or a hold, which reels. Ctrl still requests a run while zooming. Focus loss, Escape and teleports clear held input. Movement settings, collision dimensions and feet coordinates are independent of models and camera presentation.
## Reuse boundary

Elixir owns character capabilities, action eligibility, transitions and gameplay displacement. Region actors or a bounded simulation owner hold dense character state; no process per block or character. Native code supplies batched packed-voxel queries and performs prediction, rendering, rig evaluation, clip blending and cameras. Never make the renderer wait on a GenServer or native pipe write.

Use feet-space collision bodies independent of eye position, meshes and rigs. Bodies and abilities specify capabilities/tuning; the client animates approved locomotion/posture/action phases. Root motion cannot silently become a second gameplay authority. Model import and rig conventions must work for a second character. Build outputs and downloaded tools remain ignored; original editable source assets need an explicit source/runtime pipeline.
## Authoritative character foundation

Issue #11 replaces client pose reports with bounded `input` packets carrying sequence and epoch. Elixir normalizes direction, selects the ability's speed, advances 20 ms steps, applies the early and late windows and applies gravity. The client counts the presses of Space, Q, V and F, so each one counts once however short it is. Region actors return immutable chunk binaries grouped by owner; one dirty CPU NIF resolves each body-query batch. Query limits are 256 bodies, 4096 chunks, 4096 candidate cells per body, positions within one million blocks and displacements within eight blocks per axis. Missing terrain or failed acquisition explicitly freezes the body as unavailable. Collidable blocks are full cubes or the boxes of [connecting blocks](plugins.md#tags-and-connecting-blocks). Liquids allow passage and report immersion separately.

The default body uses feet coordinates, radius 0.28, height 1.8 and eye offset 1.62. Wyram overrides these with its dwarf body (see Blocks and design pixels below). Eye coordinates remain in control snapshots for compatibility. The native client reconciles epoch/sequence-tagged state and predicts at most 40 ms of approved velocity against its visual replica. It does not choose speed, gravity, jump eligibility or position from raw keys. Input is coalesced in one reserved outbound slot; 100 ms heartbeats keep it live, and the engine expires movement after 250 ms without accepted input. Teleports check clearance, reset motion/input and use a new epoch. Owner restarts also publish a new epoch so old snapshots and inputs cannot displace the reset body.

The shared owner schedules one next tick and does not accumulate an unbounded catch-up debt. Under prolonged acquisition stalls, simulation slows rather than applying one giant displacement. ClientPort initial streaming is still synchronous and may delay intent forwarding; issue #4 tracks that performance boundary. The jump tests replay one-block obstacles at several render rates.

### Flight

V toggles flight. Space rises and Left Shift descends. WASD steers. The dwarf accelerates at 40 blocks/s² up to 12 blocks/s in the combined direction. Landing ends flight. Pressing Space twice never starts it.

Hold Left Ctrl or double-tap and hold W to explore at 30 blocks/s. Acceleration rises to 100 blocks/s², so reaching full speed still takes 0.3 seconds. Releasing Run slows the dwarf back to 12 blocks/s in about 0.18 seconds while steering straight. Holding Ctrl alone lets the dwarf take off and hover in place.

### Running and momentum

Walking is precise. Up to 5 blocks/second a creature starts at 40 blocks/s² and stops at 55, so building stays comfortable. Above that, running carries weight:

- Running builds up to 10 blocks/second in about 0.6 seconds. Hold Left Ctrl, or tap W and hold it at the second press within 0.3 seconds, which lasts until W is released and leaves the hand free for Shift. Taps while sneaking do not count.
- Letting go or pulling back brakes at 25 blocks/s². A full stop from a run takes about 0.3 seconds and less than two blocks.
- A creature turns with 40 blocks/s² to the side, so faster means a wider curve. Up to 30 degrees away from its direction a turn costs nothing. A sharper one brakes as well. A quarter turn at full speed costs about a third of it, and going from W to W and D together costs nothing you notice.
- Speed above 10 is extra. It comes from a fall, a slide, a bounce and a swing. While you keep going, the ground takes away 8 blocks/s², so 20 blocks/second fade to a run in about 1.3 seconds.

In the air, steering uses 12 blocks/s². It can cut an ordinary jump short. Above running speed it only turns the flight and never slows it down. Pressing Shift in the air costs no speed either.

Speed ends at 30 blocks/second sideways and 40 falling. [flight-performance.md](flight-performance.md#world-loading-at-the-speed-caps) has the measurements behind these limits.

All of this is one rule in `Wyram.Ability.Walk`. Everything the ground does to the speed goes through one step length there, so slippery ground scales all of it at once.

### Slippery surfaces

Each side of a block has a slipperiness from 0 to 1. Ordinary blocks have 0. What is left is the grip, and the ground works on the speed with only that part of its strength. [plugins.md](plugins.md#surfaces) shows how to give it to a block.

Ice has 0.8, so a fifth of the grip is left:

- Walking speed takes about 0.6 seconds to reach, and stopping from it takes about one block.
- Stopping from a run takes nearly 9 blocks. Curves are wide.
- A slide from a run goes about 40 blocks, five times as far as on stone.
- Holding on to a wall of ice slows a fall to 10 blocks/second only, where stone gives 2.
- A wall of ice can't be [scrambled](#scrambling) up.

Jumping and steering in the air stay the same, so a jump is the way to turn or stop quickly. Top speeds don't change either.

When a body touches several blocks at once, the one it covers the most of decides. You can place Ice, but no biome uses it.

### Slowing blocks

Wet Mud takes 30% off the speed of whoever walks, runs, sneaks or crawls on it. Hookberry has no collision and takes half inside the thicket, a little less at its rim. Jumps keep their height, and hooks fly through Hookberry. [plugins.md](plugins.md#surfaces) shows how to give this to a block.

### Bouncy surfaces

Each side of a block also has a bounciness from 0 to 0.9. A side gives back that part of the speed a character hits it with. Floors, walls and ceilings all do. `Wyram.Ability.Bounce` decides what happens, and [plugins.md](plugins.md#surfaces) shows how to make a block bouncy.

| Block | Bouncy sides | Bounciness |
| --- | --- | --- |
| Trampoline | The top. The other sides are ordinary and solid | 0.75 |
| Puffcap | All | 0.6 |

- **Always less.** A bounce is slower than the impact, so each one is lower than the last. A bounce below 4 blocks/s doesn't happen. The character then stands and walks as on any other block.
- **Jump for more.** A new press of Space at the contact adds 7 blocks/s off a floor or a wall. It counts up to 0.1 seconds before the contact and 0.1 after it, as for other jumps, and both lead to the same height. A ceiling can't be pushed off.
- **The highest bounce.** Jumping at every contact lifts a character up to 20 blocks/s, which is about 5.5 blocks. After a deeper fall a boosted bounce keeps 95% of the impact, so it gets lower each time until it is back there.
- **Sneak to stay.** Holding Shift at the contact cancels the bounce. A floor is then landed on, heavily if the fall was long.
- **The way goes on.** The speed along the side stays, so a run over trampolines keeps its speed. The limits of 30 blocks/s sideways and up, and 40 falling, still count.

A bounce is never a heavy landing. It costs no speed for running and needs no roll. A wall only throws back and never up, so two bouncy walls are no way to climb.

A bounce can carry the hands to an edge that a jump never reaches. After one, the edges in reach are those the hands touch at the highest point of the flight. [Kicks up a wall](#scrambling) add nothing to that. They still end 4 blocks above the ground, and bouncy ground counts as ground.

You can place both blocks, but no biome uses them.

### Sneaking

Hold Left Shift to request crouching. Elixir selects the creature's own body height, eye height and sneak speed, which takes precedence over running. Shrinking keeps the feet anchored; expanding requires complete standing-body clearance. Releasing Shift under a ceiling retains crouching until standing fits. Grounded sneaking preserves support at cardinal and diagonal ledges; an intentional jump bypasses this protection. Collision, posture and support queries run in reusable batches for all characters. The default crouched height is one block, eye height 0.85 and speed 2 blocks/second.


### Crawling

Hold E to request prone crawling. Prone takes precedence over Shift and Ctrl; the defaults are height 0.6, eye offset 0.45 and speed 0.65 blocks/second. Releasing E requests standing, but stays prone while the standing body is blocked. Shift can request a clearance-checked intermediate crouch. Feet never move as a side effect of posture changes. Crawling shares grounded ledge protection with sneaking, and solid voxel steps remain collision obstacles. Focus loss, Escape, teleport and stale input clear crawl intent; expansion remains subject to clearance.

### Jumping

Hold Space for a full jump, which rises 1.6 blocks. A short press gives a hop of about 1.1 blocks, enough for a step of one block. Every press up to about a tenth of a second gives the same hop, and a longer one ends somewhere in between. The jump starts in the step in which the press arrives, without a wind-up.

A press up to 0.1 seconds after walking or sliding off an edge still jumps. One up to 0.1 seconds before landing jumps on landing, as a hop if Space is already released. Every jump needs its own press, so holding Space doesn't repeat it, even across a menu, a pause in packets or a teleport. Holding Space still lifts a swimmer or a flying creature when the controls return. A jump or the action of another ability, such as a hang, a wall slide or a flight, ends both chances, so they never add a second jump in the air.

The height is a setting, and the takeoff speed follows from it and from the gravity of the body. A full jump at running speed covers about 6 blocks, and nearly 7 with a perfectly late press. Two-block walls can't be jumped, also not with a run-up or a late press. Swept ceiling hits cancel upward velocity. The public 20 ms timestep drives both integration and owner scheduling; render frequency does not select it. Collision-backed replays cover 30/60/144 Hz and skipped presentation frames. A stalled authority owner still slows simulation without accumulating catch-up debt.


### Hanging from edges

Jump at an edge and the character grabs it. That works while moving toward the wall, or with Space held while looking at it, and also in a fall past the edge up to 20 blocks/second. Then the character hangs until the player acts:

| Input | What happens |
| --- | --- |
| A and D | Move along the edge, at 1.8 blocks/second. They go left and right as the player sees it, also when looking away |
| W or Space | Pull up, if there is room to stand or crouch on top |
| Left Shift | Let go. The same edge isn't grabbed again before the character stood on the ground |
| Space while looking away | Leap off in the direction of the look |

Pulling up takes a new press, so W may stay held from the approach. Holding W and Space goes over the edge in one motion that never stops, and keeps 80% of the speed.

A jump alone brings the hands to an edge 3 blocks up, and a [scramble](#scrambling) to one 4 blocks up. The reach is measured from the ground the jump started from, and doesn't grow in the air: a leap never lifts the feet above the edge it left, and the next edge counts from the same ground. So two facing walls without edges are no way up.

Moving along an edge stops at its end, at a corner, and where something is in the way of the body. The hands only need one block, so a wall one block thick or a single column will do. A roof right on top of a wall leaves no edge. Under a roof one block higher, a character that is too tall to crouch there still hangs, and can look for a better place. If the block under one hand is removed, the character shifts to the other one, and without any block it falls. Opening a menu keeps the hold. Terrain that isn't loaded ends it.

The body faces the wall and the head follows the look. The eyes are a little above the edge, so the player sees what is on top. The hang is one ability, `Wyram.Ability.Hang`, and its poses are data of the Wyram plugin.

### Scrambling

Hold W toward a wall and Space, and a few quick kicks carry the character on when its jump gets slow. The hands reach an edge 4 blocks up that way. With both keys held it goes over that edge in one motion, as it does over lower ones. It needs no timing: jumping next to the wall works, and so does jumping up to about 2 blocks away from it while walking and nearly 4 while running.

An edge that the jump reaches is grabbed directly, without kicks. Letting go of W or Space ends the scramble. So do an edge, a ceiling and Left Shift. The kicks last 0.3 seconds, and only standing on the ground brings them back.

Five blocks are always out of reach. The kicks end when the hands are 4 blocks above the ground the jump started from, and that ground counts until the character stands on another one. A run-up, more presses in the air, a leap from a hang or a second wall don't change that. There is no wall jump and no stamina.

The kicks need grip. On a [slippery wall](#slippery-surfaces) they are weaker, so the scramble is shorter: at a slipperiness of 0.4 it rises about 0.9 blocks above the jump instead of 1.3. On Ice the feet slip and the character doesn't get higher than its jump.

The scramble is its own ability, `Wyram.Ability.Scramble`, so a creature can hang without scrambling, like the companion. It only goes up and ends at an edge. The hang then grabs that edge as it does after a jump.

### Floor sliding

While running, press Shift to slide if grounded and already moving at least the ability's entry speed (default 6 blocks/second). Slide preserves the entry direction, shrinks to the approved crouched body, and loses speed to friction (default 6 blocks/second squared, and less on [slippery ground](#slippery-surfaces)). It lasts until its speed has run out, at 2 blocks/second by default, and goes over into sneaking. So a faster slide goes further: about 8 blocks from a run and 33 from 20 blocks/second. Friction is lower than what running loses above its own speed, so sliding is the way to keep extra speed. Slow entry falls back to ordinary sneaking.

Running and holding Shift in the air slides out of the landing with the speed of the flight. A jump out of a slide takes its speed along.

Letting go of running or Shift, jumping, crawling, wall contact, or unavailable terrain ends the slide. A slide goes over ledges: the character flies off with its speed, and slides on where it lands if the keys are still held. Sneaking is what guards edges. On exit, standing still requires clearance; a low tunnel retains crouching. Holding the controls does not repeatedly restart the slide. Timers and displacement share authoritative fixed steps; presentation consumes the approved action independently.


### Wall sliding

While descending, hold Shift and push a movement direction into a wall to cap fall speed (default 2 blocks/second, and faster on a [slippery wall](#slippery-surfaces)). Every fixed step needs a new push into the wall; prior contact cannot keep the character attached to a removed wall. Steering away, releasing Shift, requesting another action, lost contact, landing and unavailable terrain end the state. Ascending contact does not activate it. Space does not introduce a wall jump. Presentation follows the approved action.


### Swimming and diving

A liquid works on every body in it: it takes speed gradually, and it carries weight. `Wyram.Ability.Swim` adds the strokes. [plugins.md](plugins.md#bodies-in-liquids) lists the settings of liquids and bodies.

**Where it starts.** Water one block deep is for walking, about a quarter slower than on land. A dwarf starts to swim where the water is deeper than 1.07 blocks and stands again where it is less deep than 1.01, so it never changes back and forth at the border.

**At the surface** the keys work as in walking, whatever the player looks at. The eyes stay above the water. A dwarf that rests treads water and bobs a little. Holding Space lifts it higher, onto ground one block below the surface.

**Diving** starts with Shift, or by swimming while looking down by more than 35 degrees. The dwarf then swims where the player looks. Space goes up and Shift goes down. It comes back to the surface as soon as it gets there, unless it still swims down.

**Speed.** A dwarf swims at 3.5 blocks/second, and at 5.5 while it runs. The companion does 2.8 and 4.4. Lava allows a third of that. The body speeds up and glides out over about a quarter of a second each, and speed from before fades the same way: a fall from the board of the playground, 7 blocks up, ends with the feet nearly 5 blocks below the surface.

**Without input** a dwarf below the surface floats up at half a block per second.

**Narrow places.** A diving dwarf lies flat in the prone body, which fits through a gap of one block. It stays flat, also at rest, until there is room to stand up at the surface. The eyes stay inside that body. A tunnel that is only half full is for crawling.

**With other moves.** Swimming comes after flying, rolling, wall sliding, hanging and scrambling in the list, and before jumping and crouching. Rolls, slides, crouching and crawling work as on land where the water is shallow. Losing the focus of the window lets go of all keys, and the dwarf floats up and treads water.

The eye moves more gently from one height to the other in water than on land, because the body changes from standing to lying there.

#### Into and out of the water

**Falling in.** The water takes speed gradually, whatever the character did before. A fall goes deeper from higher up, and a run or a slide off a bank goes on under water for about half a second. Moving forward and looking down in the air dives in head first, which goes deeper than feet first.

**Deep enough.** There is one rule for landings in water: the speed that is left at the floor counts, as on land. A fall from 8 blocks needs 2 blocks of water, one from 12 blocks 3 to 4, and the fastest fall about 6. One block of water never saves a heavy landing.

**Leaping out.** Swimming up fast ends in a leap like that of a dolphin. Ctrl and Space do it from about 2 blocks deep, and so does Ctrl with W while looking up. The leap is as high as its speed explains: about 0.7 blocks from 2 blocks deep, 1.2 from 4 and 1.6 from 10. That is the most. Looking less steeply up makes it lower and longer. In the air the character is as free as after a jump. Diving in again and leaping once more works for as long as the player likes, and never gets higher. Without Ctrl, and in lava, the character is too slow and ends at the surface.

**Climbing out.** At the surface, W toward a bank is enough where the bank is level with the water or one block above it. Space may be held or not. With Space the legs kick harder, up to a bank of 3 blocks. That is as high as the hands get with a jump from the ground.

A bank of 4 blocks needs a leap out of the water right at the wall, with W and Space held. The [scramble](#scrambling) then goes on from there. The height is measured from the surface, whatever ground the character came from, so 5 blocks stay out of reach. A character must look toward the bank and be stopped by it, so swimming along a bank never grabs it.

Out of lava it works the same way, only slower. The companion climbs out as well, up to 2 blocks.

### Grappling hook

The hook is a gadget. A new character has none: take it from the inventory of Creative with B, and it goes into one of the three gadget slots. Z, X and C are the keys of the slots, and the bar at the right side shows them. **Its key** below is the one of its slot. What is worn stays on in Survival.

A press of its key shoots the hook where the character looks. The hook starts at the eyes in every camera, flies 60 blocks/second, and holds on to the first solid block within 32 blocks. If it finds none, or the block refuses hooks, it comes back. Every solid block of Wyram holds a hook. A plugin can make one that doesn't with [`Wyram.Capability.Surface`](plugins.md#surfaces).

**While a hook is out**, on a block or still on its way, its key does one of two things:

- **A tap**, shorter than a fifth of a second, lets go of it as the key goes up. The next tap shoots again.
- **A hold** [reels in](#reeling-in) for as long as the key is down.

Without a hook out the key shoots at the press, and holding it on reels in as soon as the hook holds. Every press counts once, however fast they come, and is either a tap or a hold. There is never more than one hook. A menu that opens while the key is down, or a teleport, ends the press, and that neither lets go nor reels.

**An attached hook** does nothing to a character on the ground. It can walk, jump, build, roll, climb and swim as before. The rope follows it up to 32 blocks, measured from the chest, and then holds it back. In the air it becomes a [swing](#swinging). Only [reeling in](#reeling-in) pulls the character. The rope passes through terrain, the character does not.

**It lets go** when the block it holds on to breaks or becomes another one, when the terrain there is unloaded, and on a teleport. Opening a menu keeps it.

**What the player sees.** Four small corners show where a hook would hold, while one is in reach. They also show while a hook is out, on a swing for example, so the player can aim the next one before letting go. In first person they surround the crosshair. In third person they are where the hook will really land, which can be a little beside the crosshair, because the hook starts at the character and not at the camera. The client works the hint out from the blocks it has, and Elixir alone decides whether a hook holds.

The rope hangs down while it is slack and gets straight over its last 3 blocks. In first person it starts at the lower edge of the view, a little to the right, and thins out when the hook leaves the view over the head. In the other cameras it starts at the right hand. The ropes of other characters are drawn as well. A hook that lets go flies back in 0.18 seconds. The shot has a pose of its own, which moves only the right arm, so the legs go on running.

The hook is one ability, `Wyram.Ability.Hook`. In Wyram only the player can wear it, as the gadget `Wyram.Gadgets.GrapplingHook`. The rope is not an action, so it goes on during those of other abilities.

#### Swinging

**The rope locks** at the length it has when the character leaves the ground, by a jump or over an edge. The swing begins as soon as the rope is tight, and turns the fall into speed sideways. So the hook has to be high enough: after a jump on flat ground right below a hook the character just lands again.

- **Moving** speeds the swing up, by 12 blocks/s². Against the swing it brakes with 4, so holding one direction is enough to get higher. Moving alone never brings the character above 20 blocks/s at the lowest point.
- **Shift** lets out rope, 6 blocks/s up to 32 blocks. The character doesn't crouch in the air then.
- **A tap on its key** lets go and keeps the speed. The next tap shoots again, so a swing can go on from surface to surface with two taps for each. The speed is extra speed from then on, up to the caps of 30 sideways and 40 falling, and fades as in [running and momentum](#running-and-momentum).
- **Space** lets go too, with 6 blocks/s more upward. This needs a new press while the character swings. The press of the jump that began the swing never lets go, and within 0.1 seconds after leaving the ground Space still jumps.

A swing makes no speed from nothing. Only the player adds some, by moving and by [reeling in](#reeling-in). A swinging character keeps its speed and height together, apart from about 15% of its speed per second that the air takes. When a loose rope gets tight, four fifths of the speed along it turn sideways and the rest is lost. Straight below the hook there is no side to turn to, so such a fall just ends.

**With other moves.** The body hits terrain, and the rope goes through it. On the ground the swing is over: the landing is the same as after any fall, a roll in time helps, and the speed goes on. Bouncy blocks throw the character back while it stays on the rope. At an edge the hands hold on, Space can release the rope before a climb, and in water the character swims on. Meanwhile the rope follows again, and it locks anew when the character is back in the air. Shift at a wall lets out rope instead of sliding down the wall.

The swing is an action of the hook that lasts for one step at a time. During it nothing else steers. Between the steps other moves can begin as in any fall, so none of them has to know about ropes.

**What the player sees.** The character hangs with both hands at the rope, leans to the hook while it is ahead and kicks its legs forward when it is behind. The [camera](#camera-effects) leans a little. The keys are on the Controls screen.

#### Reeling in

Hold the key of the hook to pull the character to it, at 14 blocks/s. It lifts off the ground at once, and the rope is tight however slack it was. The reel reaches its full speed in a fifth of a second and stops as fast when the key is let go. Then the character hangs there, on the rope that is left.

**During a swing** a shorter rope makes the swing faster, as a skater turns faster with the arms pulled in. Half the rope is up to twice the speed. It gives the most at the lowest point, where the swing is fastest, and the speed stays after letting go. So reeling in at the lowest point and letting go on the way up throws the character far. Close to the hook this would become a whirl, so a reel never makes the character turn faster than 4 radians per second around the hook. The caps on speed hold as well.

**A tap and Space** let go as on a swing and keep the speed, that of the reel too. Pressing its key again and holding it shoots at the next surface and reels on there.

**Shift** stops the reel while both are held: one takes rope in and the other lets it out, so the rope keeps its length. On the ground the character stays there.

**At the end** the character hangs right at the hook and rests. The rope is then 0.3 blocks long, or as long as the terrain leaves it: below a roof the head touches it, and at a wall the side of the body does. Terrain in the way stops the body, while the rope goes through it. The character slides along to the closest place and rests there. At an edge it can hold on or climb over, like after a jump: hold W while reeling up, or press Space at the end. So a hook in the highest block of a cliff leads to its top.

During other moves, such as hanging, climbing, swimming and rolling, holding the key does nothing.

**What the player sees.** The right arm stretches to the hook and the body follows it in one line, while the left hand works the reel at the belt.

The speeds are settings of `Wyram.Ability.Hook`. The rules of the rope are in `Wyram.Ability.Rope`, which any ability of a plugin can use.

### Four-direction rolling

Press Q with WASD to roll forward, backward, left or right relative to character facing. The dominant local axis resolves diagonals; ties and Q alone select forward. Default tuning covers 3 blocks over 0.35 seconds, with a 0.8-second cooldown measured from entry. It uses the approved prone body and preserves its entry direction. A normal Q release allows completion; jumping, other traversal requests, focus/Escape release, teleport, walls, ledges, lost support and unavailable terrain interrupt it. Low tunnels retain prone posture when standing remains blocked.

A held Q doesn't start another roll, and every new press counts once, however short. The cooldown still applies. A sticky cancellation flag survives input coalescing until a new key press; stale engine input also cancels the action. Prediction stays within the approved target. The action snapshot exposes direction, phase, elapsed time and duration for future reusable animation. Rolling adds no combat or invulnerability semantics.

### Landing

`Wyram.Ability.Land` looks at how fast the character hits the ground. That works for every gravity.

| Landing | When | What it does |
| --- | --- | --- |
| Light | Below 20.5 blocks/s, so jumps and drops of up to 5 blocks | Costs nothing |
| Heavy | From about 6 blocks | Keeps 60% of the speed, evenly less down to 20% at 40 blocks/s, the fastest fall |
| Rolling | Q pressed in the last 0.2 seconds before a heavy landing | Keeps all the speed for a roll of 0.4 seconds |

A heavy landing only takes speed. It never holds the character: walking, jumping, rolling and sliding work in the next step. The pose lasts 0.5 seconds on a character that stands, and 0.2 on one that goes on.

A new press of Q is needed, so holding it doesn't help. The roll goes where the character flew. After a fall straight down it goes where the player steers, or ahead, at 5 blocks/s. It runs over edges with its speed, unlike a roll from the ground.

How it goes together with other moves:

- **Early jump.** Space pressed just before a heavy landing still jumps at once, at full height, with the speed that is left. With a roll as well, the jump takes all the speed along. A new press of Space also leaps out of the roll.
- **Slide.** Running and Shift held at a heavy landing pay first and then slide, if at least 6 blocks/s are left. Otherwise a held key would beat a roll, which takes timing.
- **Wall slide.** It slows the fall, so the landing is light.

Water needs [no rule of its own](#into-and-out-of-the-water). A bounce has no landing, because `Wyram.Ability.Bounce` takes it over. Your own ability can do the same: an ability listed before `Land` that gives the motion a cue or an upward speed in `settle/1` takes it over. Damage from falls belongs into `land/1` there, next to the cost in speed.

### Models and reusable rigs

The public `Wyram.Character.Model`, `Definition` and `Catalog` values describe bounded models and character rosters. Games that list no models or characters receive a default cuboid and player definition. The shared owner simulates every definition with its own body, abilities and model reference. Player intent affects only the player; the companion currently remains idle under gravity and collision.

`plugins/wyram/lib/models/dwarf_builder.ex` contains two original editable cuboid dwarves with distinct colors and bone names. Semantic roles, rather than those names, define compatibility. Ordered parented bones carry local pivots and cuboids; named hand/head attachments reference existing bones. Catalogs allow at most 16 models and 16 characters, 32 bones and 64 cuboids per model. Both Elixir and Rust validate geometry, hierarchy and references. Plugin compilation exports the source values in the initial client batch; Rust imports them into a cached rig and evaluates posed vertices in one bounded character draw batch. The full test task exports the actual plugin catalog into ignored `.tools/character-models.json` and imports it with `wyram_client --validate-models`.

Collision remains feet-space authority with the body's dimensions. Rig evaluation anchors geometry at the approved feet and uses the approved standing height as an immutable uniform scale; meshes cannot choose collision or gameplay displacement. First person hides the player's body and renders the companion. External views reveal the player body, and state-driven animation retargets poses to both characters.
### State-driven animation

Rust selects original procedural idle, walk, run, sneak, crawl, jump, fall, landing, hang, floor-slide, wall-slide and four-direction roll poses from accepted snapshots. Semantic roles retarget the same poses onto both original rigs. Quaternion blending softens state changes; epoch/model changes reset blending. Landing recovery is a short presentation-only pose. The arms open only in a fall that lasts longer than a jump. A bounce shows the same poses as a jump and a fall. Unsupported modes or rigs without humanoid capability use a rest-pose fallback. Missing individual roles safely remain at rest. Bodies with knees have their own poses, in `native/crates/wyram_client/src/jointed.rs`; bodies with straight legs keep the poses in `animation.rs`.

Gait phase integrates approved speed over authoritative sequence time with at most 40 ms extrapolation and freezes during stale snapshots. Stride length comes from the whole leg, from hip to sole. A straight leg swings with a linear backward stance stroke and an eased return. A leg with a knee is placed from the ground up: the foot stands flat, stays where it is while the body passes over it, rolls onto its toes and swings forward. A walk always has a foot on the ground, and a run leaps between steps. Slow characters take shorter steps. Above a full run the legs keep their pace of 4.4 strides a second. The leaps grow longer instead, and the body leans further forward. The legs turn toward the way a character goes, whatever the look is: sideways it walks with crossed hips instead of shuffling, and its boots never pass through each other. Past about 105 degrees it walks backward instead. The belt and the chest follow a part of the turn, and the head keeps looking ahead. The trunk leans into a start, a stop and a turn, and over the foot that stands. After an ordinary landing the knees give for a moment, deeper after a harder one, and a runner keeps running. Speed changes retain continuous phase; clip transitions and sudden turns of the legs blend for 120 ms, or 150 ms to and from poses close to the ground, so fast steps are not filtered away. A jump out of a run is a long leap that goes on with the step it began with, and one on the spot pulls both knees up. In a crawl the knees and palms on the ground stay where they are. A floor slide goes feet first on one hip along the way, and backward it brakes on both feet and a hand. In a wall slide the boots and palms are at the wall, and `Wyram.Ability.WallSlide` turns the body to it. Rolls use approved elapsed time, duration and local direction, and to a side the body turns that way first. No animation translates a character root in gameplay; posed geometry remains anchored to approved feet, and only the leap of a run lifts it a little above them. Cuboids retain their lengths and right angles across poses; only rigid bone rotations and translations change posture. Roll rotation pivots around the body and follows the approved direction. Plugins add poses as data for what their abilities do; see [the plugin guide](plugins.md#write-your-own-pose). They travel once, with the models, and a snapshot names the one to show and how long it has been going on. The client falls back to the clips above. These are editable prototype animations, with visual polish still requiring playtesting.
Wyram's newer moves are poses written as data, in `plugins/wyram/lib/poses.ex` and `plugins/wyram/lib/poses/`. They include the skid. It shows when a character brakes hard at a run: it lets go, pulls back or turns by more than about 65 degrees. The body leans away from the way it slides, so there is one pose for each side. It takes 0.06 seconds of braking to start, which hides short taps, and then lasts at least 0.16 seconds, or 0.34 when the character comes to a stop. `Wyram.Ability.Walk` decides when. It changes nothing about the movement. On ice the character brakes less, so a skid lasts longer.

### Cameras

In third person the camera moves from the right shoulder towards a point behind the character as the look gets steeper. This keeps a nearby target from turning the scene sideways when looking up or down.

Press F5 to cycle first person, third person over the right shoulder and a front-facing view looking back at the character. Mouse look still changes character facing and pitch. In external views, hold Left Ctrl and turn the captured mouse wheel to adjust distance from 1 to 6 blocks (default 3). The wheel alone scrolls the hotbar. The camera follows the approved eye height as the posture changes. While the character hangs from an edge, an external camera turns around a point a little above the eyes, so that it sees over the edge and keeps out of the wall. A small camera body probes a straight line against the cached packed voxel replica, stopping before walls or ceilings; at most 60 probes share one borrowed packed world. Unknown terrain or insufficient room falls back to first person and hides the player body. No renderer request waits on Elixir.

Movement remains relative to character facing. Both breaking and placement always cast from the character's head along character look, retaining the existing six-block reach; switching to an external view never moves that ray to the camera. In front view the character's forward direction points away from the camera. F5 ignores key repeats and does not change held gameplay intent. Mouse capture and Escape retain their existing behavior. Translation follows immediately; local eye-height changes ease briefly and collision retracts the camera.

#### Camera effects

The camera shows how fast the character goes and how hard it lands. The setting "Camera effects" turns all of this off at once.

| Effect | View | What it does |
| --- | --- | --- |
| Wider view | All | Starts just above walking speed. At a field of view of 70 degrees, a run at 10 blocks/s shows about 82, 15 about 87 and 25 about 91. It never shows more than 125 degrees, unless the setting is wider. |
| Falling back | Outside | The camera stands up to a fifth further away, at most 6 blocks |
| Step bob | First person | The eye moves 3 hundredths of a block with every third step. It grows from a walk to a run, and stops in the air and in a skid. |
| Lines | All | Faint streaks along the way of the character at the edges, from 12 blocks/s and strongest at 26 |
| Lean | All | In a [swing](#swinging) the top of the view leans up to 6 degrees to the side where the hook is, and up to 2.5 to the hand with the rope as it gets faster |
| Dip | All | A landing pushes the eye down for a moment: about 0.06 blocks after a jump, 0.14 after 6 blocks and 0.3 after the longest fall. A bounce off a floor does the same while it throws the character up |
| Spin | First person | In a strike that takes the body once around, the view goes around with it. The aim stays where it was, and looking around still works meanwhile |

The effects follow the real speed, so a sharp turn or a wall is felt too. A fall counts from 6 blocks/s, so a jump changes nothing but a long fall does. They only change the picture. Editing still starts at the character's eye, and the crosshair stays on the same block. They ease in the same way at every frame rate and start over after a teleport.

All values are at the top of `native/crates/wyram_client/src/effects.rs`. A new effect is one more field of `Feel` there, and the same setting turns it off.

### Playtest movement tuning

[Running and momentum](#running-and-momentum) describes speeding up, slowing down and turning. Normal starts/stops at walking speed take a few fixed steps, while focus/stale-input cancellation still stops safely. Entering sneak/crawl from a walk immediately caps speed to the safe posture limit, and a faster creature brakes to walking speed first; crawl is 0.65 blocks/s versus sneak 2.0. Physics body changes stay clearance-safe, while presentation can ease the visible eye/model transition.

A full jump lasts 0.6 seconds and a hop 0.45 seconds, with a brief 80 ms landing transition at the end. Letting go of Space slows the way up with at most four times the normal gravity, so a hop ends smoothly. Snapshots expose the approved transition phase for presentation.

Third person aims at the same six-block target as editing, even during visual eye-height blends. Collision sweeps cover the complete shoulder offset. Posture eye-height changes blend over a few frames, and [camera effects](#camera-effects) add a dip on landing; approved translation and teleport epochs remain immediate.

## Blocks and design pixels

Wyram uses eight design pixels per block, matching the planned 8x8 texture grid. Write a size as blocks\pixels: 1\3 is 1 + 3/8 = 1.375 blocks. Wyram.Units.blocks/2 and pixels/1 convert authored dimensions; simulation positions, velocity and collision continue using continuous block distances.

The player and companion are original dwarf rigs with one body in two sets of colors: a head of 3.5 pixels, a body of 3.75 and legs of 3.75, with thick limbs that bend at the elbows, knees and ankles, and no nose. At the shoulders they are 7.4 pixels wide, a little more than the six-pixel collision body. Their standing height is 1\3, leaving one pixel below a 1\4 ceiling. Semantic bone roles and attachment slots stay shared across characters. Current terrain uses whole voxel cells; future half blocks forming 1.5-block-high passages require separate slab geometry support, tracked in [#40](https://github.com/nahharris/wyram/issues/40).

Rigid dwarf posture poses use a ten-pixel crouch body and seven-pixel prone body, with eyes at seven and four pixels respectively. Sneaking is a squat on flat feet, and crawling rests on knees and hands with the chin in front of the chest. Visual head pitch is limited while crawling. A roll curls into a ball about one block high. Standing remains eleven pixels and jump tuning is unchanged.
