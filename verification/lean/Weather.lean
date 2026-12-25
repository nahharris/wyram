import Elixir.Wyram.Engine.Weather

/-! The amounts of a weather: how much of the sky each layer of clouds covers, and how much
rain, lightning and fog there is. The theorems are about the translated functions of
`Wyram.Engine.Weather`, with real 64-bit floats and their rounding. -/
open Lynx
open Lynx.Term (FiniteFloat)
open Lynx.Term.FiniteFloat (Nearest)

namespace Weather

-- The smallest floats are multiples of 2 ^ -1074.
set_option exponentiation.threshold 1100

/-- What IEEE 754 says about sums and differences: they round to the nearest float, like
products and quotients. Lynx proves the latter two, but says nothing about `+` and `-`.
Theorems that need this name it as a condition. -/
structure SumsRound : Prop where
  add : ∀ {a b c : FiniteFloat}, a.add b = some c → Nearest (a.toRat + b.toRat) c
  sub : ∀ {a b c : FiniteFloat}, a.sub b = some c → Nearest (a.toRat - b.toRat) c

/-- Whether a float is no farther from a number than both of its neighbors, and even if one is
as near. -/
private def beatsNeighbors (x : Rat) (v : FiniteFloat) : Bool :=
  let code := v.exponent.val * 2 ^ 52 + v.fraction.val
  let off (code : Nat) : Rat :=
    let y := FiniteFloat.toRat ⟨v.negative, ⟨code / 2 ^ 52 % 2047, Nat.mod_lt _ (by decide)⟩,
      ⟨code % 2 ^ 52, Nat.mod_lt _ (by decide)⟩⟩
    (y - x) * (y - x)
  [code - 1, code + 1].all fun other =>
    other == code || off code < off other || (off code == off other && code % 2 == 0)

/-- Floats from 2 ^ -58 to 2, some with few digits, so that sums also lie between two floats. -/
private def samples : List FiniteFloat := (List.range 40).map fun i =>
  let digits := if i % 3 = 0 then i * 2 ^ 47 else i * 2862933555777941757 + 3037000493
  ⟨false, ⟨965 + i * 37 % 59, by omega⟩, ⟨digits % 2 ^ 52, Nat.mod_lt _ (by decide)⟩⟩

-- The condition agrees with the arithmetic of Lynx on 1,600 pairs. This is a test, no proof.
#guard samples.all fun a => samples.all fun b =>
  (a.add b).any (beatsNeighbors (a.toRat + b.toRat)) &&
    (a.sub b).any (beatsNeighbors (a.toRat - b.toRat))

/-! ## Rounding -/

def zero : FiniteFloat := ⟨false, 0, 0⟩
def one : FiniteFloat := ⟨false, 1023, 0⟩

private theorem zero_eq : zero.toRat = 0 := by decide +kernel
private theorem one_eq : one.toRat = 1 := by decide +kernel

private theorem le_of_nearest {x : Rat} {v d : FiniteFloat} (near : Nearest x v)
    (h : x ≤ d.toRat) : v.toRat ≤ d.toRat := by
  by_cases c : v.toRat ≤ d.toRat
  · exact c
  · have := (near d).1
    have : 0 < (v.toRat - d.toRat) * (v.toRat + d.toRat - 2 * x) :=
      Rat.mul_pos (by grind) (by grind)
    grind

private theorem ge_of_nearest {x : Rat} {v d : FiniteFloat} (near : Nearest x v)
    (h : d.toRat ≤ x) : d.toRat ≤ v.toRat := by
  by_cases c : d.toRat ≤ v.toRat
  · exact c
  · have := (near d).1
    have : 0 < (d.toRat - v.toRat) * (2 * x - v.toRat - d.toRat) :=
      Rat.mul_pos (by grind) (by grind)
    grind

private theorem exact {x : Rat} {v d : FiniteFloat} (near : Nearest x v) (h : x = d.toRat) :
    v.toRat = d.toRat :=
  Rat.le_antisymm (le_of_nearest near (by grind)) (ge_of_nearest near (by grind))

private theorem nonneg {x : Rat} {v : FiniteFloat} (near : Nearest x v) (h : 0 ≤ x) :
    0 ≤ v.toRat := by
  have := ge_of_nearest (d := zero) near (by rw [zero_eq]; exact h)
  rwa [zero_eq] at this

private theorem le_one {x : Rat} {v : FiniteFloat} (near : Nearest x v) (h : x ≤ 1) :
    v.toRat ≤ 1 := by
  have := le_of_nearest (d := one) near (by rw [one_eq]; exact h)
  rwa [one_eq] at this

private theorem mono_of_lt {x y : Rat} {a b : FiniteFloat} (na : Nearest x a)
    (nb : Nearest y b) (h : x < y) : a.toRat ≤ b.toRat := by
  by_cases c : a.toRat ≤ b.toRat
  · exact c
  · have := (na b).1
    have := (nb a).1
    have : 0 < (a.toRat - b.toRat) * (y - x) := Rat.mul_pos (by grind) (by grind)
    grind

private theorem magnitude_nonneg (a : FiniteFloat) : 0 ≤ a.magnitude := by
  unfold FiniteFloat.magnitude
  split
  · split
    · exact Rat.le_refl
    · exact Rat.mul_nonneg Rat.natCast_nonneg (Rat.le_of_lt (Rat.zpow_pos (by decide)))
  · exact Rat.mul_nonneg Rat.natCast_nonneg (Rat.le_of_lt (Rat.zpow_pos (by decide)))

private theorem pow_split (a b : Nat) : (2 : Rat) ^ (a + b) = 2 ^ a * 2 ^ b := by
  induction b with
  | zero => simp
  | succ b ih => rw [← Nat.add_assoc, Rat.pow_succ, Rat.pow_succ, ih]; grind

private theorem ten_pow (k : Nat) : (10 : Rat) ^ k = 5 ^ k * 2 ^ k := by
  induction k with
  | zero => simp
  | succ k ih => rw [Rat.pow_succ, Rat.pow_succ, Rat.pow_succ, ih]; grind

/-- Every float is a decimal number. -/
private theorem decimal (a : FiniteFloat) : ∃ m : Nat, ∃ e : Int, (m : Rat) * 10 ^ e = a.magnitude := by
  have binary (n : Nat) (e : Int) : ∃ m : Nat, ∃ d : Int, (m : Rat) * 10 ^ d = n * 2 ^ e := by
    cases e with
    | ofNat k =>
      refine ⟨n * 2 ^ k, 0, ?_⟩
      rw [Rat.zpow_zero, Rat.mul_one, Rat.natCast_mul, Rat.natCast_pow, Int.ofNat_eq_natCast,
        Rat.zpow_natCast]
      rfl
    | negSucc k =>
      refine ⟨n * 5 ^ (k + 1), Int.negSucc k, ?_⟩
      have exponent : Int.negSucc k = -((k + 1 : Nat) : Int) := by omega
      have ten := ten_pow (k + 1)
      have five : (0 : Rat) < 5 ^ (k + 1) := Rat.pow_pos (by decide)
      have two : (0 : Rat) < 2 ^ (k + 1) := Rat.pow_pos (by decide)
      rw [exponent, Rat.zpow_neg, Rat.zpow_neg, Rat.zpow_natCast, Rat.zpow_natCast,
        Rat.natCast_mul, Rat.natCast_pow, ten]
      show (n : Rat) * 5 ^ (k + 1) * (5 ^ (k + 1) * 2 ^ (k + 1))⁻¹ = n * (2 ^ (k + 1))⁻¹
      generalize (5 : Rat) ^ (k + 1) = f at five
      generalize (2 : Rat) ^ (k + 1) = t at two
      grind
  unfold FiniteFloat.magnitude
  split
  · split
    · exact ⟨0, 0, by simp⟩
    · exact binary _ _
  · exact binary _ _

