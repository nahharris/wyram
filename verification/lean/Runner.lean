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
the end of its own action. The action of another ability goes on, and the next one sees the motion as if
this one didn't exist. Of one that worked, `carry/3` decides what the next one sees. -/
theorem visit (dispatch : Dispatcher) {entry turn passed value phase only answers accept r before ability : Term}
    (ha : Has turn "action" before) (he : Has entry "ability" ability)
    (h : Elixir.Wyram.Character.Runner.«visit/5» dispatch entry turn passed value
      (.tuple ⟨[phase, only, answers, accept]⟩) = .ok r) :
    ∃ mine reply entry' turn' value', r = .tuple ⟨[entry', turn', value']⟩ ∧
      Elixir.Wyram.Character.Runner.«attempt/4» dispatch mine phase value accept = .ok reply ∧
      ((∃ problem, reply = .tuple ⟨[.atom "failed", problem]⟩) → value' = value ∧
        ∃ owner own, Elixir.Wyram.Character.Runner.«owner/1» before = .ok owner ∧
          Erlang.erlang.«==/2» owner ability = .ok (flag own) ∧
          Elixir.Wyram.Character.Runner.«act/2» turn (if own then .atom "nil" else before) = .ok turn') ∧
      (∀ next, reply = .tuple ⟨[.atom "ok", next, value']⟩ →
        Elixir.Wyram.Character.Runner.«carry/3» turn next phase = .ok turn') ∧
      (reply = .atom "same" → entry' = entry ∧ turn' = turn ∧ value' = value) := by
  unfold Has at ha he
  simp only [Elixir.Wyram.Character.Runner.«visit/5», ha, he, Except.pure_eq_ok, Except.ok_bind] at h
  split at h
  · simp only [Except.bind_eq_ok] at h
    obtain ⟨_, -, _, -, _, -, _, -, _, -, mine, -, reply, tried, h⟩ := h
    split at h
    · cases h
      exact ⟨mine, _, _, _, _, rfl, tried, by simp, by simp, by simp⟩
    · simp only [Except.bind_eq_ok] at h
      obtain ⟨_, -, turn', carried, h⟩ := h
      cases h
      refine ⟨mine, _, _, _, _, rfl, tried, by simp, fun next same => ?_, by simp⟩
      cases same
      exact carried
    · simp only [Except.bind_eq_ok] at h
      obtain ⟨owner, owned, action, ends, entry', -, turn', acted, h⟩ := h
      cases h
      obtain ⟨own, same⟩ := equal_flag owner ability
      refine ⟨mine, _, _, _, _, rfl, tried, fun _ => ⟨rfl, owner, own, owned, same, ?_⟩, by simp, by simp⟩
      obtain ⟨_, eq, ends⟩ := ends
      rw [same] at eq
      cases eq
      cases own <;> (simp [flag] at ends; subst ends; simpa using acted)
    · cases h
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

theorem true_truth : Lynx.Except.andAlso (Erlang.erlang.«/=/2» (.atom "true") (.atom "nil"))
    (Erlang.erlang.«/=/2» (.atom "true") (.atom "false")) = .ok (.atom "true") := by
  simp [differ_atoms, flag, Except.andAlso_eq]

theorem false_truth : Lynx.Except.andAlso (Erlang.erlang.«/=/2» (.atom "false") (.atom "nil"))
    (Erlang.erlang.«/=/2» (.atom "false") (.atom "false")) = .ok (.atom "false") := by
  simp [differ_atoms, flag, Except.andAlso_eq]

/-- What others see of a motion after the step. -/
structure Shown (motion velocity cue mode : Term) : Prop where
  velocity : Has motion "velocity" velocity
  cue : Has motion "cue" cue
  mode : Has motion "mode" mode

/-- `same_reaction?/2` compares just that. -/
theorem same_reaction {before motion v c m v' c' m' : Term} (hb : Shown before v c m)
    (hn : Shown motion v' c' m') :
    ∃ same, Elixir.Wyram.Character.Runner.«same_reaction?/2» before motion = .ok (flag same) ∧
      (same = Bool.true → Erlang.erlang.«==/2» v v' = .ok (.atom "true") ∧
        Erlang.erlang.«==/2» c c' = .ok (.atom "true") ∧ Erlang.erlang.«==/2» m m' = .ok (.atom "true")) := by
  obtain ⟨hv, hc, hm⟩ := hb
  obtain ⟨hv', hc', hm'⟩ := hn
  unfold Has at hv hc hm hv' hc' hm'
  obtain ⟨one, first⟩ := equal_flag v v'
  obtain ⟨two, second⟩ := equal_flag c c'
  obtain ⟨three, third⟩ := equal_flag m m'
  refine ⟨one && two && three, ?_, ?_⟩
  · simp only [Elixir.Wyram.Character.Runner.«same_reaction?/2», hv, hc, hm, hv', hc', hm', first,
      second, third, Except.pure_eq_ok, Except.ok_bind]
    cases one <;> cases two <;> cases three <;> simp [flag, Except.andAlso_eq]
  · rw [first, second, third]
    cases one <;> cases two <;> cases three <;> simp [flag]

/-- `react/3`: during the action of another ability, and once an ability has decided, no other one changes
the speed, the mode or the cue. It neither owns the action now nor when it returns. -/
theorem kept (dispatch : Dispatcher)
    {turn next decided r before after motion motion' v c m v' c' m' : Term}
    (hm : Has turn "motion" motion) (hn : Has next "motion" motion')
    (ha : Has turn "action" before) (hna : Has next "action" after)
    (hs : Shown motion v c m) (hs' : Shown motion' v' c' m')
    (stranger : Elixir.Wyram.Character.Turn.«acting?/1» turn = .ok (.atom "false"))
    (still : ∀ turn', Erlang.maps.«update/3» (.atom "action") after turn = .ok turn' →
      Elixir.Wyram.Character.Turn.«acting?/1» turn' = .ok (.atom "false"))
    (busy : Erlang.erlang.«==/2» before (.atom "nil") = .ok (.atom "false") ∨ decided = .atom "true")
    (h : Elixir.Wyram.Character.Runner.«react/3» dispatch turn next decided = .ok r) :
    r = .atom "invalid" ∨ ∃ next', r = .tuple ⟨[.atom "ok", next', decided]⟩ ∧
      (Has next' "motion" motion ∨ next' = next ∧ Erlang.erlang.«==/2» v v' = .ok (.atom "true") ∧
        Erlang.erlang.«==/2» c c' = .ok (.atom "true") ∧ Erlang.erlang.«==/2» m m' = .ok (.atom "true")) := by
  obtain ⟨same, compared, means⟩ := same_reaction hs hs'
  obtain ⟨turn', put, -, map⟩ := ha.update after
  have still := still turn' put
  obtain ⟨next', put', has, map'⟩ := hn.update motion
  have taken : Lynx.Except.andAlso (Erlang.erlang.«==/2» before (.atom "nil"))
      (Erlang.erlang.«not/1» decided) = .ok (.atom "false") := by
    rcases busy with other | rfl
    · rw [other]
      rfl
    · obtain ⟨c, hc⟩ := equal_flag before (.atom "nil")
      rw [hc]
      cases c <;> rfl
  unfold Has at hm hn ha hna
  simp only [Elixir.Wyram.Character.Runner.«react/3», hm, hn, ha, hna, map, map', put, put', stranger,
    still, compared, taken, guard_true, Except.pure_eq_ok, Except.ok_bind] at h
  obtain ⟨fine, -, h⟩ := peel h
  split at h
  · cases h
    exact .inl rfl
  · cases same with
    | true =>
      simp only [flag, ite_true, true_truth, guard_true] at h
      cases h
      obtain ⟨one, two, three⟩ := means rfl
      exact .inr ⟨_, rfl, .inr ⟨rfl, one, two, three⟩⟩
    | false =>
      have neither : ∀ strict, Lynx.Except.orElse (.ok (.atom "false")) (.ok (.atom "false")) strict =
          .ok (.atom "false") := by intro strict; cases strict <;> rfl
      simp only [flag, Bool.false_eq_true, ite_false, false_truth, guard_false, neither,
        Except.ok_bind] at h
      cases h
      exact .inr ⟨_, rfl, .inl has⟩
  · cases h

/-- `carry/3` after `arrive/1`: an ability that looks where the step ends, such as a guard during the
action of another one, changes that end and the action. The rest of the turn stays, also the motion. -/
theorem arrives {turn next r before after creature old to : Term} (ha : Has turn "action" before)
    (hc : Has turn "creature" creature) (hd : Has turn "destination" old) (hna : Has next "action" after)
    (hnd : Has next "destination" to)
    (h : Elixir.Wyram.Character.Runner.«carry/3» turn next (.atom "arrive") = .ok r) {key : String}
    {value : Term} (other : key ≠ "destination" ∧ key ≠ "action" ∧ key ≠ "creature")
    (has : Has turn key value) : Has r key value := by
  obtain ⟨turn', put, -, map⟩ := hd.update to
  have no : isMember (.atom "arrive") [.atom "move", .atom "settle"] = .atom "false" := by rfl
  have ha' := update_other (by decide) ha put
  have hc' := update_other (by decide) hc put
  unfold Has at hna hnd
  simp only [Elixir.Wyram.Character.Runner.«carry/3», no, hna, hnd, map, put, guard_false, guard_true,
    Except.pure_eq_ok, Except.ok_bind] at h
  exact act other.2 ha' hc' (update_other other.1 has put) h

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
