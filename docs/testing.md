# Integration tests

Run `mise run setup` once, then `mise run check` and `mise run test`. The local
test command runs the full suite in one checkout.

The `windows` result requires three successful jobs for the same revision.
Skipping a required step can leave a job green, so each job reports its
revision only after every required step succeeds. Each checkout has its own
build directories, plugin staging and saves.

- The engine job runs setup and the full analysis, including Clippy. It keeps
  the plugin archives, playground, smoke tests, ExUnit, benchmark and model
  import together so the debug client reads models from the tested plugin.
- The native job compiles the development engine and runs the Rust workspace
  tests. The launcher checks build both clients before the real sessions
  start. One [cold `perf` build took 210 seconds](https://github.com/nahharris/wyram/actions/runs/51783622514/job/160088561379),
  leaving only 30 seconds for startup if run inside the 240-second wait.
  The `perf` session edits a copy of the `dev` save and checks that the original
  is unchanged. The optimized client tests reuse the `perf` build.
- The package job compiles its own development engine before the production
  release. That supplies a real Control module from the same revision for
  the isolation check.

The [development session checks](development-verification.md) exercise fresh games,
save copies, the CLI and MCP, jump receipts and history loss. The Windows package
audit runs in `mise run package`. Before upload, Windows CI requires the audit
to reject a copy containing that Control module and pass again on the clean
package. It downloads the artifact by ID, compares every file name and SHA-256
with the staged copy and repeats the audit and smoke tests in fresh game data.

Both runs start the packaged engine with the production plugin, visit the
realms, edit and save the world, and compare the loaded models and poses with
the fixture used by the Rust tests. The release excludes the development
model validation command. The smoke test launches the shipped client, reads
its view and protocol packets, closes its input and checks for a clean exit
without a metrics capture. These packets precede graphics initialization.
The test that requires rendered frames and a graphics adapter is opt-in.

The engine tests install two compiled packages from `test/fixtures/plugins` into a fresh data directory for each run. `test_terrain` supplies three deliberately non-game block names and the layered terrain palette; `test_addon` depends on it and adds a block. These packages are test fixtures and are never included in the game release. A third one, `test_creature`, is a small game whose creatures have abilities of their own. `plugin_ability_test.exs` installs it from `dist/` in a temporary folder, and `scripts/test-plugin-ability.ps1` plays it in the running engine. A fourth one, `test_playground`, has a block that refuses grappling hooks, for the [playground](playground.md).

Tests can't open your own worlds or plugins. In the test environment the engine starts only when `WYRAM_DATA_DIR` names a folder inside the project, such as `.tools/data`. `mise run test` sets one. For a single file, set it yourself and put `test_terrain` and `test_addon` from `dist/` into its `plugins` folder. Leave `test_creature` out: it is a second game, and the engine wouldn't know which one to play.

The suite checks package loading, palette-driven native terrain, invalid block rejection, chunk edits and persistence, separate region owners and recovery after a region restart, missing-dependency and duplicate-ID rejection, and preservation of saved block IDs when an addon is installed later. The upgrade check starts the engine twice in separate processes so it exercises actual startup and save loading. A separate smoke run starts with only the Wyram game plugin and verifies its terrain contract.

Rust core tests pass arbitrary numeric palettes directly. They do not load a plugin or assume Wyram game block IDs; this keeps the packed voxel layer independent of game content.

The suite also exercises the opt-in loopback control protocol and runs a short benchmark smoke check. Performance results are recorded as JSON, but CI does not set a timing threshold.

Development shutdown tests run the real launcher in a child process with a native fixture that drains the initial view and exits. They check normal exit, nonzero exit, missing executable, bounded termination and staged-plugin cleanup. Client lifecycle tests cover waiting before exit and subscribing afterward. Game launches use a finite session script instead of `mix run --no-halt`, with Erlang input and break-menu handling disabled; launcher tests check option restoration. Interactive Nushell Ctrl+C behavior requires a manual terminal retest.

Liquid surfaces merge like solid ones where their heights allow it, and are compared with single-block faces in random mixtures. Native mesh tests expand greedy rectangles into oriented unit faces and compare coverage, triangle winding and block faces against the retained simple mesher. Fixtures include mixed materials, cavities, checkerboards, randomized voxels, procedural terrain, seams at negative coordinates and edits. Existing worker-bound, stale-result, unload/reload and collision tests remain active. Windows CI also runs native tests under the optimized `perf` profile. Launcher tests exercise actual builds and plugin staging/restoration for both profiles, replacing only the indefinite final game run; desktop/GPU captures are a separate manual verification surface.

Outbound IPC tests gate a writer to prove queue admission completes while I/O is blocked, enforce the edit capacity plus reserved latest pose, decode framed packets to check edit order and pose coalescing, and reject submissions after a single failure notification. Windows-only tests exercise real delayed and closed anonymous pipes. The matched slow-receiver benchmark is opt-in via `mise run bench:outbound`; CI runs correctness tests without timing thresholds. See [the design](outbound-ipc.md) for disconnect and shutdown delivery limits.

## Survival journey (#259)

The next placement must use the last selected shortcut even when its icon
has yet to reach the center. Changing hands must preserve the target. A hurt
dwarf must resume with exactly as much health, breath, food and water as
one who spent the same number of ticks in Survival without a restart.

- `a_change_during_collapse_places_glass_before_the_next_frame_in_either_hand`
  observes seven then five shortcuts, selects empty 9 then glass 3, and
  checks the outgoing block ID and target before another draw. Inspecting
  the centered icon alone could miss a stale edit. It repeats the edit
  after a Settings click and reloads the local preferences.
- `scripts/test-wyram-smoke.ps1` runs `test-flight.exs` with the packaged
  dwarf and generated terrain. After a 15-block fall it inserts 300 Creative
  ticks, restarts the character owner from disk and waits 50 more Creative
  ticks. After 50 resumed ticks it compares all four vitals with the
  uninterrupted control. The native client replays four of those snapshots,
  including the restart, and checks the drawn health bar. The packaged
  player also turns from water to Hookberry and back without a movement
  tick. Each click must satisfy only the targeted need.
- The separate immersion test starts at 0.008 health
  with empty needs and breath. Neither lava nor drowning alone kills on
  that tick. Together they must produce one return to dry land.

The character owner test blocks the standing head space at the start.
Reusing the death position or epoch would let an old movement packet or
hand click affect the returned dwarf. The test also requires a fresh
sequence-one input and a fresh drink to succeed. Respawn searches upward
in batches of 16 standing sweeps per tick. A flooded first batch must wait
without repeating damage. The swimming test compares actual ascent and
descent with and without Run because horizontal input misses both strokes.

The carried-piece tests check the winding and height of a thin cutout in
both hands. Palette preparation stores the local quads and both lighting
choices, trading palette memory for avoiding a texture scan on every draw.
These are implementation checks. They do not establish frame timing or
prove progress when the starting column never has dry standing room.

For visual review, run these offscreen GPU fixtures on Windows.

```powershell
$env:WYRAM_VIEW_OUTPUT = "$env:TEMP\wyram-survival-views"
mise exec -- cargo test --manifest-path native/Cargo.toml -p wyram_client --locked -- --ignored --test-threads=1 draw_the_main_hand draw_survival_warnings draw_navigation
```

Compare `hand-*` and `hidden-*` in all three views. An empty hand should
leave the first-person view clear and the third-person body intact.
`the_main_hand_looks_the_same_far_from_the_center_of_the_world` compares the
held block at the center with the one 3,000 and 30,000 blocks away. Places in
the world are rounded to more than a pixel of it out there, so its vertices are
relative to the eye. It saves `held-*` if `WYRAM_VIEW_OUTPUT` is set.
In `navigation-*`, check both hands at 480×360 and 960×540. The block
should sit partly below the bottom edge and clear the carousel on the left.
The top-right map has no label at rest. Check the new name below the map in
`navigation-change-*` and the single-line ellipsis in `navigation-long-*`.
Check that F3 lines stay below the name and Settings has no compass control.
In `map-*`, check the centered map has no idle label. Both maps should show the house and
heading arrow. With Map hidden, press M to check the large map still opens.
In `warning-*`, check all four Dynamic bars, carousel, map and
crosshair at 480×360 and 960×540 (1×) and 960×720 (2×). The renderer uses
synthetic snapshots and a fixed scene, including low breath on dry land.

For an interactive check, start a fresh world with
`mise run dev -- -World journey -Seed 2026`. Set Bar to Dynamic, assign a
distinctive piece to 3 and clear 9 in E. As the outer slots disappear,
press 9 then 3 and immediately right-click a nearby face. Change hands,
check the piece with F5 and place another beside it. In Creative build a
15-block drop over flat, dry ground. Switch to Survival, walk off without
rolling and switch back to Creative while hurt. Quit and reopen that world.
Check both edits, the hand preference and Creative mode. Return to Survival
and check that the injury remains and recovery resumes. Record timing and
visual judgments separately from the deterministic checks. Hosted proofs
and mutations are tracked on the integration PR.

## Animation coverage

Client tests animate the two shipped dwarves and check the vertices that would be drawn: feet on the ground don't slide in any direction, and neither do the knees and hands of a crawl, boots never pass through each other, legs point along the way while the head looks ahead, knees and elbows bend, low postures fit under their ceilings, changing between any two moves never jumps, and bodies without some roles still work. They read `native/crates/wyram_client/src/fixtures/dwarves.json`. The Wyram smoke test fails if that file differs from the models of the plugin. After changing a model or a pose, run it and copy `.tools/character-models.json` over the fixture.

Poses from plugins have their own tests, in `posed_tests.rs`: joints turn the way the plugin guide says, loops follow the way and run backward, feet and paws that hold on don't slip, no change ever jumps, bodies without some joints look sane, and a wrong pose is left out with a reason. They draw the gecko of the packaged test plugin from `fixtures/gecko.json`. The engine tests fail if that file differs from the plugin. After changing it, draw its poses as shown below and copy `.tools/poses/test_creature/characters.json` over the fixture.

To look at the animations, draw them without a window:

```powershell
$env:WYRAM_POSE_OUTPUT = "$PWD\.tools\poses\after"
mise exec -- cargo test --manifest-path native/Cargo.toml -p wyram_client -- --ignored draw_every_animation
```

This writes one PNG for each model and animation, with frames from left to right. The rows show the side, a corner, the front, the back, a view from above, and the legs alone from above. The marks on the ground stay in place, so a sliding foot shows. Pictures with `-change-` in their name show one move turning into another. `WYRAM_POSE_ONLY` draws only the names that contain one of its parts, for example `player-walk,change-`. The layout is always the same, so pictures drawn before and after a change can be compared one by one. Add new animations to `animations` and `changes` in `native/crates/wyram_client/src/pose_sheets.rs`.

Another test draws what the player sees at 0, 5, 10, 15 and 25 blocks/s in first and third person, and just after three landings. It needs a graphics adapter, but opens no window:

```powershell
$env:WYRAM_VIEW_OUTPUT = "$PWD\.tools\views"
mise exec -- cargo test --manifest-path native/Cargo.toml -p wyram_client -- --ignored draw_the_view_at_every_speed
```

All pictures are taken from the same spot, so they can be compared one by one. `speeds.png` shows all speeds together.

`draw_a_grappling_hook` draws into the same folder: the hint where a hook would hold, a hook in flight, a slack and a tight rope, and a look away from them, each in first and third person. These pictures also show the crosshair and the hotbar. `draw_the_gadgets` draws the bar of the gadgets beside every weapon in either hand, and in the inventory, with the models that `WYRAM_POSE_MODELS` names.

To look at the poses of a plugin, name it as for `pack-plugin.ps1`:

```powershell
mise exec -- powershell -NoProfile -ExecutionPolicy Bypass -File scripts/draw-poses.ps1 -Name test_creature
```

This packs the plugin and draws every model with every pose into `.tools/poses/<name>`, next to the standard animations. A pose that plays once starts from standing, and a loop goes around once. A pose whose whole body follows the look is also drawn looking up and down. `-straight` pictures show the same body without elbows, knees and ankles. Creatures of any size are drawn equally large. `WYRAM_POSE_MODELS` names the exported file if you draw by hand.

For Wyram it also draws the moves in `scripts/export-moves.exs` at real blocks, from what the engine reports while the player walks to a side, turns, jumps, lands, slides, rolls, crawls, hangs, goes over an edge, and bounces off a floor and a wall. These pictures have `-move-` in their name and show the side, the back and a view from above. Moves whose name begins with `water-` go into, through and out of water. Moves that begin with `swing` or `reel` are on a rope. `draw_the_moves_in_water_and_on_a_rope` draws both kinds with the real renderer as well, from the side and through the eyes, into `.tools/views`. Moves that begin with `sword`, `spear`, `hammer` or `knife` have that weapon in the hand. Those with `throw` or `shot` in the name also have somebody to hit, and the film shows what flies. `draw_the_moves_with_a_weapon` draws them through the eyes and from behind, and `film_the_moves_with_a_weapon` films every step of them, for a tool like ffmpeg. Tests in `posed_tests.rs` check that the hands stay at the edge and that nothing goes through the block.

Two poses can both be right and the change between them still lead a hand through the face. The client therefore moves hands and weapons out of the head and the chest just before it draws a body (`clear.rs`). To check every combination after a change of poses, weapons or abilities:

```powershell
mise exec -- powershell -NoProfile -ExecutionPolicy Bypass -File scripts/check-transitions.ps1
```

The engine plays seven ways to attack with bare hands and with each weapon while the player goes from one movement to another: on foot, looking up and down, on a rope and in water. The client replays those 6,419 cases. The check fails if something is more than a pixel deep in the head in over one of 2,000 pictures of a weapon. `.tools/transitions/<weapon>.tsv` lists the weapon, what touches what, how deep in pixels, the case, the step and the pose, and also each `jump` of a hand of more than 1.5 pixels in a step. The poses alone, for both hands, are checked with every run of the client tests.

For third person, set `WYRAM_VIEW_OUTPUT` to a scratch directory and run the ignored client test `draw_the_shoulder_at_a_pillar`. In `pillar.png` the rows are 34, 57, 69 and 77 degrees. The left column looks up and the right looks down. Check the pillar and the crosshair together. `draw_the_controls` saves the Controls screen in the same directory.

## Whole pictures

A change to the renderer that should not be seen is checked with whole pictures of fixed scenes. It needs a graphics card, opens no window and is run by hand:

```powershell
mise run pictures
mise run pictures -- -Scenes lake,underwater -Views first-person,up
```

Nine scenes are drawn: dense Woodland with 11 and with 16 loaded chunks, a cave with an opening, a sealed cave that is dug open, a lake from above and below its surface, a floating island, dusk and a storm. The engine generates them with the real generator and writes down the packets that a client gets, with loaded chunks and distant terrain. It uses an empty world under `.tools/pictures`, and only runs again after something changes that makes the land. The client then draws them offscreen with the renderer of the game, in first person, in third person, straight up, straight down and from inside a block. Each view gives two pictures: the first frame after the camera turned there, and a later one when all shadows have followed. The sealed cave also gives the first frame in which its wall is gone.

Then four things change while the camera stays where it is, in third person: the dwarf steps aside, a roof appears above them, the sun moves on by half an hour, and the roof goes. Each gives the first frame after the change and a later one. A shadow that stays behind, or comes late, shows here.

By default the game is compared with itself, which must give the same pixels, and with the way that draws all chunks, also those outside the view. A run without parts also checks that mistakes are found: it takes one visible chunk away, moves shadows too far, and lets the nearest shadow maps forget what changed. It also loads and drops land while drawing, and then compares every texel of the shadow maps with maps that are drawn from the beginning. Drawing takes about half a minute. The build before it takes longer after a change. `-Keep` also saves the pictures if nothing differs, all of them under `.tools/pictures/out`. Look at them after changing a scene.

A difference looks like this, and saves the expected picture, the actual one, and one with the changed pixels in red:

```text
woodland, first-person, all-chunks against game: 1407 pixels differ, from (439, 261) to (498, 310), most at (475, 269): [56, 61, 76] became [217, 213, 202]
```

To compare another way of drawing, add a `Way` to `WAYS` in `native/crates/wyram_client/src/whole_pictures.rs`. It has a name and a function that sets a switch of the game before any land arrives. Then name it in `-Ways`, where the first is the one that the others are compared with, or add it to `USUAL`. A way with `Allow::ShadowEdges` may differ where the shadows of the sun would change if they were looked up to one texel of their map aside, in any direction. It draws each scene 25 more times, in steps of half a texel, and allows a quarter of what a pixel changes between them. Everything else must stay the same.

```powershell
mise run pictures -- -Ways game,all-chunks -Scenes woodland
```

The way `hidden-chunks` also draws chunks that lie hidden behind blocks, which the game leaves out:

```powershell
mise run pictures -- -Ways game,hidden-chunks
```

It is not among the usual ways, because a few single pixels differ. The merged faces of the ground leave cracks that are thinner than a pixel, where they meet between two blocks. A line of sight that runs into such a crack shows a face inside the ground, and if its chunk is left out, whatever lies behind that. In the still pictures this changes one pixel in `lake` and one in `underwater` by up to 3 of 255. While the camera moves, one to three pixels change in about one of thirteen frames, and seldom one of them shows the sky for a frame. No line of sight gets there through blocks that hide nothing. A difference of more than such single pixels is a mistake in the search.

The way `all-faces` also sends faces to the graphics card that point away from the eye. Its pictures must be the same. Only high above the ground, with `WYRAM_PICTURE_FLIGHT` set too, single pixels differ in `cave`, and there the game also differs from itself: of two faces at the same depth, the one drawn last wins, and chunks at the same distance have no fixed order.

For fog, compare with `old-fog`. To include 32 consecutive frames of the walk and turn used for timing, set `WYRAM_PICTURE_MOTION` for the picture run. The walk starts in first person after the still views and any digging.

```powershell
$env:WYRAM_PICTURE_MOTION = '1'
try { mise run pictures -- -Ways old-fog,game } finally { Remove-Item Env:WYRAM_PICTURE_MOTION }
mise run pictures -- -Time -Ways old-fog,game
```

The experimental `float-fog` stores rounded noise values and is expected to fail the exact comparison on the reference laptop. For timing a single omission use `no-walk`, `no-corners` or `no-clouds`. The last keeps lightning and the height where the walk meets clouds.

To add a scene, describe it in `native/crates/wyram_client/src/fixtures/scenes.json`. `feet` is where the player stands and `look` is how many degrees the look points to the right of north and above the horizon. `near`, `rings`, `hour` and `weather` are those of the game. Only `wide-woodland` has more than the default view. `player` replaces parts of what the engine tells about the player. `hollow` is a box that is dug before the first picture, and `dig` one that is dug later. No code changes.

Pictures say nothing about frames while land is still loading, about other graphics cards, or about the interface, which is left out.

### Times

The same scenes also tell whether another way of drawing is faster:

```powershell
mise run pictures -- -Time
mise run pictures -- -Time -Ways game,all-chunks -Scenes woodland
```

This draws in first person at 2240 by 1260 with an optimized client, once with a still camera and once with one that walks in a small circle and looks from side to side. The clock of the world runs, so shadow maps are kept and drawn again as in the game. All ways take turns within one process, forward and then backward, nine frames at a time. The first of the nine does not count. Each frame is compared with the same frame of the first way, so other programs may use the computer meanwhile. All scenes take a little over a minute after the build.

```text
woodland, moving camera: 0 of 288 frames have no times, 3.3 s
  ms                        game  all-chunks  difference   noise  passes per frame
  World                    1.588       1.690      +0.095   0.008      1.00    1.00  real
```

`difference` is the median over all turns of what the way took more than the first one, and not the difference of the two medians before it. The first way also takes part twice, and `noise` is how far apart those two may be. A difference is `real` if its whole 95% interval lies beyond the noise. A pass that few turns draw has a median of zero, so look at the passes per frame too. The row `Draws, processor` is what the processor needs to choose and record the draws of a frame, with the draw calls in the place of the passes. `(search)` is the part of it that looks for hidden chunks. The report also names how many chunks each way draws, those with only loose sprays included. A frame counts for no way if one of them has no time for it. If that leaves too few frames, the report says so instead of showing times.

Chunks and distant tiles enter the shadow maps from near to far as the light sees them. The way `shadows-in-any-order` takes them in the order of a hash map instead, as the game did before. That order is random in each game and changes the time of these passes by up to a tenth, so here all ways share one.

The way `whole-shadows` draws all land of a shadow map again whenever some of it has changed. Its pictures must be the same. The way `shadows-every-frame` draws the land of the two nearest shadow maps in every frame, as the game did before it [kept them](lighting.md#shadow-maps). Its pictures may differ from the game's at the edges of shadows by one texel. The way `own-buffers` gives each mesh a buffer of its own. These ways exist in development builds only.

The graphics card waits for the processor between two frames here. Compare times with each other, and measure frame rates with `mise run bench:world`.

## Playground coverage

`scripts/test-playground-moves.exs` runs once from the packaged playground in `mise run test`. Each `finish/2` clause takes a course name and drives the packaged player with sequenced input packets. The character owner gets a manual tick after each packet. The chunks come from the course, and the handles, surfaces and liquids come from the installed packages. The checks read the same snapshots as the client.

| Course | What the player completes |
| --- | --- |
| `jump_gaps` | Run and jump across seven blocks with a late press |
| `walls` | Scramble over the four-block wall |
| `low_tunnels` | Crawl around both corners and stand outside |
| `track` | Run past the 120-block line |
| `platforms` | Roll on landing from 24 blocks |
| `ice` | Slide over 30 blocks and run out the lane |
| `edges` | Hang from the single post and pull up |
| `pool` | Dive through the middle hole and swim under the cover to the far shore |
| `lava_pool` | Swim across the deep part and get out |
| `dive` | Dive from 20 blocks to more than seven blocks deep |
| `bounce` | Cross the three trampolines and reach the high finish |
| `hook` | Miss on the smooth block and attach above it |
| `swing` | Swing across five beams and land on the far platform |
| `reel` | Reel up the cliff, hang and pull up onto the top |

`combinations/0` keeps the same character and press counts throughout each of two longer routes. One joins a running jump, swing, release, bounce and dive. The other continues from the cliff to a swing and changes anchors with one tap. These are repeatable examples. They check neither the timing of a physical keyboard nor how the moves feel.

Movement tests can walk the same courses as a player. `Wyram.Playground.course/1` returns a course and `Wyram.Playground.Course.terrain/2` turns it into chunks for the native collision; see [the playground](playground.md#add-a-course). Engine tests check that each start is a free place to stand, that each course has the shape it promises, and that a reset restores the original. `scripts/test-playground.ps1` runs the real launcher three times and checks that edits stay, that a reset removes them, and that normal game data is unchanged.

## Liquid coverage

`mise run test` also runs `scripts/test-liquids.exs` inside the packaged Wyram smoke game. It checks source placement, falling, flow across the x=64 region boundary, noncollision, owner restart, persistence, and drainage after source removal in a sealed channel. Unit tests cover invalid declarations, registry growth and rejected state mappings, horizontal attenuation, material height/opacity, liquid seam culling, conditional native batch writes, and transparent face sorting.

`scripts/test-submerged.ps1`, also part of `mise run test`, tries [blocks in liquids](plugins.md#blocks-in-liquids) with the rail of the example plugin and the liquids of Wyram, two plugins that don't know each other. It adds the example plugin to an existing world, puts rails into water, lava and a stream, lets water flow across a region border, and opens the world again.

## World generation coverage

`mise run test` also runs the packaged world generation smoke check: 2,048-block bounds with sea level zero, sampled ocean/mountain/island fields, safe surface spawning, rejected out-of-range edits and liquid writes, and a saved world reopened with identical terrain. It digs, builds, stands and sends control commands at the lowest and highest block, and `mise run package` repeats the edits with the packaged engine. Native tests compare chunk data against independent world-space voxel sampling at seams, exercise carvers and cross-boundary features, and check biome blend normalization, connected biome borders, and invalid parameter rejection. Tests of the realms exchange the biomes of one realm and compare every block of the others, and check where each realm begins and ends. Structure tests compare generated chunks, in any order and in batches, with independent block sampling across several regions. Public API tests cover `defbiome`, bounded data validation and reference ownership at compilation and installation. Client tests decode batched chunk packets with negative and high vertical coordinates. The atlas exporter described in [world-generation.md](world-generation.md) provides field inspection without a GPU.

Interface tests draw the real screens without a window and send clicks, drags and keys to them. One test checks that every shape is square and lies on whole art pixels. Mouse capture needs a focused window and is checked by hand.

Distant terrain tests compare tile columns with independent block sampling, check that neighboring tiles agree along their border, and cover edits seen from afar, tile planning, wire decoding, meshing at seams and shores, and the handover between coarse and loaded terrain.

World generation regression tests also cover optional feature foundation fill, preserved overhangs and buried cavities, supported chunk seams, and both buildable 12x12 patches and visible 3x3 local relief in a fixed regional sample. These shape checks establish a balance for the current seed, not a universal guarantee for all seeds or a performance benchmark.

Jump tests cover the height of hops and full jumps with different gravities, late and early presses step by step, and the playground's gaps and walls. Client and actor tests check that a press shorter than a packet or a step still arrives.

Surface tests run the real step on slippery floors and walls: starting, stopping, turning, floor slides, wall slides, sides that differ, and which block decides at a border. `scripts/test-surfaces.exs`, part of the Wyram smoke test, checks that Ice, the Trampoline and the Puffcap can be placed, that no biome uses them, and that a world saved before they existed keeps the number of every block.

Bounce tests run the real step against bouncy floors, walls and ceilings: how high bounces go and that they end, boosts step by step around the contact, sneaking, and what jumps, hangs, rolls, slides, flying and water do with them. Client tests check that the view dips.

Flight tests cover switching on and off, held and repeated keys, input coalescing after a release, capability validation, normalized movement, posture/action arbitration, floor contact, hover clearance, walls, ceilings and unavailable terrain. Actor tests verify request consumption and teleport epoch isolation. The packaged Wyram smoke test exercises ascent and automatic landing against real packed voxel collision and confirms that a used request cannot restart flight and that a new one ends it.
