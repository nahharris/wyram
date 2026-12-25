module

public import Lynx
import all Lynx.Term.FiniteFloat
import all Lynx.Term.FiniteFloat.Rounding
import all Lynx.Term.FiniteFloat.Arithmetic

-- Lynx proves that products, quotients and roots of floats round to nearest.
-- Sums and differences go through the same rounding, and this file says so.

namespace Lynx.Term.Rounding

open Float.Model Float.Model.UnpackedFloat

theorem pack_normalize (M : Int) (e : Int) :
    ∃ E R : Nat, (UnpackedFloat.pack .binary64 (normalize .binary64 M e .positive)).toNat =
        (if decide (M < 0) then 2 ^ 63 else 0) + E * 2 ^ 52 + R ∧ E < 2048 ∧ R < 2 ^ 52 ∧
      Outcome ((M.natAbs : Rat) * 2 ^ e) E R := by
  simp only [normalize]
  rcases Int.lt_trichotomy M 0 with negative | zero | positive
  · rw [Int.compare_eq_lt.mpr negative, decide_eq_true negative, show (-M).toNat = M.natAbs by omega]
    exact pack_round Bool.true (round_input (by omega) e)
  · subst zero
    refine ⟨0, 0, pack_zero Bool.false, by decide, by decide, ?_⟩
    simpa using outcome_zero
  · rw [Int.compare_eq_gt.mpr positive, decide_eq_false (Int.not_lt.mpr (Int.le_of_lt positive)),
      show M.toNat = M.natAbs by omega]
    exact pack_round Bool.false (round_input (by omega) e)

theorem add_ofBits (u v : UInt64) (fu : u.toNat / 2 ^ 52 % 2048 < 2047)
    (fv : v.toNat / 2 ^ 52 % 2048 < 2047) :
    (Float.Model.ofBits u + Float.Model.ofBits v).toBits.toNat =
      (UnpackedFloat.pack .binary64 (UnpackedFloat.add .binary64
        (UnpackedFloat.unpack .binary64 u.toBitVec) (UnpackedFloat.unpack .binary64 v.toBitVec))).toNat := by
  have ru := pack_unpack u.toBitVec fu
  have rv := pack_unpack v.toBitVec fv
  show (UInt64.ofBitVec (UnpackedFloat.pack .binary64 (UnpackedFloat.add .binary64
    (UnpackedFloat.unpack .binary64 (UInt64.ofBitVec (UnpackedFloat.pack .binary64
      (UnpackedFloat.unpack .binary64 u.toBitVec))).toBitVec)
    (UnpackedFloat.unpack .binary64 (UInt64.ofBitVec (UnpackedFloat.pack .binary64
      (UnpackedFloat.unpack .binary64 v.toBitVec))).toBitVec)))).toNat = _
  simp only [ru, rv, UInt64.toNat_ofBitVec]

theorem sub_ofBits (u v : UInt64) (fu : u.toNat / 2 ^ 52 % 2048 < 2047)
    (fv : v.toNat / 2 ^ 52 % 2048 < 2047) :
    (Float.Model.ofBits u - Float.Model.ofBits v).toBits.toNat =
      (UnpackedFloat.pack .binary64 (UnpackedFloat.sub .binary64
        (UnpackedFloat.unpack .binary64 u.toBitVec) (UnpackedFloat.unpack .binary64 v.toBitVec))).toNat := by
  have ru := pack_unpack u.toBitVec fu
  have rv := pack_unpack v.toBitVec fv
  show (UInt64.ofBitVec (UnpackedFloat.pack .binary64 (UnpackedFloat.sub .binary64
    (UnpackedFloat.unpack .binary64 (UInt64.ofBitVec (UnpackedFloat.pack .binary64
      (UnpackedFloat.unpack .binary64 u.toBitVec))).toBitVec)
    (UnpackedFloat.unpack .binary64 (UInt64.ofBitVec (UnpackedFloat.pack .binary64
      (UnpackedFloat.unpack .binary64 v.toBitVec))).toBitVec)))).toNat = _
  simp only [ru, rv, UInt64.toNat_ofBitVec]

