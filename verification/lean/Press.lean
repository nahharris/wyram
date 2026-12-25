module

public import Numbers
public import Elixir.Wyram.Character.Input

-- What `Wyram.Character.Input.edge/4` does with a press of a key that counts, for every count. `press/2`
-- asks it for each of these keys. `verification/tla/Presses.tla` uses the same rules, and shows what
-- follows when packets are late.
@[expose] public section

namespace Press

open Lynx Lynx.Term Numbers

def flag (value : Bool) : Term := .atom (if value then "true" else "false")

/-- What the owner remembers of a key. -/
def seen (held : Bool) (count : Int) : Term := .tuple ⟨[flag held, .integer count]⟩

theorem gt_integers (a b : Int) : Erlang.erlang.«>/2» (.integer a) (.integer b) =
    .ok (if b < a then .atom "true" else .atom "false") := by
  rw [Erlang.erlang.«>/2_integers»]
  rfl

/-- Letting go of the controls does not spend a pending press. -/
theorem released (held down : Bool) (request count : Int) :
    Elixir.Wyram.Character.Input.«edge/4» (flag Bool.true) (flag down) (.integer request) (seen held count) =
      .ok (.tuple ⟨[flag Bool.false, seen Bool.false count]⟩) := by
  simp [Elixir.Wyram.Character.Input.«edge/4», seen, flag]

/-- A press that no step saw makes a new one, unless the key was still seen held. Then this step sees it
released, so that the next one sees the press. -/
theorem pressed (held down : Bool) {request count : Int} (new : count < request) :
    Elixir.Wyram.Character.Input.«edge/4» (flag Bool.false) (flag down) (.integer request) (seen held count) =
      .ok (.tuple ⟨[flag (!held), if held then seen Bool.false count else seen Bool.true (count + 1)]⟩) := by
  cases held <;> simp_all [Elixir.Wyram.Character.Input.«edge/4», seen, flag]

/-- Without a new press only an uninterrupted hold keeps the key down. -/
theorem unchanged (held down : Bool) {request count : Int} (old : request ≤ count) :
    Elixir.Wyram.Character.Input.«edge/4» (flag Bool.false) (flag down) (.integer request) (seen held count) =
      .ok (.tuple ⟨[flag (held && down), seen (held && down) count]⟩) := by
  have no : ¬ count < request := by omega
  cases held <;> cases down <;>
    simp_all [Elixir.Wyram.Character.Input.«edge/4», seen, flag]

end Press
