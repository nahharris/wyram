module

public import Limits
public import Elixir.Wyram.Character.Hit
public import Elixir.Wyram.Character.Survival

-- What hits take from the health of a creature, proved on the functions and the floats of the game.
@[expose] public section

namespace Harm

open Lynx Lynx.Term Lynx.Term.FiniteFloat Numbers Limits

/-- The hits, and the harm of each in the same order. `Hit.valid?/1` checks the range. -/
inductive Harms : List Term → List Rat → Prop
  | nil : Harms [] []
  | cons {hit harm : Term} {x : Rat} {hits : List Term} {xs : List Rat} :
      Has hit "harm" harm → Num harm x → 0 ≤ x ∧ x ≤ 100 → Harms hits xs →
        Harms (hit :: hits) (x :: xs)

def total : List Rat → Rat
  | [] => 0
  | x :: xs => x + total xs

def count : List Rat → Rat
  | [] => 0
  | _ :: xs => 1 + count xs

theorem count_nonneg : ∀ xs, 0 ≤ count xs
  | [] => by simp [count]
  | _ :: xs => by
    have := count_nonneg xs
    simp only [count]
    grind

/-- `Hit.harm/1`: up to 1,000 hits in one step count together, each exactly once: the result is the sum
of them all, up to one rounding for each. It is never negative and never less than any one of them. -/
theorem harm {hits : List Term} {xs : List Rat} (each : Harms hits xs) : ∀ {r : Term},
    count xs ≤ 1000 → Elixir.Wyram.Character.Hit.«harm/1» (.list hits) = .ok r →
      ∃ v, Num r v ∧ 0 ≤ v ∧ (∀ x ∈ xs, x ≤ v) ∧ 0 ≤ total xs ∧ total xs ≤ 100 * count xs ∧
        total xs - count xs / 2 ^ 36 ≤ v ∧ v ≤ total xs + count xs / 2 ^ 36 := by
  induction each with
  | nil =>
    intro r _ h
    simp only [Elixir.Wyram.Character.Hit.«harm/1»] at h
    cases h
    refine ⟨0, num_nought, by grind, ?_, ?_, ?_, ?_, ?_⟩ <;> simp [total, count] <;> grind
  | @cons hit one x hits xs has number range _ ih =>
    intro r few h
    unfold Has at has
    unfold Elixir.Wyram.Character.Hit.«harm/1» at h
    simp only [has, Except.bind_eq_ok] at h
    obtain ⟨rest, hrest, h⟩ := h
    have some := count_nonneg xs
    simp only [count] at few
    obtain ⟨w, nw, w0, all, t0, t1, low, high⟩ := ih (by grind) hrest
    obtain ⟨v, nv, rv⟩ := add_near number nw h (by grind) (by grind)
    have ev := rv.error 131072 (by grind) (by grind) (by grind)
    have most := rv.ge number (by grind)
    have others := rv.ge nw (by grind)
    simp only [total, count]
    refine ⟨v, nv, by grind, ?_, by grind, by grind, by grind, by grind⟩
    intro y hy
    rcases List.mem_cons.mp hy with rfl | hy
    · exact most
    · exact Rat.le_trans (all y hy) others

/-- `Survival.left/2`: harm never raises health. What is left is above zero and is the health less the
harm. Nothing is left only when the harm takes it all, up to one rounding. -/
theorem left {health harm r : Term} {x d : Rat} (nx : Num health x) (sx : 0 ≤ x ∧ x ≤ 1)
    (nd : Num harm d) (sd : 0 ≤ d ∧ d ≤ 200000)
    (h : Elixir.Wyram.Character.Survival.«left/2» health harm = .ok r) :
    r = .atom "nil" ∧ x ≤ d + slack ∨
      ∃ v, Num r v ∧ 0 < v ∧ v ≤ x ∧ d < x ∧ x - d - slack ≤ v ∧ v ≤ x - d + slack := by
  simp only [Elixir.Wyram.Character.Survival.«left/2», Except.bind_eq_ok] at h
  obtain ⟨rest, hrest, more, hmore, h⟩ := h
  obtain ⟨v, nv, rv⟩ := sub_near nx nd hrest (by grind) (by grind)
  have ev := rv.error 262144 (by grind) (by grind) (by grind)
  have high := rv.le nx (by grind)
  have none : x ≤ d → v ≤ 0 := fun all => rv.nonpos (by grind)
  rw [gt_num nv num_zero] at hmore
  cases hmore
  unfold slack
  by_cases positive : 0 < v
  · simp only [positive, ite_true, Term.true] at h
    cases h
    exact .inr ⟨v, nv, positive, high, by grind, by grind, by grind⟩
  · simp only [positive, ite_false, Term.false] at h
    cases h
    exact .inl ⟨rfl, by grind⟩

end Harm
