module

public import Limits
public import Elixir.Wyram.Character.Runner

-- Who may move a creature. These theorems hold for abilities that do anything at all: the dispatcher,
-- through which `Wyram.Character.Runner` calls them, is arbitrary.
@[expose] public section

namespace Runner

open Lynx Lynx.Term Numbers Limits

def flag (value : Bool) : Term := .atom (if value then "true" else "false")

/-- Atoms are equal when their names are. -/
theorem equal_atoms (a b : String) :
    Erlang.erlang.«==/2» (.atom a) (.atom b) = .ok (flag (decide (a = b))) := by
  unfold Erlang.erlang.«==/2» flag
  rw [equal_eq_decide, compare_atoms]
  by_cases h : a = b <;> simp [h, Term.true, Term.false]

theorem differ_atoms (a b : String) :
    Erlang.erlang.«/=/2» (.atom a) (.atom b) = .ok (flag (!decide (a = b))) := by
  unfold Erlang.erlang.«/=/2» flag
  rw [equal_eq_decide, compare_atoms]
  by_cases h : a = b <;> simp [h, Term.true, Term.false]

/-- Comparing gives true or false. -/
theorem equal_flag (a b : Term) : ∃ c, Erlang.erlang.«==/2» a b = .ok (flag c) := by
  unfold Erlang.erlang.«==/2»
  split
  · exact ⟨true, rfl⟩
  · exact ⟨false, rfl⟩

theorem differ_flag (a b : Term) : ∃ c, Erlang.erlang.«/=/2» a b = .ok (flag c) := by
  unfold Erlang.erlang.«/=/2»
  split
  · exact ⟨false, rfl⟩
  · exact ⟨true, rfl⟩

theorem key_flag {key input r : Term} (h : Erlang.erlang.«is_map_key/2» key input = .ok r) :
    ∃ c, r = flag c := by
  unfold Erlang.erlang.«is_map_key/2» at h
  cases input with
  | map entries =>
    simp only [Except.ok.injEq] at h
    subst h
    split
    · exact ⟨true, rfl⟩
    · exact ⟨false, rfl⟩
  | _ => cases h

/-- What the runner keeps of an ability. -/
structure Entry (entry : Term) (ability : String) (guard failed : Bool) : Prop where
  ability : Has entry "ability" (.atom ability)
  guard : Has entry "guard" (flag guard)
  failed : Has entry "failed" (flag failed)

/-- The phase that moves a creature whose action belongs to `owner`. -/
def moving (owner : String) (answers accept : Term) : Term :=
  .tuple ⟨[.atom "move", .atom owner, answers, accept]⟩

/-- `runs?/3`: while an action goes on, an ability that doesn't own it isn't even asked to move the
creature. A guard isn't either. -/
theorem strangers {entry turn answers accept : Term} {ability owner : String} {guard failed : Bool}
    (he : Entry entry ability guard failed) (other : ability ≠ owner)
    (named : owner ≠ "all" ∧ owner ≠ "nil") :
    Elixir.Wyram.Character.Runner.«runs?/3» entry turn (moving owner answers accept) =
      .ok (.atom "false") := by
  obtain ⟨ha, hg, hf⟩ := he
  unfold Has at ha hg hf
  cases failed <;> cases guard <;>
    simp [Elixir.Wyram.Character.Runner.«runs?/3», moving, ha, hg, hf, equal_atoms, differ_atoms, flag,
      other, named, Except.andAlso_eq, Except.orElse_eq]

/-- `runs?/3`: an ability that failed in this step runs no more in it. -/
theorem failed {entry turn run : Term} (h : Has entry "failed" (.atom "true")) :
    Elixir.Wyram.Character.Runner.«runs?/3» entry turn run = .ok (.atom "false") := by
  unfold Has at h
  simp [Elixir.Wyram.Character.Runner.«runs?/3», h]

/-- `walk/5` past abilities that don't run changes nothing. -/
theorem idle (dispatch : Dispatcher) {turn value run : Term} {rest : List Term}
    (quiet : ∀ entry ∈ rest, Elixir.Wyram.Character.Runner.«runs?/3» entry turn run = .ok (.atom "false")) :
    ∀ {passed r}, Elixir.Wyram.Character.Runner.«walk/5» dispatch (.list rest) turn passed value run = .ok r →
      r = .tuple ⟨[.list rest, turn, value]⟩ := by
  induction rest with
  | nil =>
    intro passed r h
    simp only [Elixir.Wyram.Character.Runner.«walk/5», Except.pure_eq_ok] at h
    exact (Except.ok.inj h).symm
  | cons entry rest ih =>
    intro passed r h
    have refuses := quiet entry (by simp)
    unfold Elixir.Wyram.Character.Runner.«walk/5» at h
    simp only [refuses, false_member, Except.guard_ok, Except.pure_eq_ok, Except.ok_bind,
      Except.bind_eq_ok] at h
    obtain ⟨later, -, others, hothers, h⟩ := h
    have same := ih (fun other member => quiet other (by simp [member])) hothers
    subst same
    exact (Except.ok.inj h).symm

