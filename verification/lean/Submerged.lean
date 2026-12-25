import Liquid
import Elixir.Wyram.Engine.Submerged

/-! Blocks that stand in a liquid. The first part is about edits, the second about the flow.
All definitions come from the compiled Elixir modules. -/

open Lynx
open Elixir.Wyram.Engine.LiquidFlow Elixir.Wyram.Engine.Submerged

namespace Submerged

open Liquid (Unknown Place World beside offers)

/-! ## The table of liquids -/

/-- What the table says about a state of a liquid. Two states with the same kind can't be told
apart by the flow. `identity` may be missing. -/
structure Kind where
  level : Int
  source : Int
  falling : Term
  variants : Term
  most : Term
  identity : List Term

/-- An entry of the table that holds just this. -/
structure Entry (liquid : Term) (kind : Kind) : Prop where
  level : Term.getMapKeys [.atom "level"] liquid = [.integer kind.level]
  source : Term.getMapKeys [.atom "source"] liquid = [.integer kind.source]
  falling : Term.getMapKeys [.atom "falling"] liquid = [kind.falling]
  variants : Term.getMapKeys [.atom "variants"] liquid = [kind.variants]
  most : Term.getMapKeys [.atom "max_level"] liquid = [kind.most]
  identity : Term.getMapKeys [.atom "identity"] liquid = kind.identity

/-- The table knows the block as a state of this kind. -/
def Sees (table : Term) (id : Int) (kind : Kind) : Prop :=
  ∃ liquid, Elixir.Map.«get/2» table (.integer id) = .ok liquid ∧ Entry liquid kind

/-- What the proofs assume about the table. `submerged_test.exs` checks it for the tables that
`BlockRegistry` builds.

Air is no liquid. A state at level 0 is of the same kind as its source. Only the source has to
say which blocks can stand in it, and each of those has its own state of that same kind. Nothing
is assumed about the states that flow, so any level and the falling state are covered. -/
structure Registry (table : Term) : Prop where
  air : Unknown table (.integer 0)
  known : ∀ id : Int, Unknown table (.integer id) ∨ ∃ kind, Sees table id kind
  home : ∀ (id : Int) (kind : Kind), Sees table id kind → kind.level = 0 →
    ∃ own held, Elixir.Map.«get/2» table (.integer kind.source) = .ok own ∧ Entry own kind ∧
      Term.getMapKeys [.atom "submerged"] own = [held] ∧
      ∀ block : Int, Elixir.Map.«get/2» held (.integer block) = .ok (.atom "nil") ∨
        ∃ state : Int, Elixir.Map.«get/2» held (.integer block) = .ok (.integer state) ∧
          state ≠ kind.source ∧ Sees table state kind

/-- The place holds still liquid of this source: the source itself, or a block in it. -/
def Rests (table : Term) (id source : Int) : Prop :=
  ∃ kind, Sees table id kind ∧ kind.level = 0 ∧ kind.source = source

/-- The block is the source of a liquid. -/
def Source (table : Term) (id : Int) : Prop := Rests table id id

/-- The block can stand in this source, and `state` is the block in it. -/
def Thin (table : Term) (source block state : Int) : Prop :=
  ∃ own held, Elixir.Map.«get/2» table (.integer source) = .ok own ∧
    Term.getMapKeys [.atom "submerged"] own = [held] ∧
    Elixir.Map.«get/2» held (.integer block) = .ok (.integer state)

private theorem Entry.map {liquid : Term} {kind : Kind} (entry : Entry liquid kind) :
    ∃ entries, liquid = .map entries := by
  have level := entry.level
  cases liquid with
  | map entries => exact ⟨entries, rfl⟩
  | _ => simp [Term.getMapKeys] at level

