import Lean
import Packed
import Address
import Sweep
import Ray

-- Register each claimed theorem here, including those in new modules.
open Lean in
run_cmd do
  for name in [``Packed.splitAxis, ``Packed.roundTrip, ``Packed.distinct,
               ``Address.address, ``Address.fromLocal,
               ``Sweep.sweepStaysOutside, ``Sweep.neverPasses, ``Sweep.everyCellIsLookedAt,
               ``Sweep.stoppedByABlock, ``Sweep.oneBlockDecides, ``Sweep.numbersFit,
               ``Sweep.roundingExists, ``Ray.firstBlock, ``Ray.timesGrow, ``Ray.roomIsEnough,
               ``Ray.anExample] do
    let .thmInfo _ ← getConstInfo name | throwError "{name} is not a theorem"
    let deps ← collectAxioms name
    for dep in deps do
      unless [``propext, ``Quot.sound, ``Classical.choice].contains dep do
        throwError "{name} depends on unapproved axiom {dep}"
    logInfo m!"{name} checked with axioms {deps}"
