module

public import Limits
public import Elixir.Wyram.Character.Strike

-- What speed and rest make of a strike, proved on the functions and the floats of the game.
@[expose] public section

namespace Strikes

open Lynx Lynx.Term Lynx.Term.FiniteFloat Numbers Limits

theorem num_one : Num (.float ⟨false, 1023, 0⟩) 1 := .inl ⟨_, rfl, by decide +kernel⟩
theorem num_five : Num (.float ⟨false, 1025, 1125899906842624⟩) 5 := .inl ⟨_, rfl, by decide +kernel⟩
theorem num_span : Num (.float ⟨false, 1027, 2533274790395904⟩) 25 := .inl ⟨_, rfl, by decide +kernel⟩
theorem num_two : Num (.integer 2) 2 := .inr ⟨2, rfl, by decide, rfl⟩

/-- `Strike.gain/1`: speed never makes a strike weaker and never more than doubles it. Walking speed adds
nothing, 30 blocks per second double it, and in between it grows evenly. -/
theorem gain {closing r : Term} {c : Rat} (nc : Num closing c) (sc : -1000 ≤ c ∧ c ≤ 1000)
    (h : Elixir.Wyram.Character.Strike.«gain/1» closing = .ok r) :
    ∃ v, Num r v ∧ 1 ≤ v ∧ v ≤ 2 ∧ (c ≤ 5 → v = 1) ∧ (30 ≤ c → v = 2) ∧
      (5 ≤ c → c ≤ 30 → 1 + (c - 5) / 25 - slack ≤ v ∧ v ≤ 1 + (c - 5) / 25 + slack) := by
  simp only [Elixir.Wyram.Character.Strike.«gain/1», Except.bind_eq_ok] at h
  have nought := num_nought
  have one := num_one
  have five := num_five
  have span := num_span
  generalize Term.float ⟨false, 0, 0⟩ = zero at h nought
  generalize Term.float ⟨false, 1023, 0⟩ = one' at h one
  generalize Term.float ⟨false, 1025, 1125899906842624⟩ = five' at h five
  generalize Term.float ⟨false, 1027, 2533274790395904⟩ = span' at h span
  obtain ⟨more, hmore, part, hpart, least, hleast, most, hmost, h⟩ := h
  obtain ⟨more, nmore, rmore⟩ := sub_near nc five hmore (by grind) (by grind)
  have emore := rmore.error 1100 (by grind) (by grind) (by grind)
  have more0 : c ≤ 5 → more ≤ 0 := fun slow => rmore.nonpos (by grind)
  have more1 : 30 ≤ c → 25 ≤ more := fun fast => rmore.ge span (by grind)
  obtain ⟨-, part, npart, rpart⟩ := div_near nmore span hpart
  have epart := rpart.error 100 (by grind) (by grind) (by grind)
  have part0 : more ≤ 0 → part ≤ 0 := fun slow => rpart.nonpos (by grind)
  have part1 : 25 ≤ more → 1 ≤ part := fun fast => rpart.ge one (by grind)
  rw [max_num npart nought] at hleast
  cases hleast
  have nleast := Num.ite (p := 0 ≤ part) npart nought
  rw [min_num nleast one] at hmost
  cases hmost
  have nmost := Num.ite (p := (if 0 ≤ part then part else 0) ≤ 1) nleast one
  obtain ⟨added, eadded⟩ : ∃ a, a = (if (if 0 ≤ part then part else 0) ≤ 1 then
    (if 0 ≤ part then part else 0) else 1) := ⟨_, rfl⟩
  rw [← eadded] at nmost
  have inside : 0 ≤ added ∧ added ≤ 1 := by grind
  obtain ⟨v, nv, rv⟩ := add_near one nmost h (by grind) (by grind)
  have low := rv.ge one (by grind)
  have high := rv.le num_two (by grind)
  have ev := rv.error 2 (by grind) (by grind) (by grind)
  have none : added = 0 → v ≤ 1 := fun e => rv.le one (by grind)
  have all : added = 1 → 2 ≤ v := fun e => rv.ge num_two (by grind)
  refine ⟨v, nv, low, high, ?_, ?_, ?_⟩
  · intro slow
    have := part0 (more0 slow)
    grind
  · intro fast
    have := part1 (more1 fast)
    grind
  · intro a b
    unfold slack
    clear rmore rpart rv
    grind

