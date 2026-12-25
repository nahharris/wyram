module

public import Limits
public import Elixir.Wyram.Ability.Rope

-- What a reel does to a rope and to the creature on it, proved on the functions and the floats of the
-- game. Swing has the geometry of a reel, and what its work adds up to.
@[expose] public section

namespace Reel

open Lynx Lynx.Term Lynx.Term.FiniteFloat Numbers Limits

/-- `Rope.take/3`: a rope that is reeled in never gets longer. It never gets shorter than `least` either,
or not at all if it is that short already. The reel takes no more than it turned. -/
theorem take {length change least r : Term} {l c m : Rat} (nl : Num length l) (nc : Num change c)
    (nm : Num least m) (sl : 0 ≤ l ∧ l ≤ 1000) (sc : 0 ≤ c ∧ c ≤ 1000)
    (h : Elixir.Wyram.Ability.Rope.«take/3» length change least = .ok r) :
    ∃ v, Num r v ∧ v ≤ l ∧ (m ≤ v ∨ v = l) ∧ l - c - slack ≤ v := by
  unfold Elixir.Wyram.Ability.Rope.«take/3» at h
  obtain ⟨less, hless, h⟩ := peel h
  obtain ⟨less, nless, rless⟩ := sub_near nl nc hless (by grind) (by grind)
  have eless := rless.error 1000 (by grind) (by grind) (by grind)
  have upto := rless.le nl (by grind)
  obtain ⟨floor, hfloor, h⟩ := peel h
  rw [min_num nl nm] at hfloor
  cases hfloor
  have nfloor := Num.ite (p := l ≤ m) nl nm
  obtain ⟨some, hsome, h⟩ := peel h
  rw [max_num nless nfloor] at hsome
  cases hsome
  have nsome := Num.ite (p := (if l ≤ m then l else m) ≤ less) nless nfloor
  rw [min_num nsome nl] at h
  cases h
  refine ⟨_, .ite nsome nl, ?_⟩
  unfold slack
  clear rless
  grind

/-- Over any number of steps the rope keeps between its first length and `least`. -/
theorem always {length : Nat → Rat} {m : Rat}
    (each : ∀ n, length (n + 1) ≤ length n ∧ (m ≤ length (n + 1) ∨ length (n + 1) = length n)) :
    ∀ n, length n ≤ length 0 ∧ (m ≤ length n ∨ length n = length 0) := by
  intro n
  induction n with
  | zero => grind
  | succ n ih => have := each n; grind

/-- `Rope.wind/4`: the reel turns no faster than it did or than the player wants, never above `most`,
never backward, and gets faster by no more than `change`. It gets slower by no more than that as well,
unless it is at `most`. `stops` says what that means at the end of the rope. -/
theorem wind {speed wanted change most r : Term} {s w c m : Rat} (ns : Num speed s) (nw : Num wanted w)
    (nc : Num change c) (nm : Num most m) (ss : 0 ≤ s ∧ s ≤ 1000) (sw : 0 ≤ w) (sc : 0 ≤ c ∧ c ≤ 1000)
    (sm : 0 ≤ m) (h : Elixir.Wyram.Ability.Rope.«wind/4» speed wanted change most = .ok r) :
    ∃ v, Num r v ∧ 0 ≤ v ∧ v ≤ m ∧ (v ≤ s ∨ v ≤ w) ∧ v ≤ s + c + slack ∧
      (s - c - slack ≤ v ∨ v = m) := by
  unfold Elixir.Wyram.Ability.Rope.«wind/4» at h
  obtain ⟨more, hmore, h⟩ := peel h
  obtain ⟨more, nmore, rmore⟩ := add_near ns nc hmore (by grind) (by grind)
  have emore := rmore.error 2000 (by grind) (by grind) (by grind)
  have more0 := rmore.nonneg (by grind)
  obtain ⟨upto, hupto, h⟩ := peel h
  rw [min_num nmore nw] at hupto
  cases hupto
  have nupto := Num.ite (p := more ≤ w) nmore nw
  obtain ⟨less, hless, h⟩ := peel h
  obtain ⟨less, nless, rless⟩ := sub_near ns nc hless (by grind) (by grind)
  have below := rless.le ns (by grind)
  have eless := rless.error 2000 (by grind) (by grind) (by grind)
  obtain ⟨some, hsome, h⟩ := peel h
  rw [max_num nupto nless] at hsome
  cases hsome
  have nsome := Num.ite (p := less ≤ if more ≤ w then more else w) nupto nless
  rw [min_num nsome nm] at h
  cases h
  refine ⟨_, .ite nsome nm, ?_⟩
  unfold slack
  clear rmore rless
  grind

/-- A reel that turns at `s` still stops in time, so `s * s` is no more than twice the acceleration times the
rope that is left. After a step at that speed the same rule allows it `m`. That is slower by no more than
twice what the acceleration changes in a step. Only when something else brings the creature closer to the
hook, the reel can stop at once, because then it has nothing left to take in. -/
theorem stops {a d room s m : Rat} (pa : 0 ≤ a) (pd : 0 ≤ d) (pm : 0 ≤ m)
    (now : s * s ≤ 2 * a * room) (next : m * m = 2 * a * (room - s * d)) : s - 2 * (a * d) ≤ m := by
  apply Decidable.byContradiction
  intro far
  have pc := Rat.mul_nonneg pa pd
  rw [show 2 * a * (room - s * d) = 2 * a * room - 2 * (a * d) * s by grind] at next
  generalize a * d = c at *
  generalize 2 * a * room = most at *
  have less := Rat.mul_pos (show 0 < s - 2 * c - m by grind) (show 0 < s - 2 * c + m by grind)
  have rest := Rat.mul_nonneg pc (show 0 ≤ s - 2 * c by grind)
  grind

