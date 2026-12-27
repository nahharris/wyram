module

public import Shots
public import Strikes
public import Loads
public import Elixir.TestPlayground.Archer

-- What the archer of the playground does with its bow, proved on its function and floats.
@[expose] public section

namespace Archers

open Lynx Lynx.Term Numbers Limits

/-- One step of `Archer.next/4`. `l` is how long it has drawn, and `s` how long a draw takes. `ready` says that it
sees the player, looks there and rested. It shoots exactly when that holds after a whole draw, and draws while
it is too short. Otherwise it drops the draw. A step adds at most its own time, so `Loads.waits` adds the steps
up: before each shot it saw the player for a whole draw. -/
theorem next {drawn dt seconds r : Term} {l d s : Rat} (ready : Bool)
    (nl : Num drawn l) (nd : Num dt d) (ns : Num seconds s)
    (sl : 0 ≤ l ∧ l ≤ 100) (sd : 0 ≤ d ∧ d ≤ 1)
    (h : Elixir.TestPlayground.Archer.«next/4» (Shots.bool ready) drawn dt seconds = .ok r) :
    ∃ act t v, r = .tuple ⟨[.atom act, t]⟩ ∧ Num t v ∧ 0 ≤ v ∧
      (act = "shoot" ↔ ready = Bool.true ∧ s ≤ l) ∧ (act = "draw" ↔ ready = Bool.true ∧ l < s) ∧
      (act ≠ "draw" → v = 0) ∧ v ≤ l + d + slack := by
  simp only [Elixir.TestPlayground.Archer.«next/4», le_num ns nl, Except.bind_eq_ok, Except.ok.injEq] at h
  obtain ⟨full, rfl, h⟩ := h
  have none : (0 : Rat) ≤ l + d + slack := by
    unfold slack
    grind
  cases ready
  · by_cases whole : s ≤ l <;>
      simp [whole, Elixir.TestPlayground.Archer.«step/4», Shots.bool, Term.true, Term.false] at h <;>
      exact ⟨"drop", _, 0, h.symm, num_nought, by decide, by simp, by simp, fun _ => rfl, none⟩
  · by_cases whole : s ≤ l
    · simp [whole, Elixir.TestPlayground.Archer.«step/4», Shots.bool, Term.true, Term.false] at h
      exact ⟨"shoot", _, 0, h.symm, num_nought, by decide, by simp [whole],
        by simp [Rat.not_lt.mpr whole], fun _ => rfl, none⟩
    · simp [whole, Elixir.TestPlayground.Archer.«step/4», Shots.bool, Term.true, Term.false,
        Except.bind_eq_ok] at h
      obtain ⟨sum, hsum, rfl⟩ := h
      obtain ⟨v, nv, rv⟩ := add_near nl nd hsum (by grind) (by grind)
      have v0 := rv.nonneg (by grind)
      have ev := rv.error 200 (by grind) (by grind) (by grind)
      refine ⟨"draw", sum, v, rfl, nv, v0, by simp [whole], by simp [Rat.not_le.mp whole],
        fun other => absurd rfl other, ?_⟩
      unfold slack
      clear hsum rv
      grind

end Archers
