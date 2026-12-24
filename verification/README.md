# Proving a Wyram change

Start with a claim a player would care about. For example, an old mesh must
never replace a newer edit. State what counts as an edit, what the renderer
can observe, and the exact moment it accepts work. That is the boundary to
verify.

## Run the checks

From the repo root run `mise run verify`. On Windows the task uses the default
WSL distribution. Use x86-64 Ubuntu 24.04 with Bash, Java 21, curl, tar, zstd, unzip, flock, make, a C
linker and rustup with a working stable Cargo on the login PATH. On Ubuntu
install the system prerequisites with
`sudo apt install openjdk-21-jre-headless curl zstd unzip util-linux build-essential` and follow
[the Rust installer](https://rustup.rs/) inside Linux. Check the distribution
with `wsl --list --verbose`. On a Linux-only verification checkout use
`MISE_DISABLE_TOOLS=erlang,elixir,rust mise run verify` to use system rustup
without installing Windows game dependencies.

The first run needs network access and several GB of free space. The runner
downloads checksum-pinned Lean 4.36.0, Elixir 1.20.4, OTP 29.1.1 and TLC 1.7.4.
It builds Lynx 0.4.0 and installs the locked Kani 0.69.0 launcher under the
Linux user cache in `wyram/verify`. Building Lynx can take several minutes.
Subsequent runs reuse the tools and translate fresh game code. Kani sets
up its matching compiler and solver under the user's Kani and rustup homes.
Build output stays outside tracked source. The Linux CI job runs the same
task. The Windows job runs the implementation tests in `mise run test` and
analysis in `mise run check`. All three commands must succeed before shipping.

### Let GitHub run them

Proofs can need more memory than a computer has to spare, above all several
at once. GitHub can prove any commit on a machine of its own. Commit your
work, push it to a branch below `proofs/`, and wait for the result:

```sh
git push --force origin HEAD:refs/heads/proofs/my-change
gh run list --workflow proofs.yml --commit "$(git rev-parse HEAD)"
gh run watch <id> --exit-status
gh run view <id> --log
git push origin --delete proofs/my-change
```

This also works for a deliberate break. Push it to its own branch, such as
`proofs/my-change-broken`, and expect a failure in the intended check. The
branch only starts the proofs. It says nothing about the Windows tests.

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

Add the theorem to [Audit](lean/Audit.lean). For a separate module compile
it to the runner's scratch directory before its importers and import it in
the audit. The kernel must accept every proof with warnings treated as
errors. The audit checks the transitive axioms of registered theorems against
`propext`, `Quot.sound` and `Classical.choice`. No holes, custom axioms,
native decision shortcuts or suppressed checks. Review the statement itself
for circular hypotheses, hidden assumptions and vacuous implications.

### Elixir implementations in Lynx

[The isolated Mix project](lynx/mix.exs) keeps proof tooling out of the
game. [The translator](lynx/translate.exs) compiles the production World
module with debug information into a fresh directory. Lynx starts at the
private `address/1` function and follows its calls into Elixir's Integer
module. It requires no public wrapper or running world. Lean checks the
generated definitions and [the address proof](lean/Address.lean) together.

For every integer triple, `Address.address` proves the function returns
the floor quotients and nonnegative remainders in X, Y, Z order.
`Address.fromLocal` uses `Packed.splitAxis` to prove that constructing
a position from any chunk and three offsets in 0 through 15 recovers
that exact address. For example, X = -1 belongs to chunk -1 at offset 15.
Truncation towards zero would send it to chunk 0.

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
gives the promise about the reach. That a step of the engine is one of these
steps is argued and tested, not proved. The
[promises test](../apps/wyram_engine/test/character_promises_test.exs) lets
creatures play at random with all abilities to check it.

[Runner](lean/Runner.lean) holds for abilities that do anything at all, since
the dispatcher that calls them is arbitrary. The translator cuts off sine,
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
is reeled in, on the floats of the game. A reel does work, so a swing gains
energy. `Swing.work` and `Swing.reeling` bound it: apart from the lift, all the
reeling together never brings a creature above the energy of `spin` on its
longest rope, unless it had more before.

[Hold](lean/Hold.lean) is about `Hook.arrive/1`, the last word on where a step on the
rope ends, whatever moved the creature. It covers the floats of the game.

### Real Rust behavior in Kani

Add proof harnesses under [the verification crate](kani/src/lib.rs). Import
production code by path dependency. Start with arbitrary inputs. Assert
the error contract as well as success. Explain each assumption, numeric
width, loop bound and reachable branch. Check unwinding and arithmetic.
The packed harness uses the same independent inverse as Lean. Kani checks
the Rust function directly, while correspondence of the two specifications
is a review obligation. Keep the verification lockfile aligned with the
native dependencies used by the harness.

The client is a program without a library. [The crate](kani/src/lib.rs)
includes its small modules by path, so the proofs run on the files of the
game. Only the terrain of the client has a stand-in there. A module that is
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

What Kani can't hold, such as the queue of outgoing packets, has a test that
runs every case up to a stated size. The coverage table calls it a test.

### Concurrent behavior in TLA+

Put a module and matching configuration in [tla](tla/). The command runs
every configuration. Include a named safety invariant on its own line.
Keep separately interleavable actions separate. State finite bounds and
explain omitted state. Record fairness explicitly for any progress claim.
Check that a valid trace reaches the guarded operation. Read the TLC trace
or graph with pstack `/statechart`.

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

In [Presses](tla/Presses.tla), a client counts the presses of keys and numbers
its packets. Packets arrive in any order, more than once or never, while steps,
teleports and new clients come at any time. An observer counts the presses in
the packets that arrived. Every step sees a packet of the current epoch, and
never an older one than before. Flying and the hook count each press once. A
jump press gives exactly one rising edge. While presses wait, the next one
appears within two steps with controls. A menu or a timeout releases the
controls without spending a press. A hold can resume even with a zero count
after a teleport. It gives no rising edge. Teleport and reconnect discard
pending jump presses. The model takes for granted that a new client
needs longer than a step to start, and that the packets of a lost client don't
arrive after the new one has connected. Presses between a teleport and the
moment the client sees it are not counted. `Input.press/2` is proved to do
what `Press` in the model does, in [Press](lean/Press.lean).

A module can have several configurations, such as `Presses-twice.cfg`. The
part before the dash names the module.

[Press](tla/Press.tla) follows one jump key through the hook and the jump, which
both read it in each step. The player, the terrain and the other abilities may do
anything. One press must never both jump and let go of the rope, also when
it waits for the ground. A reel can lift the creature off the ground at any time. The times are 5 steps of 20 ms, as in the game, and
the model ends after three presses. It checks safety only.

[Shots](tla/Shots.tla) follows the hook's key from the keyboard over the packets to
the hook. A newer packet replaces one that waits, so a step can see several
presses, or a quick press that is already over. A menu can take the key, and packets
can stay away. An observer notes what became of the last press, how many hooks
it threw, and whether its player had let go of the key by then. The model assumes
that a step sees each menu: nobody opens one, closes it and presses a key within
20 ms. It ends after four presses. Its hold takes 3 steps and that of the game 13,
which has the same cases. [The Lean proof](lean/Shots.lean) covers the same decisions
in the code, for any number of presses in one step.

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
- **Living world.** Specify when a near chunk is ready and when distant
  coverage may be removed. Model late uploads, edits, unload and reload.
  Check single coverage at the handover and replay the trace against the
  renderer. Verify the plain-chunk shortcut against full generation
  separately. The existing stale mesh model establishes neither claim.

Include this evidence in each feature PR. For a change without a formal
claim, explain why and name the validation used instead.

| Review question | Evidence to provide |
| --- | --- |
| What can break and who notices? | Promise, harm and source symbols at the reviewed revision |
| What did the check establish? | Theorem, finite model, implementation verification or conformance test, with assumptions and bounds |
| Can it detect the bug? | Scratch mutation, observed failure and clean rerun |
| Can someone reproduce it? | Commands, results, minimized trace or seed and remaining gaps |

The workflow adapts pstack's [creation](https://github.com/cursor/plugins/blob/3f7f415a493a0d5d42c8a178469f0146e8e7f6a1/pstack/skills/create-formal-verification-skill/SKILL.md),
[maintenance](https://github.com/cursor/plugins/blob/3f7f415a493a0d5d42c8a178469f0146e8e7f6a1/pstack/skills/maintain-formal-verification-skill/SKILL.md)
and [statechart](https://github.com/cursor/plugins/blob/3f7f415a493a0d5d42c8a178469f0146e8e7f6a1/pstack/skills/statechart/SKILL.md)
skills. The checks run independently of a particular agent or skill installation.