theorem align {m : Nat} {e t : Int} (le : t ≤ e) :
    (((decreaseExponent m e t).1 : Nat) : Rat) * 2 ^ t = m * 2 ^ e := by
  simp only [decreaseExponent, Nat.shiftLeft_eq]
  rw [Rat.natCast_mul, natCast_two_pow, Rat.mul_assoc, ← two_zpow_add]
  congr 2
  omega

end Lynx.Term.Rounding

namespace Lynx.Term.FiniteFloat

open Rounding Float.Model Float.Model.UnpackedFloat

private theorem signed (s : Bool) (m : Nat) :
    (((if s then Sign.negative else Sign.positive).apply (m : Int) : Int) : Rat) =
      if s then -(m : Rat) else m := by
  cases s <;> simp [Sign.apply, Rat.intCast_neg, Rat.intCast_natCast]

private theorem square (a : Rat) : 0 ≤ a * a := by
  by_cases h : 0 ≤ a
  · exact Rat.mul_nonneg h h
  · have := Rat.mul_nonneg (show 0 ≤ -a by grind) (show 0 ≤ -a by grind)
    grind

private theorem exactly {x : Rat} {value : FiniteFloat} (h : value.toRat = x) : Nearest x value := by
  subst h
  intro other
  have z : (value.toRat - value.toRat) * (value.toRat - value.toRat) = 0 := by grind
  rw [z]
  refine ⟨?_, fun eq ne => ?_⟩
  · exact square _
  · rcases Rat.mul_eq_zero.mp eq.symm with h | h <;> exact absurd (by grind) ne

/-- `value` rounds `x`. It is the nearest float. The error is at most one part in `2 ^ 53` of
`bound`, which stands for the size of `x`, or for the smallest normal float when `x` is smaller. -/
public structure Rounds (x : Rat) (value : FiniteFloat) : Prop where
  nearest : Nearest x value
  close : ∀ bound : Rat, 2 ^ (-1022 : Int) ≤ bound → -bound ≤ x → x ≤ bound →
    -bound ≤ 2 ^ 53 * (value.toRat - x) ∧ 2 ^ 53 * (value.toRat - x) ≤ bound

private theorem half {v x k p : Rat} (low : k * p ≤ x) (high : x < (k + 1) * p)
    (a : (v - x) * (v - x) ≤ (k * p - x) * (k * p - x))
    (b : (v - x) * (v - x) ≤ ((k + 1) * p - x) * ((k + 1) * p - x)) :
    -p ≤ 2 * (v - x) ∧ 2 * (v - x) ≤ p := by
  -- One of the two neighbours is at most half a step away.
  have within {d e : Rat} (he : 0 ≤ e) (sq : d * d ≤ e * e) : -e ≤ d ∧ d ≤ e := by
    constructor
    · apply Decidable.byContradiction
      intro far
      have := Rat.mul_pos (show 0 < -d - e by grind) (show 0 < -d + e by grind)
      grind
    · apply Decidable.byContradiction
      intro far
      have := Rat.mul_pos (show 0 < d - e by grind) (show 0 < d + e by grind)
      grind
  by_cases first : 2 * (x - k * p) ≤ p
  · have := within (d := v - x) (e := x - k * p) (by grind) (by grind)
    clear within a b
    grind
  · have := within (d := v - x) (e := (k + 1) * p - x) (by grind) (by grind)
    clear within a b
    grind

