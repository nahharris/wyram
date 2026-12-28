# Playground

The playground is a flat world with a course for each move. Use it to try a movement change in seconds.

```powershell
mise run playground
```

The ground is at Y=0, so the Y in the corner of the screen is your height above it. Courses stand side by side, from left to right. Each one starts on the near side and runs away from you.

| Course | What it holds |
| --- | --- |
| `jump_gaps` | Trenches 2, 3, 4, 5, 6 and 7 blocks wide. A step in the corner leads back out. |
| `walls` | Walls 1, 2, 3, 4 and 5 blocks high. Each row of blocks has its own look. Holding W and Space leads over all but the last. Next to them is an icy wall of 4 blocks, which is too slippery to scramble up. |
| `low_tunnels` | Tunnels one block high: a short one, a long one and one with two corners. |
| `track` | A straight running track of 120 blocks, with a line every 10 blocks. |
| `platforms` | A stair with wooden platforms at 3, 6, 9, 12, 18 and 24 blocks, each long enough for a run-up. Step or run off the right side to fall. From 3 blocks you land lightly, and from 6 heavily, or in a roll if you press Q just before the ground. |
| `ice` | A rink with posts to skate around, a slide lane of 60 blocks with a mark every 10, and a high wall that is icy on the left and stone on the right. A stair leads to a platform in front of it. Jump against the wall and hold Shift and W to slide down. |
| `edges` | Edges to hang from: a long shelf with a post in the way, a thin wall and a single column, an edge under a roof, a gap whose far side only the hands reach, two walls to leap between, and a shaft that leads nowhere. |
| `pool` | A pool 1, 2 and 6 blocks deep, with posts, a wall with three holes of one block below the surface, a wooden cover on the water and steps out at the far end. A stair on the right leads to a board above the deep part. |
| `dive` | A pool 16 blocks deep with platforms at 4, 8, 12, 16 and 20 blocks, and a raft. Behind the raft are banks from 0 to 5 blocks above the water. W alone leads over the first two, W and Space over the next two, and a leap at the wall over the one of 4 blocks. A platform to the left has only one block of water in front. |
| `bounce` | Three parts, from left to right. A stair with platforms at 3, 6 and 12 blocks, each with a trampoline beside it: step off the right side. A Puffcap ceiling to jump against and a Puffcap wall to run into. A chain of trampolines over a trench with gaps of 4 and 6 blocks, which ends at a wall of 4 blocks: press Space at every contact to get there. |
| `lava_pool` | A lava pool 1 and 4 blocks deep with two posts, and a platform beside it. |
| `hook` | Targets for the grappling hook, 8, 16, 24, 31 and 36 blocks away. The last one is out of reach. The lower half of the sixth is smooth, and hooks don't hold on it. On the right a wooden beam runs 16 blocks above free ground, in front of a platform with a stair. |
| `swing` | Beams to swing from, in four lanes. Shoot the beam ahead and walk off the edge. On the way up shoot the next beam, or let go. The first lane leads over 24 blocks to an island, and then needs two swings in a row to the next. In the second the swing dips into a pool, and a leap out of the water begins another. In the third a trampoline throws the swing back, and the rope goes through a plate. The fourth is a row of five beams over 100 blocks, with two taps for each: one lets go and the next one shoots. |
| `reel` | Places to reel up to by holding the key of the hook, in three lanes. The first is a cliff of 24 blocks: hook its highest block, reel up and climb over the edge. The second has a roof 20 blocks up that sticks far out of its cliff, and a reel ends right below it. In the third a swing under a beam leads to a wall 8 blocks above the platform. Swinging alone doesn't get onto it, but reeling in on the way does. |
| `combat` | Dummies to hit. Behind a run-up stand a light one, a heavy one and one with iron plates, from left to right. A fourth stands below a platform of 4 blocks with a stair, for hits out of a fall. A fifth, farther right, stands below a beam: shoot the hook at the beam from the platform and walk off the edge, for hits out of a swing. On the far right are an archer behind cover, and a yard with a dwarf that blocks and one that strikes. |

You start without a gadget. Press B and click the grappling hook, and it goes into the slot of Z. A tap on Z shoots the hook, and the next tap lets go. Hold Z to reel in. When no hook is out, holding it shoots and reels in as soon as the hook holds. Space kicks off a swing, and Left Shift lets out rope. Hold Left Ctrl to run or tap W twice within 0.3 seconds and hold the second press. V toggles flight.

The dummies never fall, and only the archer and the striker hit back. A hit rocks it and pushes it, the light one far and the heavy one hardly at all. After 1.5 seconds it goes back to its place. A label above it says what the last hit was: the part and kind, the harm as a percentage of full health, what the speed added, how fast it was pushed, and how many hits it has taken. The plates stop three quarters of a cut and half of a stab, and nothing of a blow. Dummies aren't saved, so they stand in their places whenever the playground opens.

