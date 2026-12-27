module

public import Shots
public import Strikes
public import Elixir.Wyram.Ability.Load

-- Loading and shooting a crossbow, proved on the function and the floats of the game.
@[expose] public section

namespace Loads

open Lynx Lynx.Term Numbers Limits

/-- One step of `Load.next/5`. `l` is how long it was loaded, and it is loaded at `s` seconds. It shoots exactly
at a click while it is loaded, and is empty then. Loaded, it stays so without a click. Otherwise a step adds at
most its own time, and none without the key. -/
theorem next {loaded dt seconds r : Term} {l d s : Rat} (clicks pulls : Bool)
    (nl : Num loaded l) (nd : Num dt d) (ns : Num seconds s)
    (sl : 0 ≤ l ∧ l ≤ s) (sd : 0 ≤ d ∧ d ≤ 1) (ss : s ≤ 100)
    (h : Elixir.Wyram.Ability.Load.«next/5» loaded (Shots.bool clicks) (Shots.bool pulls) dt seconds = .ok r) :
    ∃ t v shoots, r = .tuple ⟨[t, Shots.bool shoots]⟩ ∧ Num t v ∧ 0 ≤ v ∧ v ≤ s ∧
      (shoots = Bool.true ↔ s ≤ l ∧ clicks = Bool.true) ∧ (shoots = Bool.true → v = 0) ∧
      (s ≤ l → clicks = Bool.false → v = l) ∧ (l < s → pulls = Bool.false → v = 0) ∧
      (l < s → v ≤ l + d + slack) := by
  simp only [Elixir.Wyram.Ability.Load.«next/5», le_num ns nl, Except.bind_eq_ok, Except.ok.injEq] at h
  obtain ⟨full, rfl, h⟩ := h
  by_cases loaded' : s ≤ l
  · cases clicks <;> simp [loaded', Elixir.Wyram.Ability.Load.«step/6», Shots.bool, Term.true, Term.false] at h
    · exact ⟨loaded, l, false, by simp [← h, Shots.bool, Term.false], nl, by grind, by grind, by grind, by grind,
        by grind, by grind, by grind⟩
    · exact ⟨_, 0, true, by simp [← h, Shots.bool, Term.true], num_nought, by grind, by grind, by grind, by grind,
        by grind, by grind, by grind⟩
  · cases pulls
    · cases clicks <;>
        simp [loaded', Elixir.Wyram.Ability.Load.«step/6», Shots.bool, Term.true, Term.false] at h <;>
        exact ⟨_, 0, false, by simp [← h, Shots.bool, Term.false], num_nought, by grind, by grind, by grind,
          by grind, by grind, by grind, by unfold slack; grind⟩
    · have more : ∃ t, r = .tuple ⟨[t, Term.false]⟩ ∧ ∃ sum, Erlang.erlang.«+/2» loaded dt = .ok sum ∧
          Erlang.erlang.«min/2» sum seconds = .ok t := by
        cases clicks <;>
          simp [loaded', Elixir.Wyram.Ability.Load.«step/6», Shots.bool, Term.true, Term.false,
            Except.bind_eq_ok] at h <;>
          obtain ⟨sum, hsum, t, least, rfl⟩ := h <;>
          exact ⟨t, rfl, sum, hsum, least⟩
      obtain ⟨t, rfl, sum, hsum, least⟩ := more
      obtain ⟨v, nv, rv⟩ := add_near nl nd hsum (by grind) (by grind)
      have v0 := rv.nonneg (by grind)
      have ev := rv.error 200 (by grind) (by grind) (by grind)
      rw [min_num nv ns] at least
      cases least
      refine ⟨_, _, false, rfl, Num.ite (p := v ≤ s) nv ns, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩ <;>
        (try unfold slack) <;> clear rv <;> grind

/-- A shot needs a whole load. After `n` steps with the key since the last shot no more than their time is
loaded, so whoever shoots spent `s` seconds on it, up to rounding. -/
theorem waits {l d s : Rat} {n : Nat} (sofar : l ≤ n * (d + slack)) :
    (s ≤ l → s ≤ n * (d + slack)) ∧ ∀ v, v ≤ l + d + slack → v ≤ (n + 1 : Nat) * (d + slack) := by
  refine ⟨fun full => Rat.le_trans full sofar, fun v step => ?_⟩
  have one : ((n + 1 : Nat) : Rat) * (d + slack) = n * (d + slack) + (d + slack) := by
    push_cast
    grind
  grind

end Loads