private theorem tiny_close {X : Rat} {E R : Nat} (nonneg : 0 ≤ X) (small : X < 2 ^ (-1022 : Int))
    (near : NearestFields X E R) :
    -2 ^ (-1022 : Int) ≤ 2 ^ 53 * (fieldsValue E R - X) ∧
      2 ^ 53 * (fieldsValue E R - X) ≤ 2 ^ (-1022 : Int) := by
  have p := two_zpow_pos (-1074)
  have scale : (2 : Rat) ^ (-1022 : Int) = 2 ^ 52 * 2 ^ (-1074 : Int) := by
    rw [show (-1022 : Int) = ((52 : Nat) : Int) + -1074 by omega, two_zpow_add, Rat.zpow_natCast]
  rw [scale] at small ⊢
  obtain ⟨k, low, high⟩ : ∃ k : Nat, (k : Rat) * 2 ^ (-1074 : Int) ≤ X ∧
      X < ((k : Rat) + 1) * 2 ^ (-1074 : Int) := by
    have n : 0 ≤ X / 2 ^ (-1074 : Int) := by
      rw [Rat.div_def]
      exact Rat.mul_nonneg nonneg (Rat.le_of_lt (Rat.inv_pos.mpr p))
    have eq : X / 2 ^ (-1074 : Int) * 2 ^ (-1074 : Int) = X := by grind
    generalize X / 2 ^ (-1074 : Int) = q at n eq
    have a := Rat.floor_le q
    have b := Rat.lt_floor_add_one q
    have c : 0 ≤ q.floor := Rat.le_floor_iff.mpr (by simpa using n)
    have d : ((q.floor.toNat : Nat) : Rat) = (q.floor : Rat) := by
      rw [← Rat.intCast_natCast, Int.toNat_of_nonneg c]
    refine ⟨q.floor.toNat, ?_, ?_⟩ <;> rw [d, ← eq]
    · exact Rat.mul_le_mul_of_nonneg_right a (Rat.le_of_lt p)
    · refine Rat.mul_lt_mul_of_pos_right ?_ p
      simpa [Rat.intCast_add] using b
  have kSmall : k < 2 ^ 52 := by
    apply Decidable.byContradiction
    intro big
    have := Rat.mul_le_mul_of_nonneg_right (c := 2 ^ (-1074 : Int))
      (Rat.natCast_le_natCast.mpr (show 2 ^ 52 ≤ k by omega)) (Rat.le_of_lt p)
    rw [show ((2 ^ 52 : Nat) : Rat) = 2 ^ 52 from Rat.natCast_pow 2 52] at this
    grind
  have a := (near k (-1074) (by omega) (by omega)).1
  have b := (near (k + 1) (-1074) (by omega) (by omega)).1
  rw [Rat.natCast_add, show ((1 : Nat) : Rat) = 1 from rfl] at b
  have := half low high a b
  generalize (2 : Rat) ^ (-1074 : Int) = p at *
  grind

private theorem rounds_fields {x X : Rat} {value : FiniteFloat} (nonneg : 0 ≤ X)
    (hx : x = if value.negative then -X else X)
    (outcome : Rounding.Outcome X value.exponent.val value.fraction.val) : Rounds x value := by
  obtain ⟨relative, -, near⟩ := outcome.2 value.exponent.isLt
  refine ⟨nearest_fields nonneg hx near, fun bound tiny low high => ?_⟩
  have size : X ≤ bound := by split at hx <;> grind
  have magnitude : -bound ≤ 2 ^ 53 * (fieldsValue value.exponent.val value.fraction.val - X) ∧
      2 ^ 53 * (fieldsValue value.exponent.val value.fraction.val - X) ≤ bound := by
    by_cases small : X < 2 ^ (-1022 : Int)
    · have := tiny_close nonneg small near
      grind
    · have := relative (Rat.not_lt.mp small)
      grind
  rw [toRat_sign, magnitude_fields, hx]
  split <;> grind

private theorem rounds_exact {x : Rat} {value : FiniteFloat} (h : value.toRat = x) :
    Rounds x value := by
  have p := two_zpow_pos (-1022)
  exact ⟨exactly h, fun bound tiny _ _ => by grind⟩

/-- What a rounded sum or difference `x` of floats says. -/
private def Sound (x : Rat) (result : Option FiniteFloat) : Prop :=
  (∀ value, result = some value → Rounds x value) ∧
  (∀ bound : Rat, bound < 2 ^ 1024 - 2 ^ 970 → x ≤ bound → -x ≤ bound → result.isSome)