private theorem unseen {table : Term} {id : Int} {kind : Kind}
    (unknown : Unknown table (.integer id)) (seen : Sees table id kind) : False := by
  obtain ⟨liquid, found, entry⟩ := seen
  obtain ⟨entries, rfl⟩ := entry.map
  unfold Unknown at unknown
  rw [unknown] at found
  cases found

private theorem one_kind {table : Term} {id : Int} {a b : Kind}
    (first : Sees table id a) (second : Sees table id b) :
    a.level = b.level ∧ a.source = b.source := by
  obtain ⟨liquid, found, one⟩ := first
  obtain ⟨other, again, two⟩ := second
  rw [found] at again
  cases again
  exact ⟨by simpa using one.level.symm.trans two.level,
    by simpa using one.source.symm.trans two.source⟩

private theorem one_source {table : Term} {id a b : Int}
    (first : Rests table id a) (second : Rests table id b) : a = b := by
  obtain ⟨_, one, -, rfl⟩ := first
  obtain ⟨_, two, -, rfl⟩ := second
  exact (one_kind one two).2

private theorem air_moves {table : Term} (registry : Registry table) {source : Int}
    (rests : Rests table 0 source) : False := by
  obtain ⟨_, seen, -, -⟩ := rests
  exact unseen registry.air seen

private theorem source_rests {table : Term} (registry : Registry table) {id source : Int}
    (rests : Rests table id source) : Source table source := by
  obtain ⟨kind, seen, still, rfl⟩ := rests
  obtain ⟨own, _, found, entry, -, -⟩ := registry.home id kind seen still
  exact ⟨kind, ⟨own, found, entry⟩, still, rfl⟩

/-! ## Edits -/

private theorem filled (entries : List (Term × Term)) :
    Erlang.erlang.«==/2» (.map entries) (.atom "nil") = .ok (.atom "false") := by
  simp [Erlang.erlang.«==/2»]

private theorem put_unknown {table old : Term} (id : Term) (unknown : Unknown table old) :
    «put/3» id old table = .ok id := by
  have known : Elixir.Map.«get/2» table old = .ok (.atom "nil") := unknown
  simp only [«put/3»]
  rw [known]
  simp [Erlang.erlang.«==/2»]

private theorem put_flowing {table old liquid : Term} {kind : Kind} (id : Term)
    (found : Elixir.Map.«get/2» table old = .ok liquid) (entry : Entry liquid kind)
    (flows : kind.level ≠ 0) : «put/3» id old table = .ok id := by
  obtain ⟨entries, rfl⟩ := entry.map
  simp only [«put/3»]
  rw [found]
  simp [filled, entry.level, flows]

private theorem put_over {table old liquid own held : Term} {kind : Kind} {id : Int}
    (found : Elixir.Map.«get/2» table old = .ok liquid) (entry : Entry liquid kind)
    (still : kind.level = 0)
    (home : Elixir.Map.«get/2» table (.integer kind.source) = .ok own)
    (room : Term.getMapKeys [.atom "submerged"] own = [held]) (solid : id ≠ 0) :
    «put/3» (.integer id) old table =
      (Elixir.Map.«get/2» held (.integer id) >>= fun state => «kept/2» (.integer id) state) := by
  obtain ⟨entries, rfl⟩ := entry.map
  simp only [«put/3»]
  rw [found]
  simp [filled, entry.level, still, solid, entry.source, home, room]

/-- What stays when a block is taken out of still liquid: nothing of the source itself, and the
source of a block that stood in it. -/
theorem takenOut {table : Term} {old source : Int} (rests : Rests table old source) :
    «put/3» (.integer 0) (.integer old) table =
      .ok (.integer (if old = source then 0 else source)) := by
  obtain ⟨kind, ⟨liquid, found, entry⟩, still, rfl⟩ := rests
  obtain ⟨entries, rfl⟩ := entry.map
  simp only [«put/3»]
  rw [found]
  by_cases same : old = kind.source
  · simp [filled, entry.level, still, entry.source, «left/2», same]
  · have other : ¬kind.source = old := fun back => same back.symm
    simp [filled, entry.level, still, entry.source, «left/2», same, other]

