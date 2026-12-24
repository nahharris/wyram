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

/-- Letting go of the controls forgets the hold and the presses so far. -/
theorem released {input before : Term} {jump : Bool} {request : Int}
    (hi : Input input true jump request) :
    Elixir.Wyram.Character.Input.«press/2» input before = .ok (.tuple ⟨[input, seen false request]⟩) := by
  obtain ⟨hs, hc, -, hr⟩ := hi
  have two := hs.cons hc
  unfold Has at hr
  simp only [Elixir.Wyram.Character.Input.«press/2», two, hr, ite_true, Except.pure_eq_ok, Except.ok_bind]
  rfl

/-- A press that no step saw makes a new jump, unless Space was still seen held. Then this step sees it
released, so that the next one sees the press. -/
theorem pressed {input : Term} {held jump : Bool} {request count : Int}
    (hi : Input input false jump request) (new : count < request) :
    ∃ next, Elixir.Wyram.Character.Input.«press/2» input (seen held count) =
        .ok (.tuple ⟨[next, if held then seen false count else seen true request]⟩) ∧
      Has next "jump" (flag (!held)) := by
  obtain ⟨hs, hc, hj, hr⟩ := hi
  have two := hs.cons hc
  have three := hs.cons hr
  obtain ⟨next, put, has, map⟩ := hj.update (flag (!held))
  refine ⟨next, ?_, has⟩
  cases held <;>
    simp_all [Elixir.Wyram.Character.Input.«press/2», gt_integers, seen, flag, Except.guard_ok]

/-- Without a new press the step sees whether Space is held now. -/
theorem unchanged {input : Term} {held jump : Bool} {request count : Int}
    (hi : Input input false jump request) (old : request ≤ count) :
    Elixir.Wyram.Character.Input.«press/2» input (seen held count) =
      .ok (.tuple ⟨[input, seen jump count]⟩) := by
  obtain ⟨hs, hc, hj, hr⟩ := hi
  have two := hs.cons hc
  have three := hs.cons hr
  have no : ¬ count < request := by omega
  unfold Has at hs hj
  simp_all [Elixir.Wyram.Character.Input.«press/2», gt_integers, seen, flag, Except.guard_ok]

end Press
