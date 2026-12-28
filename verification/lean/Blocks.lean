module

public import Shots
public import Strikes
public import Elixir.Wyram.Ability.Block

-- What a raised shield stops and when it is up, proved on the functions and floats of the game.
@[expose] public section

namespace Blocks

open Lynx Lynx.Term Numbers Limits

set_option linter.unusedSimpArgs false in
/-- One step of `Block.next/5`. `u` is how long the shield has been coming up, and `b` how long it still stays
down after it was knocked open. While that is longer than a step the shield doesn't come up at all, and the time
gets shorter by at most the step. After that it comes up while the key is held, by at most the step, and never
further than all the way. Without the key it is down at once. -/
theorem next {up down dt raise r : Term} {u b d s : Rat} (wants : Bool)
    (nu : Num up u) (nb : Num down b) (nd : Num dt d) (ns : Num raise s)
    (su : 0 ≤ u ∧ u ≤ s) (sb : 0 ≤ b ∧ b ≤ 100) (sd : 0 ≤ d ∧ d ≤ 1) (ss : s ≤ 100)
    (h : Elixir.Wyram.Ability.Block.«next/5» (Shots.bool wants) up down dt raise = .ok r) :
    ∃ t k v c, r = .tuple ⟨[t, k]⟩ ∧ Num t v ∧ Num k c ∧ 0 ≤ v ∧ v ≤ s ∧ 0 ≤ c ∧
      (d < b → v = 0 ∧ b - d - slack ≤ c) ∧ (b ≤ d → c = 0) ∧
      (wants = Bool.false → v = 0) ∧ v ≤ u + d + slack := by
  have some : (0 : Rat) < slack := by
    unfold slack
    grind
  by_cases long : d < b
  · have shut : ∃ k, r = .tuple ⟨[.float ⟨false, 0, 0⟩, k]⟩ ∧ Erlang.erlang.«-/2» down dt = .ok k := by
      simp [Elixir.Wyram.Ability.Block.«next/5», gt_num nb nd, long, Term.true, Term.false,
        Except.bind_eq_ok] at h
      obtain ⟨k, hk, rfl⟩ := h
      exact ⟨k, rfl, hk⟩
    clear h
    obtain ⟨k, rfl, hk⟩ := shut
    obtain ⟨c, nc, rc⟩ := sub_near nb nd hk (by grind) (by grind)
    have c0 := rc.nonneg (by grind)
    have ec := rc.error 200 (by grind) (by grind) (by grind)
    refine ⟨_, _, 0, c, rfl, num_nought, nc, by decide, by grind, c0, fun _ => ⟨rfl, ?_⟩,
      fun short => absurd long (Rat.not_lt.mpr short), fun _ => rfl, by grind⟩
    unfold slack
    clear rc some
    grind
  · cases wants
    · simp [Elixir.Wyram.Ability.Block.«next/5», gt_num nb nd, long, Shots.bool, Term.true, Term.false,
        Runner.differ_atoms, Runner.flag, Except.andAlso_eq] at h
      subst h
      exact ⟨_, _, 0, 0, rfl, num_nought, num_nought, by decide, by grind, by decide,
        fun more => absurd more long, fun _ => rfl, fun _ => rfl, by grind⟩
    · have rises : ∃ t, r = .tuple ⟨[t, .float ⟨false, 0, 0⟩]⟩ ∧ ∃ sum,
          Erlang.erlang.«+/2» up dt = .ok sum ∧ Erlang.erlang.«min/2» sum raise = .ok t := by
        simp [Elixir.Wyram.Ability.Block.«next/5», gt_num nb nd, long, Shots.bool, Term.true, Term.false,
          Runner.differ_atoms, Runner.flag, Except.andAlso_eq, Except.bind_eq_ok] at h
        obtain ⟨sum, hsum, t, least, rfl⟩ := h
        exact ⟨t, rfl, sum, hsum, least⟩
      clear h
      obtain ⟨t, rfl, sum, hsum, least⟩ := rises
      obtain ⟨v, nv, rv⟩ := add_near nu nd hsum (by grind) (by grind)
      have v0 := rv.nonneg (by grind)
      have ev := rv.error 200 (by grind) (by grind) (by grind)
      rw [min_num nv ns] at least
      cases least
      refine ⟨_, _, _, 0, rfl, Num.ite (p := v ≤ s) nv ns, num_nought, ?_, ?_, by decide,
        fun more => absurd more long, fun _ => rfl, fun other => (by cases other), ?_⟩ <;>
        (try unfold slack) <;> clear rv some <;> grind