Left click is a light attack, a punch. Hold right click to charge a heavy one, a kick, and let go to land it. Each strikes along the crosshair, about two blocks far. Punches that land one after the other switch arms. How you move picks the attack:

| You | Left click | Hold and let go of right click |
| --- | --- | --- |
| stand or walk | punch | kick |
| run | shoulder | flying kick |
| are in the air | kick | stomp on whoever is below |
| slide | leg sweep | kick with both feet |
| crawl | low punch | strong punch, up from the ground |
| come out of a roll | uppercut | rising kick |
| swing on the hook | kick | kick with both feet |

With the short sword from the inventory in the selected slot, both buttons use it instead:

| You | Left click | Hold and let go of right click |
| --- | --- | --- |
| stand or walk | slash | cut straight down from over the head |
| run | wide passing slash | cut out of a leap |
| are in the air | steep slash | stab down at whoever is below |
| slide | cut at the legs | slash that throws up |
| crawl | sweep flat over the ground | stab ahead |
| come out of a roll | quick stab, a bit farther | cut straight up |
| swing on the hook | wide slash | cut all around you |

A slash meets everyone in its arc, almost three blocks far, and slashes that land one after the other while you stand go back and forth. A sword that was just drawn is weak for half a second, and it breaks no blocks. On the hook the other hand holds the rope.

The spear reaches a block further, but only along a thin line, so it needs a better aim:

| You | Left click | Hold and let go of right click |
| --- | --- | --- |
| stand or walk | thrust | stab down from above the head |
| run | charge with the spear ahead | the same stab out of a leap |
| are in the air | thrust down ahead | plunge at whoever is below |
| slide | low thrust at the legs | the same stab, down at the legs |
| crawl | low thrust | the same thrust, longer |
| come out of a roll | short jab, less far | the same stab out of a vault |
| swing on the hook | thrust | long plunge |

Thrusts that land one after the other while you stand come from the hip and from beside the head in turn. A spear that was just drawn needs a bit more than half a second.

The rapier only thrusts. It is quick, reaches half a block further than the short sword and follows a thin line:

| You | Left click | Hold and let go of right click |
| --- | --- | --- |
| stand or walk | quick thrust | long lunge with a deep step |
| run | thrust in passing | lunge out of a leap |
| are in the air | thrust down ahead | dive with the point down |
| slide | low thrust at the shins | thrust up under the ribs |
| crawl | short thrust | long thrust over the ground |
| come out of a roll | thrust from one knee | rising lunge |
| swing on the hook | thrust | long thrust with the whole swing |

A lunge that hits nobody leaves you open: for half a second all your attacks are at their weakest and don't recover, also with another weapon. You can still walk, roll and block. The dive from the air is free of that.

The greatsword takes both hands. Its cuts are wide and slow, and a fully charged cleave takes all of the health of a dwarf without armor:

| You | Left click | Hold and let go of right click |
| --- | --- | --- |
| stand or walk | wide slash | cleave from over the head |
| run | wide slash in passing | the same cleave out of a leap |
| are in the air | slash down ahead | plunge with the point down |
| slide | low sweep | slash that throws up |
| crawl | flat slash over the ground | long stab |
| come out of a roll | short stab | slash that rises |
| swing on the hook | wide slash | cut all around you |

It needs a second between two slashes, and a second for a full charge.

The one-blade axe leaves a hand free for a shield. Every attack is a steep chop, and a full charge keeps the shield of somebody else down for two seconds instead of one:

| You | Left click | Hold and let go of right click |
| --- | --- | --- |
| stand or walk | chop from the shoulder | chop from over the head |
| run | chop across in passing | the same chop out of a leap |
| are in the air | steep chop ahead | chop at whoever is below |
| slide | low chop at the shins | hook that throws up |
| crawl | short flat chop | chop from the elbow |
| come out of a roll | chop upwards from one knee | chop while rising |
| swing on the hook | chop ahead | big round chop |

It needs 0.75 seconds between two chops, and 0.8 seconds for a full charge.

The two-blade axe takes both hands. Its full charge is a spin that kills every dwarf without armor around you, and pushes the others away:

| You | Left click | Hold and let go of right click |
| --- | --- | --- |
| stand or walk | wide chop | spin all around |
| run | wide chop in passing | the same spin out of a leap |
| are in the air | chop down ahead | heavy chop at whoever is below |
| slide | low chop at the shins | chop that throws up |
| crawl | flat chop | long flat chop |
| come out of a roll | short chop straight down | chop that rises |
| swing on the hook | wide chop | spin around the rope |

It needs a second between two chops, and a second for a full charge.

The club is plain and quick, and leaves a hand free for a shield. It hits blunt, without a rule of its own:

