---
name: pdd
description: "Use proof-driven development (PDD) to design or change software with a correctness guarantee. Use when choosing state representations, APIs or protocols, investigating a broken invariant, or using proofs and counterexamples to guide implementation and refactoring."
---

# Proof-driven development

Pick one observable promise. Try to break it while the design is still cheap to
change. Let what you learn shape the next small piece of code.

Read the project's contracts, verification guidance and existing checks first.
Respect the requested scope. For design work, stop at a justified recommendation
and the checks that would distinguish the options. For existing code, reproduce
the current behavior before proposing a change.

## 1. State the obligation before writing the behavior

- Name who relies on the promise and what a violation would look like.
- Specify the inputs or reachable states, operation, and required observation.
  Separate what must never happen from what must succeed or eventually happen.
  For eventual progress, identify the scheduling or environmental assumptions.
- Write the smallest checkable statement that could rule out a plausible design.
  For a function, relate its result to its inputs. For a protocol, check that
  initialization establishes the invariant and every transition preserves it.
  Define the expected outcome independently of the proposed algorithm.
- Show a reachable case where the rule matters and a bad outcome it should reject.
  Check that the premises can hold together. Would rejecting every request pass?
  Would skipping the operation pass? Add a positive obligation where needed.

## 2. Use the first proof attempt to make a design decision

Sketch the simplest candidate and try the hardest step first. Use the project's
prover for a general law, a small model for interleavings, or a verifier over
the implementation for machine-level behavior. Run the check as soon as there
is something to check. When the proof gets difficult, ask why.

| What you observe | What to try next |
| --- | --- |
| A counterexample | Minimize it. Replay each step against the contract and real callers. Distinguish a feasible failure from a model that permits impossible steps. |
| A proof needs a fact nobody enforces | Find the owner that can establish it at construction, validation or commit time. Otherwise leave it open. |
| Many cases only exclude impossible states | Compare a tagged state or a constrained constructor with the current representation. |
| A fact can change between check and use | Try a single owner, an atomic transition or revalidation at commit. |
| A timeout or stuck proof | Try a smaller instance, a missing invariant or a simpler lemma. A timeout gives no verdict on the design. |

When a choice matters, compare the current design with one concrete alternative
against **the same obligation and assumptions**. Replay the distinguishing case
on both. Consider runtime costs, compatibility and how future changes could
break the guarantee. Keep the current design if only the proof needs work.
Record the deciding case and the trade-off near the decision.

Never weaken a promise, exclude a reachable case or assume the conclusion to
get a pass. If two requirements conflict, show the smallest conflict and surface
the contract decision before implementing either interpretation.

## 3. Implement and check one slice

1. Implement the smallest change that enforces the obligation. Keep the
   statement fixed as you refactor. Rework the proof as needed.
2. Check the actual implementation where possible. For a separate model, map
   its steps to code, including other writers, failure paths and atomicity.
   Exercise the observable behavior through a public boundary with an independent
   test. Preserve feasible counterexamples as regressions.
3. In a disposable copy, break the guarantee in a plausible way. Confirm the
   intended check catches it for the expected reason. If it survives, investigate
   coverage or vacuity. Discard the mutation and rerun clean.
4. Report each claim with its evidence, assumptions, bounds and remaining gaps.
   Distinguish a theorem about a model, an implementation proof, a bounded check
   and sampled tests. Check for proof holes and unverified assumptions. If tools
   are unavailable, give the exact open obligation and run available tests.
   Never report an unchecked claim as proved.

Use the project's existing handoff format. Include what the proof attempt
changed or justified, the decisive example, and how to rerun the checks.
Keep measurements and human judgments such as latency and game feel separate.
Repeat for the next promise.

## Can a cache entry own its version counter?

For a cache with one outstanding job, assume entries change only on eviction.
At completion, require `accepted ↔ no eviction of this key since dispatch`.
Track evictions independently of the version check. A policy that rejects all
work satisfies only the forward implication.

1. Create key K at version 1, start work, evict K, recreate K, then finish the
   old work. A counter stored on the entry restarts at 1. The stale result wins.
2. Move token allocation to an owner that outlives outstanding work. Replay the
   trace. The tokens differ, so the old result is rejected. Also complete fresh
   work without eviction and check that it is accepted.
3. The owner now needs shared state. Check whether tokens can repeat on wrap
   or restart while old work can still arrive. If they can, the proof is open.