/-- `Rope.spun/4`: a creature around the center gets faster by no more than the shorter rope explains, as
a skater does. And it turns no faster than `spin` or than it did, in radians per second. -/
theorem spun {speed length shorter spin r : Term} {s l q w : Rat} (ns : Num speed s) (nl : Num length l)
    (nq : Num shorter q) (nw : Num spin w) (ss : 0 ≤ s ∧ s ≤ 100) (sq : 1 / 20 ≤ q) (ql : q ≤ l)
    (sl : l ≤ 100) (sw : 0 ≤ w ∧ w ≤ 100)
    (h : Elixir.Wyram.Ability.Rope.«spun/4» speed length shorter spin = .ok r) :
    ∃ v, Num r v ∧ 0 ≤ v ∧ v * q ≤ s * l + slack ∧ (v ≤ w * q + slack ∨ v * l ≤ s * q + slack) := by
  have sl0 := mul_le ss.1 ss.2 (show 0 ≤ l by grind) sl
  have sl1 := Rat.mul_nonneg ss.1 (show 0 ≤ l by grind)
  have wq0 := mul_le sw.1 sw.2 (show 0 ≤ q by grind) (show q ≤ 100 by grind)
  have wq1 := Rat.mul_nonneg sw.1 (show 0 ≤ q by grind)
  have sq0 := mul_le ss.1 ss.2 (show 0 ≤ q by grind) (show q ≤ 100 by grind)
  have sq1 := Rat.mul_nonneg ss.1 (show 0 ≤ q by grind)
  have sqsl := Rat.mul_le_mul_of_nonneg_left ql ss.1
  unfold Elixir.Wyram.Ability.Rope.«spun/4» at h
  obtain ⟨a, ha, h⟩ := peel h
  obtain ⟨a, na, ra⟩ := mul_near ns nl ha (by grind) (by grind)
  have ea := ra.error 10000 (by grind) (by grind) (by grind)
  have a0 := ra.nonneg sl1
  obtain ⟨b, hb, h⟩ := peel h
  obtain ⟨-, b, nb, rb⟩ := div_near na nq hb
  have quotient : a / q * q = a := Rat.div_mul_cancel (by grind)
  have part0 : 0 ≤ a / q := div_nonneg a0 (by grind)
  generalize a / q = part at rb quotient part0
  have small : part ≤ 300000 := by
    apply Decidable.byContradiction
    intro far
    have := Rat.mul_nonneg (show 0 ≤ part - 300000 by grind) (show 0 ≤ q - 1 / 20 by grind)
    grind
  have eb := rb.error 300000 (by grind) (by grind) (by grind)
  have b0 := rb.nonneg part0
  have bq := Rat.mul_le_mul_of_nonneg_right eb.2 (show 0 ≤ q by grind)
  obtain ⟨c, hc, h⟩ := peel h
  obtain ⟨c, nc, rc⟩ := mul_near nw nq hc (by grind) (by grind)
  have ec := rc.error 10000 (by grind) (by grind) (by grind)
  have c0 := rc.nonneg wq1
  obtain ⟨d, hd, h⟩ := peel h
  obtain ⟨d, nd, rd⟩ := mul_near ns nq hd (by grind) (by grind)
  have ed := rd.error 10000 (by grind) (by grind) (by grind)
  have d0 := rd.nonneg sq1
  obtain ⟨e, he, h⟩ := peel h
  obtain ⟨-, e, ne, re⟩ := div_near nd nl he
  have quotient' : d / l * l = d := Rat.div_mul_cancel (by grind)
  have rest0 : 0 ≤ d / l := div_nonneg d0 (by grind)
  generalize d / l = rest at re quotient' rest0
  have slow : rest ≤ s + 1 / 2 ^ 30 := by
    apply Decidable.byContradiction
    intro far
    have one := Rat.mul_nonneg (show 0 ≤ rest - s - 1 / 2 ^ 30 by grind) (show 0 ≤ l - 1 / 20 by grind)
    grind
  have ee := re.error 200 (by grind) (by grind) (by grind)
  obtain ⟨top, htop, h⟩ := peel h
  rw [max_num nc ne] at htop
  cases htop
  have ntop := Num.ite (p := e ≤ c) nc ne
  rw [min_num nb ntop] at h
  cases h
  have e0 := re.nonneg rest0
  refine ⟨_, .ite nb ntop, ?_, ?_, ?_⟩
  · clear ra rb rc rd re bq quotient quotient' sqsl
    grind
  · have bound : (if b ≤ if e ≤ c then c else e then b else if e ≤ c then c else e) ≤ b := by
      split <;> grind
    have := Rat.mul_le_mul_of_nonneg_right bound (show 0 ≤ q by grind)
    clear ra rb rc rd re
    unfold slack
    grind
  · by_cases slower : e ≤ c
    · left
      have : (if b ≤ if e ≤ c then c else e then b else if e ≤ c then c else e) ≤ c := by
        split <;> grind
      clear ra rb rc rd re bq quotient quotient' sqsl
      unfold slack
      grind
    · right
      have bound : (if b ≤ if e ≤ c then c else e then b else if e ≤ c then c else e) ≤ e := by
        split <;> grind
      have := Rat.mul_le_mul_of_nonneg_right bound (show 0 ≤ l by grind)
      have := Rat.mul_le_mul_of_nonneg_right ee.2 (show 0 ≤ l by grind)
      clear ra rb rc rd re bq quotient sqsl
      unfold slack
      grind

end Reel
