import Lean
import Packed
import Address
import Sweep
import Ray
import Swing
import Rope
import Shots

-- Register each claimed theorem here, including those in new modules.
open Lean in
run_cmd do
  for name in [``Packed.splitAxis, ``Packed.roundTrip, ``Packed.distinct,
               ``Address.address, ``Address.fromLocal,
               ``Sweep.sweepStaysOutside, ``Sweep.neverPasses, ``Sweep.everyCellIsLookedAt,
               ``Sweep.stoppedByABlock, ``Sweep.oneBlockDecides, ``Sweep.numbersFit,
               ``Sweep.roundingExists, ``Ray.firstBlock, ``Ray.timesGrow, ``Ray.roomIsEnough,
               ``Ray.anExample,
               ``Swing.flight, ``Swing.place, ``Swing.along, ``Swing.caught, ``Swing.around,
               ``Swing.atMost_le, ``Swing.step, ``Swing.pump, ``Swing.pumped,
               ``Swing.swinging, ``Swing.pumping,
               ``Rope.pay, ``Rope.payExact, ``Rope.paidOutLe, ``Rope.energy,
               ``Rope.pressOnGround, ``Rope.pressOnRope, ``Rope.pump,
               ``Shots.presses, ``Shots.once, ``Shots.shoots, ``Shots.split, ``Shots.found,
               ``Shots.nothing, ``Shots.holding, ``Shots.firstShot] do
    let .thmInfo _ ← getConstInfo name | throwError "{name} is not a theorem"
    let deps ← collectAxioms name
    for dep in deps do
      unless [``propext, ``Quot.sound, ``Classical.choice].contains dep do
        throwError "{name} depends on unapproved axiom {dep}"
    logInfo m!"{name} checked with axioms {deps}"