/-- A thin block that is put into still liquid stands in it, also in the place of another one. -/
theorem stands {table : Term} (registry : Registry table) {old source block state : Int}
    (rests : Rests table old source) (thin : Thin table source block state)
    (solid : block ≠ 0) :
    «put/3» (.integer block) (.integer old) table = .ok (.integer state) ∧
      Rests table state source ∧ state ≠ source := by
  obtain ⟨kind, ⟨liquid, found, entry⟩, still, rfl⟩ := rests
  obtain ⟨own, held, home, room, holds⟩ := thin
  refine ⟨?_, ?_⟩
  · rw [put_over found entry still home room solid, holds]
    simp [«kept/2»]
  · obtain ⟨_, _, home', -, room', all⟩ :=
      registry.home old kind ⟨liquid, found, entry⟩ still
    rw [home] at home'
    cases home'
    rw [room] at room'
    cases room'
    rcases all block with none | ⟨_, holds', other, seen⟩
    · rw [holds] at none
      cases none
    · rw [holds] at holds'
      cases holds'
      exact ⟨⟨kind, seen, still, rfl⟩, other⟩

/-- Putting a thin block into a source and taking it out gives back exactly that source. Taking
out once more leaves air. -/
theorem givesBack {table : Term} (registry : Registry table) {source block state : Int}
    (water : Source table source) (thin : Thin table source block state) (solid : block ≠ 0) :
    «put/3» (.integer block) (.integer source) table = .ok (.integer state) ∧
      «put/3» (.integer 0) (.integer state) table = .ok (.integer source) ∧
      «put/3» (.integer 0) (.integer source) table = .ok (.integer 0) := by
  obtain ⟨put, rests, other⟩ := stands registry water thin solid
  refine ⟨put, ?_, ?_⟩
  · rw [takenOut rests]
    simp [other]
  · rw [takenOut water]
    simp

/-- In air, in a solid block, in liquid of any level that flows and in falling liquid, a block
takes the whole place. -/
theorem wholePlace {table : Term} (registry : Registry table) {old : Int} (id : Int)
    (moves : ∀ source, ¬Rests table old source) :
    «put/3» (.integer id) (.integer old) table = .ok (.integer id) := by
  rcases registry.known old with unknown | ⟨kind, liquid, found, entry⟩
  · exact put_unknown _ unknown
  · by_cases still : kind.level = 0
    · exact absurd ⟨kind, ⟨liquid, found, entry⟩, still, rfl⟩ (moves kind.source)
    · exact put_flowing _ found entry still

/-- Taking out twice leaves air, whatever the place held. -/
theorem twice {table : Term} (registry : Registry table) (old : Int) :
    ∃ first : Int, «put/3» (.integer 0) (.integer old) table = .ok (.integer first) ∧
      «put/3» (.integer 0) (.integer first) table = .ok (.integer 0) := by
  by_cases still : ∃ source, Rests table old source
  · obtain ⟨source, rests⟩ := still
    by_cases same : old = source
    · refine ⟨0, ?_, put_unknown _ registry.air⟩
      rw [takenOut rests]
      simp [same]
    · refine ⟨source, ?_, ?_⟩
      · rw [takenOut rests]
        simp [same]
      · rw [takenOut (source_rests registry rests)]
        simp
  · exact ⟨0, wholePlace registry 0 fun source rests => still ⟨source, rests⟩,
      put_unknown _ registry.air⟩

