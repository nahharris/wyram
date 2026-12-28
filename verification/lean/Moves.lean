module

public import Runner
public import Shots
public import Elixir.Wyram.Ability.Blow

-- Which attack the movement of a body gives, proved on the function that the game runs.
@[expose] public section

namespace Moves
open Lynx

/-- The attack for the kind of the action, or "nil" without one, and what the body does. -/
def attack (kind : String) (grounded carried prone fresh runs : Bool) : String :=
  if kind = "slide" then "slide"
  else if kind = "swim" ∨ kind = "fly" then "stand"
  else if grounded then (if prone then "crawl" else if fresh then "roll" else if runs then "run" else "stand")
  else (if carried then "rope" else "air")

/-- `Blow.which/6` answers for every state of a body. Without an answer the ability would fail, and the
key would do nothing. -/
theorem which (kind : String) (grounded carried prone fresh runs : Bool) :
    Elixir.Wyram.Ability.Blow.«which/6» (.atom kind) (Shots.bool grounded) (Shots.bool carried) (Shots.bool prone)
      (Shots.bool fresh) (Shots.bool runs) = .ok (.atom (attack kind grounded carried prone fresh runs)) := by
  by_cases slides : kind = "slide"
  · subst slides
    cases grounded <;> cases carried <;> cases prone <;> cases fresh <;> cases runs <;>
      simp [Elixir.Wyram.Ability.Blow.«which/6», attack, Shots.bool]
  by_cases swims : kind = "swim"
  · subst swims
    cases grounded <;> cases carried <;> cases prone <;> cases fresh <;> cases runs <;>
      simp [Elixir.Wyram.Ability.Blow.«which/6», attack, Shots.bool]
  by_cases flies : kind = "fly"
  · subst flies
    cases grounded <;> cases carried <;> cases prone <;> cases fresh <;> cases runs <;>
      simp [Elixir.Wyram.Ability.Blow.«which/6», attack, Shots.bool]
  cases grounded <;> cases carried <;> cases prone <;> cases fresh <;> cases runs <;>
    simp [Elixir.Wyram.Ability.Blow.«which/6», attack, Shots.bool, slides, swims, flies]

/-- The answer is always one of the seven that the abilities have settings and poses for. -/
theorem always (kind : String) (grounded carried prone fresh runs : Bool) :
    attack kind grounded carried prone fresh runs ∈ ["stand", "run", "air", "slide", "crawl", "roll", "rope"] := by
  unfold attack
  repeat' split
  all_goals simp

/-- A stomp or a kick on a rope never comes from a body on the ground, and an attack that needs the ground
never from one in the air. A body that lies on the ground never gets an attack made for one that stands: its
arms would reach below the ground and lift it. -/
theorem places (kind : String) (grounded carried prone fresh runs : Bool) :
    (attack kind grounded carried prone fresh runs = "air" → grounded = false ∧ carried = false) ∧
    (attack kind grounded carried prone fresh runs = "rope" → grounded = false ∧ carried = true) ∧
    (attack kind grounded carried prone fresh runs = "roll" → grounded = true ∧ prone = false ∧ fresh = true) ∧
    (attack kind grounded carried prone fresh runs = "run" → grounded = true ∧ prone = false ∧ runs = true) ∧
    (attack kind grounded carried prone fresh runs = "crawl" → grounded = true ∧ prone = true) ∧
    (attack kind true carried true fresh runs = "stand" → kind = "swim" ∨ kind = "fly") ∧
    (attack kind grounded carried prone fresh runs = "slide" ↔ kind = "slide") := by
  unfold attack
  by_cases slides : kind = "slide" <;> by_cases other : kind = "swim" ∨ kind = "fly" <;>
    cases grounded <;> cases carried <;> cases prone <;> cases fresh <;> cases runs <;> simp [slides, other]

/-- Whoever comes out of a roll at a run still gets the attack out of a roll. -/
theorem first (carried runs : Bool) : attack "nil" true carried false true runs = "roll" := by
  simp [attack]

/-- Every attack can happen. -/
theorem each :
    attack "nil" true false false false false = "stand" ∧ attack "nil" true false false false true = "run" ∧
    attack "nil" false false false false false = "air" ∧ attack "slide" true false false false true = "slide" ∧
    attack "nil" true false false true false = "roll" ∧ attack "nil" false true false false false = "rope" ∧
    attack "nil" true false true true true = "crawl" := by
  decide

end Moves
