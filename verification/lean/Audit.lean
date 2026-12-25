import Lean
import Packed
import Address
import Sums
import Limits
import Reach
import Rise
import Climb
import Trace
import Bounce
import Sweep
import Ray
import Swing
import Rope
import Shots
import Reel
import Hold
import Press
import Swim
import Runner
import Anchor

-- Register each claimed theorem here, including those in new modules.
open Lean in
run_cmd do
  for name in [``Packed.splitAxis, ``Packed.roundTrip, ``Packed.distinct,
               ``Address.address, ``Address.fromLocal,
               ``Limits.limit, ``Limits.integrate, ``Limits.redirect,
               ``Reach.ground_standing, ``Reach.ground_air, ``Reach.in_reach,
               ``Rise.takeoff, ``Rise.cut, ``Rise.leap, ``Rise.highest, ``Climb.lift, ``Climb.climb, ``Climb.ease,
               ``Trace.always, ``Trace.reach, ``Trace.reached,
               ``Bounce.boosted, ``Bounce.fall, ``Bounce.side, ``Bounce.ends,
               ``Sweep.sweepStaysOutside, ``Sweep.neverPasses, ``Sweep.everyCellIsLookedAt,
               ``Sweep.stoppedByABlock, ``Sweep.oneBlockDecides, ``Sweep.numbersFit,
               ``Sweep.roundingExists, ``Ray.firstBlock, ``Ray.timesGrow, ``Ray.roomIsEnough,
               ``Ray.anExample,
               ``Swing.flight, ``Swing.place, ``Swing.along, ``Swing.caught, ``Swing.around,
               ``Swing.atMost_le, ``Swing.step, ``Swing.pump, ``Swing.pumped,
               ``Swing.swinging, ``Swing.pumping, ``Swing.reel, ``Swing.lift, ``Swing.work,
               ``Swing.reeling, ``Reel.take, ``Reel.always, ``Reel.wind, ``Reel.stops, ``Reel.spun,
               ``Rope.pay, ``Rope.payExact, ``Rope.paidOutLe, ``Rope.energy,
               ``Rope.pressOnGround, ``Rope.pressOnRope, ``Rope.pump,
               ``Hold.distance, ``Hold.hold, ``Hold.arrive,
               ``Press.released, ``Press.pressed, ``Press.unchanged,
               ``Swim.push,
               ``Runner.strangers, ``Runner.failed, ``Runner.alone, ``Runner.act, ``Runner.visit,
               ``Runner.action, ``Runner.react, ``Runner.kept, ``Runner.arrives,
               ``Runner.stay,
               ``Anchor.attached, ``Anchor.flying,
               ``Shots.presses, ``Shots.once, ``Shots.taps, ``Shots.split, ``Shots.means,
               ``Shots.downThrowsNothing, ``Shots.tapThrows, ``Shots.goesUp, ``Shots.staysDown] do
    let .thmInfo _ ← getConstInfo name | throwError "{name} is not a theorem"
    let deps ← collectAxioms name
    for dep in deps do
      unless [``propext, ``Quot.sound, ``Classical.choice].contains dep do
        throwError "{name} depends on unapproved axiom {dep}"
    logInfo m!"{name} checked with axioms {deps}"