/-- No edit makes a spring. Still liquid is there after an edit only if the same liquid was
there before, or if the edit placed it. -/
theorem noSpring {table : Term} (registry : Registry table) {id old new source : Int}
    (edit : «put/3» (.integer id) (.integer old) table = .ok (.integer new))
    (rests : Rests table new source) : Rests table id source ∨ Rests table old source := by
  by_cases still : ∃ source, Rests table old source
  · obtain ⟨own, was⟩ := still
    by_cases out : id = 0
    · subst out
      rw [takenOut was] at edit
      by_cases same : old = own
      · simp only [same, ite_true, Except.ok.injEq, Term.integer.injEq] at edit
        subst edit
        exact (air_moves registry rests).elim
      · simp only [same, ite_false, Except.ok.injEq, Term.integer.injEq] at edit
        subst edit
        cases one_source (source_rests registry was) rests
        exact Or.inr was
    · obtain ⟨kind, ⟨liquid, found, entry⟩, quiet, rfl⟩ := was
      obtain ⟨own, held, home, -, room, all⟩ :=
        registry.home old kind ⟨liquid, found, entry⟩ quiet
      rw [put_over found entry quiet home room out] at edit
      rcases all id with none | ⟨state, holds, -, seen⟩
      · rw [none] at edit
        simp [«kept/2»] at edit
        subst edit
        exact Or.inl rests
      · rw [holds] at edit
        simp [«kept/2»] at edit
        subst edit
        cases one_source ⟨kind, seen, quiet, rfl⟩ rests
        exact Or.inr ⟨kind, ⟨liquid, found, entry⟩, quiet, rfl⟩
  · rw [wholePlace registry id fun source rests => still ⟨source, rests⟩] at edit
    cases edit
    exact Or.inl rests

/-! ## The flow -/

/-- Air, or a state of a liquid that flows. -/
def Flows (table : Term) (id : Int) : Prop :=
  id = 0 ∨ ∃ kind, Sees table id kind ∧ 0 < kind.level

private theorem flows_iff {table : Term} (registry : Registry table) (id : Int) :
    «flows?/2» (.integer id) table = .ok (.atom "true") ↔ Flows table id := by
  by_cases air : id = 0
  · subst air
    simp [«flows?/2», Flows]
  · rcases registry.known id with unknown | seen
    · have known : Elixir.Map.«get/2» table (.integer id) = .ok (.atom "nil") := unknown
      have never : ¬Flows table id := by
        rintro (zero | ⟨_, seen, -⟩)
        · exact air zero
        · exact unseen unknown seen
      simp [«flows?/2», air, known, never, Erlang.erlang.«==/2»]
    · obtain ⟨kind, liquid, found, entry⟩ := seen
      have means : Flows table id ↔ 0 < kind.level := by
        constructor
        · rintro (zero | ⟨_, seen, flows⟩)
          · exact absurd zero air
          · rwa [(one_kind ⟨liquid, found, entry⟩ seen).1]
        · exact fun flows => Or.inr ⟨kind, ⟨liquid, found, entry⟩, flows⟩
      obtain ⟨entries, rfl⟩ := entry.map
      rw [means]
      simp [«flows?/2», air, found, filled, entry.level]

/-- When the region lets a step of the flow write: only over air and what flows, and only air
and what flows. -/
theorem mayWrite {table : Term} (registry : Registry table) (old new : Int) :
    «may_write?/3» (.integer old) (.integer new) table = .ok (.atom "true") ↔
      Flows table old ∧ Flows table new := by
  simp only [«may_write?/3», Lynx.Except.andAlso_eq_true, flows_iff registry]

private theorem restless {table : Term} (registry : Registry table) {id source : Int}
    (flows : Flows table id) : ¬Rests table id source := by
  intro rests
  rcases flows with rfl | ⟨_, seen, flows⟩
  · exact air_moves registry rests
  · obtain ⟨_, other, still, -⟩ := rests
    have same := (one_kind seen other).1
    omega