/-- `Strike.strength/3`: an early strike keeps at least `weakest` of its strength, and it never gets
stronger than a whole one. A strike after the whole `cooldown` is a whole one, up to two roundings. -/
theorem strength {since cooldown weakest r : Term} {s k w : Rat} (ns : Num since s)
    (nk : Num cooldown k) (nw : Num weakest w) (ss : 0 ≤ s) (sk : 0 < k) (sw : 0 ≤ w ∧ w ≤ 1)
    (h : Elixir.Wyram.Character.Strike.«strength/3» since cooldown weakest = .ok r) :
    ∃ v, Num r v ∧ w ≤ v ∧ v ≤ 1 + slack ∧ (k ≤ s → 1 - slack ≤ v) := by
  simp only [Elixir.Wyram.Character.Strike.«strength/3», Except.bind_eq_ok] at h
  have one := num_one
  generalize Term.float ⟨false, 1023, 0⟩ = one' at h one
  obtain ⟨part, hpart, rested, hrested, rest, hrest, square, hsquare, gained, hgained, h⟩ := h
  obtain ⟨-, part, npart, rpart⟩ := div_near ns nk hpart
  have part0 := rpart.nonneg (div_nonneg ss (by grind))
  have part1 : k ≤ s → 1 ≤ part := by
    intro long
    refine rpart.ge one ?_
    have back : s / k * k = s := Rat.div_mul_cancel (by grind)
    apply Decidable.byContradiction
    intro less
    have := Rat.mul_pos (show 0 < 1 - s / k by grind) sk
    grind
  rw [min_num npart one] at hrested
  cases hrested
  have nrested := Num.ite (p := part ≤ 1) npart one
  obtain ⟨q, eq⟩ : ∃ q, q = (if part ≤ 1 then part else 1) := ⟨_, rfl⟩
  rw [← eq] at nrested
  have inside : 0 ≤ q ∧ q ≤ 1 := by grind
  have qq0 := Rat.mul_nonneg inside.1 inside.1
  have qq1 := Rat.mul_le_mul_of_nonneg_left inside.2 inside.1
  obtain ⟨rest, nrest, rrest⟩ := sub_near one nw hrest (by grind) (by grind)
  have rest0 := rrest.nonneg (by grind)
  have rest1 := rrest.le one (by grind)
  have erest := rrest.error 1 (by grind) (by grind) (by grind)
  obtain ⟨square, nsquare, rsquare⟩ := mul_near nrested nrested hsquare (by grind) (by grind)
  have square0 := rsquare.nonneg qq0
  have square1 := rsquare.le one (by grind)
  have whole : q = 1 → 1 ≤ square := fun e => rsquare.ge one (by subst e; grind)
  have some0 := Rat.mul_nonneg rest0 square0
  have some1 := Rat.mul_le_mul_of_nonneg_left square1 rest0
  obtain ⟨gained, ngained, rgained⟩ := mul_near nrest nsquare hgained (by grind) (by grind)
  have gained0 := rgained.nonneg some0
  have gained1 := rgained.le nrest (by grind)
  have full : square = 1 → rest ≤ gained := fun e => rgained.ge nrest (by subst e; grind)
  obtain ⟨v, nv, rv⟩ := add_near nw ngained h (by grind) (by grind)
  have low := rv.ge nw (by grind)
  have ev := rv.error 4 (by grind) (by grind) (by grind)
  unfold slack
  refine ⟨v, nv, low, by grind, fun long => ?_⟩
  have := part1 long
  have := whole (by grind)
  have := full (by grind)
  grind

/-- `Strike.strength/3` with no rest at all, as right after a weapon is drawn: exactly the weakest part. By
`strength` nothing is weaker, so putting a weapon away and drawing it again never helps. -/
theorem drawn {since cooldown weakest r : Term} {k w : Rat} (ns : Num since 0)
    (nk : Num cooldown k) (nw : Num weakest w) (sw : 0 ≤ w ∧ w ≤ 1)
    (h : Elixir.Wyram.Character.Strike.«strength/3» since cooldown weakest = .ok r) :
    Num r w := by
  simp only [Elixir.Wyram.Character.Strike.«strength/3», Except.bind_eq_ok] at h
  have one := num_one
  generalize Term.float ⟨false, 1023, 0⟩ = one' at h one
  obtain ⟨part, hpart, rested, hrested, rest, hrest, square, hsquare, gained, hgained, h⟩ := h
  obtain ⟨-, part, npart, rpart⟩ := div_near ns nk hpart
  have none : (0 : Rat) / k = 0 := by rw [Rat.div_def, Rat.zero_mul]
  rw [none] at rpart
  have part0 := rpart.nonneg (by grind)
  have part1 := rpart.nonpos (by grind)
  have e : part = 0 := by grind
  subst e
  rw [min_num npart one, ite_eq_left (show (0 : Rat) ≤ 1 by grind)] at hrested
  cases hrested
  obtain ⟨rest, nrest, rrest⟩ := sub_near one nw hrest (by grind) (by grind)
  have rest0 := rrest.nonneg (by grind)
  have rest1 := rrest.le one (by grind)
  obtain ⟨square, nsquare, rsquare⟩ := mul_near npart npart hsquare (by grind) (by grind)
  have square0 := rsquare.nonneg (by grind)
  have square1 := rsquare.nonpos (by grind)
  have e : square = 0 := by grind
  subst e
  obtain ⟨gained, ngained, rgained⟩ := mul_near nrest nsquare hgained (by grind) (by grind)
  have gained0 := rgained.nonneg (by grind)
  have gained1 := rgained.nonpos (by grind)
  have e : gained = 0 := by grind
  subst e
  obtain ⟨v, nv, rv⟩ := add_near nw ngained h (by grind) (by grind)
  have low := rv.ge nw (by grind)
  have high := rv.le nw (by grind)
  have e : v = w := by grind
  exact e ▸ nv