private theorem sound_normalize {x : Rat} {value : Float.Model} {M : Int} {e : Int}
    (bits : value.toBits.toNat =
      (UnpackedFloat.pack .binary64 (normalize .binary64 M e .positive)).toNat)
    (hx : x = (M : Rat) * 2 ^ e) : Sound x (ofModel value) := by
  obtain ⟨E, R, packed, he, hr, outcome⟩ := pack_normalize M e
  obtain ⟨finite, infinite⟩ := ofModel_fields (bits.trans packed) he hr
  have p := two_zpow_pos e
  have sign : x = if decide (M < 0) then -((M.natAbs : Rat) * 2 ^ e) else (M.natAbs : Rat) * 2 ^ e := by
    rw [hx, int_sign M]
    split <;> grind
  have nonneg : (0 : Rat) ≤ (M.natAbs : Rat) * 2 ^ e :=
    Rat.mul_nonneg Rat.natCast_nonneg (Rat.le_of_lt p)
  constructor
  · intro result h
    by_cases top : E < 2047
    · rw [finite top] at h
      cases h
      exact rounds_fields nonneg sign outcome
    · rw [infinite (by omega)] at h
      cases h
  · intro bound small above below
    have : (M.natAbs : Rat) * 2 ^ e < 2 ^ 1024 - 2 ^ 970 := by
      split at sign <;> grind
    rw [finite (outcome.1.mp this)]
    rfl

private theorem sound_exact {x : Rat} {value : Float.Model} {kept : FiniteFloat} {n : Nat}
    (bits : value.toBits.toNat = n)
    (same : n = (if kept.negative then 2 ^ 63 else 0) + kept.exponent.val * 2 ^ 52 + kept.fraction.val)
    (hx : x = kept.toRat) : Sound x (ofModel value) := by
  have := (ofModel_fields (bits.trans same) (by have := kept.exponent.isLt; omega) kept.fraction.isLt).1
    kept.exponent.isLt
  rw [this]
  exact ⟨fun v h => by cases h; exact rounds_exact hx.symm, fun _ _ _ _ => rfl⟩

private theorem toRat_value (value : FiniteFloat) {m : Nat} {e : Int}
    (h : fieldsValue value.exponent.val value.fraction.val = m * 2 ^ e) :
    value.toRat = (if value.negative then -(m : Rat) else m) * 2 ^ e := by
  rw [toRat_sign, magnitude_fields, h]
  split <;> grind

private theorem toRat_nothing (value : FiniteFloat)
    (h : fieldsValue value.exponent.val value.fraction.val = 0) : value.toRat = 0 := by
  rw [toRat_sign, magnitude_fields, h]
  split <;> grind

private theorem pack_own (value : FiniteFloat) :
    (UnpackedFloat.pack .binary64 (unpack .binary64 (UInt64.ofNat
      ((if value.negative then 2 ^ 63 else 0) + value.exponent.val * 2 ^ 52 +
        value.fraction.val)).toBitVec)).toNat =
      (if value.negative then 2 ^ 63 else 0) + value.exponent.val * 2 ^ 52 + value.fraction.val := by
  obtain ⟨eq, f⟩ := toNat_fields (negative := value.negative) rfl value.exponent.isLt value.fraction.isLt
  rw [pack_unpack _ f]
  exact eq

private theorem pack_nothing (a b : Bool) :
    (∃ s : Bool, (UnpackedFloat.pack .binary64 (if ((if a = Bool.true then Sign.negative else Sign.positive) ==
        if b = Bool.true then Sign.negative else Sign.positive) = Bool.true then
          zero (if a = Bool.true then Sign.negative else Sign.positive)
        else zero Sign.positive)).toNat = (if s then 2 ^ 63 else 0) + 0 * 2 ^ 52 + 0) := by
  cases a <;> cases b
  · exact ⟨Bool.false, pack_zero Bool.false⟩
  · exact ⟨Bool.false, pack_zero Bool.false⟩
  · exact ⟨Bool.false, pack_zero Bool.false⟩
  · exact ⟨Bool.true, pack_zero Bool.true⟩

private theorem pack_nothing_sub (a b : Bool) :
    (∃ s : Bool, (UnpackedFloat.pack .binary64 (if ((if a = Bool.true then Sign.negative else Sign.positive) ==
        -if b = Bool.true then Sign.negative else Sign.positive) = Bool.true then
          zero (if a = Bool.true then Sign.negative else Sign.positive)
        else zero Sign.positive)).toNat = (if s then 2 ^ 63 else 0) + 0 * 2 ^ 52 + 0) := by
  cases a <;> cases b
  · exact ⟨Bool.false, pack_zero Bool.false⟩
  · exact ⟨Bool.false, pack_zero Bool.false⟩
  · exact ⟨Bool.true, pack_zero Bool.true⟩
  · exact ⟨Bool.false, pack_zero Bool.false⟩