/-- No step of the flow takes a source or a block in it, and none makes one. This holds even if
the place has changed since the step was worked out. -/
theorem flowTakesNone {table : Term} (registry : Registry table) {old new : Int}
    (write : «may_write?/3» (.integer old) (.integer new) table = .ok (.atom "true"))
    (source : Int) : ¬Rests table old source ∧ ¬Rests table new source := by
  obtain ⟨one, two⟩ := (mayWrite registry old new).mp write
  exact ⟨restless registry one, restless registry two⟩

private theorem present (entries : List (Term × Term)) :
    Term.isMember (.map entries) [.atom "false", .atom "nil"] = .atom "false" := by
  simp

/-- The rule itself leaves still liquid as it is, whatever lies around it. -/
theorem restsStay {table : Term} {id source : Int} (rests : Rests table id source)
    (above sides : Term) : «next/4» (.integer id) above sides table = .ok (.integer id) := by
  obtain ⟨kind, ⟨liquid, found, entry⟩, still, -⟩ := rests
  obtain ⟨entries, rfl⟩ := entry.map
  simp only [«next/4»]
  rw [found]
  simp [entry.level, still, Erlang.erlang.«/=/2»]

/-- The flow sees the same in both: they are one block, or states of one kind. -/
inductive Same (table : Term) : Term → Term → Prop
  | self (block : Term) : Same table block block
  | state {a b : Int} {kind : Kind} : Sees table a kind → Sees table b kind →
      Same table (.integer a) (.integer b)