/-- `Strike.within_arc/2`: a sweep never turns further than half of its arc to either side, and nothing in
the arc is closer to the target than where it turns. A target inside of the arc is met exactly. -/
theorem within_arc {off half r : Term} {o a : Rat} (no : Num off o) (na : Num half a) (sa : 0 ≤ a)
    (h : Elixir.Wyram.Character.Strike.«within_arc/2» off half = .ok r) :
    ∃ v, Num r v ∧ -a ≤ v ∧ v ≤ a ∧ (-a ≤ o → o ≤ a → v = o) ∧
      (∀ x, -a ≤ x → x ≤ a → (o < v → v ≤ x) ∧ (v < o → x ≤ v)) := by
  simp only [Elixir.Wyram.Character.Strike.«within_arc/2», Except.bind_eq_ok] at h
  obtain ⟨other, hother, most, hmost, h⟩ := h
  have nother := neg_num na hother
  rw [max_num no nother] at hmost
  cases hmost
  have nmost := Num.ite (p := -a ≤ o) no nother
  rw [min_num nmost na] at h
  cases h
  have nv := Num.ite (p := (if -a ≤ o then o else -a) ≤ a) nmost na
  refine ⟨_, nv, ?_, ?_, ?_, ?_⟩ <;> grind

/-- `Strike.strength/4`: whoever a missed strike left open strikes with exactly the weakest part, however long the
strike rested. By `strength` nothing is weaker. Everybody else strikes as `strength/3` says. -/
theorem «open» {since cooldown weakest left : Term} {o : Rat} (no : Num left o) :
    Elixir.Wyram.Character.Strike.«strength/4» since cooldown weakest left =
      if 0 < o then .ok weakest else Elixir.Wyram.Character.Strike.«strength/3» since cooldown weakest := by
  by_cases long : 0 < o <;>
    simp [Elixir.Wyram.Character.Strike.«strength/4», gt_num no num_zero, long, Term.true, Term.false]

theorem num_sixty : Num (.float ⟨false, 1028, 3940649673949184⟩) 60 := .inl ⟨_, rfl, by decide +kernel⟩

set_option linter.unusedSimpArgs false in
/-- `Strike.rest/3`: a rest stands exactly still while its creature is open. Otherwise it never shrinks, and grows by no
more than the step, up to a minute. So a miss never makes a strike ready sooner. -/
theorem rest {since dt left r : Term} {s d o : Rat} (ns : Num since s) (nd : Num dt d) (no : Num left o)
    (ss : 0 ≤ s ∧ s ≤ 60) (sd : 0 ≤ d ∧ d ≤ 1)
    (h : Elixir.Wyram.Character.Strike.«rest/3» since dt left = .ok r) :
    ∃ v, Num r v ∧ s ≤ v ∧ v ≤ 60 ∧ v ≤ s + d + slack ∧ (0 < o → v = s) := by
  by_cases long : 0 < o
  · simp [Elixir.Wyram.Character.Strike.«rest/3», gt_num no num_zero, long, Term.true, Term.false] at h
    subst h
    refine ⟨s, ns, by grind, ss.2, ?_, fun _ => rfl⟩
    unfold slack
    grind
  · simp only [Elixir.Wyram.Character.Strike.«rest/3», gt_num no num_zero, long, ite_false,
      Except.bind_eq_ok, Except.ok_bind] at h
    simp [Term.true, Term.false, Except.bind_eq_ok] at h
    obtain ⟨sum, hsum, h⟩ := h
    have sixty := num_sixty
    generalize Term.float ⟨false, 1028, 3940649673949184⟩ = most at h sixty
    obtain ⟨v, nv, rv⟩ := add_near ns nd hsum (by grind) (by grind)
    have low := rv.ge ns (by grind)
    have ev := rv.error 64 (by grind) (by grind) (by grind)
    rw [min_num nv sixty] at h
    cases h
    refine ⟨_, Num.ite (p := v ≤ 60) nv sixty, ?_, ?_, ?_, ?_⟩ <;> (try unfold slack) <;> clear rv <;> grind