private theorem sound_add (left right : FiniteFloat) :
    Sound (left.toRat + right.toRat) (left.add right) := by
  obtain ⟨-, f₁⟩ := toNat_fields (negative := left.negative) rfl left.exponent.isLt left.fraction.isLt
  obtain ⟨-, f₂⟩ := toNat_fields (negative := right.negative) rfl right.exponent.isLt right.fraction.isLt
  have bits := add_ofBits _ _ f₁ f₂
  have own₁ := pack_own left
  have own₂ := pack_own right
  unfold add toModel
  rcases operand_cases (s := left.negative) rfl left.exponent.isLt left.fraction.isLt with
    ⟨z₁, u₁⟩ | ⟨m₁, e₁, h₁, u₁, v₁, c₁⟩ <;>
  rcases operand_cases (s := right.negative) rfl right.exponent.isLt right.fraction.isLt with
    ⟨z₂, u₂⟩ | ⟨m₂, e₂, h₂, u₂, v₂, c₂⟩ <;>
  rw [u₁, u₂] at bits <;> rw [u₁] at own₁ <;> rw [u₂] at own₂ <;>
  simp only [UnpackedFloat.add] at bits
  · rw [toRat_nothing left z₁, toRat_nothing right z₂]
    obtain ⟨s, own⟩ := pack_nothing left.negative right.negative
    exact sound_exact (kept := ⟨s, 0, 0⟩) bits own (by simp [Rat.add_zero])
  · exact sound_exact bits own₂ (by rw [toRat_nothing left z₁, Rat.zero_add])
  · exact sound_exact bits own₁ (by rw [toRat_nothing right z₂, Rat.add_zero])
  · refine sound_normalize bits ?_
    rw [toRat_value left v₁, toRat_value right v₂, Rat.intCast_add, signed, signed]
    have a₁ := align (m := m₁) (show min e₁ e₂ ≤ e₁ by omega)
    have a₂ := align (m := m₂) (show min e₁ e₂ ≤ e₂ by omega)
    cases left.negative <;> cases right.negative <;> simp <;> grind

private theorem sound_sub (left right : FiniteFloat) :
    Sound (left.toRat - right.toRat) (left.sub right) := by
  obtain ⟨-, f₁⟩ := toNat_fields (negative := left.negative) rfl left.exponent.isLt left.fraction.isLt
  obtain ⟨-, f₂⟩ := toNat_fields (negative := right.negative) rfl right.exponent.isLt right.fraction.isLt
  have bits := sub_ofBits _ _ f₁ f₂
  have own₁ := pack_own left
  have own₂ := pack_own right
  unfold sub toModel
  rcases operand_cases (s := left.negative) rfl left.exponent.isLt left.fraction.isLt with
    ⟨z₁, u₁⟩ | ⟨m₁, e₁, h₁, u₁, v₁, c₁⟩ <;>
  rcases operand_cases (s := right.negative) rfl right.exponent.isLt right.fraction.isLt with
    ⟨z₂, u₂⟩ | ⟨m₂, e₂, h₂, u₂, v₂, c₂⟩ <;>
  rw [u₁, u₂] at bits <;> rw [u₁] at own₁ <;> rw [u₂] at own₂ <;>
  simp only [UnpackedFloat.sub] at bits
  · rw [toRat_nothing left z₁, toRat_nothing right z₂]
    obtain ⟨s, own⟩ := pack_nothing_sub left.negative right.negative
    exact sound_exact (kept := ⟨s, 0, 0⟩) bits own (by simp [Rat.sub_eq_add_neg, Rat.add_zero])
  · rw [toRat_nothing left z₁, toRat_value right v₂]
    have finite : e₂ ≤ 971 := by
      obtain ⟨Ef, R, own, -, hr, -, big⟩ := pack_canonical right.negative h₂ c₂
      have := right.exponent.isLt
      have := right.fraction.isLt
      by_cases top : e₂ ≤ 971
      · exact top
      · have := big (by omega)
        rw [own₂] at own
        split at own <;> omega
    obtain ⟨Ef, R, own, -, hr, fields, -⟩ := pack_canonical (!right.negative) h₂ c₂
    obtain ⟨he, value, -⟩ := fields finite
    rw [show -(if right.negative = Bool.true then Sign.negative else Sign.positive) =
      if (!right.negative) = Bool.true then Sign.negative else Sign.positive by
        cases right.negative <;> rfl] at bits
    refine sound_exact (kept := ⟨!right.negative, ⟨Ef, he⟩, ⟨R, hr⟩⟩) bits own ?_
    rw [toRat_value ⟨!right.negative, ⟨Ef, he⟩, ⟨R, hr⟩⟩ value]
    cases right.negative <;> simp <;> grind
  · exact sound_exact bits own₁ (by rw [toRat_nothing right z₂, Rat.sub_eq_add_neg, Rat.neg_zero, Rat.add_zero])
  · refine sound_normalize bits ?_
    rw [toRat_value left v₁, toRat_value right v₂, Rat.intCast_sub, signed, signed]
    have a₁ := align (m := m₁) (show min e₁ e₂ ≤ e₁ by omega)
    have a₂ := align (m := m₂) (show min e₁ e₂ ≤ e₂ by omega)
    cases left.negative <;> cases right.negative <;> simp <;> grind

