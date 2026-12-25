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
               ``Structure.every_choice,
               ``Wear.cut, ``Wear.hit_mono, ``Wear.wider, ``Wear.readers,
               ``Wear.zero_exact, ``Wear.only_loses, ``Wear.tile_keeps_solid,
               ``Wear.outer_loses_more, ``Wear.layers_keep_order,
               ``Wear.same_end, ``Wear.break_takes_the_end,
               ``Wear.layers_keep_solid, ``Wear.layered_tile_keeps_solid,
               ``Wear.shown_has_no_open_side,
               ``Near.box, ``Near.loaded, ``Near.ball, ``Near.rings, ``Near.oneFewest,
               ``Near.keepBound, ``Near.keepAfterMove, ``Near.keepCurrent,
               ``Groups.rockBetween, ``Groups.chasmsStayClear, ``Groups.placesExist] do
    let .thmInfo _ ← getConstInfo name | throwError "{name} is not a theorem"
    let deps ← collectAxioms name
    for dep in deps do
      unless [``propext, ``Quot.sound, ``Classical.choice].contains dep do
        throwError "{name} depends on unapproved axiom {dep}"
    logInfo m!"{name} checked with axioms {deps}"

-- The model of neighboring runs is separate from Elixir's Enum.chunk_by.
-- Exercise the real builder and decoder here as well as in the Windows suite.
open Lean in
run_cmd do
  let api := "../../apps/wyram_plugin_api/"
  let src := api ++ "lib/wyram/"
  let result ← IO.Process.output {
    cmd := "elixir"
    args := #["-r", src ++ "block/ref.ex", "-r", src ++ "world_gen/schema.ex",
              "-r", src ++ "world_gen/part.ex", "-r", src ++ "world_gen/structure.ex",
              "-e", "ExUnit.start()", "-r", api ++ "test/structure_compaction_test.exs"] }
  if result.exitCode != 0 then
    throwError "Structure compaction failed: {result.stdout}{result.stderr}"
  logInfo m!"Structure compaction against Elixir: {result.stdout}"

-- The rules for breaks and layers in Runs.lean are about any numbers. Put the
-- numbers of every standing stone trunk into them, from the real builder of
-- the game plugin. The Windows suite runs the same file.
open Lean in
run_cmd do
  let api := "../../apps/wyram_plugin_api/lib/wyram/"
  let plugin := "../../plugins/wyram/lib/"
  let result ← IO.Process.output {
    cmd := "elixir"
    args := #["-r", api ++ "block/ref.ex", "-r", api ++ "world_gen/schema.ex",
              "-r", api ++ "world_gen/part.ex", "-r", api ++ "world_gen/structure.ex",
              "-r", plugin ++ "stone_trunks/pieces.ex", "-r", plugin ++ "stone_trunks/grove.ex",
              "-r", plugin ++ "stone_trunks.ex", "../../scripts/test-stone-trunk-breaks.exs"] }
  if result.exitCode != 0 then
    throwError "Stone trunk breaks failed: {result.stdout}{result.stderr}"
  logInfo m!"Stone trunk breaks against Elixir: {result.stdout}"