/-- Only zero has two floats. -/
private theorem same {a b : FiniteFloat} (h : a.toRat = b.toRat) (nonzero : a.toRat ≠ 0) :
    a = b := by
  have ma := magnitude_nonneg a
  have mb := magnitude_nonneg b
  have both : a.negative = b.negative ∧ a.magnitude = b.magnitude := by
    unfold FiniteFloat.toRat at h nonzero
    cases na : a.negative <;> cases nb : b.negative <;> simp [na, nb] at h nonzero ⊢ <;> grind
  obtain ⟨m, e, value⟩ := decimal a
  have first := FiniteFloat.ofScientific_magnitude a value
  have second := FiniteFloat.ofScientific_magnitude b (value.trans both.2)
  rw [both.1, second] at first
  exact (Option.some.inj first).symm

private theorem mul_mono {a b w p q : FiniteFloat} (h : a.toRat ≤ b.toRat) (hw : 0 ≤ w.toRat)
    (hp : a.mul w = some p) (hq : b.mul w = some q) : p.toRat ≤ q.toRat := by
  have np := FiniteFloat.mul_nearest hp
  have nq := FiniteFloat.mul_nearest hq
  have := Rat.mul_nonneg (show 0 ≤ b.toRat - a.toRat by grind) hw
  by_cases lt : a.toRat * w.toRat < b.toRat * w.toRat
  · exact mono_of_lt np nq lt
  · have tie : (b.toRat - a.toRat) * w.toRat = 0 := by grind
    rcases Rat.mul_eq_zero.mp tie with equal | none
    · by_cases az : a.toRat = 0
      · have := exact (d := zero) np (by rw [zero_eq, az]; grind)
        have := exact (d := zero) nq (by rw [zero_eq, show b.toRat = 0 by grind]; grind)
        grind
      · rw [same (show a.toRat = b.toRat by grind) az, hq] at hp
        cases hp
        exact Rat.le_refl
    · have := exact (d := zero) np (by rw [zero_eq, none]; grind)
      have := exact (d := zero) nq (by rw [zero_eq, none]; grind)
      grind

private theorem add_mono (ieee : SumsRound) {a b x y p q : FiniteFloat}
    (h : a.toRat ≤ b.toRat) (hx : x.toRat ≤ y.toRat)
    (hp : a.add x = some p) (hq : b.add y = some q) : p.toRat ≤ q.toRat := by
  have np := ieee.add hp
  have nq := ieee.add hq
  by_cases lt : a.toRat + x.toRat < b.toRat + y.toRat
  · exact mono_of_lt np nq lt
  · have ab : a.toRat = b.toRat := by grind
    have xy : x.toRat = y.toRat := by grind
    by_cases az : a.toRat = 0
    · have := exact (d := x) np (by grind)
      have := exact (d := y) nq (by grind)
      grind
    · by_cases xz : x.toRat = 0
      · have := exact (d := a) np (by grind)
        have := exact (d := b) nq (by grind)
        grind
      · rw [same ab az, same xy xz, hq] at hp
        cases hp
        exact Rat.le_refl

