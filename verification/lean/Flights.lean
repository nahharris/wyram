module

public import Strikes
public import Elixir.Wyram.Entity
public import Elixir.Wyram.Entity.Projectile
public import Elixir.Wyram.Entity.Shot
public import Elixir.Wyram.Ability.Draw

-- What a projectile gets from its shooter, keeps and gives, proved on the functions and the floats of the
-- game.
@[expose] public section

namespace Flights

open Lynx Lynx.Term Lynx.Term.FiniteFloat Numbers Limits

/-- `Projectile.force/2`: a projectile that flies away harms nobody, one that is slower than its shot never
harms more than its shooter gave it, a faster one never less, and none ever more than double. -/
theorem force {closing speed r : Term} {c s : Rat} (nc : Num closing c) (ns : Num speed s)
    (sc : -500 ≤ c ∧ c ≤ 500) (ss : 1 ≤ s ∧ s ≤ 100)
    (h : Elixir.Wyram.Entity.Projectile.«force/2» closing speed = .ok r) :
    ∃ v, Num r v ∧ 0 ≤ v ∧ v ≤ 2 ∧ (c ≤ 0 → v = 0) ∧ (c ≤ s → v ≤ 1) ∧ (s ≤ c → 1 ≤ v) := by
  simp only [Elixir.Wyram.Entity.Projectile.«force/2», Except.bind_eq_ok] at h
  have nought := num_nought
  have one := num_one
  generalize Term.float ⟨false, 0, 0⟩ = zero at h nought
  generalize Term.float ⟨false, 1023, 0⟩ = one' at h one
  obtain ⟨part, hpart, least, hleast, most, hmost, more, hmore, gained, hgained, h⟩ := h
  obtain ⟨-, part, npart, rpart⟩ := div_near nc ns hpart
  have back : c / s * s = c := Rat.div_mul_cancel (by grind)
  have away : c ≤ 0 → part ≤ 0 := by
    intro slow
    refine rpart.nonpos ?_
    apply Decidable.byContradiction
    intro up
    have := Rat.mul_pos (show 0 < c / s by grind) (show 0 < s by grind)
    grind
  have fast : s ≤ c → 1 ≤ part := by
    intro quick
    refine rpart.ge one ?_
    apply Decidable.byContradiction
    intro less
    have := Rat.mul_pos (show 0 < 1 - c / s by grind) (show 0 < s by grind)
    grind
  rw [max_num npart nought] at hleast
  cases hleast
  have nleast := Num.ite (p := 0 ≤ part) npart nought
  rw [min_num nleast one] at hmost
  cases hmost
  have nmost := Num.ite (p := (if 0 ≤ part then part else 0) ≤ 1) nleast one
  obtain ⟨kept, ekept⟩ : ∃ a, a = (if (if 0 ≤ part then part else 0) ≤ 1 then
    (if 0 ≤ part then part else 0) else 1) := ⟨_, rfl⟩
  rw [← ekept] at nmost
  have inside : 0 ≤ kept ∧ kept ≤ 1 := by grind
  have none : c ≤ 0 → kept = 0 := fun slow => by have := away slow; grind
  have whole : s ≤ c → kept = 1 := fun quick => by have := fast quick; grind
  obtain ⟨more, nmore, rmore⟩ := sub_near nc ns hmore (by grind) (by grind)
  have emore := rmore.error 700 (by grind) (by grind) (by grind)
  have slower : c ≤ s → more ≤ 0 := fun slow => rmore.nonpos (by grind)
  obtain ⟨gained, ngained, g1, g2, still, -, -⟩ := Strikes.gain nmore (by grind) hgained
  have low := Rat.mul_nonneg inside.1 (show 0 ≤ gained by grind)
  have high := Rat.mul_le_mul_of_nonneg_right inside.2 (show 0 ≤ gained by grind)
  obtain ⟨v, nv, rv⟩ := mul_near nmost ngained h (by grind) (by grind)
  refine ⟨v, nv, rv.nonneg low, rv.le num_integer_two (by grind), ?_, ?_, ?_⟩
  · intro slow
    have e := none slow
    subst e
    have a := rv.nonneg (by grind)
    have b := rv.nonpos (by grind)
    grind
  · intro slow
    have e := still (by have := slower slow; grind)
    subst e
    exact rv.le one (by grind)
  · intro quick
    have e := whole quick
    refine rv.ge one ?_
    rw [e]
    grind

