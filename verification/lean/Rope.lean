import Elixir.Wyram.Ability.Rope
import Elixir.Wyram.Ability.Vector
import Elixir.Wyram.Ability.Hook

-- The decisions of the rope and the hook, proved on the functions that the game runs.
namespace Rope
open Lynx

-- For every length, change and limit, floats with all their rounding included: a rope that was paid out
-- is never longer than the limit, or than it was if that is more.
theorem pay (length change most paid : Term)
    (done : Elixir.Wyram.Ability.Rope.«pay/3» length change most = .ok paid) :
    ∃ limit, Erlang.erlang.«max/2» length most = .ok limit ∧
      Erlang.erlang.«=</2» paid limit = .ok Term.true := by
  simp only [Elixir.Wyram.Ability.Rope.«pay/3»] at done
  cases sum : Erlang.erlang.«+/2» length change with
  | error _ => simp [sum] at done
  | ok sum' =>
    refine ⟨_, rfl, ?_⟩
    simp only [sum, Erlang.erlang.«max/2», Erlang.erlang.«min/2», Except.ok.injEq, bind,
      Except.bind] at done
    subst done
    simp only [Erlang.erlang.«=</2», Except.ok.injEq]
    have least : ∀ a b : Term, ¬ Term.compare
        ((if (Term.compare (a.fuel b) a b).isLE = true then a else b).fuel b)
        (if (Term.compare (a.fuel b) a b).isLE = true then a else b) b = .gt := by
      intro a b
      split
      · rename_i le
        intro more
        rw [more] at le
        simp at le
      · simp
    split <;> simp <;> exact least _ _

-- With whole numbers nothing rounds, and it is exactly the shorter of the two.
theorem payExact (length change most : Int) :
    Elixir.Wyram.Ability.Rope.«pay/3» (.integer length) (.integer change) (.integer most) =
      .ok (.integer (min (length + change) (max length most))) := by
  simp [Elixir.Wyram.Ability.Rope.«pay/3»]

def paidOut (length most : Int) : List Int → Int
  | [] => length
  | change :: rest => paidOut (min (length + change) (max length most)) most rest

-- Over any number of steps: no more than the start with all that was let out, and never past the limit.
theorem paidOutLe (length most : Int) (changes : List Int) :
    paidOut length most changes ≤ length + changes.sum ∧
      paidOut length most changes ≤ max length most := by
  induction changes generalizing length with
  | nil => simp [paidOut]; omega
  | cons change rest ih =>
    have := ih (min (length + change) (max length most))
    simp only [paidOut, List.sum_cons]
    omega

-- A step that leaves the speed that `left/3` allows has the same energy as before it.
theorem energy (x y z a b c h0 h1 g : Int)
    (speed : a * a + b * b + c * c = x * x + y * y + z * z + 2 * g * h0 - 2 * g * h1) :
    ∃ e, Elixir.Wyram.Ability.Rope.«energy/3»
          (.tuple #[.integer x, .integer y, .integer z]) (.integer h0) (.integer g) = .ok e ∧
      Elixir.Wyram.Ability.Rope.«left/3» e (.integer h1) (.integer g) =
        .ok (.integer (a * a + b * b + c * c)) ∧
      Elixir.Wyram.Ability.Rope.«energy/3»
          (.tuple #[.integer a, .integer b, .integer c]) (.integer h1) (.integer g) = .ok e := by
  refine ⟨.integer (x * x + y * y + z * z + 2 * g * h0), ?_, ?_, ?_⟩
  · simp [Elixir.Wyram.Ability.Rope.«energy/3»]
  · simp [Elixir.Wyram.Ability.Rope.«left/3», speed]
  · simp only [Elixir.Wyram.Ability.Rope.«energy/3»]
    simp
    omega

-- Only a creature that the rope carries lets go with a press of jump.
theorem pressOnGround (air late : Term) :
    Elixir.Wyram.Ability.Hook.«press/3» Term.false air late = .ok (.atom "jump") := by
  simp [Elixir.Wyram.Ability.Hook.«press/3»]

-- For the others `late` decides, less a billionth of a second for rounding. The function has these two
-- answers and no third, so one press never means both.
theorem pressOnRope (air late moment : Term)
    (sub : Erlang.erlang.«-/2» late (.float ⟨false, 993, 332103651088021⟩) = .ok moment) :
    Elixir.Wyram.Ability.Hook.«press/3» Term.true air late =
      .ok (if (Term.compare (Term.fuel air moment) air moment).isGT then .atom "release"
        else .atom "jump") := by
  simp only [Elixir.Wyram.Ability.Hook.«press/3»]
  by_cases later : (Term.compare (Term.fuel air moment) air moment).isGT <;>
    simp [sub, Erlang.erlang.«>/2», later]

-- A push below the limit is added as it is. A larger one scales the velocity by the rounded square root
-- of what is allowed. Swing.pump shows that the exact root keeps the limit.
theorem pump (x y z a b c most : Int) :
    Elixir.Wyram.Ability.Rope.«pump/3» (.tuple #[.integer x, .integer y, .integer z])
        (.tuple #[.integer a, .integer b, .integer c]) (.integer most) =
      if (x + a) * (x + a) + (y + b) * (y + b) + (z + c) * (z + c) ≤
          max (x * x + y * y + z * z) most then
        .ok (.tuple #[.integer (x + a), .integer (y + b), .integer (z + c)])
      else (do
        let part ← Erlang.erlang.«//2» (.integer (max (x * x + y * y + z * z) most))
          (.integer ((x + a) * (x + a) + (y + b) * (y + b) + (z + c) * (z + c)))
        let factor ← Erlang.math.«sqrt/1» part
        let x ← Erlang.erlang.«*/2» (.integer (x + a)) factor
        let y ← Erlang.erlang.«*/2» (.integer (y + b)) factor
        let z ← Erlang.erlang.«*/2» (.integer (z + c)) factor
        .ok (.tuple #[x, y, z])) := by
  by_cases below : (x + a) * (x + a) + (y + b) * (y + b) + (z + c) * (z + c) ≤
      max (x * x + y * y + z * z) most <;>
    simp [Elixir.Wyram.Ability.Rope.«pump/3», Elixir.Wyram.Ability.Vector.«add/2»,
      Elixir.Wyram.Ability.Rope.«square/1», Elixir.Wyram.Ability.Vector.«dot/2»,
      Elixir.Wyram.Ability.Rope.«at_most/2», Elixir.Wyram.Ability.Vector.«scale/2», below]

end Rope
