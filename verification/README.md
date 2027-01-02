# Proving a Wyram change

Start with a claim a player would care about. For example, an old mesh must
never replace a newer edit. State what counts as an edit, what the renderer
can observe, and the exact moment it accepts work. That is the boundary to
verify.

## Run formal checks on GitHub

Use GitHub-hosted runners for every proof and model check, including
experiments and deliberate failures. The [CI workflow](../.github/workflows/ci.yml)
runs the `verification` job on PRs and pushes to `main`. The separate
[Proofs workflow](../.github/workflows/proofs.yml) checks commits pushed to
`proofs/**` without requiring a PR. Both use the [same matrix](../.github/workflows/verification-parts.yml).
One runner checks Lean, Lynx and TLC. Five split the Kani harnesses of the
core and one takes those of the client.
Each runs `bash verification/verify.sh <part>` on Ubuntu. Without a part the
script runs every check. Do not run it or individual proof
tools locally, including in WSL.

The [runner script](verify.sh) downloads checksum-pinned Lean 4.36.0,
Elixir 1.20.4, OTP 29.1.1 and TLC 1.7.4. It builds Lynx 0.4.0 and installs
the locked Kani 0.69.0 launcher. The action caches the Lynx build and
translates fresh game code on each run.

### What CI skips

[checks.toml](../.github/ci/checks.toml) lists the files that each check reads.
The `plan` job of both workflows looks for a run on any branch of this
repository where the same files passed the same check. If there is one, the check
is skipped and the summary of `plan` links that run. The files are the same, so
the linked run is the evidence for the current revision too. GitHub keeps
a result for 90 days.

Three proof checks are skipped or run as a whole: `logic` (Lean, Lynx and TLC),
`kani-core` and `kani-client`.

When a check starts to read another file, add it to the list. Each job checks
out only its listed files, so a forgotten one usually fails as missing. A search
over a folder can miss files without failing. List such a folder whole. A file on
no list counts for every check, which is safe but slow. Put it under `unread`
only if no check reads it.

Everything runs again each night if main has changed, and whenever CI
is started by hand. A check that fails there loses its earlier passes.

### Kani placement and timings

