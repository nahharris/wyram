module

public import Numbers
public import Elixir.Wyram.Character.Input

-- What `Wyram.Character.Input.press/2` does with a press of jump, for every input and every count.
-- `verification/tla/Presses.tla` uses the same rules, and shows what follows when packets are late.
@[expose] public section

namespace Press

open Lynx Lynx.Term Numbers

/-- The fields of an input that count here. -/
structure Input (input : Term) (cancel jump : Bool) (request : Int) : Prop where
  struct : Has input "__struct__" (.atom "Elixir.Wyram.Character.Input")
  cancel : Has input "cancel_actions" (.atom (if cancel then "true" else "false"))
  jump : Has input "jump" (.atom (if jump then "true" else "false"))
  request : Has input "jump_request" (.integer request)

def flag (value : Bool) : Term := .atom (if value then "true" else "false")

/-- What `press/2` remembers. -/
def seen (held : Bool) (count : Int) : Term := .tuple ⟨[flag held, .integer count]⟩

theorem gt_integers (a b : Int) : Erlang.erlang.«>/2» (.integer a) (.integer b) =
    .ok (if b < a then .atom "true" else .atom "false") := by
  rw [Erlang.erlang.«>/2_integers»]
  rfl

/-- Letting go of the controls does not spend a pending press. -/
theorem released {input : Term} {held jump : Bool} {request count : Int}
    (hi : Input input true jump request) :
    Elixir.Wyram.Character.Input.«press/2» input (seen held count) =
      .ok (.tuple ⟨[input, seen false count]⟩) := by
  obtain ⟨hs, hc, -, -⟩ := hi
  have two := hs.cons hc
  simp [Elixir.Wyram.Character.Input.«press/2», two, seen, flag]

/-- A press that no step saw makes a new jump, unless Space was still seen held. Then this step sees it
released, so that the next one sees the press. -/
theorem pressed {input : Term} {held jump : Bool} {request count : Int}
    (hi : Input input false jump request) (new : count < request) :
    ∃ next, Elixir.Wyram.Character.Input.«press/2» input (seen held count) =
        .ok (.tuple ⟨[next, if held then seen false count else seen true (count + 1)]⟩) ∧
      Has next "jump" (flag (!held)) := by
  obtain ⟨hs, hc, hj, hr⟩ := hi
  have two := hs.cons hc
  have three := hs.cons hr
  obtain ⟨next, put, has, map⟩ := hj.update (flag (!held))
  refine ⟨next, ?_, has⟩
  cases held <;>
    simp_all [Elixir.Wyram.Character.Input.«press/2», seen, flag]

/-- Without a new press only an uninterrupted hold can keep jump true. -/
theorem unchanged {input : Term} {held jump : Bool} {request count : Int}
    (hi : Input input false jump request) (old : request ≤ count) :
    ∃ next, Elixir.Wyram.Character.Input.«press/2» input (seen held count) =
        .ok (.tuple ⟨[next, seen (held && jump) count]⟩) ∧
      Has next "jump" (flag (held && jump)) := by
  obtain ⟨hs, hc, hj, hr⟩ := hi
  have two := hs.cons hc
  have three := hs.cons hr
  have no : ¬ count < request := by omega
  obtain ⟨next, put, has, map⟩ := hj.update (flag (held && jump))
  refine ⟨next, ?_, has⟩
  unfold Has at hs hj
  cases held <;> cases jump <;>
    simp_all [Elixir.Wyram.Character.Input.«press/2», seen, flag]

end Press
