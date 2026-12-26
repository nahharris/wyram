module

public import Numbers
public import Runner
public import Elixir.Wyram.Character.Hit

-- What an ability may do to the hits of its creature, proved on the functions that the game runs.
@[expose] public section

namespace Hits

open Lynx Lynx.Term Numbers Runner

/-- Two lists of the same length, with `R` between the hits in the same places. -/
inductive Pairs (R : Term → Term → Prop) : List Term → List Term → Prop
  | nil : Pairs R [] []
  | cons {before hit : Term} {others hits : List Term} :
      R before hit → Pairs R others hits → Pairs R (before :: others) (hit :: hits)

/-- What `lower?/2` accepts for one hit. -/
def Lower (before hit : Term) : Prop :=
  Elixir.Wyram.Character.Hit.«lower?/2» before hit = .ok (.atom "true")

/-- `lowered?/2`: no hit is lost, added or moved to another place, and each was accepted. -/
theorem every {before : List Term} : ∀ {hits : List Term},
    Elixir.Wyram.Character.Hit.«lowered?/2» (.list before) (.list hits) = .ok (.atom "true") →
      Pairs Lower before hits := by
  induction before with
  | nil =>
    intro hits h
    cases hits with
    | nil => exact .nil
    | cons hit hits => simp [Elixir.Wyram.Character.Hit.«lowered?/2», Term.list] at h
  | cons one others ih =>
    intro hits h
    cases hits with
    | nil => simp [Elixir.Wyram.Character.Hit.«lowered?/2», Term.list] at h
    | cons hit hits =>
      unfold Elixir.Wyram.Character.Hit.«lowered?/2» at h
      simp only [Term.list, Except.andAlso_eq_true] at h
      exact .cons h.1 (ih h.2)

theorem num_zero : Num (.integer 0) 0 := .inr ⟨0, rfl, by decide, rfl⟩

/-- `less?/2`: between nothing and what it was. A push never grows and never turns around. -/
theorem less {before now : Term} {x y : Rat} (hb : Num before x) (hn : Num now y)
    (h : Elixir.Wyram.Character.Hit.«less?/2» before now = .ok (.atom "true")) :
    0 ≤ x ∧ 0 ≤ y ∧ y ≤ x ∨ x < 0 ∧ x ≤ y ∧ y ≤ 0 := by
  simp only [Elixir.Wyram.Character.Hit.«less?/2», ge_num hb num_zero, ge_num hn num_zero,
    le_num hn hb, le_num hn num_zero, ge_num hn hb, Except.pure_eq_ok, Except.ok_bind] at h
  by_cases a : 0 ≤ x <;> by_cases b : 0 ≤ y <;> by_cases c : y ≤ x <;> by_cases d : y ≤ 0 <;>
    by_cases e : x ≤ y <;> simp_all [Term.true, Term.false, Except.andAlso_eq] <;> grind

/-- `pushed/3`: without a hit nothing moves. -/
theorem still (velocity weight : Term) :
    Elixir.Wyram.Character.Hit.«pushed/3» velocity (.list []) weight = .ok velocity := by
  simp [Elixir.Wyram.Character.Hit.«pushed/3», Term.list]

end Hits