/-- `Strike.close/2`: the time that a creature is still open never grows, never falls below 0, and is over after a step at
least as long. Until then a step takes its whole time off, up to rounding. -/
theorem close {left dt r : Term} {o d : Rat} (no : Num left o) (nd : Num dt d)
    (so : 0 ≤ o ∧ o ≤ 10) (sd : 0 ≤ d ∧ d ≤ 1)
    (h : Elixir.Wyram.Character.Strike.«close/2» left dt = .ok r) :
    ∃ v, Num r v ∧ 0 ≤ v ∧ v ≤ o ∧ (o ≤ d → v = 0) ∧ (0 < v → v ≤ o - d + slack) := by
  simp only [Elixir.Wyram.Character.Strike.«close/2», Except.bind_eq_ok] at h
  obtain ⟨less, hless, h⟩ := h
  have nought := num_nought
  generalize Term.float ⟨false, 0, 0⟩ = zero at h nought
  obtain ⟨v, nv, rv⟩ := sub_near no nd hless (by grind) (by grind)
  have most := rv.le no (by grind)
  have over : o ≤ d → v ≤ 0 := fun short => rv.nonpos (by grind)
  have ev := rv.error 16 (by grind) (by grind) (by grind)
  rw [max_num nv nought] at h
  cases h
  refine ⟨_, Num.ite (p := 0 ≤ v) nv nought, ?_, ?_, ?_, ?_⟩ <;> (try unfold slack) <;> clear rv <;> grind

/-- `Strike.down/3`: the time that a block still stays down after a step. It is at least what the hits of the step ask
for, and at least what was left before without the step. So a later hit never makes it shorter. And it is never longer
than the longest of both. -/
theorem down {before dt asked r : Term} {b d k : Rat} (nb : Num before b) (nd : Num dt d) (nk : Num asked k)
    (sb : 0 ≤ b ∧ b ≤ 10) (sd : 0 ≤ d ∧ d ≤ 1) (sk : 0 ≤ k ∧ k ≤ 10)
    (h : Elixir.Wyram.Character.Strike.«down/3» before dt asked = .ok r) :
    ∃ v, Num r v ∧ k ≤ v ∧ b - d - slack ≤ v ∧ v ≤ 10 ∧ (v ≤ b ∨ v = k) ∧ (k = 0 → b ≤ d → v = 0) := by
  simp only [Elixir.Wyram.Character.Strike.«down/3», Except.bind_eq_ok] at h
  obtain ⟨rest, hrest, h⟩ := h
  simp only [Elixir.Wyram.Character.Strike.«close/2», Except.bind_eq_ok] at hrest
  obtain ⟨less, hless, hrest⟩ := hrest
  have nought := num_nought
  generalize Term.float ⟨false, 0, 0⟩ = zero at hrest nought
  obtain ⟨w, nw, rw'⟩ := sub_near nb nd hless (by grind) (by grind)
  have most := rw'.le nb (by grind)
  have over : b ≤ d → w ≤ 0 := fun short => rw'.nonpos (by grind)
  have ew := rw'.error 16 (by grind) (by grind) (by grind)
  rw [max_num nw nought] at hrest
  cases hrest
  rw [max_num (Num.ite (p := 0 ≤ w) nw nought) nk] at h
  cases h
  refine ⟨_, .ite (Num.ite (p := 0 ≤ w) nw nought) nk, ?_, ?_, ?_, ?_, ?_⟩ <;> (try unfold slack) <;> clear rw' <;> grind

/-- Nobody stays open forever. After `n` steps that all left some of it, no more is left than what those steps did not
take, so it is over once their time is longer than the opening. -/
theorem closes {o d : Rat} (left : Nat → Rat) (start : left 0 = o)
    (step : ∀ n, 0 < left (n + 1) → left (n + 1) ≤ left n - d + slack)
    (n : Nat) (still : ∀ m, m ≤ n → 0 < left m) : left n ≤ o - n * (d - slack) := by
  induction n with
  | zero => simp [start]; grind
  | succ n ih =>
    have before := ih (fun m small => still m (by omega))
    have now := step n (still (n + 1) (by omega))
    have one : ((n + 1 : Nat) : Rat) * (d - slack) = n * (d - slack) + (d - slack) := by
      push_cast
      grind
    grind

end Strikes