/-- The steps after a shield was knocked open for `o` seconds. `sofar` holds at first, and `next` keeps it as
long as the shield is down. So it stays down until the steps took that long, up to rounding. -/
theorem opens {o b d : Rat} {n : Nat} (sofar : o - n * (d + slack) ≤ b) :
    (n * (d + slack) + d < o → d < b) ∧
      ∀ c, b - d - slack ≤ c → o - (n + 1 : Nat) * (d + slack) ≤ c := by
  refine ⟨fun early => by grind, fun c step => ?_⟩
  have one : ((n + 1 : Nat) : Rat) * (d + slack) = n * (d + slack) + (d + slack) := by
    push_cast
    grind
  grind

set_option linter.unusedSimpArgs false in
/-- `Block.knocked/5`: a covered heavy hit knocks the shield open for at least as long as it says and as the shield
says. Any other hit changes nothing. So no hit, in whatever order they come, makes it shorter than the ones before, and
the time is always one that a hit or the shield asked for. -/
theorem knocked {before opens own r : Term} {b o s : Rat} (covered heavy : Bool) (nb : Num before b)
    (no : Num opens o) (ns : Num own s)
    (h : Elixir.Wyram.Ability.Block.«knocked/5» before (Shots.bool covered) (Shots.bool heavy) opens own = .ok r) :
    ∃ v, Num r v ∧ b ≤ v ∧ (v = b ∨ v = o ∨ v = s) ∧
      ((covered && heavy) = Bool.true → o ≤ v ∧ s ≤ v) ∧ ((covered && heavy) = Bool.false → v = b) := by
  have longer := max_num no ns
  have nl : Num (if s ≤ o then opens else own) (if s ≤ o then o else s) := .ite no ns
  have longest := max_num nb nl
  cases covered <;> cases heavy <;>
    simp [Elixir.Wyram.Ability.Block.«knocked/5», Shots.bool, Term.true, Term.false, Runner.differ_atoms,
      Runner.flag, Except.andAlso_eq, longer, longest] at h <;> subst h
  · exact ⟨b, nb, by grind, by grind, by simp, by simp⟩
  · exact ⟨b, nb, by grind, by grind, by simp, by simp⟩
  · exact ⟨b, nb, by grind, by grind, by simp, by simp⟩
  · exact ⟨_, .ite nb nl, by grind, by grind, fun _ => by grind, by simp⟩

/-- `Block.up?/2`: the shield stops hits once it has come up for the whole time, and not yet when two
billionths of a second are left. -/
theorem up {up raise r : Term} {u s : Rat} (nu : Num up u) (ns : Num raise s) (ss : 0 ≤ s ∧ s ≤ 10)
    (h : Elixir.Wyram.Ability.Block.«up?/2» up raise = .ok r) :
    (s ≤ u → r = .atom "true") ∧ (u ≤ s - 1 / 500000000 → r = .atom "false") := by
  obtain ⟨e, ne, he⟩ : ∃ e, Num (.float ⟨false, 993, 332103651088021⟩) e ∧ 1 / 2000000000 ≤ e ∧
      e ≤ 1 / 900000000 := ⟨_, num_float _, by decide +kernel, by decide +kernel⟩
  simp only [Elixir.Wyram.Ability.Block.«up?/2»] at h
  generalize Term.float ⟨false, 993, 332103651088021⟩ = moment at h ne
  obtain ⟨m, hm, h⟩ := peel h
  obtain ⟨m, nm, rm⟩ := sub_near ns ne hm (by grind) (by grind)
  have em := rm.error 10 (by grind) (by grind) (by grind)
  rw [ge_num nu nm] at h
  cases h
  constructor <;> intro far
  · rw [ite_eq_left (by grind)]
    rfl
  · rw [ite_eq_right (by grind)]
    rfl

set_option linter.unusedSimpArgs false in
/-- `Block.left/2`: what a covered hit keeps is its share, up to rounding, and never more than the hit or less
than nothing. A hit that isn't covered lands whole. -/
theorem left {share r : Term} {p : Rat} (covered : Bool) (np : Num share p) (sp : 0 ≤ p ∧ p ≤ 1)
    (h : Elixir.Wyram.Ability.Block.«left/2» (Shots.bool covered) share = .ok r) :
    ∃ v, Num r v ∧ 0 ≤ v ∧ v ≤ 1 ∧ (covered = Bool.false → v = 1) ∧
      (covered = Bool.true → 1 - p - slack ≤ v ∧ v ≤ 1 - p + slack) := by
  have one := num_one
  cases covered
  · simp [Elixir.Wyram.Ability.Block.«left/2», Shots.bool, Term.true, Term.false] at h
    subst h
    exact ⟨1, one, by decide, by decide, fun _ => rfl, fun other => by cases other⟩
  · simp [Elixir.Wyram.Ability.Block.«left/2», Shots.bool, Term.true, Term.false] at h
    generalize Term.float ⟨false, 1023, 0⟩ = one' at h one
    obtain ⟨v, nv, rv⟩ := sub_near one np h (by grind) (by grind)
    have v0 := rv.nonneg (by grind)
    have v1 := rv.le one (by grind)
    have ev := rv.error 1 (by grind) (by grind) (by grind)
    refine ⟨v, nv, v0, v1, fun other => (by cases other), fun _ => ?_⟩
    unfold slack
    clear rv
    grind