| You | Left click | Hold and let go of right click |
| --- | --- | --- |
| stand or walk | knock from the side | blow from over the head |
| run | knock in passing | the same blow out of a leap |
| are in the air | knock down ahead | blow at whoever is below |
| slide | knock at the shins | knock upwards |
| crawl | short knock | knock up from the ground |
| come out of a roll | knock at the knee | blow that rises |
| swing on the hook | knock ahead | blow all around the rope |

It needs 0.6 seconds between two knocks, and 0.8 seconds for a full charge.

The staff takes both hands. It is quick and long and harms little. Light hits in a row alternate its two ends, and its full charge pushes everybody around you away:

| You | Left click | Hold and let go of right click |
| --- | --- | --- |
| stand or walk | sweep, then the other end | spin all around |
| run | sweep in passing | leap over the planted staff, feet first |
| are in the air | strike down ahead | slam at whoever is below |
| slide | low sweep | flick upwards |
| crawl | poke | long poke |
| come out of a roll | poke with the end | strike that rises |
| swing on the hook | sweep | full round spin |

It needs half a second between two sweeps, and 0.8 seconds for a full charge.

The battle hammer takes both hands. It is the slowest and hits the hardest, and what it hits flies off:

| You | Left click | Hold and let go of right click |
| --- | --- | --- |
| stand or walk | swing across | smash from over the head |
| run | wide swing | ram with the head of the hammer |
| are in the air | chop ahead | smash into the ground below you |
| slide | sweep at the legs | swing up from the ground |
| crawl | jab with the head of the hammer | ram with both arms |
| come out of a roll | quick jab with the head of the hammer | rising swing |
| swing on the hook | swing with one arm | full smash with one arm |

Swings that land one after the other while you stand go left and right in turn. A hammer that was just drawn needs a bit more than a second.

The throwing knife stabs from close by or flies. Hold the right button for 0.4 seconds for a full throw, and the marks around the crosshair close and turn golden. Letting go earlier throws weaker. There is always another knife.

| You | Left click | Hold and let go of right click |
| --- | --- | --- |
| stand or walk | stab from the hip, then from above the shoulder | throw over the shoulder |
| run | low stab past the hip | throw around the side |
| are in the air | stab down ahead | throw with both arms up |
| slide | stab at the legs | throw lying back |
| crawl | short stab ahead | throw beside the head |
| come out of a roll | stab up from below | throw from below |
| swing on the hook | stab ahead | throw with one arm |

Knives stay in blocks and in the dummies. They fall out of a dummy after ten seconds and lie around for five minutes.

Hold the right button for one second to draw the bow, and let go to shoot. With a full draw the marks at the crosshair are golden, and the arrow flies fastest, straightest and hits hardest. A left click swings the bow itself at whoever is close, which does little harm and pushes them away.

| You | Left click | Hold and let go of right click |
| --- | --- | --- |
| stand or walk | swing of the bow, and back | draw to the cheek with the side to the target |
| run | wide swing in passing | draw low, with the bow aslant |
| are in the air | swing down | draw with the back bent and the bow high |
| slide | sweep at the legs | draw lying back, with the bow level |
| crawl | poke with the end of the bow | draw with the bow flat over the ground |
| come out of a roll | poke with the end of the bow | draw bent low, and rise with the shot |
| swing on the hook | wide swing with one arm | draw with both hands while the belt holds the rope |

While you draw or wind up, you walk only as fast as when you sneak. Out of a run a quick tap still shoots at full speed.

One arrow in four breaks at the end of its flight.

The crossbow has to be loaded. Hold the right button for one and a half seconds until the marks at the crosshair are golden. Letting go earlier loads nothing. You can see the bolt on a loaded crossbow. It then points ahead and stays loaded in every movement, until you shoot or put it away. While you load it and as long as it is loaded, you walk only as fast as when you sneak. You only come to a run or a slide with it by landing fast, as from the hook. A left click then shoots at once, faster and harder than anything else. Without a load a left click is a blow with the steel front.

| You | Left click without a load | Hold right click to load | Left click with a load |
| --- | --- | --- | --- |
| stand or walk | jab into the belly, then down from above | braced against the belly | from the shoulder |
| run | ram from the hip | across the chest | from the chest |
| are in the air | chop down with both arms | pointing up, with the arm pulling down | held out with both arms |
| slide | sweep at the legs | on the thighs | low over the legs |
| crawl | jab ahead | out ahead, pointing a bit up | level ahead of the face |
| come out of a roll | up under the chin | tilted, close over the knee | up from below |
| swing on the hook | wide swing with one arm | with both hands while the belt holds the rope | with one arm |

There are three shields in the inventory. Each is a gadget, so it goes into one of the three slots. Hold the key of its slot to block, and let go to lower it:

| Shield | It covers | Up after | You walk behind it |
| --- | --- | --- | --- |
| Buckler | 80 degrees ahead | 0.1 seconds | 3 blocks per second |
| Round shield | 120 degrees | 0.2 seconds | 2, as when you sneak |
| Tower shield | 170 degrees | 0.35 seconds | 1.2 |

A raised shield stops three quarters of the harm and of the push of whatever comes from where you look. From the side or from behind everything lands. A strike or a throw with a full charge is stopped like any other, but it knocks the shield open, and it stays down for a second. You can block while you walk, run, crawl, jump, fall, slide and swing on the hook, but not in a roll. Any other strike has to wait until the shield is down. Arrows stick in it.

Weapons for both hands leave no arm for a shield, so it hangs on your back while you hold the battle hammer, the bow or the crossbow. There it stops two fifths of the harm and of the push that come from behind, as wide as it covers in front, during every movement and without a key. A heavy hit doesn't knock it off. When you change the weapon it moves around your side, with the arrows that are stuck in it.

A left click behind a raised shield is a bash. It pushes as hard as a swing of the hammer, harms little and never knocks another shield open. You are still covered during it. A click while the shield comes up waits until it is there. Each movement that can block has its own: running pushes the hardest, and a slide takes the legs and lifts. The buckler is ready for the next full one after 0.5 seconds, the round shield after 0.7 and the tower shield after 1.

Two dwarves with swords stand in the yard next to the archer; start there with the `yard` start. The one on the left holds a round shield up while you are near, so go around it or knock it open with a full heavy strike. The one on the right strikes whoever is within its reach: a slash, then a big slash that it charges for a second, and so on.

The archer stands at the end of the course and shoots back; start there with the `archer` start. It is a dwarf with the bow of the game. Within 20 blocks and with a clear line it turns to you, draws for a second and shoots, by the same rules as you. In Survival a full hit costs 45% of your health, and in Creative it only pushes. Its arrows stick in you and in blocks. It aims where you are, not where you are going, so keep moving to the side, or stand behind one of the two walls. When it loses sight of you, it drops the draw. It never dies.

Click during a roll, and the attack comes at its end. A script can also hit the dummies directly; see `hit` in [automation](automation.md).

The smooth block and the dummies are not part of the game. They come from a small plugin, `test/fixtures/plugins/test_playground`, that only the playground installs.

## Options

Start at a course:

```powershell
mise run playground -- -Course walls
```

Restore the original playground. This deletes your edits in it:

```powershell
mise run playground -- -Reset
```

Add `-Profile perf` for an optimized client. The options can be combined.

The playground keeps your edits between runs. When its courses have changed since it was built, the command says so in the terminal and opens it as it was. Use `-Reset` to get the new courses.

## Where it lives

The playground has its own data directory, `playground`, inside the normal game data directory. It has its own world, plugins and client settings. Normal worlds, saves and installed plugins are never opened or changed. The first run copies your client settings.

It is a development tool, so the packaged game does not include it.

## Add a course

1. Write a module with a `course/0` function in `apps/wyram_engine/playground/courses/`.
2. Add it to the end of `@courses` in `apps/wyram_engine/playground/playground.ex`. Courses before it keep their place.
3. Add a row to the table above and a route in `scripts/test-playground-moves.exs`.

A course is plain data in its own coordinates:

```elixir
defmodule Wyram.Playground.Courses.Pit do
  @moduledoc "A pit with a wooden floor."
  alias Wyram.Playground.Course

  def course do
    %Course{
      id: "pit",
      starts: [{"edge", {2.5, 0.0, 3.5}}],
      boxes: [
        {0..4, -4..-1, -5..-1, :air},
        {0..4, -5..-5, -5..-1, "wyram:wood"}
      ]
    }
  end
end
```

- The top of the ground is `y = 0`. The character looks along `-Z`, and `X` runs to its right.
- A box is three ranges of cells and a block name. `:air` digs into the ground. The last box wins where boxes overlap.
- A start is a name and a feet position. Play begins at the first one. The starts must be free places to stand; a test checks this for every course.
- `creatures` is optional and takes `{id, creature, feet, yaw}`, such as `{"dummy_light", "test_playground:light_dummy", {3.5, 0.0, -3.5}, :math.pi()}`. Give each its own ID.
- Keep courses between Y=-64 and Y=127.

Tests use the same course as terrain:

```elixir
course = Wyram.Playground.course("walls")
chunks = Wyram.Playground.Course.terrain(course)
collision = &Wyram.Engine.Native.sweep_bodies(chunks, &1)
body = State.new(%Body{}, [%Jump{}, %Walk{}], Wyram.Playground.Course.start(course, 3))
```

By default every block in these chunks is a solid block with the handle 1. Give `terrain/2` a function from a block name to a handle when blocks must differ, for example for liquids or slippery ground.