Each Kani runner lists the compiled harnesses and compares their count with the
declarations in the files that it checked out. The six memory-intensive harnesses named in
[`large`](verify.sh) run one after another on two runners, so each has the whole
machine for itself. The `memory` part was added after three
runners had shut down seconds after `bends_and_blades_share_a_face_and_stay_in_the_square`
started beside it ([one of them](https://github.com/nahharris/wyram/actions/runs/52003219272/job/160788126297)).
The logs show no reason, and too little memory is the likely one. The `realms` part
followed when a runner shut down 45 seconds after `every_realm_leaves_the_others` started
beside it ([the job](https://github.com/nahharris/wyram/actions/runs/52167509893/job/161314594616)).

The client's harnesses stay together on one runner. For the rest, the runner reads
[estimated milliseconds](kani-times.tsv) from the checked-out commit. It
assigns the longest remaining harness to the lightest shard. Ties go to the
first full name in byte order and the lower shard number.

Within a timed shard the same rule divides work between workers 0 and 1.
[Kani 0.69.0 sorts by source location](https://github.com/model-checking/kani/blob/kani-0.69.0/kani-driver/src/harness_runner.rs#L124-L149)
before dispatch, so changing the order of `--harness` flags cannot control
which worker gets a slow proof. Each worker runs its own `cargo kani -j 1`
on the same runner. Worker 0 can reuse the inventory build. Worker 1 builds
separately because Kani modifies its binaries in place. This costs another
build and an idle worker cannot take work from its sibling if estimates drift.

A new name gets 13 seconds, the rounded median of the 174 ordinary harnesses
in [CI run 254](https://github.com/nahharris/wyram/actions/runs/51777914912).
That run had two 35-harness jobs lasting 25m30s and 12m32s. The scheduler
ignores obsolete names. If the snapshot is missing, contains a malformed row
or lists a name twice, equal weights restore round robin.
An ordinary shard with no matching timings or just one harness keeps a
single `cargo kani -j 2` invocation.
Retrying a job uses the same snapshot, even after another run has finished.

Each invocation checks the executed names, success count and cover properties.
Both workers must succeed and their combined names must match the shard
assignment before the runner writes its single report. The audit
checks the run ID, commit and part of each report, reconstructs the assignments
and compares the combined results with the shared inventory including duplicates. Earlier
successful parts of the same run stay valid on a partial retry.

To refresh estimates, open **Kani verification times** in the `verification`
summary of a complete run. Others leave out the checks that they skipped. Copy
the first block, including the run link, into [kani-times.tsv](kani-times.tsv).
Review outliers, additions and removals before committing. Keep one full name,
a tab and a positive integer in milliseconds per row. Lines starting with `#`
record the source. Each
`proof-*` Kani artifact also has a `timings.tsv` to compare with its `ran`
file. The runner and CI reporter use the [same parser](../scripts/kani_timings.py)
to pair harnesses and verification times on each worker. Missing timings
produce a warning and leave the proof checks intact. Timings exclude
setup and compilation. The summary reports setup and
inventory separately from shard wall time, which includes compilation and
counts overlapping work only once. The live log labels workers with
`Thread 0:` and `Thread 1:` for the [CI reporter](../scripts/ci-report.py).

To check worker balance, compare the two workers' estimated loads and their
last verification timestamps in each ordinary job. In
[CI 260, kani-3](https://github.com/nahharris/wyram/actions/runs/51792397202/job/160116577922),
`a_ramp_stays_close_to_its_middle` started last and took 608 seconds. The
other worker finished 9m01s earlier despite nearly equal shard estimates.
For the same inventory and timing snapshot, check that each worker runs
its assigned names exactly once, the shard still reports the same 34 names,
and the audit and timing summary both account for all 178. Compare elapsed
time and runner-minutes across hosted runs before claiming a speedup.

### Before a pull request

For feedback before a PR, commit the candidate and pick an unused branch
name for your work. For example, to check the current commit, run

```sh
git push origin HEAD:refs/heads/proofs/my-change
```

Find **Proofs** in GitHub Actions and match the branch and commit SHA.
Inspect the job log and save the run URL. A newer push to the same branch
can cancel an earlier run. A cancelled or unavailable check leaves the
claim open.

To try only a few proofs, end the message of the pushed commit with a line like

```text
Proofs: caverns, every_realm_leaves_the_others
```

One job then runs the harnesses with one of these words in their full names,
and `logic` stands for Lean, Lynx and TLC. A word that matches no harness fails.
CI never reuses such a run.

For a mutation, commit the break on a disposable branch and name the proof
that has to catch it. Push it to a
separate ref such as `proofs/my-change-broken` and confirm the intended
assertion fails. Keep the mutation off the feature branch. Rerun the clean
revision on GitHub, record both links, then delete only your scratch refs.

Run `mise run check` and `mise run test` locally on Windows before publishing.
Before shipping, confirm both `windows` and `verification` passed for the
latest PR revision. Both accept a check that the plan skipped because its files
had passed. A proof-only branch does not run the Windows tests.

Use the [project skill and coverage table](../.agents/skills/verify-wyram/SKILL.md)
to review drift. A green run covers the registered claims only. New work
needs an explicit proof impact assessment. Performance, graphics quality and
play feel still require benchmarks, captures or playtesting.

## Write a check

### Mathematical rules in Lean

Write the smallest executable definitions that express the public rule.
Quantify the inputs and state preconditions explicitly. Show the domain is
inhabited. Prefer a useful inverse or preserved invariant to repeating the
definition as its own expected value. For a transition system prove an initial
state, preservation by each legal transition, then induction on traces.

In [Packed](lean/Packed.lean) the signed split is unique for every integer.
For local coordinates, decoding the slot recovers the original triple.
Applying that inverse to two equal slots proves the triples equal. This
argument needs neither enumeration nor a trusted native evaluator.

In [Noise](lean/Noise.lean) the noise of world generation stays within the
limits that the generator works out for a box. `Noise.limits_hold` covers one
to five octaves, any random numbers from 0 to 1, any scale and any box. It
includes every rounding: a sample passes the limits by at most 2^-35. It
assumes that each floating point operation gives a nearest double, that
integers and `floor` are exact, and that lattice positions fit in 32 bits.
These definitions are written in Lean, so they could drift from the Rust code.
[A small program](noise/main.rs) built from the real `noise.rs` therefore
prints 2,000 samples and limits, and [NoiseCheck](lean/NoiseCheck.lean) runs
the Lean definitions on the same input and compares every bit. That is a
test, not a proof.

In [Sight](lean/Sight.lean) no chunk is left out that a straight line from the
eye can reach. The [search of the client](../native/crates/wyram_client/src/sight.rs)
goes from chunk to chunk through sides that are connected by blocks which hide
nothing. A line has any length, so Kani cannot follow it. Kani proves each step
[within a chunk](kani/passages.rs) and [between chunks](kani/sight.rs) on the
real files, for any state before it, and Lean joins the steps by induction.
The fields of `Rooms` and `Search` are those steps, so compare them with the
harnesses when either side changes.
The proof decided three things. The search joins all sides by which it enters
a chunk, because the first one alone misses ways. It ignores where the camera
looks. It leaves nothing out while any block around the eye hides others, since
the picture begins a little before the eye and could begin inside that block.

Add the theorem to [Audit](lean/Audit.lean). For a separate module compile
it to the runner's scratch directory before its importers and import it in
the audit. The kernel must accept every proof with warnings treated as
errors. The audit checks the transitive axioms of registered theorems against
`propext`, `Quot.sound` and `Classical.choice`. No holes, custom axioms,
native decision shortcuts or suppressed checks. Review the statement itself
for circular hypotheses, hidden assumptions and vacuous implications.

### Elixir implementations in Lynx

[The isolated Mix project](lynx/mix.exs) keeps proof tooling out of the
game. [The translator](lynx/translate.exs) requires `MIX_ENV=prod` so that
ability and region macros expand exactly as in the release. It preserves
debug information in a fresh output directory. Lynx starts at private
functions such as `address/1` in World and follows their calls into
Elixir's Integer module. It requires no public wrapper or running world.
Lean checks the
generated definitions and [the address proof](lean/Address.lean) together.

For every integer triple, `Address.address` proves the function returns
the floor quotients and nonnegative remainders in X, Y, Z order.
`Address.fromLocal` uses `Packed.splitAxis` to prove that constructing
a position from any chunk and three offsets in 0 through 15 recovers
that exact address. For example, X = -1 belongs to chunk -1 at offset 15.
Truncation towards zero would send it to chunk 0.

[The chunk data proofs](lean/ChunkData.lean) are about the translated
`Wyram.Engine.ChunkData.full/1`. Full data stays as it is, two bytes fill all
4,096 places with their block, and anything else raises an error, including
data that ends within a byte. The translation leaves out how the text of that
error is built. Such cutoffs are listed in the translator; use them only for
code that cannot change a result.

[Near](lean/Near.lean) proves which chunks the engine loads and how many rings
it shows. `Near.InBall` and `Near.Fewest` are the written rules. The engine
follows them for every integer, and the [harnesses](kani/src/near.rs) check the
real client files against the same rules. `Near.most` and
`the_highest_ring_fits_the_view` check the highest of five rings within 352
chunks for radii 2 through 44. The loaded radius still stops at 11.
That both state the same rules
is a review obligation. `Near.Listed` stands for the loops in
`ChunkStream.keys/4`, which are not translated. A test compares the finished
list with the rule for each radius. Functions that Lynx should translate take
and return plain numbers: a `Range` brings along Elixir's code for printing.

`Near.keepBound` checks the translated `ChunkStream.keep?/4` against the squared
distance to the new center. `Near.keepAfterMove` proves that moving up to two
chunks along one axis keeps every chunk of the old ball. `Near.keepCurrent`
covers the current ball. The engine tests cover which previously sent chunks
receive edits, which requests are skipped and when chunks are dropped.

[Weather](lean/Weather.lean) is about the translated `clouded/1`, `above/2` and
`sum/3` of `Wyram.Engine.Weather`, with 64-bit floats and their rounding. There is
never more rain or lightning than rain clouds, amounts lie between 0 and 1, and a
small change of what goes in makes a small change of what comes out. Lynx proves
how products and quotients round, but says nothing about `+` and `-`. The theorems
that need this name `SumsRound` as a condition: sums round to the nearest float,
as IEEE 754 demands. A check on 1,600 pairs of floats supports it, but proves nothing.
All theorems speak of calls that return, and of amounts that are floats. `blend/1`
calls `sum/3` once for each amount. That step and `at/3` around it are only tested.

[Liquid](lean/Liquid.lean) is about the translated `LiquidFlow.next/4` and
`still?/2`. `Liquid.stillMeans` says what `still?/2` asks of a block: it is not
air, and the table of liquids does not know it. `Liquid.stays` proves that the
rule leaves such a block as it is, for any table and whatever lies around it.
`Liquid.quiet` proves that the rule makes no block where the table knows neither
the block above nor a block beside: the cell keeps its block or becomes air.
The world in that file is written in Lean. `Liquid.waterStays` takes any number
of steps in any order, each with a neighbourhood read at any time, and
`Liquid.noSource` one round of the simulation. That `LiquidSimulation.advance`
and the conditional write of the region act like these steps is a review
obligation. The rule uses plain recursion and `Map.get/2`, so the translation
holds no code of `Enum` or `Access`.

[Submerged](lean/Submerged.lean) is about blocks that stand in a liquid. It covers
the translated `Submerged.put/3`, `LiquidFlow.may_write?/3` and `next/4`.
`Registry` names what the proofs assume about the table of liquids. Air is no
liquid. A state at level 0 is of one kind with its source, and only the source says
which blocks can stand in it. Nothing is assumed about the states that flow, so
every level and the falling state are covered. `Submerged.tablesExist` shows that
such a table exists. `submerged_test.exs` checks that the registry builds one.

- Edits: `givesBack` puts a thin block into a source and takes it out again.
  `twice` takes out what any place holds, two times. `wholePlace` covers places
  without still liquid. `noSpring` says where still liquid can come from.
- Flow: `mayWrite` says when the region lets a step write, and `flowTakesNone`
  that no such step takes or makes a source or a block in one. `givesTheSame`
  compares two worlds, one with thin blocks taken out of their sources. The rule
  gives the same in both.
- Both: `noSpringEver` takes any edits and any steps of the flow in any order.

Extend the translation roots. [The runner](verify.sh) compiles the generated
modules and every file in [lean](lean/) in the order of their imports. Register
the new theorem in the audit. Keep OTP and Elixir aligned with the game when updating the pinned
downloads. Inspect regenerated definitions on upgrades. The proof depends
on the compiler's debug information, Lynx's translation and its model of
Erlang operations. Routing, native calls and real I/O need their own checks.
If translation fails, report the unsupported operation and the open claim.

#### Floats

Wyram moves creatures with floats, and Lean's model of Erlang computes them
exactly, bit by bit. [Sums](lean/Sums.lean) proves that each operation rounds
the exact result to the nearest float. [Numbers](lean/Numbers.lean) turns this
into facts about exact fractions: `Num term x` says that a term stands for
the number `x`, and `Near x v` that `v` is `x` after one rounding. So the
theorems about movement are about the floats of the game, not about ideal
numbers. Rounding shows up as a visible tolerance, `slack`, of 1/2^26 blocks
or blocks per second. Preconditions such as `Sane` say how large the numbers
may be. Lean's kernel can't open a function whose body holds a float unless
the proof is in a file that begins with `module`.

#### Movement

The proofs about single functions name the function in their statement.
[Limits](lean/Limits.lean) covers `Motion.limit/2`, `integrate/3` and
`redirect/7`. [Reach](lean/Reach.lean), [Rise](lean/Rise.lean) and
[Climb](lean/Climb.lean) cover the ground that the reach counts from, the edge
that hands may take, and the speeds upward of a leap, a scramble and a climb.
[Trace](lean/Trace.lean) puts them together. Each kind of its steps has just
the bounds that those theorems give, and induction over any sequence of steps
gives the promise about the reach, as long as a jump is no higher than the
reach. The player jumps 1.6 blocks and reaches 4. That a step of the engine is one of these
steps is argued and tested, not proved. The
[promises test](../apps/wyram_engine/test/character_promises_test.exs) lets
creatures play at random with all abilities to check it.

[Runner](lean/Runner.lean) holds for abilities that do anything at all, since
the dispatcher that calls them is arbitrary. During an action only its owner
is asked to move the creature. Guards still look at where a step ends, and may
ask for another end. That is what they are for. The translator cuts off sine,
cosine, `exp`, logging and the text of errors. A call to one of these has no
result in Lean, so a theorem of the form "if it returns, then" says nothing
about what comes after it.

[The rope proof](lean/Rope.lean) starts at the small decisions of `Wyram.Ability.Rope`
and `Wyram.Ability.Hook`. `Rope.pay` covers every float with its rounding.
`Rope.energy` and `Rope.pump` use whole numbers, where only the root and
the quotient of `pump/3` round. [Swing](lean/Swing.lean) states the geometry of a
swing in exact numbers, with every square root given by its square. It is a
model, not the code. Two things tie it to the game. The names follow the
functions, and [the swing test](../apps/wyram_engine/test/character_swing_test.exs)
measures length and energy after each step of real swings against a stated
tolerance. `Swing.swinging` and `Swing.pumping` say what an error of that size
in each step can add up to.

[Reel](lean/Reel.lean) covers `take/3`, `wind/4` and `spun/4`, which decide how a rope
is reeled in, on the floats of the game. A reel slows down by at most twice its
acceleration, unless the creature comes closer to the hook by itself. The rope
then stops sooner, as it must not get shorter than `least`. A reel does work, so a swing gains
energy. `Swing.work` and `Swing.reeling` bound it: apart from the lift, all the
reeling together never brings a creature above the energy of `spin` on its
longest rope, unless it had more before.

[Hold](lean/Hold.lean) is about `Hook.arrive/1`, the last word on where a step on the
rope ends, whatever moved the creature. It covers the floats of the game. A
rope that isn't tight leaves the end of the step alone. [Anchor](lean/Anchor.lean) says
when a hook holds on: only while its block is there and still the same.

### Real Rust behavior in Kani

Add proof harnesses to the files in [kani](kani/). The verification crate
there builds the production `wyram_core` itself. A production module includes
its harnesses with `#[cfg(kani)] #[path = "..."] mod proofs;`, so they reach
private functions, and no other build sees them. Start with arbitrary inputs. Assert
the error contract as well as success. Explain each assumption, numeric
width, loop bound and reachable branch. Check unwinding and arithmetic.
The packed harness uses the same independent inverse as Lean. Kani checks
the Rust function directly, while correspondence of the two specifications
is a review obligation. Keep the verification lockfile aligned with the
native dependencies used by the harness.

The client is a program without a library. [A second target](kani/src/main.rs)
of the crate includes its small modules by path, so the proofs run on the files
of the game. Only the terrain of the client has a stand-in there. A module that is
included this way may name other modules only if the crate has them too.

Additions of 64-bit floats are hard for a solver when a position can be of
any size, and divisions are harder. Two things keep them within a few
seconds. Prove one step along one axis, and take the case where rounding is
worst: the outer half of the world, where neighboring floats lie the
furthest apart. [Sweep](lean/Sweep.lean) then covers every place and any
number of blocks. It assumes only what the standard for floats promises,
and one fact about `EPSILON` that Kani checks everywhere. Split a harness by
cases before you shorten its ranges. A harness that ends for lack of time or
memory has proved nothing.

#### Connecting blocks

[The shape checks](kani/src/connecting.rs) choose any width from 1 to 7,
all six answers independently and any sixteenth cube. The two cuts per
axis form 27 pieces with constant membership within each piece. The neighbor
check classifies coordinates independently of the lookup order. It uses
one arbitrary matching handle and any six optional handles. Missing data
must prevent a result. The shape is recomputed on each immutable snapshot.

For fixed shapes the check uses no neighbors. With one nonzero handle
and each coordinate within 1,000,020 of the origin, it checks the spray
target, the ground cover target at 1/256 above the floor and all seven
layer heights. Only layers report a solid height. This check covers
shape decoding and bounds. The engine and mesh tests exercise walking,
hooks and the single ground cover face.

[Sweep](lean/Sweep.lean) uses inclusive runs of grid slots. A whole cell
is one block slot or sixteen sixteenth slots. A connecting box takes a
subinterval per axis. The model follows the candidate search in `sweep_by`
and the x, z, y fold in `move_body`. `containingCell` links overlap with an
inset interval to the enclosing whole cell that the search must visit.
[The span checks](kani/src/sweep.rs) keep the original integer path and
also exercise the actual floating-point operations on every pair of
sixteenth edges in a block, with positions in the outer half of the world.
The epsilon comparison covers every position through 2^20 on both grids.
The [packed tests](../native/crates/wyram_core/src/collision_tests.rs)
exercise the loop at all six faces for every width and mask.

[The ray checks](kani/box_ray.rs) ask whether any time in [0, 1] belongs
to all three slabs. A moving axis includes entry and excludes exit. On
a parallel axis the lower coordinate belongs to the box, the upper one to
the next interval, as in the grid walk. Crossing a corner at one instant
without entering is a miss for a partial box. The whole-cell walk may
visit a grazed cell when two crossings tie. [Ray](lean/Ray.lean) keeps
that distinction. Given a contact in the cell, reporting it after the
cell crossing skips no earlier interior of another qualifying cell.

Kani checks the first face and time for any non-NaN crossing times,
including infinities. The full division and position calculation is checked
for unit axial steps of either sign from sixteenth starts between -1 and 2
around a centered core. Arbitrary division and rounding of grazing lines
remain outside that proof. Regression tests include a nonzero crossing
rounded to zero. [Anchor](lean/Anchor.lean) checks the translated hook
decision when the cell stays but an arm retracts.

#### Submerged blocks

[The mesher checks](kani/src/submerged.rs) run `filling`, `visible` and `hidden`
of the client's own `chunk_mesh.rs`. Their catalog holds a liquid, a thin block,
that block in the liquid and one more block that may be anything. Only the colors
and the vertex type are stand-ins. A face towards the submerged place, and a face
of the liquid in it, must be the same as with the source alone. That `layers`
draws a block and its liquid with these functions, that faces are merged well and
that chunk borders fit is tested with 40 random mixes in
[the mesh tests](../native/crates/wyram_client/src/mesh_tests.rs).

#### Coverage and scheduling

What Kani can't hold, such as the queue of outgoing packets, has a test that
runs every case up to a stated size. The coverage table calls it a test.

The runner uses `cargo kani list` to find every harness. It checks the
count against proof attributes in tracked Rust files under `verification/kani`
so a missing module declaration fails the run. The entries of
`large` in [verify.sh](verify.sh) never share a machine with a running proof.
Update that list when renaming one of those harnesses. The script deals the
remaining names of the core across three runners, two workers per
runner. Each part checks its own log for the assigned names, zero failures
and no missed cover cases. The final `verification` job requires every part
to pass and checks that each compiled harness ran exactly once.

[The chunk harnesses](kani/chunks.rs) cover data sizes, edits and simple hills.
They also include the harnesses for distant terrain in `kani/src`.
[The world harnesses](kani/plain.rs) prove that a plain chunk holds what
computing each block gives. The decision has parts, so no proof has to
know about everything at once:

- `every_column_of_a_plain_chunk_counts` shows that all 256 columns are joined,
  `joined_columns_agree` what one such step keeps, and
  [Columns](lean/Columns.lean) by induction what follows: all columns have the
  same filling, and none reaches higher than the next part is told.
- `a_plain_chunk_holds_one_block_everywhere` takes any such column and any
  place in it. The block computed there is the block of the chunk.
- For banded rock, `rock_at_world_height_uses_the_last_declared_bed` compares
  the binary search with a scan of up to 32 ordered starts. A bed ends just
  below the next declaration, even if it repeats the material. Without a
  following declaration the world ceiling is the end.
  `plain_rock_agrees_with_every_layer` compares the real plain fill with
  the full lookup for any place in a chunk and up to six ordered starts.
  This includes chunks crossing the roof of the underworld.
  `a_plain_fill_cannot_erase_an_interior_bed` exercises a one-block bed
  between equal ends and a whole bed that fills a chunk.
- `no_cave_is_missed` and `no_rift_is_missed` cover the two kinds of carvers. If
  one cannot reach a box, it opens no place in it. `no_carver_is_forgotten`
  shows that all of up to four carvers are asked.

Noise is replaced by arbitrary numbers there. The only thing assumed about
them is `Noise.limits_hold`, with the same slack of 2^-35. The decision itself
allows 1e-9, which is more. `accepted_settings_are_in_range` shows that the
settings in these proofs leave out no world that the game accepts.

What rooms open in a column and what covers their rock are arbitrary there too: two
openings anywhere below the top of the ground, covers of any depth, and two blocks of
trails at any height. So a chunk beside a room, a chasm or a covered wall is plain only if
nothing changes in it. The large proof takes the answers of `opened` and `covered` from two small ones on the real
functions, `rock_away_from_openings_and_carvers_is_closed` and
`rock_away_from_caves_is_never_covered`. All at once ran out of memory.
The [tree harnesses](kani/trees.rs) check one path before anything else
can cover it. A vertical span contains all its heights. Two such spans share
a face when their columns are neighbors and their height intervals overlap.
Starting with the log, the checks follow every span to the tip.

- A root can take up to five steps. For each prospective landing, the ground,
  biome, exposure and sea can vary. The top through five below it must be
  closed, including the block below the deepest possible tip. Once a landing
  fails there are no more steps. A rise can extend the preceding span and a
  drop can extend the new one. Even a clipped tip must end below the top.
- A tree on an island asks about the island of each column instead of the land.
  `a_root_on_an_island_stays_above_its_underside_and_out_of_its_brooks` runs the real
  `Plot::landing`. The island must reach five blocks below its top, and the top must
  lie above the water of that island. A tip ends at most four blocks below the top,
  so a block of the island stays below every root. Every bed lies below the water,
  which the island harnesses show, so no root lies in one.
- For a branch, every hash can give any result. The check chooses any branch
  of a full-size plan, from height 10 to 64 and radius 4 to 16. The last
  block and the block above it must be inside that branch's own tuft.
- In [plain.rs](kani/plain.rs), the queries for a root and for a canopy
  may answer anything. The real growth rules still have to stay inside
  the tree's box and keep every other feature out of solid ground. A tree
  that could reach a rock chunk rules out the shortcut, even if the only
  change would be one buried tip. The tree may stand on land or on an island. Whatever
  a root answers, it changes only the ground of its own realm in that column.

These checks rely on the terrain queries to report the actual surface and
openings. They do not prove that every instance is found, that different
plans leave each other intact, or that a path survives later structures or
edits. The [forest tests](../native/crates/wyram_core/tests/worldgen_trees.rs)
walk connected wood and compare packed chunks with individual blocks.

[Kelp and coral](kani/kelp.rs) have a private tip. Only planting a foot,
rising or bending can produce a new tip. Each step checks one arbitrary
word of each 49-word mask, including every bit that must stay as it was.
The foot occupies the first cell above ground exactly when it has water.
A rise and a successful bend add a face neighbor. A failed bend leaves the
tip where it was. A blade can only grow beside the current stem at its
height. Later stems can cover a blade. They cannot erase a stem.

This gives an induction over any sequence of calls. Review that the two
callers copy only tips of the same plant and use the same bed throughout.
The solver need not follow the hash or unroll 64 heights. The winner check
uses arbitrary draw results for one ordered biome list. Only the first
successful entry of the same kind and spacing can claim that square.
The generator passes the same grid origin it adds to the anchor offset.
The offset is the margin plus a remainder less than spacing minus twice
the margin. The check includes every offset inside the square.
The [plain checks](kani/plain.rs) take even impossible masks when reading
outside a box and reject plain water where any ocean plant box intersects.
They assume that the generator found the instances.

[Distant water](kani/src/wet.rs) checks the extra word on a distant vertex
against the signed shift and low half used in `light.wgsl`. The real
descriptor decides whether there is clear liquid. An opaque liquid,
solid or air must yield zero even for the open sky sentinel. Check the
quarter-block scale in both files when either changes. World limits bound
the packed value to −16384 through 16384 quarters. The error is relative
to the f32 surface drawn by the mesh. The ordered keys and the rule that
extends a vertical run distinguish unequal words. The rest of the mesh
builder and the shader are exercised by tile and graphics tests.

The [cave harnesses](kani/caverns.rs) show the rest on the real `caverns.rs`:

- `what_is_kept_spares_the_lowest_layer_and_the_lid_near_the_sea` lets a part ask for
  anything. What `kept` leaves of it never touches the lowest layer, never reaches above
  the ground, and stays eight blocks below ground that is lower than three blocks above
  the sea. `a_part_opens_only_what_is_kept_and_no_other_shell` shows it for what a part opens
  beside three sealed heights, and `openings_hold_only_what_parts_open` that a column of
  three parts gets no other openings. All at once took more than six minutes and too much
  memory.
- `a_site_joins_only_cells_of_its_group` runs `Plan::add` with arbitrary cells and
  choices. Each part starts at the middle of its own cell, and a passage ends at a cell of
  the same group.
- Four harnesses bound how far each kind of part reaches. With that,
  [Groups](lean/Groups.lean) concludes that at least 30 blocks lie between two groups.
- A chasm is wider. `a_wide_way_down_is_open_to_the_sky` shows that it is open up to the
  ground wherever it is, `a_chasm_is_shallow_far_from_its_ramp` that its rim is at most
  a lid deep. `Groups.chasmsStayClear` needs a spacing of at least 175 blocks.
- `the_search_skips_only_open_places` connects openings with the distant tiles: the search
  for the ground agrees with the single blocks where rooms, floors and carvers meet.

[Sealed caverns](../docs/world-generation.md#sealed-caverns) have rock on every side:

- Three harnesses show that a height that belongs to a sealed cavern or its shell is open
  only if that very cavern opens it. `a_column_knows_every_shell` runs the real
  `Nearby::open`. `a_part_opens_only_what_is_kept_and_no_other_shell` shows that an opening
  meets no shell but that of its own part. `nothing_but_an_opening_opens_a_shell` lets carvers open anything
  and shows that they stop at shells. All at once had no result after more than ten minutes.
- `a_shell_surrounds_every_open_place_of_a_sealed_cavern` shows that the shell reaches four
  blocks above and below each open place and into the four columns beside it, and that the
  ground there is not lower. Together, no place beside the cavern is open. It takes from
  geometry that the distance to the middle changes by at most one from a column to the next.
- `the_search_skips_only_open_places` includes sealed heights, so distant tiles agree.

[Remains in the underworld](../docs/world-generation.md#halls) rest on rock, and a hall
opens around most of them. The [hall harnesses](kani/halls.rs) run the real `halls.rs`:

- `a_bed_keeps_and_opens_only_what_its_box_holds` builds a bed with the real `Bed::new`
  and asks the real `Bed::kept` and `Bed::opening` about any column. Below every part the
  bed keeps at least four blocks of rock, from below the lowest part up to the floor.
  Around a buried structure it keeps the rock up to four blocks above the highest part
  and opens nothing. A hall begins on the floor and ends below the roof. Nothing is kept
  or opened beside the box of the bed or above it. The structure is 16 blocks wide and
  not turned. Its heights are arbitrary, up to 2,048 blocks above and below the anchor.
  The same harness takes any box that holds the column. If the bed keeps or opens
  anything there and the box does not lie above the box of the bed, `Bed::touches` finds
  the bed. The box of a bed has no lower end for that: an opening that reaches into the
  kept rock ends on it, however deep it began.
- `an_opening_ends_on_the_rock_that_beds_keep` runs `ends_on` with the rock of three
  beds. What is left of an opening meets none of that rock, keeps its top and only loses
  places at its lower end. An opening that meets no kept rock stays as it is.
- `remains_rest_on_ground_that_nothing_opens` runs the real `lay`, `hall`, `ends_on` and
  `caverns::kept` on a column with one room, one sealed cavern and two beds. What the beds
  keep and what their halls ask for is arbitrary. Carvers may open anything. No place in
  the kept rock is open afterwards, the sealed cavern is still noted, and whatever is open
  lies in the room or in a hall that a bed asked for.
- `a_hall_opens_nothing_that_must_stay_closed` runs the real `hall` and `caverns::kept`
  beside three sealed caverns. What a hall opens lies within what its bed asked for, above
  the lowest layer, not above the ground, below the lid of low ground, below the roof, and
  outside every sealed cavern and its shell. `a_column_knows_every_shell` shows that the
  column knows every shell by then. So no hall joins a sealed cavern.
- `a_chunk_misses_nothing_that_a_bed_changes` runs `lay` on one column twice: with a bed
  that keeps and opens nothing above some height, and without it, in both orders beside
  another bed. Above that height the open places, the floors and the kept rock are the
  same. `rock_far_below_changes_no_opening_above_it` shows the same for one opening and
  three beds in any order.
- `the_box_of_a_bed_ends_within_its_reach` takes corners that lie anywhere within a
  distance of the middle of the anchor's block and rounds them as `Bed::new` does. The
  box ends within `blocks` of that distance, so `structures::beds` finds the anchor from
  every box that the bed touches.
- A hall can be higher than any cave: Wyram's highest have about 340 blocks. It opens
  nothing in a column where it meets a sealed cavern, so a chunk at one end of it must
  know a cavern at the other. `a_box_knows_every_shell_that_closes_a_place_in_it` runs the
  real `Nearby::new` and `Nearby::wants` for any box, cavern and opening. The height of the
  highest hall comes from the settings, and `a_bed_keeps_and_opens_only_what_its_box_holds`
  shows that no hall is higher. `no_room_opens_more_than_a_box_expects`,
  `no_passage_opens_more_than_a_box_expects` and `a_wide_way_down_is_open_to_the_sky` show
  that no other cave opens more than 96 blocks.
- `a_column_knows_every_bed` in the [cavern harnesses](kani/caverns.rs) shows that
  `Nearby::open_all` hands every bed to `lay`, also where no room is near. The harnesses
  for [plain chunks](kani/plain.rs) take a structure with any bed and three sealed heights.

The solver ran out of memory on `lay` with more beds, rooms and sealed caverns at once,
and on `Vec::retain_mut`. So `lay` is made of small steps with a plain loop, each step is
shown alone for more of them, and the whole for the small column.

A hall is no part of a group of rooms. It lies on the floor of a room and opens into it,
and its walls stand up to 48 blocks from its structure. Nothing keeps it out of the rooms,
passages or ramps of a second group, so a hall may join two groups. `Groups.rockBetween`
is about rooms, passages, ramps and chasms only.

Each population of structures [remembers what it found](kani/structures.rs) in 256 cells.
`a_remembered_cell_equals_a_fresh_search` runs the real `Memory::recall` with any two
cells and any earlier questions about both. The cells have any slots, the same one or not,
as the solver ran out of memory with 256 of them. That every cell has one of these, and
that they begin empty, is `a_new_memory_has_256_slots_and_knows_nothing`. A question about
the other cell may fall into the search, as one from another thread could. The answer is
the right one. Afterwards each slot holds nothing or the right answer for the cell that it
names, so the next question starts from the same place. This gives an induction over any
number of questions and cells. Review that a search depends on nothing but the cell and the
generator, which never changes.

[Halls](lean/Halls.lean) has the numbers that the solver behind Kani finds too hard.
`within` shows that a part lies within the reach of its structure along each axis at any
size. `walls` shows that the walls of a hall around one end lie within those of a hall
around all of it. `turned` shows that a corner lies at most 1.415 times as far from the
anchor after any turn. `halls::reach` uses 1.42, which leaves room for the rounding of the
floats. `island_holds` is about remains on islands: `Site::find` takes an anchor only if
it lies a block more than the reach of the structure inside `Isle::inner`, and then
`Isle::rim` counts every column that a part reaches as part of the island. These theorems
are about numbers. That the Rust code computes them this way is read, and tested by
`worldgen_remains.rs`.

[The harnesses for veins](kani/trails.rs) are about the trail that leads there.
`a_vein_has_no_gaps` follows one real step of a vein: it begins at its place, ends at the
place of the next step, and all blocks between them touch. By induction the vein is one
piece. The harness lets a step move by up to four blocks along each axis. A real step moves
by at most three: one along its line, and by less than 1.3 because it wanders (its bends
differ by at most 2, change by at most 1.5 / 11 of that in a block, and are at most 4 wide,
and the width grows by 0.12), before both ends are rounded down.
`every_vein_meets_the_others_at_the_hub` shows where step 0 lies, and
`a_trail_leads_into_its_cavern` that a trail is kept only if its cavern opens that place.

[The realm harnesses](kani/realms.rs) compare two worlds at the same place. One
realm has other biomes in the second world, and one more of them. The real
`Generator::column` and `base` run in both. A block may differ only where one of
the worlds has a block of the changed realm. The entrances to rooms of the
underworld and the shells of sealed caverns are left out, as they change the ground
on purpose. The choice within a realm, the shape of the land and the caves are
replaced there. Other proofs run the real ones with a list of biomes that lies
nowhere in memory, so reading any biome of another realm fails.

`every_realm_leaves_the_others` gives each populated realm two biomes,
or three in the changed realm. None has a grove. To keep Kani from expanding
all the Surface profiles, two stubs check the early returns of `region` and
`stand`. They assert that the real `region_ids` finds no atlas and that
the chosen ground has neither a border nor a grove. A fixture that enables
either path must fail these checks. The proof does not cover the atlas.
In [the grove tests](../native/crates/wyram_core/tests/worldgen_groves.rs),
`replacing_two_plain_biomes_with_the_atlas_leaves_the_other_realms_in_place`
compares 32,768 columns using the real generator. It visits all 20 Surface
families and both biome choices in each other realm.

[Air](lean/Air.lean) proves that the shares of all biomes add up to 1, with every
rounding, for up to 32 biomes in each realm. It is about a copy of the few lines in
Rust. The solver behind Kani finds such sums of fractions too hard.

The [island harnesses](kani/islands.rs) and the [water harnesses](kani/waterfalls.rs)
run the real `islands.rs` and `waterfalls.rs`. Hashes, noise, the outline, the
underside and the banks of a brook are arbitrary numbers there, so the proofs hold
for whatever these give:

- `a_settled_island_keeps_its_hills_below_the_top_of_its_layer` runs `Islands::settle`
  with any accepted settings of up to eight layers. The island gets one of these
  layers, a place, and a meadow that leaves its hills room below the top of the layer.
- `an_island_keeps_to_its_layer_and_rises_above_its_water` takes any such island and
  any column. The ground that `Isle::column` gives lies in the layer. Outside the
  water of the brooks it is higher than their water, and in every bed it is lower. All
  brooks of an island have the same level.
- `a_fall_ends_in_mist_within_its_height` runs `Water::new`: water and mist together
  are no longer than the feature is high.
- `water_never_stands_above_the_level_of_its_brook` runs `Water::block` for any brook
  and any fall. It gives water, mist or nothing, and nothing above the level.
- `a_feature_stays_within_its_reach` takes any block at all for the water. Outside the
  box of its feature nothing is placed, so a plain chunk may skip a waterfall like
  any other feature.

A replaced function (`kani::stub`) must allow at least everything that the
real one does. Say why next to it. Use `kani::cover!` for the cases that a
proof is about. The runner fails if one of them is never reached. "Failed"
without a failed check means that the solver ran out of memory. Then avoid
unknown positions in large data, or split the proof.

The [columns](kani/src/columns.rs) of distant tiles show how to keep such a check
small. The functions hand their result to a callback, so the harness needs no
growing list. It follows a single arbitrary height through the call. A loop over
the height of the world is checked for one arbitrary step, and
[Runs](lean/Runs.lean) proves by induction what the repeated step gives.

For distant bands, check the layer step with zero to six ordered starts,
including bare walls and the roof of the underworld. The height returned by
`surface_column` is checked apart from drawing. The sampled height and biome
stand in for terrain generation. Drawing can write the output runs but cannot
change the borrowed column or settings. `thicken_shows_the_surface` checks
at any height in five runs that smoothing preserves the protected part.
The Rust tests compare real cells of width 2, 4, 8, 16 and 32 with the same
locations up close. They also exercise longer columns than the harness.

### Concurrent behavior in TLA+

Put a module and matching configuration in [tla](tla/). The command runs
every configuration. Include a named safety invariant on its own line.
Keep separately interleavable actions separate. State finite bounds and
explain omitted state. Record fairness explicitly for any progress claim.
Check that a valid trace reaches the guarded operation. Read the TLC trace
in the Actions log. If using pstack `/statechart`, run it on a GitHub-hosted
runner because it invokes TLC.

In [Mesh](tla/Mesh.tla), loads and edits assign fresh generations,
forgetting removes the current token, and dispatch captures one token.
The renderer checks a completion and uploads in the same frame-thread
operation. A deferred result waits until that check. The independent
observer remembers any intervening invalidation. The model allows extra
dispatches of clean chunks and ignores worker timing, other keys and budget
limits. Those abstractions permit extra schedules. It checks safety only.

A broken guard that accepts any loaded key admits a four-step trace. Load
generation 1, dispatch it, edit to generation 2, then accept generation 1.
The implementation tests also exercise unloading and reloading the same
revision. An already displayed mesh may remain visible while work is pending.
This property concerns acceptance of new results.

In [TraceHistory](tla/TraceHistory.tla), six writers can reserve consecutive
event IDs before any of them publishes to a two-slot ring. A writer may pause
across two wraps. A reader samples the cursor once and may pause before each
lookup. A slot keeps the greatest ID published to it. Every ID through the
sampled cursor is returned once or counted as lost, even when it is still
pending. This checks one read from zero, before filtering. No fairness, restart,
payload or receipt semantics are modeled. The separate receipt key has one
writer, the client port. The frame tests cover that assumption at the protocol
boundary. An unconditional slot replacement lets writer 1 overwrite writer 3.

[GpuReceipt](tla/GpuReceipt.tla) follows one independent GPU readback slot
through at most five frames. A submission owns the slot until collection.
Advancing without submitting represents a skipped frame. A successful
collection names the submitting frame, even after intervening advances.
A failed collection has no valid sample. Substituting the collecting frame
violates `Attribution` after submission on frame 1 and collection on frame 2.
The [hosted runs](../docs/development-verification.md#phase-2-verification)
also check a positive frame ID. This projection assumes atomic submission
and collection. It excludes cross-slot aliasing, pass order, timing accuracy,
eventual completion and presentation. Rust tests exercise all four slots,
out-of-order completion, saturation and unusable timestamps.

The fifth ring must give each retained column a distinct map entry and let
the finest ready tile keep drawing it until another mesh takes over. At 352
chunks of reach plus six kept and 63 more in the last tile, each axis spans
at most 843 columns. The [old period of 512 failed in Kani](https://github.com/nahharris/wyram/actions/runs/51991637944/job/160751168921)
with a shared mark. This is why both maps and their shader masks grew to a
period of 1,024. The regression uses columns −256 and +256 in one layer.

In [Handover](tla/Handover.tla), chunks and distant tiles draw one place in turn.
The engine sends and forgets chunks and tiles in any order.
Packets keep their order and may wait. Mesh and tile workers finish at any
time. A frame takes its steps in the order of the client: packets, finished
meshes, finished tiles, letting go of dropped terrain, drawing. The place may
leave the view and return in any frame. The model promises:

- `NeverTwice`: a chunk and a tile never draw the place together.
- `NeverLost`: a place that was drawn and is in view is drawn again.
- `NoGhost`: dropped terrain that is still drawn waits to go.

The original bounds are two rings, six packets, four mesh generations and
two waiting packets. [Handover-five](tla/Handover-five.cfg) also checks six
rings with four packets, starting empty or with all six tiles ready. Kani
checks release with every subset of six ready rings.
Six packets are enough to load a chunk and a tile, drop both, load the chunk
again and get a coarser tile. The model has one layer and only
checks safety. It leaves out the limit of 16,384 chunks that may wait at once.
Beyond it, the farthest go early.

The model decides with the same rules as [place.rs](../native/crates/wyram_client/src/distant/place.rs).
The [harnesses for places](kani/src/place.rs) read that very file and check
the rules for all marks, layers and rings. In
`native/crates/wyram_client/src/distant/coverage_tests.rs`, one test tries every event in
all 27 states of a column with two layers and two rings. Another sends random
packets through the real world, mesh workers and marks.

A tile that loaded chunks hide is not drawn. `is_hidden` and `within` in the same
file decide this. Two more harnesses check them: a hidden tile has no face in an
open place, and each column of a tile keeps its own faces. Where the faces of a
tile lie is only tested, in `mesh_tests.rs`.

The [harnesses for the highest ground](kani/src/top.rs) read
`native/crates/wyram_client/src/distant/top.rs`. Above the highest ground the
shaders skip the search for cover. The harnesses show that no height in the
texture is higher than what the light is told. The shortcuts themselves are in
`underground.wgsl`, outside the tools. The test
`the_shortcuts_of_the_search_change_no_picture` draws views with and without
them on a graphics card and compares every value. It is run by hand.

The [harnesses for the shadow maps](kani/src/shadows.rs) read
`native/crates/wyram_client/src/light/plan.rs`, which decides what each map
draws in a frame. The two nearest maps keep their land and draw only moving
things in every frame. So the plan must know of every map whose land is
outdated, and of every texel where a moving thing was drawn. The harnesses
keep their own account of what the graphics card holds: in which squares each
map shows the present land at the place where pixels look it up, and which
texels of a map of 3 by 3 show a moving thing. A map that stays in place draws
only the squares in which land has changed, and never others. One harness is the step of an induction.
From any plan and any card that agree, a change of land, a drawn frame or a
frame that was planned and then not drawn leaves them in agreement. After a
drawn frame the nearest maps show the present land at the wanted place and
only the things of this frame. The others show that a marked map that takes
turns is drawn within three frames, and that a frame at rest draws no land.
Two more read real sizes: a change marks the square of every texel that it
reaches and no square beyond, and exactly the marked squares are emptied. In
`place.rs`, two harnesses show that a column of distant terrain reports the
layers in which it draws something else, and that their box leaves none out.
That a face drawn again over an untouched square changes nothing follows from
the depth test, which keeps the nearest. The test
`maps_drawn_in_parts_hold_the_same_as_whole_ones` compares every texel on a
graphics card.
`Light::cast` follows the plan with a scissor around every patch, and
`Light::changed` gets a box for every change. Both are outside the tools.
The picture tests in `whole_pictures.rs` compare them with maps that are drawn
in every frame, see [the testing guide](../docs/testing.md#whole-pictures).

The [hydrology survey](../scripts/survey-hydrology.exs) compares two generated courses of the same river. The world model fixes the supply during play. In Kani, `a_reach_never_routes_uphill_or_above_its_lowest_spill` checks the priority queue's local spill calculation on two arbitrary signed elevations. Choosing the lesser of the two lets a stream drain uphill or below the bed. Both failures appeared on the [broken build](https://github.com/nahharris/wyram/actions/runs/53220055370/job/164808324525). The [clean build](https://github.com/nahharris/wyram/actions/runs/53220055210/job/164808316354) also checks the uniform chunk shortcut with an independently selected optional water level. These obligations say nothing about where a basin occurs, whether a narrow ridge falls between samples or how a player perceives depth. See [the measured crossing](../docs/atlas/surface/hydrology.md#the-archwood-crossing-on-seed-2026).

The [spillway harness](kani/spillways.rs) checks the actual overlay for arbitrary ordered signed heights, distinct nonzero lip and fall handles and any existing block. It fills every air cell in that interval, keeps the lip at the top, and preserves occupied and out-of-range cells. [Leaving the bottom cell empty](https://github.com/nahharris/wyram/actions/runs/53238782510/job/164868985104) failed the nonzero assertion. The [clean overlay](https://github.com/nahharris/wyram/actions/runs/53238782364/job/164868976527) passed. The earlier plain chunk guarantee applies before the overlay, which can expand uniform air. A negative-coordinate seam in `worldgen_groves.rs` checks the final packed, point and full-resolution tile readers. The packaged survey compares 5,681 cells at the two field sites with the engine’s next liquid step, including air above a second drop. Seven gaps at the outlet in an earlier implementation motivated carrying a shallow sheet over a second brink. Finding every possible drop, global equilibrium and the displayed shape remain outside the proof.

The [geology harness](kani/geology.rs) checks how much moisture remains after
one historical divide. It calls the production integer calculation for all
signed 16-bit heights and supplies from 0 to 1000. A flat or downhill path
leaves supply unchanged. A rise removes some positive supply and retains at
least half rounded down. See [the implementation record](../docs/superpowers/plans/2027-01-01-surface-atmosphere.md#verification)
for a counterexample and field tests. This excludes present weather,
interception, gameplay, rendering and the accuracy of reconstructed relief.

The [harnesses for the sky](kani/src/sky.rs) read two files of the client,
`clouds/heights.rs` and `sky/weather.rs`. They cover all heights that a plugin may
choose for the clouds, and any height of the eye. The nearest layer comes first, up
and down. Neither rain nor the darkness of its clouds is left above them. To keep the
solver fast, `overhead` is proven on its own, and a stand-in with just these
properties takes its place where weather is multiplied by it. What `clouds.wgsl` makes of these
numbers is outside the tools. The tests in `distant/height_tests.rs` ask the graphics
card and are run by hand.

The shader that leaves out marked places is outside both tools. The test
`the_shader_finds_the_same_owner_and_mark_as_the_client` asks the graphics
card about 262,144 random faces. It needs a card and is run by hand with
`cargo test --manifest-path native/Cargo.toml -p wyram_client -- --ignored the_shader_finds`.

In [Heights](tla/Heights.tla), two distant tiles share one place in the texture that
tells how high the ground is. Tiles arrive and are dropped in any order between two
frames, and a worker turns them into heights. A frame first clears what is no longer
wanted, then writes any number of finished tiles, then draws. The model promises:

- `LastWanted`: a frame sees the last tile that was written and not dropped since, or nothing.
- `NothingDropped`: it never sees heights of a tile that is not wanted.
- `Newest`: an older version of a tile only stays while a newer one is being made.
- `Present`: a wanted tile is there once it is made, if the engine never wants both at once.

The bound is six packets. Each step of the slots is proven on the real
[ground.rs](../native/crates/wyram_client/src/distant/ground.rs) by the
[harnesses for heights](kani/src/heights.rs), from any state. They also check the rule
for the ground and the rock over its caves for columns of up to six runs. The solver
does not finish the loop over all 256 places, so it checks one arbitrary step of it.
The test `heights_come_and_go_with_their_tiles` sends the orders of the model through the
real worker and graphics card. It is run by hand, like the other tests that need a card.

In [Presses](tla/Presses.tla), a client counts the presses of keys and numbers
its packets. Packets arrive in any order, more than once or never, while steps,
teleports and new clients come at any time. An observer counts the presses in
the packets that arrived. Every step sees a packet of the current epoch, and
never an older one than before. Flying and the hook count each press once. A
jump press gives exactly one rising edge. While presses wait, the next one
appears within two steps with controls. A menu or a timeout releases the
controls without spending a press. A hold can resume even with a zero count
after a teleport. It gives no rising edge. Teleport and reconnect discard
pending jump presses. A new client may connect before the next step. The
terrain around the player may be missing in any step, and presses then wait
for one with terrain. The model takes for granted that the packets of a lost
client don't arrive after the new one has connected, since the owner ignores
the old port. Presses between a teleport and the moment the client sees it are
not counted. `Input.edge/4` is proved to do what `Press` in the model does, in
[Press](lean/Press.lean). It decides for jump and roll alike.

A module can have several configurations, such as `Presses-twice.cfg`. The
part before the dash names the module.

[Edit](tla/Edit.tla) is about blocks that players place. A step reads the
terrain and then moves the bodies, and the owner of the characters decides
edits only between two steps. So no block ends up in a body. With
`OwnerDecides = FALSE` the port of the client decides, as it did before, and
TLC finds a body that moves in between.

[Press](tla/Press.tla) follows one jump key through the hook and the jump, which
both read it in each step, the hook first and both with the same `late`. A plugin
that lists them otherwise doesn't build. The player, the terrain and the other abilities may do
anything. One press must never both jump and let go of the rope, also when
it waits for the ground. A reel can lift the creature off the ground at any time. The times are 5 steps of 20 ms, as in the game, and
the model ends after three presses. It checks safety only.

[Shots](tla/Shots.tla) follows the hook's key from the keyboard over the packets to
the hook. A newer packet replaces one that waits, so a step can see several
presses, or a quick press that is already over. A menu can take the key, and packets
can stay away. An observer notes what became of the last press, how many hooks
it threw, and why a hook went away. When a step sees a new press before the end of
the last one, the last one was a tap. The model assumes that a step sees each menu:
nobody opens one, closes it and presses a key within 20 ms. It ends after four
presses. Its hold takes 3 steps and that of the game 10, which has the same cases.
[The Lean proof](lean/Shots.lean) covers the same decisions in the
code, for any number of presses in one step.

### Executable evidence

Test the highest stable behavior available. In Elixir, use StreamData or
an exhaustive small set to generate commands or positions from an independent
oracle and compare observable results through
the public boundary. The [address test](../apps/wyram_engine/test/packed_address_test.exs)
constructs positions from known offsets and inspects raw bytes, avoiding a
shared bug in reads and writes. Preserve seeds and minimize failing traces.
A sample can disprove a claim. Passing samples give conformance evidence.

## Handoff for the feature branches

- **Movement.** The rows for movement in the coverage table say what is proved.
  The abilities and the native sweep have proofs of their own. What connects
  them is only tested: that the abilities work together over a whole step, and
  that the engine hands the sweep the right chunks and a body that is free. The
  rounding within a swing has no proof either.
- **Living world.** `Handover` covers the change between near chunks and
  distant terrain. A change to what is loaded or drawn must keep it in step.
  A plain chunk is proven to hold what the full computation gives, see the
  world harnesses above.

Include this evidence in each feature PR. For a change without a formal
claim, explain why and name the validation used instead.

| Review question | Evidence to provide |
| --- | --- |
| What can break and who notices? | Promise, harm and source symbols at the reviewed revision |
| What did the check establish? | Theorem, finite model, implementation verification or conformance test, with assumptions and bounds |
| Can it detect the bug? | Scratch mutation, observed failure and clean rerun |
| Can someone reproduce it? | Commit SHAs, GitHub Actions run links, test commands, minimized trace or seed and remaining gaps |

The workflow adapts pstack's [creation](https://github.com/cursor/plugins/blob/3f7f415a493a0d5d42c8a178469f0146e8e7f6a1/pstack/skills/create-formal-verification-skill/SKILL.md),
[maintenance](https://github.com/cursor/plugins/blob/3f7f415a493a0d5d42c8a178469f0146e8e7f6a1/pstack/skills/maintain-formal-verification-skill/SKILL.md)
and [statechart](https://github.com/cursor/plugins/blob/3f7f415a493a0d5d42c8a178469f0146e8e7f6a1/pstack/skills/statechart/SKILL.md)
skills. The checks run independently of a particular agent or skill installation.
