import Elixir.Wyram.Engine.LiquidFlow

/-! What the engine's flow rule does with a block that is no liquid, as the brooks and the
mist of the islands are. The definitions come from the compiled Elixir module. -/

open Lynx
open Elixir.Wyram.Engine.LiquidFlow

namespace Liquid

/-- The table of liquids has nothing for this block. -/
def Unknown (table block : Term) : Prop :=
  Elixir.Map.«get/2» table block = .ok (.atom "nil")

/-- A computation that answers yes or no. -/
private def Answer (asked : Except Exception Term) : Prop :=
  asked = .ok (.atom "true") ∨ asked = .ok (.atom "false")

private theorem differs_answer (a b : Term) : Answer (Erlang.erlang.«/=/2» a b) := by
  unfold Erlang.erlang.«/=/2»
  split <;> simp [Answer]

private theorem equals_answer (a b : Term) : Answer (Erlang.erlang.«==/2» a b) := by
  unfold Erlang.erlang.«==/2»
  split <;> simp [Answer]

private theorem both_answer {left right : Except Exception Term}
    (first : Answer left) (second : Answer right) :
    Answer (Lynx.Except.andAlso left right) := by
  rcases first with rfl | rfl <;> rcases second with rfl | rfl <;> simp [Answer]

private theorem guard_true {α : Type} (body next : Unit → Except Exception α) :
    Lynx.Except.guard (.ok (.atom "true")) body next = body () := rfl

private theorem guard_false {α : Type} (body next : Unit → Except Exception α) :
    Lynx.Except.guard (.ok (.atom "false")) body next = next () := rfl

private theorem nil_differs_nil :
    Erlang.erlang.«/=/2» (.atom "nil") (.atom "nil") = .ok (.atom "false") := by
  simp [Erlang.erlang.«/=/2»]

private theorem nil_of_equals (value : Term)
    (same : Erlang.erlang.«==/2» value (.atom "nil") = .ok (.atom "true")) :
    value = .atom "nil" := by
  by_cases known : value = .atom "nil"
  · exact known
  · simp [Erlang.erlang.«==/2», known] at same

private theorem still_unknown (block table : Term)
    (still : «still?/2» block table = .ok (.atom "true")) :
    Erlang.erlang.«/=/2» block (.integer 0) = .ok (.atom "true") ∧ Unknown table block := by
  simp only [«still?/2»] at still
  obtain ⟨solid, asked⟩ := (Lynx.Except.andAlso_eq_true _ _ _).mp still
  obtain ⟨value, found, same⟩ := (Lynx.Except.bind_eq_ok _ _ _).mp asked
  rw [nil_of_equals value same] at found
  exact ⟨solid, found⟩

/-- What `still?/2` asks of a block: that it is not air, and that the table does not know
it. The catalog asks this of the blocks of every waterfall. -/
theorem stillMeans (id : Int) (table : Term) :
    «still?/2» (.integer id) table = .ok (.atom "true") ↔
      id ≠ 0 ∧ Unknown table (.integer id) := by
  constructor
  · intro still
    obtain ⟨solid, unknown⟩ := still_unknown _ _ still
    refine ⟨?_, unknown⟩
    intro air
    subst air
    simp at solid
  · rintro ⟨solid, unknown⟩
    have known : Elixir.Map.«get/2» table (.integer id) = .ok (.atom "nil") := unknown
    simp only [«still?/2»]
    rw [known]
    simp [solid]

/-- A still block stays as it is, whatever lies above it and beside it. -/
theorem stays (block above sides table : Term)
    (still : «still?/2» block table = .ok (.atom "true")) :
    «next/4» block above sides table = .ok block := by
  obtain ⟨solid, unknown⟩ := still_unknown block table still
  have known : Elixir.Map.«get/2» table block = .ok (.atom "nil") := unknown
  simp only [«next/4»]
  rw [known]
  simp [solid, nil_differs_nil]

/-- No side offers a liquid: the block beside the cell is unknown to the table, whatever
lies below it. -/
inductive Dry (table : Term) : Term → Prop
  | none : Dry table .nil
  | side {neighbor below rest : Term} : Unknown table neighbor → Dry table rest →
      Dry table (.cons (.tuple ⟨[neighbor, below]⟩) rest)

private theorem no_offer (neighbor below current table : Term)
    (unknown : Unknown table neighbor) :
    «side_supply/4» neighbor below current table = .ok (.atom "nil") := by
  have known : Elixir.Map.«get/2» table neighbor = .ok (.atom "nil") := unknown
  simp only [«side_supply/4»]
  rw [known]
  simp

private theorem stronger_nil (best : Term) : «stronger/2» (.atom "nil") best = .ok best := by
  simp [«stronger/2»]

private theorem no_supply (current table : Term) {sides : Term} (dry : Dry table sides)
    (best : Term) : «strongest/4» sides current table best = .ok best := by
  induction dry generalizing best with
  | none => simp [«strongest/4»]
  | @side neighbor below rest unknown _ ih =>
    simp [«strongest/4», no_offer neighbor below current table unknown, stronger_nil, ih]