/-- Numbers with few binary digits are floats. -/
private theorem few_digits (n k : Nat) (hn : n < 2 ^ 53) (hk : k ≤ 1022) :
    ∃ d : FiniteFloat, d.toRat * 2 ^ k = n := by
  by_cases n0 : n = 0
  · exact ⟨zero, by rw [zero_eq, n0]; simp⟩
  · have low := Nat.log2_self_le n0
    have high : n < 2 ^ (n.log2 + 1) := Nat.lt_log2_self
    have small : n.log2 < 53 := (Nat.log2_lt n0).mpr hn
    generalize n.log2 = l at low high small
    have split : 2 ^ l * 2 ^ (52 - l) = 2 ^ 52 := by rw [← Nat.pow_add]; congr 1; omega
    have split' : 2 ^ (l + 1) * 2 ^ (52 - l) = 2 ^ 53 := by rw [← Nat.pow_add]; congr 1; omega
    have least : 2 ^ 52 ≤ n * 2 ^ (52 - l) := by
      rw [← split]; exact Nat.mul_le_mul_right _ low
    have most : n * 2 ^ (52 - l) < 2 ^ 53 := by
      rw [← split']; exact Nat.mul_lt_mul_of_pos_right high (Nat.two_pow_pos _)
    refine ⟨⟨false, ⟨1023 + l - k, by omega⟩, ⟨n * 2 ^ (52 - l) - 2 ^ 52, by omega⟩⟩, ?_⟩
    have nonzero : 1023 + l - k ≠ 0 := by omega
    have digits : 2 ^ 52 + (n * 2 ^ (52 - l) - 2 ^ 52) = n * 2 ^ (52 - l) := by omega
    simp only [FiniteFloat.toRat, FiniteFloat.magnitude, nonzero, digits, Bool.false_eq_true,
      ite_false]
    have two : (2 : Rat) ≠ 0 := by decide
    rw [Rat.natCast_mul, Rat.natCast_pow, ← Rat.zpow_natCast 2 k, Rat.mul_assoc, Rat.mul_assoc,
      ← Rat.zpow_add two]
    have cast : ((2 : Nat) : Rat) ^ (52 - l) = (2 : Rat) ^ ((52 - l : Nat) : Int) := by
      rw [Rat.zpow_natCast]; rfl
    rw [cast, ← Rat.zpow_add two]
    have exponent : ((52 - l : Nat) : Int) + (Int.ofNat (1023 + l - k) - 1075 + (k : Int)) = 0 := by
      simp only [Int.ofNat_eq_natCast]; omega
    rw [exponent, Rat.zpow_zero, Rat.mul_one]

private theorem sq_le {a b : Rat} (hb : 0 ≤ b) (h : a * a ≤ b * b) : -b ≤ a ∧ a ≤ b := by
  constructor
  · by_cases c : -b ≤ a
    · exact c
    · have : 0 < (-a - b) * (-a + b) := Rat.mul_pos (by grind) (by grind)
      grind
  · by_cases c : a ≤ b
    · exact c
    · have : 0 < (a - b) * (a + b) := Rat.mul_pos (by grind) (by grind)
      grind

private theorem sq_mono {a b : Rat} (h : -b ≤ a ∧ a ≤ b) : a * a ≤ b * b := by
  have : 0 ≤ (b - a) * (b + a) := Rat.mul_nonneg (by grind) (by grind)
  grind

/-- A float is as near as any number with few digits. -/
private theorem as_near {x e : Rat} {v d : FiniteFloat} (near : Nearest x v) (he : 0 ≤ e)
    (h : -e ≤ d.toRat - x ∧ d.toRat - x ≤ e) : -e ≤ v.toRat - x ∧ v.toRat - x ≤ e :=
  sq_le he (Rat.le_trans (near d).1 (sq_mono h))

private theorem flip (d : FiniteFloat) : ∃ f : FiniteFloat, f.toRat = -d.toRat := by
  refine ⟨{ d with negative := !d.negative }, ?_⟩
  have : ({ d with negative := !d.negative } : FiniteFloat).magnitude = d.magnitude := rfl
  unfold FiniteFloat.toRat
  rw [this]
  cases d.negative <;> simp [Rat.neg_neg]

/-- One rounding step between -4 and 4. -/
def tiny : Rat := 1 / 2 ^ 50

private theorem floor_nat {y : Rat} (h : 0 ≤ y) : ∃ n : Nat, (n : Rat) ≤ y ∧ y < n + 1 := by
  have low := Rat.floor_le y
  have high := Rat.lt_floor_add_one y
  have pos : 0 ≤ y.floor := Rat.le_floor_iff.mpr (by simpa using h)
  obtain ⟨n, hn⟩ := Int.eq_ofNat_of_zero_le pos
  rw [hn] at low high
  exact ⟨n, by simpa [Rat.intCast_natCast] using low, by simpa [Rat.intCast_natCast] using high⟩

private theorem close {x : Rat} {v : FiniteFloat} (near : Nearest x v) (h : -4 < x ∧ x < 4) :
    -tiny ≤ v.toRat - x ∧ v.toRat - x ≤ tiny := by
  have grid (y : Rat) (pos : 0 ≤ y) (small : y < 4) :
      ∃ d : FiniteFloat, -tiny ≤ d.toRat - y ∧ d.toRat - y ≤ tiny := by
    obtain ⟨n, low, high⟩ := floor_nat (y := y * 2 ^ 50) (by grind)
    have : n < 2 ^ 53 := by
      have : (n : Rat) < ((2 ^ 53 : Nat) : Rat) := by
        have : ((2 ^ 53 : Nat) : Rat) = 2 ^ 53 := by decide +kernel
        grind
      exact Rat.natCast_lt_natCast.mp this
    obtain ⟨d, value⟩ := few_digits n 50 this (by decide)
    exact ⟨d, by unfold tiny; grind, by unfold tiny; grind⟩
  have step : 0 ≤ tiny := by decide +kernel
  by_cases pos : 0 ≤ x
  · obtain ⟨d, hd⟩ := grid x pos h.2
    exact as_near near step hd
  · obtain ⟨d, hd⟩ := grid (-x) (by grind) (by grind)
    obtain ⟨f, hf⟩ := flip d
    exact as_near near step (d := f) (by grind)

/-- Below 1 the steps are finer. -/
private theorem closer {x : Rat} {v : FiniteFloat} (near : Nearest x v) (h : 0 ≤ x ∧ x ≤ 1) :
    v.toRat - x ≤ 1 / 2 ^ 54 := by
  have step : (0 : Rat) ≤ 1 / 2 ^ 54 := by decide +kernel
  obtain ⟨n, low, high⟩ := floor_nat (y := x * 2 ^ 53 + 1 / 2) (by grind)
  by_cases small : n < 2 ^ 53
  · obtain ⟨d, value⟩ := few_digits n 53 small (by decide)
    exact (as_near near step (d := d) (by grind)).2
  · have : ((2 ^ 53 : Nat) : Rat) ≤ n := Rat.natCast_le_natCast.mpr (by omega)
    have : ((2 ^ 53 : Nat) : Rat) = 2 ^ 53 := by decide +kernel
    exact (as_near near step (d := one) (by rw [one_eq]; grind)).2

private theorem one_le_pow (m : Nat) : (1 : Rat) ≤ 2 ^ m := by
  induction m with
  | zero => simp
  | succ m ih => rw [Rat.pow_succ]; grind

/-- There is no float just above 1. -/
private theorem gap {a : FiniteFloat} (h : 1 < a.toRat) : 1 + 1 / 2 ^ 52 ≤ a.toRat := by
  have magnitude : a.toRat = a.magnitude := by
    have := magnitude_nonneg a
    unfold FiniteFloat.toRat at h ⊢
    split at h <;> grind
  rw [magnitude] at h ⊢
  obtain ⟨negative, ⟨e, he⟩, ⟨f, hf⟩⟩ := a
  have two : (2 : Rat) ≠ 0 := by decide
  have most : (f : Rat) ≤ 2 ^ 52 - 1 := by
    have : ((f + 1 : Nat) : Rat) ≤ ((2 ^ 52 : Nat) : Rat) := Rat.natCast_le_natCast.mpr hf
    have : ((2 ^ 52 : Nat) : Rat) = 2 ^ 52 := by decide +kernel
    rw [Rat.natCast_add] at *
    grind
  have base : ((2 ^ 52 + f : Nat) : Rat) = 2 ^ 52 + f := by
    rw [Rat.natCast_add, Rat.natCast_pow]; rfl
  have fpos : (0 : Rat) ≤ f := Rat.natCast_nonneg
  by_cases large : 1023 ≤ e
  · have e0 : e ≠ 0 := by omega
    simp only [FiniteFloat.magnitude, e0, ite_false, base] at h ⊢
    obtain ⟨m, rfl⟩ := Nat.exists_eq_add_of_le large
    have power : (2 : Rat) ^ (Int.ofNat (1023 + m) - 1075) * 2 ^ 52 = 2 ^ m := by
      rw [← Rat.zpow_natCast 2 m, ← Rat.zpow_natCast 2 52, ← Rat.zpow_add two]
      congr 1
      simp only [Int.ofNat_eq_natCast]; omega
    have pos : 0 < (2 : Rat) ^ (Int.ofNat (1023 + m) - 1075) := Rat.zpow_pos (by decide)
    generalize (2 : Rat) ^ (Int.ofNat (1023 + m) - 1075) = p at power h pos ⊢
    cases m with
    | zero =>
      have p52 : p * 2 ^ 52 = 1 := by simpa using power
      have p' : p = 1 / 2 ^ 52 := by grind
      subst p'
      have : f ≠ 0 := by rintro rfl; simp at h; grind
      have : ((1 : Nat) : Rat) ≤ f := Rat.natCast_le_natCast.mpr (by omega)
      have : ((1 : Nat) : Rat) = 1 := rfl
      grind
    | succ m =>
      have := one_le_pow m
      have double : (2 : Rat) ^ (m + 1) = 2 ^ m * 2 := by rw [Rat.pow_succ]
      rw [double] at power
      have := Rat.mul_nonneg fpos (Rat.le_of_lt pos)
      have : 2 ≤ p * 2 ^ 52 := by rw [power]; grind
      grind
  · exfalso
    have below : (2 : Rat) ^ (-1022 : Int) * 2 ^ 1022 = 1 := by
      rw [← Rat.zpow_natCast 2 1022, ← Rat.zpow_add two]
      exact Rat.zpow_zero 2
    by_cases e0 : e = 0
    · subst e0
      have small : (2 : Rat) ^ (-1074 : Int) * 2 ^ 1074 = 1 := by
        rw [← Rat.zpow_natCast 2 1074, ← Rat.zpow_add two]
        exact Rat.zpow_zero 2
      have split : (2 : Rat) ^ 1074 = 2 ^ 52 * 2 ^ 1022 := pow_split 52 1022
      have := one_le_pow 1022
      rw [split] at small
      simp only [FiniteFloat.magnitude, ite_true] at h
      split at h
      · grind
      · generalize (2 : Rat) ^ (-1074 : Int) = p at h small
        generalize (2 : Rat) ^ 1022 = q at this small
        have pos : 0 < p := by
          by_cases c : 0 < p
          · exact c
          · have := Rat.mul_nonneg (show 0 ≤ -p by grind) (show 0 ≤ q by grind)
            grind
        have := Rat.mul_nonneg (show 0 ≤ p by grind) (show 0 ≤ q - 1 by grind)
        have := Rat.mul_nonneg (show 0 ≤ p by grind) (show 0 ≤ 2 ^ 52 - 1 - (f : Rat) by grind)
        grind
    · simp only [FiniteFloat.magnitude, e0, ite_false, base] at h
      obtain ⟨m, hm⟩ := Nat.exists_eq_add_of_le (show e ≤ 1022 by omega)
      have power : (2 : Rat) ^ (Int.ofNat e - 1075) * (2 ^ 53 * 2 ^ m) = 1 := by
        rw [← pow_split, ← Rat.zpow_natCast 2 (53 + m), ← Rat.zpow_add two]
        have : Int.ofNat e - 1075 + ((53 + m : Nat) : Int) = 0 := by
          simp only [Int.ofNat_eq_natCast]; omega
        rw [this, Rat.zpow_zero]
      have pos : 0 < (2 : Rat) ^ (Int.ofNat e - 1075) := Rat.zpow_pos (by decide)
      have := one_le_pow m
      generalize (2 : Rat) ^ (Int.ofNat e - 1075) = p at h power pos
      generalize (2 : Rat) ^ m = q at this power
      have := Rat.mul_nonneg (show 0 ≤ p by grind) (show 0 ≤ q - 1 by grind)
      have := Rat.mul_nonneg (show 0 ≤ p by grind) (show 0 ≤ 2 ^ 52 - 1 - (f : Rat) by grind)
      grind

/-- What a sum rounds to is at most 1 if its parts are at most `1 - share` and `share`, also
after `1 - share` was rounded. -/
private theorem two_shares {y share : Rat} {rest total : FiniteFloat}
    (h : 0 ≤ share ∧ share ≤ 1) (hr : Nearest (1 - share) rest)
    (hy : y ≤ rest.toRat + share) (ht : Nearest y total) : total.toRat ≤ 1 := by
  have := closer hr ⟨by grind, by grind⟩
  by_cases c : total.toRat ≤ 1
  · exact c
  · have := gap (a := total) (by grind)
    have := (ht one).1
    rw [one_eq] at this
    have : 0 < (total.toRat - 1) * (total.toRat + 1 - 2 * y) :=
      Rat.mul_pos (by grind) (by grind)
    grind

/-! ## The operations of the translated code -/

/-- The amount that a map holds under a name. -/
def Has (map : Term) (name : String) (amount : FiniteFloat) : Prop :=
  ∃ entries, map = .map entries ∧ Term.mapLookup entries (.atom name) = some (.float amount)

def higher (a b : FiniteFloat) : FiniteFloat := if b.toRat ≤ a.toRat then a else b
def lower (a b : FiniteFloat) : FiniteFloat := if a.toRat ≤ b.toRat then a else b

private theorem max_eq (a b : FiniteFloat) :
    Erlang.erlang.«max/2» (.float a) (.float b) = .ok (.float (higher a b)) := by
  simp only [Erlang.erlang.«max/2», Term.compare_floats, compareOfLessAndEq, higher]
  by_cases lt : a.toRat < b.toRat
  · have : ¬ b.toRat ≤ a.toRat := by grind
    simp [lt, this]
  · have : b.toRat ≤ a.toRat := by grind
    by_cases eq : a.toRat = b.toRat <;> simp [lt, this, eq]

private theorem min_eq (a b : FiniteFloat) :
    Erlang.erlang.«min/2» (.float a) (.float b) = .ok (.float (lower a b)) := by
  simp only [Erlang.erlang.«min/2», Term.compare_floats, compareOfLessAndEq, lower]
  by_cases lt : a.toRat < b.toRat
  · have : a.toRat ≤ b.toRat := by grind
    simp [lt, this]
  · by_cases eq : a.toRat = b.toRat
    · have : a.toRat ≤ b.toRat := by grind
      simp [eq]
    · have : ¬ a.toRat ≤ b.toRat := by grind
      simp [lt, eq, this]

private theorem bind_ok {α β : Type} {x : Except Lynx.Exception α}
    {f : α → Except Lynx.Exception β} {v : β} (h : (x >>= f) = .ok v) :
    ∃ a, x = .ok a ∧ f a = .ok v := by
  cases x with
  | error => cases h
  | ok a => exact ⟨a, rfl, h⟩

private theorem sub_ok {a b : FiniteFloat} {t : Term}
    (h : Erlang.erlang.«-/2» (.float a) (.float b) = .ok t) :
    ∃ v, a.sub b = some v ∧ t = .float v := by
  simp only [Erlang.erlang.«-/2»] at h
  cases e : a.sub b with
  | none => simp [e] at h
  | some v => simp [e] at h; exact ⟨v, rfl, h.symm⟩

-- For any integer, so that nothing unfolds how a certain one becomes a float.
set_option maxRecDepth 4000 in
private theorem int_sub_ok {n : Int} {u b : FiniteFloat} {t : Term}
    (hu : FiniteFloat.ofInt n = some u)
    (h : Erlang.erlang.«-/2» (.integer n) (.float b) = .ok t) :
    ∃ v, u.sub b = some v ∧ t = .float v := by
  have plain : Erlang.erlang.«-/2» (.integer n) (.float b) =
      (FiniteFloat.ofInt n >>= fun x => x.sub b).elim
        (throw (.error (.atom "badarith")) : Except Lynx.Exception Term)
        fun value => .ok (.float value) := rfl
  have bound (f : FiniteFloat → Option FiniteFloat) : (some u >>= f) = f u := rfl
  rw [plain, hu, bound] at h
  generalize u.sub b = found at h ⊢
  cases found with
  | none => cases h
  | some v => cases h; exact ⟨v, rfl, rfl⟩

private theorem one_minus {b : FiniteFloat} {t : Term} (ieee : SumsRound)
    (h : Erlang.erlang.«-/2» (.integer 1) (.float b) = .ok t) :
    ∃ v, Nearest (1 - b.toRat) v ∧ t = .float v := by
  obtain ⟨u, hu, value⟩ := FiniteFloat.ofInt_exact 1 (by decide)
  obtain ⟨v, e, ht⟩ := int_sub_ok hu h
  have near := ieee.sub e
  rw [value] at near
  exact ⟨v, near, ht⟩

private theorem div_ok {a b : FiniteFloat} {t : Term}
    (h : Erlang.erlang.«//2» (.float a) (.float b) = .ok t) :
    ∃ v, a.div b = some v ∧ t = .float v := by
  simp only [Erlang.erlang.«//2»] at h
  cases e : a.div b with
  | none => simp [e] at h
  | some v => simp [e] at h; exact ⟨v, rfl, h.symm⟩

private theorem mul_ok {a b : FiniteFloat} {t : Term}
    (h : Erlang.erlang.«*/2» (.float a) (.float b) = .ok t) :
    ∃ v, a.mul b = some v ∧ t = .float v := by
  simp only [Erlang.erlang.«*/2»] at h
  cases e : a.mul b with
  | none => simp [e] at h
  | some v => simp [e] at h; exact ⟨v, rfl, h.symm⟩

private theorem add_ok {a b : FiniteFloat} {t : Term}
    (h : Erlang.erlang.«+/2» (.float a) (.float b) = .ok t) :
    ∃ v, a.add b = some v ∧ t = .float v := by
  simp only [Erlang.erlang.«+/2»] at h
  cases e : a.add b with
  | none => simp [e] at h
  | some v => simp [e] at h; exact ⟨v, rfl, h.symm⟩

/-! ## Sharing clouds out: `clouded/1` -/

/-- The numbers in the code: 0.5, 0.35, 0.6 and 1.5. -/
private def half : FiniteFloat := ⟨false, 1022, 0⟩
private def span : FiniteFloat := ⟨false, 1021, 1801439850948198⟩
private def lot : FiniteFloat := ⟨false, 1022, 900719925474099⟩
private def more : FiniteFloat := ⟨false, 1023, 2251799813685248⟩

private theorem half_eq : half.toRat = 1 / 2 := by decide +kernel
private theorem span_near : 3499 / 10000 ≤ span.toRat ∧ span.toRat ≤ 3501 / 10000 := by
  decide +kernel
private theorem lot_near : 5999 / 10000 ≤ lot.toRat ∧ lot.toRat ≤ 6001 / 10000 := by
  decide +kernel
private theorem more_eq : more.toRat = 3 / 2 := by decide +kernel

/-- What `clouded/1` does with the three amounts, step by step. -/
private structure Steps (c r s heavy scattered veils rain storm : FiniteFloat) : Prop where
  heavyIs : ∃ less q, c.sub half = some less ∧ less.div span = some q ∧
    heavy = lower (higher q zero) one
  scatteredIs : ∃ thin rest, lot.mul heavy = some thin ∧
    Erlang.erlang.«-/2» (.integer 1) (.float thin) = .ok (.float rest) ∧ c.mul rest = some scattered
  veilsIs : ∃ full, c.mul more = some full ∧ veils = lower full lot
  rainIs : r.mul heavy = some rain
  stormIs : s.mul heavy = some storm

private theorem sub_float {t u : Term} (h : Erlang.erlang.«-/2» (.integer 1) t = .ok u)
    {a : FiniteFloat} (ht : t = .float a) : ∃ v, u = .float v := by
  subst ht
  rcases Erlang.erlang.«-/2_ok_cases» h with ⟨_, _, _, impossible, _⟩ | found
  · cases impossible
  · exact found

private theorem steps {weather result : Term} {c r s : FiniteFloat}
    (hc : Has weather "clouds" c) (hr : Has weather "rain" r) (hs : Has weather "storm" s)
    (returned : Elixir.Wyram.Engine.Weather.«clouded/1» weather = .ok result) :
    ∃ heavy scattered veils rain storm, Steps c r s heavy scattered veils rain storm ∧
      Has result "rain_clouds" heavy ∧ Has result "scattered" scattered ∧
      Has result "veils" veils ∧ Has result "rain" rain ∧ Has result "storm" storm := by
  obtain ⟨entries, rfl, hc⟩ := hc
  obtain ⟨_, same, hr⟩ := hr
  cases same
  obtain ⟨_, same, hs⟩ := hs
  cases same
  have keys : Term.getMapKeys [.atom "clouds", .atom "rain", .atom "storm"] (.map entries) =
      [.float c, .float r, .float s] := by
    rw [Term.getMapKeys_map]
    simp [List.mapM_cons, hc, hr, hs]
  simp only [Elixir.Wyram.Engine.Weather.«clouded/1», keys] at returned
  obtain ⟨_, step, returned⟩ := bind_ok returned
  obtain ⟨less, h1, rfl⟩ := sub_ok step
  obtain ⟨_, step, returned⟩ := bind_ok returned
  obtain ⟨q, h2, rfl⟩ := div_ok step
  obtain ⟨_, step, returned⟩ := bind_ok returned
  rw [max_eq] at step
  cases step
  obtain ⟨_, step, returned⟩ := bind_ok returned
  rw [min_eq] at step
  cases step
  obtain ⟨_, step, returned⟩ := bind_ok returned
  simp only [Erlang.maps.«remove/2»] at step
  cases step
  obtain ⟨_, step, returned⟩ := bind_ok returned
  obtain ⟨thin, h3, rfl⟩ := mul_ok step
  obtain ⟨_, h4, returned⟩ := bind_ok returned
  obtain ⟨rest, rfl⟩ := sub_float h4 rfl
  obtain ⟨_, step, returned⟩ := bind_ok returned
  obtain ⟨scattered, h5, rfl⟩ := mul_ok step
  obtain ⟨_, step, returned⟩ := bind_ok returned
  obtain ⟨full, h6, rfl⟩ := mul_ok step
  obtain ⟨_, step, returned⟩ := bind_ok returned
  rw [min_eq] at step
  cases step
  obtain ⟨_, step, returned⟩ := bind_ok returned
  obtain ⟨rain, h7, rfl⟩ := mul_ok step
  obtain ⟨_, step, returned⟩ := bind_ok returned
  obtain ⟨storm, h8, rfl⟩ := mul_ok step
  simp [Erlang.maps.«put/3», Erlang.erlang.«is_map/1», Term.true] at returned
  subst returned
  refine ⟨_, scattered, _, rain, storm,
    ⟨⟨less, q, h1, h2, rfl⟩, ⟨thin, rest, h3, h4, h5⟩, ⟨full, h6, rfl⟩, h7, h8⟩, ?_, ?_, ?_, ?_, ?_⟩ <;>
    exact ⟨_, rfl, by simp <;> rfl⟩

def Amount (a : FiniteFloat) : Prop := 0 ≤ a.toRat ∧ a.toRat ≤ 1

private theorem unit {a b : Rat} (ha : 0 ≤ a ∧ a ≤ 1) (hb : 0 ≤ b ∧ b ≤ 1) :
    0 ≤ a * b ∧ a * b ≤ a ∧ a * b ≤ b := by
  have := Rat.mul_nonneg ha.1 hb.1
  have := Rat.mul_nonneg ha.1 (show 0 ≤ 1 - b by grind)
  have := Rat.mul_nonneg hb.1 (show 0 ≤ 1 - a by grind)
  grind

private theorem cut (q : FiniteFloat) : Amount (lower (higher q zero) one) := by
  have := zero_eq
  have := one_eq
  unfold Amount lower higher
  repeat' split
  all_goals grind

/-- There is never more rain or lightning than rain clouds. No assumption is needed. -/
theorem rain_needs_clouds {weather result : Term} {c r s : FiniteFloat}
    (hc : Has weather "clouds" c) (hr : Has weather "rain" r) (hs : Has weather "storm" s)
    (rain : Amount r) (storm : Amount s)
    (returned : Elixir.Wyram.Engine.Weather.«clouded/1» weather = .ok result) :
    ∃ clouds rain storm, Has result "rain_clouds" clouds ∧ Has result "rain" rain ∧
      Has result "storm" storm ∧ rain.toRat ≤ clouds.toRat ∧ storm.toRat ≤ clouds.toRat := by
  obtain ⟨heavy, _, _, rain', storm', done, h1, _, _, h2, h3⟩ := steps hc hr hs returned
  have : Amount heavy := by
    obtain ⟨_, q, _, _, rfl⟩ := done.heavyIs
    exact cut q
  exact ⟨heavy, rain', storm', h1, h2, h3,
    le_of_nearest (FiniteFloat.mul_nearest done.rainIs) (unit rain this).2.2,
    le_of_nearest (FiniteFloat.mul_nearest done.stormIs) (unit storm this).2.2⟩

private theorem product {a b p : FiniteFloat} (ha : Amount a) (hb : Amount b)
    (h : a.mul b = some p) : Amount p := by
  have := unit ha hb
  have near := FiniteFloat.mul_nearest h
  exact ⟨nonneg near this.1, le_one near (Rat.le_trans this.2.1 ha.2)⟩

private theorem rest_amount {b v : FiniteFloat} (hb : Amount b) (h : Nearest (1 - b.toRat) v) :
    Amount v := by
  unfold Amount at hb
  exact ⟨nonneg h (by grind), le_one h (by grind)⟩

/-- Every amount that `clouded/1` gives lies between 0 and 1. -/
theorem clouded_amounts (ieee : SumsRound) {weather result : Term} {c r s : FiniteFloat}
    (hc : Has weather "clouds" c) (hr : Has weather "rain" r) (hs : Has weather "storm" s)
    (clouds : Amount c) (rain : Amount r) (storm : Amount s)
    (returned : Elixir.Wyram.Engine.Weather.«clouded/1» weather = .ok result) :
    ∀ name ∈ ["rain_clouds", "scattered", "veils", "rain", "storm"],
      ∃ amount, Has result name amount ∧ Amount amount := by
  obtain ⟨heavy, scattered, veils, rain', storm', done, h1, h2, h3, h4, h5⟩ :=
    steps hc hr hs returned
  have heavyAmount : Amount heavy := by
    obtain ⟨_, q, _, _, rfl⟩ := done.heavyIs
    exact cut q
  have scatteredAmount : Amount scattered := by
    obtain ⟨thin, rest, ht, hrest, hsc⟩ := done.scatteredIs
    obtain ⟨_, near, same⟩ := one_minus ieee hrest
    cases same
    have : Amount lot := by have := lot_near; unfold Amount; grind
    exact product clouds (rest_amount (product this heavyAmount ht) near) hsc
  have veilsAmount : Amount veils := by
    obtain ⟨full, hf, rfl⟩ := done.veilsIs
    have := lot_near
    have := nonneg (FiniteFloat.mul_nearest hf) (Rat.mul_nonneg clouds.1 (by rw [more_eq]; decide +kernel))
    unfold Amount lower
    split <;> grind
  simp only [List.mem_cons, List.not_mem_nil, or_false, forall_eq_or_imp, forall_eq]
  exact ⟨⟨_, h1, heavyAmount⟩, ⟨_, h2, scatteredAmount⟩, ⟨_, h3, veilsAmount⟩,
    ⟨_, h4, product rain heavyAmount done.rainIs⟩, ⟨_, h5, product storm heavyAmount done.stormIs⟩⟩

/-! ## No jumps -/

/-- Two amounts differ by at most `d`. -/
def Within (d : Rat) (a b : FiniteFloat) : Prop := -d ≤ a.toRat - b.toRat ∧ a.toRat - b.toRat ≤ d

/-- What rounding adds at most, over all steps. -/
def slack : Rat := 1 / 2 ^ 46

private theorem slack_eq : slack = 16 * tiny := by decide +kernel
private theorem tiny_small : 0 ≤ tiny ∧ tiny ≤ 1 / 10000 := by decide +kernel

private theorem scaled {x w d : Rat} (hx : -d ≤ x ∧ x ≤ d) (hw : -1 ≤ w ∧ w ≤ 1) :
    -d ≤ x * w ∧ x * w ≤ d := by
  have := Rat.mul_nonneg (show 0 ≤ d - x by grind) (show 0 ≤ 1 + w by grind)
  have := Rat.mul_nonneg (show 0 ≤ d + x by grind) (show 0 ≤ 1 - w by grind)
  have := Rat.mul_nonneg (show 0 ≤ d - x by grind) (show 0 ≤ 1 - w by grind)
  have := Rat.mul_nonneg (show 0 ≤ d + x by grind) (show 0 ≤ 1 + w by grind)
  grind

/-- A product of two amounts changes by no more than both of them together. -/
private theorem product_within {a a' b b' d e : Rat} (ha : -d ≤ a - a' ∧ a - a' ≤ d)
    (hb : -e ≤ b - b' ∧ b - b' ≤ e) (ub : 0 ≤ b ∧ b ≤ 1) (ua : 0 ≤ a' ∧ a' ≤ 1) :
    -(d + e) ≤ a * b - a' * b' ∧ a * b - a' * b' ≤ d + e := by
  have := scaled ha (w := b) (by grind)
  have := scaled hb (w := a') (by grind)
  grind

private theorem unscale {x y k d : Rat} (h : x * k = y) (hk : 3499 / 10000 ≤ k)
    (hy : -d ≤ y ∧ y ≤ d) : -(29 / 10 * d) ≤ x ∧ x ≤ 29 / 10 * d := by
  have := Rat.mul_nonneg (show 0 ≤ d by grind) (show 0 ≤ k - 3499 / 10000 by grind)
  constructor
  · by_cases c : -(29 / 10 * d) ≤ x
    · exact c
    · have : 0 < (-(29 / 10 * d) - x) * k := Rat.mul_pos (by grind) (by grind)
      grind
  · by_cases c : x ≤ 29 / 10 * d
    · exact c
    · have : 0 < (x - 29 / 10 * d) * k := Rat.mul_pos (by grind) (by grind)
      grind

private theorem quotient (ieee : SumsRound) {c less q : FiniteFloat} (hc : Amount c)
    (h1 : c.sub half = some less) (h2 : less.div span = some q) :
    ∃ x, x * span.toRat = less.toRat ∧ (-tiny ≤ q.toRat - x ∧ q.toRat - x ≤ tiny) ∧
      (-tiny ≤ less.toRat - (c.toRat - 1 / 2) ∧ less.toRat - (c.toRat - 1 / 2) ≤ tiny) := by
  have t := tiny_small
  have k := span_near
  have near := ieee.sub h1
  rw [half_eq] at near
  unfold Amount at hc
  have small := close near ⟨by grind, by grind⟩
  have back : less.toRat / span.toRat * span.toRat = less.toRat :=
    Rat.div_mul_cancel (by grind)
  have size := unscale (d := 1) back k.1 ⟨by grind, by grind⟩
  exact ⟨_, back, close (FiniteFloat.div_nearest h2) ⟨by grind, by grind⟩, small⟩

private theorem cut_within {q q' : FiniteFloat} {d : Rat} (hd : 0 ≤ d)
    (h : -d ≤ q.toRat - q'.toRat ∧ q.toRat - q'.toRat ≤ d) :
    Within d (lower (higher q zero) one) (lower (higher q' zero) one) := by
  have := zero_eq
  have := one_eq
  unfold Within lower higher
  repeat' split
  all_goals grind

private theorem heavy_within (ieee : SumsRound) {c c' heavy heavy' : FiniteFloat} {d : Rat}
    (hc : Amount c) (hc' : Amount c') (h : Within d c c')
    (done : ∃ less q, c.sub half = some less ∧ less.div span = some q ∧
      heavy = lower (higher q zero) one)
    (done' : ∃ less q, c'.sub half = some less ∧ less.div span = some q ∧
      heavy' = lower (higher q zero) one) :
    Within (29 / 10 * d + 8 * tiny) heavy heavy' := by
  obtain ⟨less, q, h1, h2, rfl⟩ := done
  obtain ⟨less', q', h1', h2', rfl⟩ := done'
  obtain ⟨x, hx, hq, hl⟩ := quotient ieee hc h1 h2
  obtain ⟨x', hx', hq', hl'⟩ := quotient ieee hc' h1' h2'
  have t := tiny_small
  unfold Within at h
  have := unscale (x := x - x') (y := less.toRat - less'.toRat) (d := d + 2 * tiny)
    (by grind) span_near.1 ⟨by grind, by grind⟩
  exact cut_within (by grind) ⟨by grind, by grind⟩

private theorem times_within {a a' b b' p p' : FiniteFloat} {d e : Rat} (ha : Amount a)
    (ha' : Amount a') (hb : Amount b) (hb' : Amount b') (h : Within d a a') (k : Within e b b')
    (hp : a.mul b = some p) (hp' : a'.mul b' = some p') : Within (d + e + 2 * tiny) p p' := by
  have := product_within h k hb ha'
  have u := unit ha hb
  have u' := unit ha' hb'
  unfold Amount at ha ha'
  have := close (FiniteFloat.mul_nearest hp) ⟨by grind, by grind⟩
  have := close (FiniteFloat.mul_nearest hp') ⟨by grind, by grind⟩
  unfold Within
  grind

/-- A small change of the amounts that go into `clouded/1` changes what comes out by at most
three times the change of the clouds, plus the change of rain and lightning. -/
theorem clouded_never_jumps (ieee : SumsRound) {before after result result' : Term}
    {c r s c' r' s' : FiniteFloat} {clouds rain : Rat}
    (hc : Has before "clouds" c) (hr : Has before "rain" r) (hs : Has before "storm" s)
    (hc' : Has after "clouds" c') (hr' : Has after "rain" r') (hs' : Has after "storm" s')
    (amounts : ∀ a ∈ [c, r, s, c', r', s'], Amount a)
    (near : Within clouds c c' ∧ Within rain r r' ∧ Within rain s s')
    (returned : Elixir.Wyram.Engine.Weather.«clouded/1» before = .ok result)
    (returned' : Elixir.Wyram.Engine.Weather.«clouded/1» after = .ok result') :
    ∀ name ∈ ["rain_clouds", "scattered", "veils", "rain", "storm"],
      ∃ a a', Has result name a ∧ Has result' name a' ∧
        Within (3 * clouds + rain + slack) a a' := by
  simp only [List.mem_cons, List.not_mem_nil, or_false, forall_eq_or_imp, forall_eq] at amounts
  obtain ⟨ac, ar, as, ac', ar', as'⟩ := amounts
  obtain ⟨nc, nr, ns⟩ := near
  obtain ⟨heavy, scattered, veils, rain₁, storm₁, done, h1, h2, h3, h4, h5⟩ :=
    steps hc hr hs returned
  obtain ⟨heavy', scattered', veils', rain₂, storm₂, done', h1', h2', h3', h4', h5'⟩ :=
    steps hc' hr' hs' returned'
  have t := tiny_small
  have room : 0 ≤ clouds ∧ 0 ≤ rain := by unfold Within at nc nr; constructor <;> grind
  have ah : Amount heavy := by obtain ⟨_, q, _, _, rfl⟩ := done.heavyIs; exact cut q
  have ah' : Amount heavy' := by obtain ⟨_, q, _, _, rfl⟩ := done'.heavyIs; exact cut q
  have nh := heavy_within ieee ac ac' nc done.heavyIs done'.heavyIs
  have wide {d : Rat} {a a' : FiniteFloat} (h : Within d a a')
      (fits : d ≤ 3 * clouds + rain + 16 * tiny) : Within (3 * clouds + rain + slack) a a' := by
    rw [slack_eq]; unfold Within at h ⊢; grind
  have ns' : Within (3 * clouds + rain + slack) scattered scattered' := by
    obtain ⟨thin, rest, ht, hrest, hsc⟩ := done.scatteredIs
    obtain ⟨thin', rest', ht', hrest', hsc'⟩ := done'.scatteredIs
    obtain ⟨_, nrest, same⟩ := one_minus ieee hrest
    cases same
    obtain ⟨_, nrest', same⟩ := one_minus ieee hrest'
    cases same
    have l := lot_near
    have al : Amount lot := by unfold Amount; grind
    have at' := product al ah ht
    have at'' := product al ah' ht'
    have rt := rest_amount at' nrest
    have rt' := rest_amount at'' nrest'
    have u := unit al ah
    have u' := unit al ah'
    unfold Amount at al at' at''
    have c1 := close (FiniteFloat.mul_nearest ht) ⟨by grind, by grind⟩
    have c2 := close (FiniteFloat.mul_nearest ht') ⟨by grind, by grind⟩
    have c3 := close nrest ⟨by grind, by grind⟩
    have c4 := close nrest' ⟨by grind, by grind⟩
    have shrink : -(6001 / 10000 * (29 / 10 * clouds + 8 * tiny)) ≤
          lot.toRat * heavy.toRat - lot.toRat * heavy'.toRat ∧
        lot.toRat * heavy.toRat - lot.toRat * heavy'.toRat ≤
          6001 / 10000 * (29 / 10 * clouds + 8 * tiny) := by
      unfold Within at nh
      have := Rat.mul_nonneg (show 0 ≤ lot.toRat by grind)
        (show 0 ≤ 29 / 10 * clouds + 8 * tiny - (heavy.toRat - heavy'.toRat) by grind)
      have := Rat.mul_nonneg (show 0 ≤ lot.toRat by grind)
        (show 0 ≤ 29 / 10 * clouds + 8 * tiny + (heavy.toRat - heavy'.toRat) by grind)
      have := Rat.mul_nonneg (show 0 ≤ 6001 / 10000 - lot.toRat by grind)
        (show 0 ≤ 29 / 10 * clouds + 8 * tiny by grind)
      constructor <;> grind
    have nr : Within (6001 / 10000 * (29 / 10 * clouds + 8 * tiny) + 4 * tiny) rest rest' := by
      unfold Within; constructor <;> grind
    exact wide (times_within ac ac' rt rt' nc nr hsc hsc') (by grind)
  have nv : Within (3 * clouds + rain + slack) veils veils' := by
    obtain ⟨full, hf, rfl⟩ := done.veilsIs
    obtain ⟨full', hf', rfl⟩ := done'.veilsIs
    have m := more_eq
    unfold Amount at ac ac'
    have c1 := close (FiniteFloat.mul_nearest hf) (by rw [m]; constructor <;> grind)
    have c2 := close (FiniteFloat.mul_nearest hf') (by rw [m]; constructor <;> grind)
    rw [m] at c1 c2
    refine wide (d := 3 / 2 * clouds + 2 * tiny) ?_ (by grind)
    unfold Within at nc ⊢
    unfold lower
    repeat' split
    all_goals grind
  simp only [List.mem_cons, List.not_mem_nil, or_false, forall_eq_or_imp, forall_eq]
  exact ⟨⟨_, _, h1, h1', wide nh (by grind)⟩, ⟨_, _, h2, h2', ns'⟩, ⟨_, _, h3, h3', nv⟩,
    ⟨_, _, h4, h4', wide (times_within ar ar' ah ah' nr nh done.rainIs done'.rainIs) (by grind)⟩,
    ⟨_, _, h5, h5', wide (times_within as as' ah ah' ns nh done.stormIs done'.stormIs) (by grind)⟩⟩

/-! ## The skies above some land: `above/2` -/

private theorem above_eq {skies land : Term} {a b c x y z : FiniteFloat}
    (ha : Has skies "rain_clouds" a) (hb : Has skies "rain" b) (hc : Has skies "storm" c)
    (hx : Has land "rain_clouds" x) (hy : Has land "rain" y) (hz : Has land "storm" z) :
    ∃ result, Elixir.Wyram.Engine.Weather.«above/2» skies land = .ok result ∧
      Has result "rain_clouds" (higher a x) ∧ Has result "rain" (higher b y) ∧
      Has result "storm" (higher c z) := by
  obtain ⟨s, rfl, ha⟩ := ha
  obtain ⟨_, same, hb⟩ := hb
  cases same
  obtain ⟨_, same, hc⟩ := hc
  cases same
  obtain ⟨l, rfl, hx⟩ := hx
  obtain ⟨_, same, hy⟩ := hy
  cases same
  obtain ⟨_, same, hz⟩ := hz
  cases same
  refine ⟨.map (Term.mapPut (.atom "storm") (.float (higher c z))
    (Term.mapPut (.atom "rain") (.float (higher b y))
      (Term.mapPut (.atom "rain_clouds") (.float (higher a x)) s))), ?_, ?_, ?_, ?_⟩
  · simp [Elixir.Wyram.Engine.Weather.«above/2», Term.getMapKeys_single, ha, hb, hc, hx, hy, hz,
      max_eq, Erlang.maps.«update/3», Erlang.erlang.«is_map/1», Term.true]
  all_goals exact ⟨_, rfl, by simp⟩

private theorem higher_eq (a b : FiniteFloat) :
    a.toRat ≤ (higher a b).toRat ∧ b.toRat ≤ (higher a b).toRat ∧
      (higher a b = a ∨ higher a b = b) := by
  unfold higher
  split <;> grind

/-- Rain clouds, rain and lightning above some land are those of the land or of the skies,
whichever are stronger. So there is still no more rain than rain clouds, amounts stay between
0 and 1, and they change by no more than what goes in. No assumption is needed. -/
theorem above {skies land : Term} {a b c x y z : FiniteFloat}
    (ha : Has skies "rain_clouds" a) (hb : Has skies "rain" b) (hc : Has skies "storm" c)
    (hx : Has land "rain_clouds" x) (hy : Has land "rain" y) (hz : Has land "storm" z)
    (skiesRain : b.toRat ≤ a.toRat ∧ c.toRat ≤ a.toRat)
    (landRain : y.toRat ≤ x.toRat ∧ z.toRat ≤ x.toRat)
    (amounts : ∀ v ∈ [a, b, c, x, y, z], Amount v) :
    ∃ result clouds rain storm,
      Elixir.Wyram.Engine.Weather.«above/2» skies land = .ok result ∧
      Has result "rain_clouds" clouds ∧ Has result "rain" rain ∧ Has result "storm" storm ∧
      rain.toRat ≤ clouds.toRat ∧ storm.toRat ≤ clouds.toRat ∧
      Amount clouds ∧ Amount rain ∧ Amount storm := by
  obtain ⟨result, returned, h1, h2, h3⟩ := above_eq ha hb hc hx hy hz
  simp only [List.mem_cons, List.not_mem_nil, or_false, forall_eq_or_imp, forall_eq] at amounts
  have p := higher_eq a x
  have q := higher_eq b y
  have r := higher_eq c z
  refine ⟨result, _, _, _, returned, h1, h2, h3, ?_, ?_, ?_, ?_, ?_⟩ <;>
    unfold Amount at * <;> grind

theorem above_never_jumps {skies land skies' land' : Term} {d : Rat}
    {a b c x y z a' b' c' x' y' z' : FiniteFloat}
    (ha : Has skies "rain_clouds" a) (hb : Has skies "rain" b) (hc : Has skies "storm" c)
    (hx : Has land "rain_clouds" x) (hy : Has land "rain" y) (hz : Has land "storm" z)
    (ha' : Has skies' "rain_clouds" a') (hb' : Has skies' "rain" b') (hc' : Has skies' "storm" c')
    (hx' : Has land' "rain_clouds" x') (hy' : Has land' "rain" y') (hz' : Has land' "storm" z')
    (near : Within d a a' ∧ Within d b b' ∧ Within d c c' ∧ Within d x x' ∧ Within d y y' ∧
      Within d z z') :
    ∃ result result', Elixir.Wyram.Engine.Weather.«above/2» skies land = .ok result ∧
      Elixir.Wyram.Engine.Weather.«above/2» skies' land' = .ok result' ∧
      ∀ name ∈ ["rain_clouds", "rain", "storm"],
        ∃ v v', Has result name v ∧ Has result' name v' ∧ Within d v v' := by
  obtain ⟨result, returned, h1, h2, h3⟩ := above_eq ha hb hc hx hy hz
  obtain ⟨result', returned', h1', h2', h3'⟩ := above_eq ha' hb' hc' hx' hy' hz'
  have highest {p q p' q' : FiniteFloat} (h : Within d p p') (k : Within d q q') :
      Within d (higher p q) (higher p' q') := by
    unfold Within at *
    unfold higher
    repeat' split
    all_goals grind
  obtain ⟨na, nb, nc, nx, ny, nz⟩ := near
  refine ⟨result, result', returned, returned', ?_⟩
  simp only [List.mem_cons, List.not_mem_nil, or_false, forall_eq_or_imp, forall_eq]
  exact ⟨⟨_, _, h1, h1', highest na nx⟩, ⟨_, _, h2, h2', highest nb ny⟩,
    ⟨_, _, h3, h3', highest nc nz⟩⟩

/-! ## Mixing weathers: `sum/3`, which `blend/1` calls for each amount -/

/-- Weathers with their weights, as `blend/1` gets them. -/
def weighed : List (Term × FiniteFloat) → Term
  | [] => .nil
  | (weather, weight) :: rest => .cons (.tuple ⟨[weather, .float weight]⟩) (weighed rest)

private theorem sum_cons {weather : Term} {name : String} {v weight start total : FiniteFloat}
    {rest : List (Term × FiniteFloat)} (hv : Has weather name v)
    (h : Elixir.Wyram.Engine.Weather.«sum/3» (weighed ((weather, weight) :: rest)) (.atom name)
      (.float start) = .ok (.float total)) :
    ∃ part next, v.mul weight = some part ∧ start.add part = some next ∧
      Elixir.Wyram.Engine.Weather.«sum/3» (weighed rest) (.atom name) (.float next) =
        .ok (.float total) := by
  obtain ⟨entries, rfl, found⟩ := hv
  have got : Erlang.erlang.«map_get/2» (.atom name) (.map entries) = .ok (.float v) := by
    simp only [Erlang.erlang.«map_get/2», found]
  simp only [weighed, Elixir.Wyram.Engine.Weather.«sum/3», got] at h
  obtain ⟨_, step, h⟩ := bind_ok h
  cases step
  obtain ⟨_, step, h⟩ := bind_ok h
  obtain ⟨part, h1, rfl⟩ := mul_ok step
  obtain ⟨_, step, h⟩ := bind_ok h
  obtain ⟨next, h2, rfl⟩ := add_ok step
  exact ⟨part, next, h1, h2, h⟩

private theorem sum_nil {name : String} {start total : FiniteFloat}
    (h : Elixir.Wyram.Engine.Weather.«sum/3» (weighed []) (.atom name) (.float start) =
      .ok (.float total)) : total = start := by
  simp only [weighed, Elixir.Wyram.Engine.Weather.«sum/3»] at h
  cases h
  rfl

/-- Mixing keeps the order of two amounts, for any number of weathers. With `low` as rain and
`high` as rain clouds, a mix has no more rain than rain clouds. If all of `high` are 1, it says
that no amount is above the sum of the weights, as the computer adds them. -/
theorem mix_keeps_order (ieee : SumsRound) {low high : String}
    (parts : List (Term × Term × FiniteFloat))
    (ordered : ∀ p ∈ parts, 0 ≤ p.2.2.toRat ∧
      ∃ a b, Has p.1 low a ∧ Has p.2.1 high b ∧ a.toRat ≤ b.toRat)
    {start start' total total' : FiniteFloat} (begins : start.toRat ≤ start'.toRat)
    (h : Elixir.Wyram.Engine.Weather.«sum/3» (weighed (parts.map fun p => (p.1, p.2.2)))
      (.atom low) (.float start) = .ok (.float total))
    (h' : Elixir.Wyram.Engine.Weather.«sum/3» (weighed (parts.map fun p => (p.2.1, p.2.2)))
      (.atom high) (.float start') = .ok (.float total')) :
    total.toRat ≤ total'.toRat := by
  induction parts generalizing start start' with
  | nil => rw [sum_nil h, sum_nil h']; exact begins
  | cons p rest ih =>
    obtain ⟨positive, a, b, ha, hb, le⟩ := ordered p (by simp)
    obtain ⟨part, next, m, s, h⟩ := sum_cons ha h
    obtain ⟨part', next', m', s', h'⟩ := sum_cons hb h'
    exact ih (fun q hq => ordered q (by simp [hq]))
      (add_mono ieee begins (mul_mono le positive m m') s s') h h'

/-- What a mix of two weathers is before rounding, and how little rounding adds. -/
private theorem two_parts (ieee : SumsRound) {one' two : Term} {name : String}
    {a b share rest total : FiniteFloat} (ha : Has one' name a) (hb : Has two name b)
    (ua : Amount a) (ub : Amount b) (us : Amount share)
    (weight : Erlang.erlang.«-/2» (.integer 1) (.float share) = .ok (.float rest))
    (h : Elixir.Wyram.Engine.Weather.«sum/3» (weighed [(one', rest), (two, share)]) (.atom name)
      (.float zero) = .ok (.float total)) :
    Amount total ∧
      -(4 * tiny) ≤ total.toRat - (a.toRat * (1 - share.toRat) + b.toRat * share.toRat) ∧
      total.toRat - (a.toRat * (1 - share.toRat) + b.toRat * share.toRat) ≤ 4 * tiny := by
  obtain ⟨_, near, same⟩ := one_minus ieee weight
  cases same
  obtain ⟨p, first, m1, s1, h⟩ := sum_cons ha h
  obtain ⟨q, second, m2, s2, h⟩ := sum_cons hb h
  cases sum_nil h
  have ur := rest_amount us near
  have up := product ua ur m1
  have uq := product ub us m2
  have same : first.toRat = p.toRat := exact (ieee.add s1) (by rw [zero_eq]; grind)
  have np := FiniteFloat.mul_nearest m1
  have nq := FiniteFloat.mul_nearest m2
  have ns := ieee.add s2
  rw [same] at ns
  have u1 := unit ua ur
  have u2 := unit ub us
  have lp := le_of_nearest np u1.2.2
  have lq := le_of_nearest nq u2.2.2
  have t := tiny_small
  unfold Amount at *
  have c1 := close near ⟨by grind, by grind⟩
  have c2 := close np ⟨by grind, by grind⟩
  have c3 := close nq ⟨by grind, by grind⟩
  have c4 := close ns ⟨by grind, by grind⟩
  have := scaled c1 (w := a.toRat) (by grind)
  exact ⟨⟨nonneg ns (by grind), two_shares us near (by grind) ns⟩, by grind, by grind⟩

/-- While one spell of weather becomes the next, with the weights `1 - share` and `share`,
every amount stays between 0 and 1. -/
theorem change_amounts (ieee : SumsRound) {before after : Term} {name : String}
    {a b share rest total : FiniteFloat} (ha : Has before name a) (hb : Has after name b)
    (ua : Amount a) (ub : Amount b) (us : Amount share)
    (weight : Erlang.erlang.«-/2» (.integer 1) (.float share) = .ok (.float rest))
    (h : Elixir.Wyram.Engine.Weather.«sum/3» (weighed [(before, rest), (after, share)])
      (.atom name) (.float zero) = .ok (.float total)) : Amount total :=
  (two_parts ieee ha hb ua ub us weight h).1

/-- It also never changes by more than the share does. -/
theorem change_never_jumps (ieee : SumsRound) {before after : Term} {name : String} {d : Rat}
    {a b share rest total share' rest' total' : FiniteFloat}
    (ha : Has before name a) (hb : Has after name b)
    (ua : Amount a) (ub : Amount b) (us : Amount share) (us' : Amount share')
    (near : Within d share share')
    (weight : Erlang.erlang.«-/2» (.integer 1) (.float share) = .ok (.float rest))
    (weight' : Erlang.erlang.«-/2» (.integer 1) (.float share') = .ok (.float rest'))
    (h : Elixir.Wyram.Engine.Weather.«sum/3» (weighed [(before, rest), (after, share)])
      (.atom name) (.float zero) = .ok (.float total))
    (h' : Elixir.Wyram.Engine.Weather.«sum/3» (weighed [(before, rest'), (after, share')])
      (.atom name) (.float zero) = .ok (.float total')) : Within (d + slack) total total' := by
  have x := (two_parts ieee ha hb ua ub us weight h).2
  have y := (two_parts ieee ha hb ua ub us' weight' h').2
  have t := tiny_small
  unfold Amount at ua ub
  have := scaled (w := b.toRat - a.toRat) near (by grind)
  rw [slack_eq]
  unfold Within
  constructor <;> grind

end Weather