/-- `Entity.rubbed/3`: a side takes speed along it away and never gives any, and never turns it around. -/
theorem rubbed {speed pressed grip r : Term} {s p g : Rat} (ns : Num speed s) (np : Num pressed p)
    (ng : Num grip g) (ss : 0 ≤ s ∧ s ≤ 1000) (sp : 0 ≤ p ∧ p ≤ 1000) (sg : 0 ≤ g ∧ g ≤ 1)
    (h : Elixir.Wyram.Entity.«rubbed/3» speed pressed grip = .ok r) :
    ∃ v, Num r v ∧ 0 ≤ v ∧ v ≤ s := by
  simp only [Elixir.Wyram.Entity.«rubbed/3», Except.bind_eq_ok] at h
  have nought := num_nought
  have half := num_half
  generalize Term.float ⟨false, 0, 0⟩ = zero at h nought
  generalize Term.float ⟨false, 1022, 0⟩ = half' at h half
  obtain ⟨holds, hholds, lost, hlost, left, hleft, h⟩ := h
  obtain ⟨holds, nholds, rholds⟩ := mul_near half ng hholds (by grind) (by grind)
  have holds0 := rholds.nonneg (by grind)
  have holds1 := rholds.le num_one (by grind)
  have some0 := Rat.mul_nonneg holds0 sp.1
  have some1 := Rat.mul_le_mul_of_nonneg_right holds1 sp.1
  obtain ⟨lost, nlost, rlost⟩ := mul_near nholds np hlost (by grind) (by grind)
  have lost0 := rlost.nonneg some0
  have elost := rlost.error 1000 (by grind) (by grind) (by grind)
  obtain ⟨left, nleft, rleft⟩ := sub_near ns nlost hleft (by grind) (by grind)
  have most := rleft.le ns (by grind)
  rw [max_num nleft nought] at h
  cases h
  exact ⟨_, .ite nleft nought, by grind, by grind⟩

/-- `Shot.leaving/2`: whoever moves toward the target never slows the shot, and whoever moves away never takes
more than half of its speed. -/
theorem leaving {speed along r : Term} {s a : Rat} (ns : Num speed s) (na : Num along a)
    (ss : 1 ≤ s ∧ s ≤ 100) (sa : -1000 ≤ a ∧ a ≤ 1000)
    (h : Elixir.Wyram.Entity.Shot.«leaving/2» speed along = .ok r) :
    ∃ v, Num r v ∧ s / 2 - slack ≤ v ∧ (0 ≤ a → s ≤ v) := by
  simp only [Elixir.Wyram.Entity.Shot.«leaving/2», Except.bind_eq_ok] at h
  obtain ⟨both, hboth, half, hhalf, h⟩ := h
  obtain ⟨both, nboth, rboth⟩ := add_near ns na hboth (by grind) (by grind)
  obtain ⟨-, half, nhalf, rhalf⟩ := div_near ns num_integer_two hhalf
  have ehalf := rhalf.error 100 (by grind) (by grind) (by grind)
  have toward : 0 ≤ a → s ≤ both := fun up => rboth.ge ns (by grind)
  rw [max_num nboth nhalf] at h
  cases h
  refine ⟨_, .ite nboth nhalf, ?_, ?_⟩
  · unfold slack
    clear rboth rhalf
    grind
  · intro up
    have := toward up
    grind

/-- `Draw.grown/3`: a draw gives what lies between none and a full one, evenly up to rounding. So a longer one
is never worse. -/
theorem grown {least most part r : Term} {l m p : Rat} (nl : Num least l) (nm : Num most m)
    (np : Num part p) (sl : 0 ≤ l) (lm : l ≤ m) (sm : m ≤ 100) (sp : 0 ≤ p ∧ p ≤ 1)
    (h : Elixir.Wyram.Ability.Draw.«grown/3» least most part = .ok r) :
    ∃ v, Num r v ∧ l ≤ v ∧ l + (m - l) * p - slack ≤ v ∧ v ≤ l + (m - l) * p + slack := by
  simp only [Elixir.Wyram.Ability.Draw.«grown/3», Except.bind_eq_ok] at h
  obtain ⟨more, hmore, some', hsome, h⟩ := h
  obtain ⟨more, nmore, rmore⟩ := sub_near nm nl hmore (by grind) (by grind)
  have more0 := rmore.nonneg (by grind)
  have emore := rmore.error 100 (by grind) (by grind) (by grind)
  have some0 := Rat.mul_nonneg more0 sp.1
  have some1 := Rat.mul_le_mul_of_nonneg_left sp.2 more0
  obtain ⟨given, ngiven, rgiven⟩ := mul_near nmore np hsome (by grind) (by grind)
  have given0 := rgiven.nonneg some0
  have egiven := rgiven.error 101 (by grind) (by grind) (by grind)
  obtain ⟨v, nv, rv⟩ := add_near nl ngiven h (by grind) (by grind)
  have low := rv.ge nl (by grind)
  have ev := rv.error 202 (by grind) (by grind) (by grind)
  have off := mul_abs_le (p := more - (m - l)) (e := p) (P := 1 / 2 ^ 40) (E := 1) (by grind) (by grind)
  have split : more * p = (m - l) * p + (more - (m - l)) * p := by grind
  refine ⟨v, nv, low, ?_, ?_⟩ <;> unfold slack <;> clear rmore rgiven rv <;> grind

/-- `Projectile.survives?/2`: a chance of 1 always survives, and a chance of 0 never does. -/
theorem survives {drawn chance r : Term} {d c : Rat} (nd : Num drawn d) (nc : Num chance c)
    (sd : 0 ≤ d ∧ d < 1) (h : Elixir.Wyram.Entity.Projectile.«survives?/2» drawn chance = .ok r) :
    (c = 1 → r = Term.true) ∧ (c = 0 → r = Term.false) := by
  simp only [Elixir.Wyram.Entity.Projectile.«survives?/2»] at h
  rw [lt_num nd nc] at h
  constructor <;> intro e <;> subst e <;> grind

end Flights