/-- A sum rounds to nearest, ties to even. -/
public theorem add_rounds {left right sum : FiniteFloat} (h : left.add right = some sum) :
    Rounds (left.toRat + right.toRat) sum :=
  (sound_add left right).1 sum h

/-- A difference rounds to nearest, ties to even. -/
public theorem sub_rounds {left right difference : FiniteFloat}
    (h : left.sub right = some difference) : Rounds (left.toRat - right.toRat) difference :=
  (sound_sub left right).1 difference h

/-- Sums below the midpoint between the largest float and `2 ^ 1024` are finite. -/
public theorem add_isSome (left right : FiniteFloat) {bound : Rat} (small : bound < 2 ^ 1024 - 2 ^ 970)
    (above : left.toRat + right.toRat ≤ bound) (below : -(left.toRat + right.toRat) ≤ bound) :
    (left.add right).isSome :=
  (sound_add left right).2 bound small above below

/-- Differences below that midpoint are finite. -/
public theorem sub_isSome (left right : FiniteFloat) {bound : Rat} (small : bound < 2 ^ 1024 - 2 ^ 970)
    (above : left.toRat - right.toRat ≤ bound) (below : -(left.toRat - right.toRat) ≤ bound) :
    (left.sub right).isSome :=
  (sound_sub left right).2 bound small above below

/-- A product rounds to nearest, ties to even. -/
public theorem mul_rounds {left right product : FiniteFloat} (h : left.mul right = some product) :
    Rounds (left.toRat * right.toRat) product := by
  obtain ⟨E, R, hr, finite, infinite, outcome⟩ := mul_cases left right
  by_cases he : E < 2047
  · rw [finite he] at h
    cases h
    exact rounds_fields (Rat.mul_nonneg (magnitude_nonneg _) (magnitude_nonneg _))
      (mul_sign left right) outcome
  · rw [infinite (by omega)] at h
    cases h

/-- A quotient rounds to nearest, ties to even. -/
public theorem div_rounds {left right quotient : FiniteFloat} (h : left.div right = some quotient) :
    right.toRat ≠ 0 ∧ Rounds (left.toRat / right.toRat) quotient := by
  obtain ⟨S, E, R, hr, finite, infinite, zero, outcome⟩ := div_cases left right
  by_cases he : E < 2047
  · rw [finite he] at h
    cases h
    have nonzero : right.magnitude ≠ 0 := fun z => absurd (zero z) (by omega)
    obtain ⟨sign, quotient⟩ := outcome nonzero
    subst sign
    refine ⟨fun z => nonzero ?_, rounds_fields ?_ (div_sign left right) quotient⟩
    · unfold toRat at z
      split at z <;> grind
    · rw [Rat.div_def]
      exact Rat.mul_nonneg (magnitude_nonneg _) (Rat.le_of_lt (Rat.inv_pos.mpr
        (Rat.lt_of_le_of_ne (magnitude_nonneg _) (Ne.symm nonzero))))
  · rw [infinite (by omega)] at h
    cases h

end Lynx.Term.FiniteFloat
