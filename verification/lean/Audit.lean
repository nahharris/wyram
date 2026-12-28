import Lean
import Packed
import Address
import ChunkData
import Noise
import Columns
import Runs
import Hollow
import Near
import Air
import Groups
import Region
import Weather
import Sums
import Limits
import Reach
import Rise
import Climb
import Trace
import Bounce
import Sweep
import Ray
import Sight
import Swing
import Rope
import Shots
import Reel
import Hold
import Press
import Swim
import Runner
import Hits
import Strikes
import Flights
import Loads
import Blocks
import Archers
import Harm
import Moves
import Anchor
import Liquid
import Submerged
import Halls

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
               ``Structure.every_choice, ``Structure.signed_word, ``Structure.fallback,
               ``Structure.record_boundary, ``Structure.packed_choices,
               ``Crownbacks.same_sites, ``Crownbacks.thirds, ``Crownbacks.surviving_form,
               ``Hollow.land, ``Hollow.shaft_height, ``Hollow.upright, ``Hollow.shaft, ``Hollow.body,
               ``Hollow.gate, ``Hollow.headroom, ``Hollow.taper, ``Hollow.opening, ``Hollow.fifths,
               ``Wear.cut, ``Wear.hit_mono, ``Wear.wider, ``Wear.readers,
               ``Wear.zero_exact, ``Wear.only_loses, ``Wear.tile_keeps_solid,
               ``Wear.outer_loses_more, ``Wear.layers_keep_order,
               ``Wear.same_end, ``Wear.break_takes_the_end,
               ``Wear.layers_keep_solid, ``Wear.layered_tile_keeps_solid,
               ``Wear.shown_has_no_open_side,
               ``Near.box, ``Near.loaded, ``Near.ball, ``Near.rings, ``Near.oneFewest, ``Near.most,
               ``Near.keepBound, ``Near.keepAfterMove, ``Near.keepCurrent,
               ``Groups.rockBetween, ``Groups.chasmsStayClear, ``Groups.placesExist,
               ``Halls.within, ``Halls.walls, ``Halls.turned, ``Halls.island_holds,
               ``Sight.across, ``Sight.Rooms.found, ``Sight.Search.finds, ``Sight.firstBlockIsDrawn,
               ``Sight.anExample,
               ``Liquid.stillMeans, ``Liquid.stays, ``Liquid.quiet, ``Liquid.waterStays,
               ``Liquid.noSource,
               ``Submerged.takenOut, ``Submerged.stands, ``Submerged.givesBack,
               ``Submerged.wholePlace, ``Submerged.twice, ``Submerged.noSpring,
               ``Submerged.mayWrite, ``Submerged.flowTakesNone, ``Submerged.restsStay,
               ``Submerged.sameFlow, ``Submerged.givesTheSame, ``Submerged.noSpringEver,
               ``Submerged.tablesExist,
               ``Weather.rain_needs_clouds, ``Weather.clouded_amounts,
               ``Weather.clouded_never_jumps, ``Weather.above, ``Weather.above_never_jumps,
               ``Weather.mix_keeps_order, ``Weather.change_amounts,
               ``Weather.change_never_jumps,
               ``Limits.limit, ``Limits.integrate, ``Limits.redirect,
               ``Reach.ground_standing, ``Reach.ground_air, ``Reach.in_reach,
               ``Rise.takeoff, ``Rise.cut, ``Rise.leap, ``Rise.highest, ``Climb.lift, ``Climb.climb, ``Climb.ease,
               ``Trace.always, ``Trace.reach, ``Trace.reached,
               ``Bounce.boosted, ``Bounce.fall, ``Bounce.side, ``Bounce.ends,
               ``Sweep.sweepStaysOutside, ``Sweep.neverPasses, ``Sweep.everyCellIsLookedAt, ``Sweep.containingCell,
               ``Sweep.stoppedByABlock, ``Sweep.oneBlockDecides, ``Sweep.numbersFit,
               ``Sweep.roundingExists, ``Ray.firstBlock, ``Ray.firstBox, ``Ray.timesGrow, ``Ray.roomIsEnough,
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
               ``Hits.every, ``Hits.less, ``Hits.weaker, ``Hits.lower, ``Hits.still, ``Hits.pushed,
               ``Strikes.gain, ``Strikes.strength, ``Strikes.drawn, ``Strikes.within_arc,
               ``Strikes.open, ``Strikes.rest, ``Strikes.close, ``Strikes.closes, ``Strikes.down,
               ``Harm.harm, ``Harm.left,
               ``Flights.force, ``Flights.rubbed, ``Flights.leaving, ``Flights.grown, ``Flights.survives,
               ``Loads.next, ``Loads.waits, ``Archers.next,
               ``Blocks.knocked, ``Blocks.next, ``Blocks.opens, ``Blocks.up, ``Blocks.left, ``Blocks.covered, ``Blocks.unknown,
               ``Moves.which, ``Moves.always, ``Moves.places, ``Moves.first, ``Moves.each,
               ``Runner.strangers, ``Runner.failed, ``Runner.alone, ``Runner.act, ``Runner.visit,
               ``Runner.action, ``Runner.react, ``Runner.kept, ``Runner.arrives,
               ``Runner.stay,
               ``Anchor.attached, ``Anchor.release, ``Anchor.tip, ``Anchor.flying,
               ``Shots.presses, ``Shots.fresh, ``Shots.once, ``Shots.taps, ``Shots.split, ``Shots.means,
               ``Shots.downKeeps, ``Shots.tapLetsGo, ``Shots.goesUp, ``Shots.staysDown,
               ``Air.shares_add_up, ``Air.weights_add_up, ``Air.parts_add_up, ``Air.adds_up,
               ``Air.some_realms] do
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
    args := #["-r", src ++ "block/ref.ex", "-r", src ++ "block/submerged.ex",
              "-r", src ++ "world_gen/schema.ex",
              "-r", src ++ "world_gen/hall.ex",
              "-r", src ++ "world_gen/part.ex", "-r", src ++ "world_gen/structure.ex",
              "-e", "ExUnit.start()", "-r", api ++ "test/structure_compaction_test.exs",
              "-r", "crownbacks_test.exs", "-r", "../../plugins/wyram/lib/giant_trees.ex",
              "-r", "../../scripts/test-hollow-forms.exs", "-r", "giant_trees_test.exs"] }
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
    args := #["-r", api ++ "block/ref.ex", "-r", api ++ "block/submerged.ex",
              "-r", api ++ "world_gen/schema.ex",
              "-r", api ++ "world_gen/hall.ex",
              "-r", api ++ "world_gen/part.ex", "-r", api ++ "world_gen/structure.ex",
              "-r", plugin ++ "stone_trunks/pieces.ex", "-r", plugin ++ "stone_trunks/grove.ex",
              "-r", plugin ++ "stone_trunks.ex", "../../scripts/test-stone-trunk-breaks.exs"] }
  if result.exitCode != 0 then
    throwError "Stone trunk breaks failed: {result.stdout}{result.stderr}"
  logInfo m!"Stone trunk breaks against Elixir: {result.stdout}"
