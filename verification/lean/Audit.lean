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
import Rope
import Press
import Swim
import Runner

-- Register each claimed theorem here, including those in new modules.
open Lean in
run_cmd do
  for name in [``Packed.splitAxis, ``Packed.roundTrip, ``Packed.distinct,
               ``Address.address, ``Address.fromLocal,
               ``Limits.limit, ``Limits.integrate, ``Limits.redirect,
               ``Reach.ground_standing, ``Reach.ground_air, ``Reach.in_reach,
               ``Rise.leap, ``Rise.highest, ``Climb.lift, ``Climb.climb, ``Climb.ease, ``Trace.always, ``Trace.reach, ``Trace.reached,
               ``Bounce.boosted, ``Bounce.fall, ``Bounce.side, ``Bounce.ends,
               ``Rope.distance, ``Rope.hold, ``Rope.arrive,
               ``Press.released, ``Press.pressed, ``Press.unchanged,
               ``Swim.push,
               ``Runner.strangers, ``Runner.failed, ``Runner.alone, ``Runner.act, ``Runner.visit,
               ``Runner.action, ``Runner.react, ``Runner.stay] do
    let .thmInfo _ ← getConstInfo name | throwError "{name} is not a theorem"
    let deps ← collectAxioms name
    for dep in deps do
      unless [``propext, ``Quot.sound, ``Classical.choice].contains dep do
        throwError "{name} depends on unapproved axiom {dep}"
    logInfo m!"{name} checked with axioms {deps}"