/-- `walk/5` with one ability that may run: what it returns is what `visit/5` made of that one. With
`strangers`, only the owner of an action moves the creature. -/
theorem alone (dispatch : Dispatcher) {turn value run entry : Term} {before after : List Term}
    (first : ∀ other ∈ before, Elixir.Wyram.Character.Runner.«runs?/3» other turn run = .ok (.atom "false"))
    (last : ∀ other ∈ after, ∀ turn, Elixir.Wyram.Character.Runner.«runs?/3» other turn run = .ok (.atom "false")) :
    ∀ {passed r}, Elixir.Wyram.Character.Runner.«walk/5» dispatch (.list (before ++ entry :: after)) turn
        passed value run = .ok r →
      ∃ entry' turn' value', r = .tuple ⟨[.list (before ++ entry' :: after), turn', value']⟩ ∧
        (entry' = entry ∧ turn' = turn ∧ value' = value ∨
          ∃ passed, Elixir.Wyram.Character.Runner.«visit/5» dispatch entry turn passed value run =
            .ok (.tuple ⟨[entry', turn', value']⟩)) := by
  induction before with
  | nil =>
    intro passed r h
    unfold Elixir.Wyram.Character.Runner.«walk/5» at h
    simp only [List.nil_append, Term.list, Except.bind_eq_ok] at h
    obtain ⟨visited, ⟨runs, -, hvisited⟩, h⟩ := h
    split at h
    · rename_i entry' turn' value'
      simp only [Except.bind_eq_ok] at h
      obtain ⟨later, -, others, hothers, h⟩ := h
      have same := idle dispatch (fun other member => last other member turn') hothers
      subst same
      refine ⟨entry', turn', value', (Except.ok.inj h).symm, ?_⟩
      simp only [Except.guard_ok] at hvisited
      split at hvisited
      · cases hvisited
        exact .inl ⟨rfl, rfl, rfl⟩
      · exact .inr ⟨passed, hvisited⟩
    · cases h
  | cons other before ih =>
    intro passed r h
    have refuses := first other (by simp)
    unfold Elixir.Wyram.Character.Runner.«walk/5» at h
    simp only [List.cons_append, Term.list, refuses, false_member, Except.guard_ok, Except.pure_eq_ok,
      Except.ok_bind, Except.bind_eq_ok] at h
    obtain ⟨later, -, others, hothers, h⟩ := h
    obtain ⟨entry', turn', value', same, visits⟩ :=
      ih (fun other member => first other (by simp [member])) hothers
    subst same
    exact ⟨entry', turn', value', (Except.ok.inj h).symm, visits⟩

theorem exact_flag (a b : Term) : ∃ c, Erlang.erlang.«=:=/2» a b = .ok (flag c) := by
  unfold Erlang.erlang.«=:=/2»
  split
  · exact ⟨true, rfl⟩
  · exact ⟨false, rfl⟩

/-- `act/2` changes the action of a turn, and nothing about its motion or destination. -/
theorem act {turn before creature action r value : Term} {key : String}
    (kept : key ≠ "action" ∧ key ≠ "creature")
    (ha : Has turn "action" before) (hc : Has turn "creature" creature) (h : Has turn key value)
    (ran : Elixir.Wyram.Character.Runner.«act/2» turn action = .ok r) : Has r key value := by
  obtain ⟨-, -, -, map⟩ := hc.update creature
  obtain ⟨c, same⟩ := exact_flag action before
  unfold Has at ha hc
  simp only [Elixir.Wyram.Character.Runner.«act/2», ha, hc, same, map, flag, guard_true,
    Except.pure_eq_ok, Except.ok_bind] at ran
  cases c with
  | true =>
    simp only [ite_true, guard_true] at ran
    cases ran
    exact h
  | false =>
    simp only [Bool.false_eq_true, ite_false, guard_false] at ran
    obtain ⟨creature', -, ran⟩ := peel ran
    obtain ⟨middle, first, second⟩ := peel ran
    exact update_other kept.2 (update_other kept.1 h first) second

/-- `visit/5`: an ability that raises an error or returns something invalid leaves nothing behind but
the end of its own action. The next ability sees the motion as if this one didn't exist. -/
theorem visit (dispatch : Dispatcher) {entry turn passed value phase only answers accept r : Term}
    (h : Elixir.Wyram.Character.Runner.«visit/5» dispatch entry turn passed value
      (.tuple ⟨[phase, only, answers, accept]⟩) = .ok r) :
    ∃ mine reply entry' turn' value', r = .tuple ⟨[entry', turn', value']⟩ ∧
      Elixir.Wyram.Character.Runner.«attempt/4» dispatch mine phase value accept = .ok reply ∧
      ((∃ problem, reply = .tuple ⟨[.atom "failed", problem]⟩) → value' = value ∧
        ∃ action, Elixir.Wyram.Character.Runner.«act/2» turn action = .ok turn') ∧
      (reply = .atom "same" → entry' = entry ∧ turn' = turn ∧ value' = value) := by
  unfold Elixir.Wyram.Character.Runner.«visit/5» at h
  simp only [Except.bind_eq_ok] at h
  obtain ⟨_, -, _, -, _, -, _, -, _, -, _, -, _, -, _, -, mine, -, reply, tried, h⟩ := h
  split at h
  · cases h
    exact ⟨mine, _, _, _, _, rfl, tried, by simp, by simp⟩
  · simp only [Except.bind_eq_ok] at h
    obtain ⟨_, -, _, -, _, -, _, -, _, -, _, -, _, -, _, -, _, -, h⟩ := h
    cases h
    exact ⟨mine, _, _, _, _, rfl, tried, by simp, by simp⟩
  · simp only [Except.bind_eq_ok] at h
    obtain ⟨_, -, _, -, _, -, action, -, entry', -, turn', acted, h⟩ := h
    cases h
    exact ⟨mine, _, _, _, _, rfl, tried, fun _ => ⟨rfl, action, acted⟩, by simp⟩
  · cases h

/-- `action?/2`: an ability can start an action only where the turn is free for it or in its own
action, and only its own action. It can end an action only if that is its own. -/
theorem action {turn before next ability owner : Term} {free acting : Bool}
    (ha : Has turn "action" before) (hf : Has turn "free" (flag free))
    (hb : Has turn "ability" ability) (ho : next ≠ .atom "nil" → Has next "owner" owner)
    (acts : Elixir.Wyram.Character.Turn.«acting?/1» turn = .ok (flag acting))
    (h : Elixir.Wyram.Character.Runner.«action?/2» turn next = .ok (.atom "true")) :
    Erlang.erlang.«=:=/2» next before = .ok (.atom "true") ∨
      next = .atom "nil" ∧ acting = Bool.true ∨
      (free = Bool.true ∨ acting = Bool.true) ∧ Erlang.erlang.«==/2» owner ability = .ok (.atom "true") := by
  obtain ⟨c, hc⟩ := exact_flag next before
  unfold Has at ha hf hb ho
  cases c with
  | true => exact .inl hc
  | false =>
    right
    simp only [Elixir.Wyram.Character.Runner.«action?/2», ha, hc, flag, Bool.false_eq_true, ite_false,
      guard_false] at h
    split at h
    · left
      rw [acts] at h
      refine ⟨rfl, ?_⟩
      cases acting
      · simp [flag] at h
      · rfl
    · right
      rename_i other
      have ho := ho (fun nothing => other nothing)
      simp only [hf, acts, hb, ho, Except.pure_eq_ok, Except.ok_bind, Except.andAlso_eq_true,
        Except.orElse_eq_true] at h
      refine ⟨?_, h.2⟩
      cases free <;> cases acting <;> simp_all [flag]

/-- `react/3`, which judges every ability after the step: it refuses what `allowed?/2` refuses, and so
also what `action?/2` refuses. -/
theorem react (dispatch : Dispatcher) {turn next decided r : Term}
    (h : Elixir.Wyram.Character.Runner.«react/3» dispatch turn next decided = .ok r) :
    r = .atom "invalid" ∨ Elixir.Wyram.Character.Runner.«allowed?/2» dispatch turn next = .ok (.atom "true") := by
  unfold Elixir.Wyram.Character.Runner.«react/3» at h
  simp only [Except.bind_eq_ok] at h
  obtain ⟨fine, judged, h⟩ := h
  split at h
  · cases h
    exact .inl rfl
  · exact .inr ((Except.andAlso_eq_true _ _ _).mp judged).1
  · cases h

/-- `stay/1`: when an ability asks for it, the creature stays where the step began, at rest. Nothing else
about it changes. -/
theorem stay {creature position radius height before r : Term}
    (hp : Has creature "position" position) (hr : Has creature "radius" radius)
    (hh : Has creature "height" height) (hv : Has creature "velocity" before)
    (h : Elixir.Wyram.Character.Runner.«stay/1» creature = .ok r) :
    ∃ next below nought, r = .tuple #[next, .tuple #[position, below, radius, height]] ∧ Num nought 0 ∧
      Has next "velocity" (.tuple #[nought, nought, nought]) ∧
      ∀ key value, key ≠ "velocity" → Has creature key value → Has next key value := by
  obtain ⟨next, put, has, map⟩ := hv.update
    (.tuple #[.float ⟨Bool.false, 0, 0⟩, .float ⟨Bool.false, 0, 0⟩, .float ⟨Bool.false, 0, 0⟩])
  unfold Has at hp hr hh
  simp only [Elixir.Wyram.Character.Runner.«stay/1», map, put, guard_true, hp, hr, hh,
    Except.pure_eq_ok, Except.ok_bind] at h
  cases h
  exact ⟨next, _, _, rfl, num_nought, has, fun _ _ different h => update_other different h put⟩

end Runner
