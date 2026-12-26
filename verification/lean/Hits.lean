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
    | cons hit hits => simp [Elixir.Wyram.Character.Hit.«lowered?/2»] at h
  | cons one others ih =>
    intro hits h
    cases hits with
    | nil => simp [Elixir.Wyram.Character.Hit.«lowered?/2»] at h
    | cons hit hits =>
      unfold Elixir.Wyram.Character.Hit.«lowered?/2» at h
      simp only [Except.andAlso_eq_true] at h
      exact .cons h.1 (ih h.2)

theorem num_zero : Num (.integer 0) 0 := .inr ⟨0, rfl, by decide, rfl⟩

/-- `less?/2`: between nothing and what it was. A push never grows and never turns around. -/
theorem less {before now : Term} {x y : Rat} (hb : Num before x) (hn : Num now y)
    (h : Elixir.Wyram.Character.Hit.«less?/2» before now = .ok (.atom "true")) :
    0 ≤ x ∧ 0 ≤ y ∧ y ≤ x ∨ x < 0 ∧ x ≤ y ∧ y ≤ 0 := by
  simp only [Elixir.Wyram.Character.Hit.«less?/2», ge_num hb num_zero, ge_num hn num_zero,
    le_num hn hb, le_num hn num_zero, ge_num hn hb] at h
  by_cases a : 0 ≤ x <;> by_cases b : 0 ≤ y <;> by_cases c : y ≤ x <;> by_cases d : y ≤ 0 <;>
    by_cases e : x ≤ y <;> simp_all [Term.true, Term.false, Except.andAlso_eq] <;> grind

/-- `weaker?/2`: `less` in all three directions. -/
theorem weaker {x y z a b c : Term}
    (h : Elixir.Wyram.Character.Hit.«weaker?/2» (.tuple #[x, y, z]) (.tuple #[a, b, c]) =
      .ok (.atom "true")) :
    Elixir.Wyram.Character.Hit.«less?/2» x a = .ok (.atom "true") ∧
      Elixir.Wyram.Character.Hit.«less?/2» y b = .ok (.atom "true") ∧
      Elixir.Wyram.Character.Hit.«less?/2» z c = .ok (.atom "true") := by
  simp only [Elixir.Wyram.Character.Hit.«weaker?/2», Except.andAlso_eq_true] at h
  exact ⟨h.1.1, h.1.2, h.2⟩

theorem both (a b : Bool) :
    Erlang.erlang.«and/2» (flag a) (flag b) = .ok (flag (a && b)) := by
  cases a <;> cases b <;> rfl

set_option linter.unusedSimpArgs false in
/-- `lower?/2`: a hit that an ability changed keeps its part, kind and speed. It never harms more, and
its push is `weaker`. -/
theorem lower {before hit : Term} {part kind speed most strongest part' kind' speed' harm push : Term}
    {m n : Rat} (hm : Num most m) (hn : Num harm n)
    (hb : getMapKeys [.atom "harm", .atom "kind", .atom "part", .atom "push", .atom "speed"] before =
      [most, kind, part, strongest, speed])
    (hh : getMapKeys [.atom "__struct__", .atom "harm", .atom "kind", .atom "part", .atom "push",
      .atom "speed"] hit = [.atom "Elixir.Wyram.Character.Hit", harm, kind', part', push, speed'])
    (h : Lower before hit) :
    Erlang.erlang.«=:=/2» hit before = .ok (.atom "true") ∨
      Erlang.erlang.«=:=/2» kind' kind = .ok (.atom "true") ∧
      Erlang.erlang.«=:=/2» part' part = .ok (.atom "true") ∧
      Erlang.erlang.«=:=/2» speed' speed = .ok (.atom "true") ∧
      n ≤ m ∧ Elixir.Wyram.Character.Hit.«weaker?/2» strongest push = .ok (.atom "true") := by
  obtain ⟨c, hc⟩ := exact_flag hit before
  cases c with
  | true => exact .inl hc
  | false =>
    right
    unfold Lower at h
    simp only [Elixir.Wyram.Character.Hit.«lower?/2», hc, flag, Bool.false_eq_true, ite_false,
      guard_false, hb, hh, le_num hn hm] at h
    obtain ⟨k, hk⟩ := exact_flag kind' kind
    obtain ⟨p, hp⟩ := exact_flag part' part
    obtain ⟨s, hs⟩ := exact_flag speed' speed
    simp only [hk, hp, hs, both, Except.ok_bind] at h
    cases all : (k && (p && s)) with
    | false =>
      rw [all] at h
      simp [flag, guard_false] at h
    | true =>
      simp only [all, flag, ite_true, guard_true, Except.andAlso_eq_true] at h
      simp only [Bool.and_eq_true] at all
      obtain ⟨rfl, rfl, rfl⟩ := all
      refine ⟨hk, hp, hs, ?_, h.2⟩
      by_cases le : n ≤ m
      · exact le
      · have small := h.1.2
        simp [le, Term.true, Term.false] at small

/-- `pushed/3`: without a hit nothing moves. -/
theorem still (velocity weight : Term) :
    Elixir.Wyram.Character.Hit.«pushed/3» velocity (.list []) weight = .ok velocity := by
  simp [Elixir.Wyram.Character.Hit.«pushed/3»]

/-- One direction of a body at the speed `x`, pushed by `a` at the weight `w`, with two roundings. -/
def Moves (x a w : Rat) (speed : FiniteFloat) : Prop :=
  w ≠ 0 ∧ ∃ part, FiniteFloat.Rounds (a / w) part ∧ FiniteFloat.Rounds (x + part.toRat) speed

/-- `pushed/3`: a hit adds its push, divided by the weight, in every direction. -/
theorem pushed {hit weight r vx vy vz px py pz : Term} {x y z a b c w : Rat} (hx : Num vx x)
    (hy : Num vy y) (hz : Num vz z) (ha : Num px a) (hb : Num py b) (hc : Num pz c)
    (hw : Num weight w) (push : Has hit "push" (.tuple #[px, py, pz]))
    (h : Elixir.Wyram.Character.Hit.«pushed/3» (.tuple #[vx, vy, vz]) (.list [hit]) weight = .ok r) :
    ∃ sx sy sz, r = .tuple #[.float sx, .float sy, .float sz] ∧
      Moves x a w sx ∧ Moves y b w sy ∧ Moves z c w sz := by
  unfold Has at push
  unfold Elixir.Wyram.Character.Hit.«pushed/3» at h
  simp only [push, Except.bind_eq_ok] at h
  obtain ⟨_, dx, _, ax, _, dy, _, ay, _, dz, _, az, h⟩ := h
  obtain ⟨no, qx, rfl, rx⟩ := div_num ha hw dx
  obtain ⟨-, qy, rfl, ry⟩ := div_num hb hw dy
  obtain ⟨-, qz, rfl, rz⟩ := div_num hc hw dz
  obtain ⟨sx, rfl, ex⟩ := add_num hx (num_float qx) (.inr ⟨_, rfl⟩) ax
  obtain ⟨sy, rfl, ey⟩ := add_num hy (num_float qy) (.inr ⟨_, rfl⟩) ay
  obtain ⟨sz, rfl, ez⟩ := add_num hz (num_float qz) (.inr ⟨_, rfl⟩) az
  cases (still _ weight).symm.trans h
  exact ⟨sx, sy, sz, rfl, ⟨no, qx, rx, ex⟩, ⟨no, qy, ry, ey⟩, ⟨no, qz, rz, ez⟩⟩

end Hits