/-- `Block.covered?/2`: a hit is stopped exactly when it comes from no further aside than the edge of the shield.
Both numbers are cosines, so a smaller one is further aside. -/
theorem covered {ahead least : Term} {a l : Rat} (na : Num ahead a) (nl : Num least l) :
    Elixir.Wyram.Ability.Block.«covered?/2» ahead least = .ok (Shots.bool (decide (l ≤ a))) := by
  simp only [Elixir.Wyram.Ability.Block.«covered?/2», ge_num na nl]
  by_cases near : l ≤ a <;> simp [near, Shots.bool]

/-- `Block.covers?/3`: a hit that says nothing about its way is never stopped. -/
theorem unknown (look least : Term) :
    Elixir.Wyram.Ability.Block.«covers?/3» look (.atom "nil") least = .ok (.atom "false") := by
  simp [Elixir.Wyram.Ability.Block.«covers?/3»]

/-- `Block.bash/3`: whether a press gives a bash now, and whether it goes on waiting. -/
def bash (asked ready rises : Bool) : Bool × Bool := (asked && ready, asked && !ready && rises)

/-- `Block.bash/3` answers for every state of a shield, and as `bash` says. -/
theorem bashes (asked ready rises : Bool) :
    Elixir.Wyram.Ability.Block.«bash/3» (Shots.bool asked) (Shots.bool ready) (Shots.bool rises) =
      .ok (.tuple ⟨[Shots.bool (bash asked ready rises).1, Shots.bool (bash asked ready rises).2]⟩) := by
  cases asked <;> cases ready <;> cases rises <;>
    simp [Elixir.Wyram.Ability.Block.«bash/3», bash, Shots.bool, Term.true, Term.false, Runner.differ_atoms,
      Runner.flag, Except.andAlso_eq]

/-- Nothing bashes without a press or with the shield down. A press that gave a bash waits no longer, so it never gives
a second one, and none waits for a shield that isn't coming up. A press behind a shield that is up always counts. -/
theorem once (asked ready rises : Bool) :
    ((bash asked ready rises).1 = Bool.true → asked = Bool.true ∧ ready = Bool.true ∧ (bash asked ready rises).2 = Bool.false) ∧
      ((bash asked ready rises).2 = Bool.true → asked = Bool.true ∧ rises = Bool.true) ∧
      (asked = Bool.true → ready = Bool.true → (bash asked ready rises).1 = Bool.true) := by
  cases asked <;> cases ready <;> cases rises <;> decide

/-- `Block.guards/2`: with something in both hands the shield is on the back and nowhere else, whatever else it does.
Otherwise it guards the front once it is up. So a hit never meets it twice. -/
theorem guards (both raised : Bool) :
    Elixir.Wyram.Ability.Block.«guards/2» (Shots.bool both) (Shots.bool raised) =
      .ok (.atom (if both then "back" else if raised then "front" else "nil")) := by
  cases both <;> cases raised <;>
    simp [Elixir.Wyram.Ability.Block.«guards/2», Shots.bool, Term.true, Term.false, Runner.differ_atoms,
      Runner.flag, Except.andAlso_eq]

/-- `Block.behind/1`: on the back a shield covers as much as in front, but never more than the half behind the body. -/
theorem behind {least r : Term} {l : Rat} (nl : Num least l)
    (h : Elixir.Wyram.Ability.Block.«behind/1» least = .ok r) :
    ∃ m, Num r m ∧ 0 ≤ m ∧ l ≤ m ∧ (0 ≤ l → m = l) := by
  simp only [Elixir.Wyram.Ability.Block.«behind/1»] at h
  rw [max_num nl num_nought] at h
  cases h
  exact ⟨_, .ite nl num_nought, by grind, by grind, by grind⟩

/-- Whatever a shield on the back stops comes from behind or right from the side. `a` is how far the hit comes from
behind, as a cosine, so it is `-a` ahead. A hit from ahead always lands whole, for every width of a shield. -/
theorem back {ahead least m r : Term} {a l : Rat} (na : Num ahead a) (nl : Num least l)
    (hm : Elixir.Wyram.Ability.Block.«behind/1» least = .ok m)
    (h : Elixir.Wyram.Ability.Block.«covered?/2» ahead m = .ok r) :
    (a < 0 → r = Shots.bool Bool.false) ∧ (a < l → r = Shots.bool Bool.false) := by
  obtain ⟨e, ne, e0, el, -⟩ := behind nl hm
  rw [covered na ne] at h
  cases h
  constructor <;> intro ahead <;> rw [decide_eq_false (by grind)]

end Blocks