private theorem drained (current above sides table : Term)
    (noneAbove : Unknown table above) (noneBeside : Dry table sides) :
    «supplied/4» current above sides table = .ok (.integer 0) := by
  have known : Elixir.Map.«get/2» table above = .ok (.atom "nil") := noneAbove
  simp only [«supplied/4»]
  rw [known]
  simp [no_supply current table noneBeside]

/-- Without a liquid above the cell or beside it, the rule makes no block: the cell keeps
what it has, or it becomes air. -/
theorem quiet (block above sides table result : Term)
    (noneAbove : Unknown table above) (noneBeside : Dry table sides)
    (step : «next/4» block above sides table = .ok result) :
    result = block ∨ result = .integer 0 := by
  simp only [«next/4»] at step
  obtain ⟨current, -, step⟩ := (Lynx.Except.bind_eq_ok _ _ _).mp step
  obtain ⟨truth, -, step⟩ := (Lynx.Except.bind_eq_ok _ _ _).mp step
  rcases both_answer (differs_answer truth (.atom "nil")) (differs_answer truth (.atom "false"))
    with source | flowing
  · rw [source, guard_true] at step
    exact Or.inl (by simpa using step.symm)
  · rw [flowing, guard_false] at step
    rcases both_answer (differs_answer block (.integer 0)) (equals_answer current (.atom "nil"))
      with solid | fed
    · rw [solid] at step
      exact Or.inl (by simpa using step.symm)
    · rw [fed] at step
      refine Or.inr ?_
      simpa [drained current above sides table noneAbove noneBeside] using step.symm

/-! ## The world

`LiquidSimulation.advance` reads a neighbourhood for each place and asks the rule. A region
then writes the answer only where the place still holds the block that was read. -/

/-- A place in the world: east, up and south. -/
abbrev Place := Int × Int × Int

/-- A world gives each place a block. -/
abbrev World := Place → Term

def above : Place → Place
  | (x, y, z) => (x, y + 1, z)

def below : Place → Place
  | (x, y, z) => (x, y - 1, z)

/-- The four places beside a place, in the order of the simulation. -/
def beside : Place → List Place
  | (x, y, z) => [(x + 1, y, z), (x - 1, y, z), (x, y, z + 1), (x, y, z - 1)]

/-- The blocks at some places, each with the block below it. -/
def offers (world : World) : List Place → Term
  | [] => .nil
  | place :: rest => .cons (.tuple ⟨[world place, world (below place)]⟩) (offers world rest)

/-- One step of the flow at any time and in any order. Each place keeps its block or takes
what the rule gives for it, whatever was read above it and beside it, and whenever. -/
def Step (table : Term) (before after : World) : Prop :=
  ∀ place, after place = before place ∨
    ∃ over sides, «next/4» (before place) over sides table = .ok (after place)

/-- Any number of steps. -/
inductive Flow (table : Term) : World → World → Prop
  | rest (world : World) : Flow table world world
  | step {first middle last : World} :
      Flow table first middle → Step table middle last → Flow table first last

/-- A still block stays where it is for as long as the liquids flow. -/
theorem waterStays {table : Term} {first last : World} (flow : Flow table first last)
    (place : Place) (still : «still?/2» (first place) table = .ok (.atom "true")) :
    last place = first place := by
  induction flow with
  | rest => rfl
  | step _ moved kept =>
    rcases moved place with same | ⟨over, sides, changed⟩
    · rw [same, kept]
    · rw [kept] at changed
      rw [stays (first place) over sides table still] at changed
      exact (Except.ok.inj changed).symm

/-- One round of the simulation: the answers for the neighbourhoods of one moment. -/
def Round (table : Term) (before after : World) : Prop :=
  ∀ place, after place = before place ∨
    «next/4» (before place) (before (above place)) (offers before (beside place)) table =
      .ok (after place)

private theorem dry_offers (table : Term) (world : World) (places : List Place)
    (unknown : ∀ place ∈ places, Unknown table (world place)) :
    Dry table (offers world places) := by
  induction places with
  | nil => exact Dry.none
  | cons place rest ih =>
    exact Dry.side (unknown place (by simp))
      (ih fun other member => unknown other (List.mem_cons_of_mem _ member))

/-- No round makes a liquid at a place without one above it or beside it. Such a place keeps
its block, or a liquid that flowed there dries up. -/
theorem noSource {table : Term} {before after : World} (round : Round table before after)
    (place : Place) (noneAbove : Unknown table (before (above place)))
    (noneBeside : ∀ side ∈ beside place, Unknown table (before side)) :
    after place = before place ∨ after place = .integer 0 := by
  rcases round place with same | asked
  · exact Or.inl same
  · exact quiet _ _ _ table _ noneAbove (dry_offers table before _ noneBeside) asked

end Liquid
