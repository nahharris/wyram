import Lean
import Packed
import Address
import ChunkData
import Noise
import Columns
import Runs
import Near
import Groups
import Region

-- Register each claimed theorem here, including those in new modules.
open Lean in
run_cmd do
  for name in [``Packed.splitAxis, ``Packed.roundTrip, ``Packed.distinct,
               ``Address.address, ``Address.fromLocal,
               ``Region.keep,
               ``ChunkData.fullStays, ``ChunkData.singleFills, ``ChunkData.othersFail,
               ``Noise.roundingExists, ``Noise.limits_hold,
               ``Columns.all_count, ``Columns.step_exists,
               ``Runs.change_is_visited, ``Runs.cover_is_visited, ``Runs.borders_are_visited,
               ``Near.box, ``Near.loaded, ``Near.ball, ``Near.rings, ``Near.oneFewest,
               ``Near.keepBound, ``Near.keepAfterMove, ``Near.keepCurrent,
               ``Groups.rockBetween, ``Groups.chasmsStayClear, ``Groups.placesExist] do
    let .thmInfo _ ← getConstInfo name | throwError "{name} is not a theorem"
    let deps ← collectAxioms name
    for dep in deps do
      unless [``propext, ``Quot.sound, ``Classical.choice].contains dep do
        throwError "{name} depends on unapproved axiom {dep}"
    logInfo m!"{name} checked with axioms {deps}"