/-- The same for the places beside a cell, each with the block below it. -/
inductive Sides (table : Term) : Term → Term → Prop
  | none : Sides table .nil .nil
  | side {near near' below below' rest rest' : Term} :
      Same table near near' → Same table below below' → Sides table rest rest' →
      Sides table (.cons (.tuple ⟨[near, below]⟩) rest) (.cons (.tuple ⟨[near', below']⟩) rest')

private theorem same_liquid {a b : Term} {kind : Kind} (one : Entry a kind) (two : Entry b kind)
    (current : Term) : «same_liquid?/2» current a = «same_liquid?/2» current b := by
  simp only [«same_liquid?/2», one.source, two.source]

private theorem same_offer {a b : Term} {kind : Kind} (one : Entry a kind)
    (two : Entry b kind) : «attenuate/1» a = «attenuate/1» b := by
  obtain ⟨_, rfl⟩ := one.map
  obtain ⟨_, rfl⟩ := two.map
  simp only [«attenuate/1», Elixir.Map.«get/3», one.falling, two.falling, one.level, two.level,
    one.most, two.most, one.source, two.source, one.variants, two.variants, one.identity,
    two.identity]

private theorem support {liquid : Term} {kind : Kind} {id : Int} (solid : id ≠ 0)
    (entry : Entry liquid kind) : «supported?/2» (.integer id) liquid =
      Erlang.erlang.«==/2» (.integer kind.level) (.integer 0) := by
  obtain ⟨_, rfl⟩ := entry.map
  simp [«supported?/2», solid, entry.level]

private theorem same_near {table near near' : Term} (same : Same table near near')
    (below current : Term) :
    «side_supply/4» near below current table = «side_supply/4» near' below current table := by
  cases same with
  | self => rfl
  | state first second =>
    obtain ⟨_, found, one⟩ := first
    obtain ⟨_, found', two⟩ := second
    have liquid := same_liquid one two current
    have offer := same_offer one two
    obtain ⟨_, rfl⟩ := one.map
    obtain ⟨_, rfl⟩ := two.map
    simp only [«side_supply/4»]
    rw [found, found']
    simp [liquid, offer]

private theorem same_below {table below below' : Term} (registry : Registry table)
    (same : Same table below below') (near current : Term) :
    «side_supply/4» near below current table = «side_supply/4» near below' current table := by
  cases same with
  | self => rfl
  | @state a b _ first second =>
    have one : a ≠ 0 := fun zero => unseen registry.air (zero ▸ first)
    have two : b ≠ 0 := fun zero => unseen registry.air (zero ▸ second)
    obtain ⟨_, found, first⟩ := first
    obtain ⟨_, found', second⟩ := second
    simp [«side_supply/4», found, found', support one first, support two second]

private theorem same_sides {table sides sides' : Term} (registry : Registry table)
    (same : Sides table sides sides') (current best : Term) :
    «strongest/4» sides current table best = «strongest/4» sides' current table best := by
  induction same generalizing best with
  | none => rfl
  | @side near near' below below' _ _ one two _ ih =>
    have offer := (same_near one below current).trans (same_below registry two near' current)
    simp [«strongest/4», offer, ih]

private theorem same_above {table above above' : Term} (over : Same table above above')
    (sides current : Term) :
    «supplied/4» current above sides table = «supplied/4» current above' sides table := by
  cases over with
  | self => rfl
  | state first second =>
    obtain ⟨_, found, one⟩ := first
    obtain ⟨_, found', two⟩ := second
    have liquid := same_liquid one two current
    have top := one.variants
    have top' := two.variants
    obtain ⟨_, rfl⟩ := one.map
    obtain ⟨_, rfl⟩ := two.map
    simp only [«supplied/4»]
    rw [found, found']
    simp [liquid, top, top']

private theorem same_supply {table above above' sides sides' : Term} (registry : Registry table)
    (over : Same table above above') (around : Sides table sides sides') (current : Term) :
    «supplied/4» current above sides table = «supplied/4» current above' sides' table := by
  rw [same_above over]
  simp only [«supplied/4», same_sides registry around]

/-- The rule gives the same answer for any two surroundings that look the same to it. -/
theorem sameFlow {table above above' sides sides' : Term} (registry : Registry table)
    (over : Same table above above') (around : Sides table sides sides') (block : Term) :
    «next/4» block above sides table = «next/4» block above' sides' table := by
  simp only [«next/4», same_supply registry over around]

/-- The same world with some of its thin blocks taken out of their liquid. -/
def Alone (table : Term) (world bare : World) : Prop :=
  ∀ place, bare place = world place ∨ ∃ id source : Int,
    world place = .integer id ∧ Rests table id source ∧ bare place = .integer source

private theorem alone_same {table : Term} (registry : Registry table) {world bare : World}
    (alone : Alone table world bare) (place : Place) :
    Same table (world place) (bare place) := by
  rcases alone place with same | ⟨id, source, here, ⟨kind, seen, still, rfl⟩, there⟩
  · rw [same]
    exact Same.self _
  · rw [here, there]
    obtain ⟨own, _, found, entry, -, -⟩ := registry.home id kind seen still
    exact Same.state seen ⟨own, found, entry⟩

private theorem alone_sides {table : Term} (registry : Registry table) {world bare : World}
    (alone : Alone table world bare) (places : List Place) :
    Sides table (offers world places) (offers bare places) := by
  induction places with
  | nil => exact Sides.none
  | cons place rest ih =>
    exact Sides.side (alone_same registry alone place) (alone_same registry alone _) ih

/-- A block that stands in a source gives the places around it what the source alone gives. -/
theorem givesTheSame {table : Term} (registry : Registry table) {world bare : World}
    (alone : Alone table world bare) (block : Term) (place : Place) :
    «next/4» block (world (Liquid.above place)) (offers world (beside place)) table =
      «next/4» block (bare (Liquid.above place)) (offers bare (beside place)) table :=
  sameFlow registry (alone_same registry alone _) (alone_sides registry alone _) block

/-! ## Any play -/

/-- What one place goes through: any edits that don't place still liquid of this source, and any
steps of the flow that the region lets through, in any order. -/
inductive Play (table : Term) (source : Int) : Int → Int → Prop
  | start (first : Int) : Play table source first first
  | edit {first old id new : Int} : Play table source first old → ¬Rests table id source →
      «put/3» (.integer id) (.integer old) table = .ok (.integer new) →
      Play table source first new
  | flow {first old new : Int} : Play table source first old →
      «may_write?/3» (.integer old) (.integer new) table = .ok (.atom "true") →
      Play table source first new

/-- By any play, a place gets no source that wasn't there and wasn't poured into it. -/
theorem noSpringEver {table : Term} (registry : Registry table) {source first last : Int}
    (play : Play table source first last) (none : ¬Rests table first source) :
    ¬Rests table last source := by
  induction play with
  | start => exact none
  | edit _ poured edit ih =>
    intro rests
    exact (noSpring registry edit rests).elim poured ih
  | flow _ write => exact (flowTakesNone registry write source).2

/-! ## Such tables exist

A liquid with one level that flows (2), a falling state (3), and one thin block (5) that can
stand in its source (1) as 4. -/

private def state (level : Int) (falling : String) (rest : List (Term × Term)) : Term :=
  .map ([(.atom "level", .integer level), (.atom "source", .integer 1),
    (.atom "falling", .atom falling), (.atom "max_level", .integer 1),
    (.atom "identity", .atom "water"),
    (.atom "variants", .cons (.integer 1) (.cons (.integer 2) (.cons (.integer 3) .nil)))] ++ rest)

private def held : Term := .map [(.integer 5, .integer 4)]

private def pond : Term := state 0 "false" [(.atom "submerged", held)]

private def small : Term :=
  .map [(.integer 1, pond), (.integer 2, state 1 "false" []), (.integer 3, state 2 "true" []),
    (.integer 4, state 0 "false" [])]

private def kind (level : Int) (falling : String) : Kind where
  level := level
  source := 1
  falling := .atom falling
  variants := .cons (.integer 1) (.cons (.integer 2) (.cons (.integer 3) .nil))
  most := .integer 1
  identity := [.atom "water"]

private theorem state_entry (level : Int) (falling : String) (rest : List (Term × Term)) :
    Entry (state level falling rest) (kind level falling) := by
  constructor <;> simp [state, kind, Term.getMapKeys_single, Term.mapLookup]

private theorem look (id : Int) : Elixir.Map.«get/2» small (.integer id) =
    .ok (if id = 1 then pond else if id = 2 then state 1 "false" [] else
      if id = 3 then state 2 "true" [] else if id = 4 then state 0 "false" [] else
      .atom "nil") := by
  by_cases one : id = 1
  · simp [small, Elixir.Map.«get/2», Elixir.Map.«get/3», Term.getMapKeys_single, Term.mapLookup, one]
  by_cases two : id = 2
  · simp [small, Elixir.Map.«get/2», Elixir.Map.«get/3», Term.getMapKeys_single, Term.mapLookup, two]
  by_cases three : id = 3
  · simp [small, Elixir.Map.«get/2», Elixir.Map.«get/3», Term.getMapKeys_single, Term.mapLookup, three]
  by_cases four : id = 4
  · simp [small, Elixir.Map.«get/2», Elixir.Map.«get/3», Term.getMapKeys_single, Term.mapLookup, four]
  simp [small, Elixir.Map.«get/2», Elixir.Map.«get/3», Term.getMapKeys_single, Term.mapLookup, one,
    two, three, four]

private theorem look_held (block : Int) : Elixir.Map.«get/2» held (.integer block) =
    .ok (if block = 5 then .integer 4 else .atom "nil") := by
  by_cases five : block = 5 <;>
    simp [held, Elixir.Map.«get/2», Elixir.Map.«get/3», Term.getMapKeys_single, Term.mapLookup, five]

private theorem pond_seen : Sees small 1 (kind 0 "false") :=
  ⟨pond, by simp [look], state_entry _ _ _⟩

private theorem pond_room : Term.getMapKeys [.atom "submerged"] pond = [held] := by
  simp [pond, state, Term.getMapKeys_single, Term.mapLookup]

private theorem small_known (id : Int) :
    (id = 1 ∧ Sees small id (kind 0 "false")) ∨ (id = 2 ∧ Sees small id (kind 1 "false")) ∨
      (id = 3 ∧ Sees small id (kind 2 "true")) ∨ (id = 4 ∧ Sees small id (kind 0 "false")) ∨
      Unknown small (.integer id) := by
  by_cases one : id = 1
  · subst one
    exact Or.inl ⟨rfl, pond_seen⟩
  by_cases two : id = 2
  · subst two
    exact Or.inr (Or.inl ⟨rfl, _, by simp [look]; rfl, state_entry _ _ _⟩)
  by_cases three : id = 3
  · subst three
    exact Or.inr (Or.inr (Or.inl ⟨rfl, _, by simp [look]; rfl, state_entry _ _ _⟩))
  by_cases four : id = 4
  · subst four
    exact Or.inr (Or.inr (Or.inr (Or.inl ⟨rfl, _, by simp [look]; rfl, state_entry _ _ _⟩)))
  refine Or.inr (Or.inr (Or.inr (Or.inr ?_)))
  simp [Unknown, look, one, two, three, four]

private theorem whole_kind {table : Term} {id : Int} {a b : Kind} (first : Sees table id a)
    (second : Sees table id b) : a = b := by
  obtain ⟨liquid, found, one⟩ := first
  obtain ⟨other, again, two⟩ := second
  rw [found] at again
  cases again
  have level := one.level.symm.trans two.level
  have source := one.source.symm.trans two.source
  have falling := one.falling.symm.trans two.falling
  have variants := one.variants.symm.trans two.variants
  have most := one.most.symm.trans two.most
  have identity := one.identity.symm.trans two.identity
  cases a
  cases b
  simp_all

/-- The assumptions can be met, by a table with a flowing and a falling state and a block that
stands in the source. -/
theorem tablesExist : ∃ table, Registry table ∧ Source table 1 ∧ Thin table 1 5 4 ∧
    Flows table 2 ∧ Flows table 3 := by
  refine ⟨small, ⟨?_, ?_, ?_⟩, ⟨_, pond_seen, rfl, rfl⟩,
    ⟨pond, held, by simp [look], pond_room, by simp [look_held]⟩, ?_, ?_⟩
  · simp [Unknown, look]
  · intro id
    rcases small_known id with ⟨-, seen⟩ | ⟨-, seen⟩ | ⟨-, seen⟩ | ⟨-, seen⟩ | unknown
    · exact Or.inr ⟨_, seen⟩
    · exact Or.inr ⟨_, seen⟩
    · exact Or.inr ⟨_, seen⟩
    · exact Or.inr ⟨_, seen⟩
    · exact Or.inl unknown
  · intro id any seen still
    have same : any = kind 0 "false" := by
      rcases small_known id with ⟨-, own⟩ | ⟨-, own⟩ | ⟨-, own⟩ | ⟨-, own⟩ | unknown
      · exact whole_kind seen own
      · cases whole_kind seen own
        simp [kind] at still
      · cases whole_kind seen own
        simp [kind] at still
      · exact whole_kind seen own
      · exact (unseen unknown seen).elim
    subst same
    refine ⟨pond, held, by simp [look, kind], state_entry _ _ _, pond_room, fun block => ?_⟩
    by_cases five : block = 5
    · refine Or.inr ⟨4, by simp [look_held, five], by simp [kind], ?_⟩
      exact ⟨state 0 "false" [], by simp [look], state_entry _ _ _⟩
    · exact Or.inl (by simp [look_held, five])
  · exact Or.inr ⟨kind 1 "false", ⟨state 1 "false" [], by simp [look], state_entry _ _ _⟩,
      by simp [kind]⟩
  · exact Or.inr ⟨kind 2 "true", ⟨state 2 "true" [], by simp [look], state_entry _ _ _⟩,
      by simp [kind]⟩

end Submerged
