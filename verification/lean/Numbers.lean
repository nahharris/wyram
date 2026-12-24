module

public import Lynx
public import Lynx.Modules.Erlang.erlang
public import Lynx.Modules.Erlang.maps
public import Lynx.Modules.Erlang.math
public import Sums

-- How the operators of Erlang act on floats, as facts about the exact numbers that they stand for.
@[expose] public section

namespace Numbers

open Lynx Lynx.Term Lynx.Term.FiniteFloat

theorem one_le_two_pow (n : Nat) : (1 : Rat) ≤ 2 ^ n := by
  induction n with
  | zero => simp
  | succ n h => rw [Rat.pow_succ]; grind

/-- `map` has the value `value` under the atom `key`, as every struct field access reads it. -/
def Has (map : Term) (key : String) (value : Term) : Prop :=
  getMapKeys [.atom key] map = [value]

/-- The size that one rounding can add to numbers up to `2 ^ 53 * unit`. -/
def unit : Rat := 1 / 2 ^ 53

theorem tiny_lt : (2 : Rat) ^ (-1022 : Int) ≤ 1 / 2 ^ 100 := by
  have small : (2 : Rat) ^ (-1022 : Int) * 2 ^ (922 : Nat) = 2 ^ (-100 : Int) := by
    rw [← Rat.zpow_natCast, ← Rat.zpow_add (by decide)]
    rfl
  have hundred : (2 : Rat) ^ (-100 : Int) = 1 / 2 ^ 100 := by
    rw [show (-100 : Int) = -((100 : Nat) : Int) from rfl, Rat.zpow_neg, Rat.zpow_natCast,
      Rat.div_def, Rat.one_mul]
  have positive : (0 : Rat) < 2 ^ (-1022 : Int) := Rat.zpow_pos (by decide)
  have big : (1 : Rat) ≤ 2 ^ (922 : Nat) := one_le_two_pow 922
  have := Rat.mul_le_mul_of_nonneg_left big (Rat.le_of_lt positive)
  rw [small, hundred, Rat.mul_one] at this
  exact this

/-- Rounding never crosses a float. -/
theorem below {x : Rat} {value bound : FiniteFloat} (near : Nearest x value)
    (h : x ≤ bound.toRat) : value.toRat ≤ bound.toRat := by
  apply Decidable.byContradiction
  intro far
  have a := (near bound).1
  have := Rat.mul_pos (show 0 < value.toRat - bound.toRat by grind)
    (show 0 < value.toRat - x + (bound.toRat - x) by grind)
  grind

theorem above {x : Rat} {value bound : FiniteFloat} (near : Nearest x value)
    (h : bound.toRat ≤ x) : bound.toRat ≤ value.toRat := by
  apply Decidable.byContradiction
  intro far
  have a := (near bound).1
  have := Rat.mul_pos (show 0 < bound.toRat - value.toRat by grind)
    (show 0 < (x - bound.toRat) + (x - value.toRat) by grind)
  grind

set_option exponentiation.threshold 2000 in
theorem neg_toRat (f : FiniteFloat) : ({ f with negative := !f.negative } : FiniteFloat).toRat = -f.toRat := by
  cases f with
  | mk n e r => cases n <;> simp [toRat, magnitude]

@[simp] theorem neg_float (a : FiniteFloat) :
    Erlang.erlang.«-/1» (.float a) = .ok (.float { a with negative := !a.negative }) := rfl

theorem add_ok {a b : FiniteFloat} {r : Term} :
    Erlang.erlang.«+/2» (.float a) (.float b) = .ok r ↔ ∃ s, a.add b = some s ∧ r = .float s := by
  rw [Erlang.erlang.«+/2_floats»]
  cases a.add b <;> simp [eq_comm]

theorem sub_ok {a b : FiniteFloat} {r : Term} :
    Erlang.erlang.«-/2» (.float a) (.float b) = .ok r ↔ ∃ s, a.sub b = some s ∧ r = .float s := by
  simp only [Erlang.erlang.«-/2»]
  cases a.sub b <;> simp [eq_comm]

theorem mul_ok {a b : FiniteFloat} {r : Term} :
    Erlang.erlang.«*/2» (.float a) (.float b) = .ok r ↔ ∃ s, a.mul b = some s ∧ r = .float s := by
  simp only [Erlang.erlang.«*/2»]
  cases a.mul b <;> simp [eq_comm]

theorem div_ok {a b : FiniteFloat} {r : Term} :
    Erlang.erlang.«//2» (.float a) (.float b) = .ok r ↔ ∃ s, a.div b = some s ∧ r = .float s := by
  simp only [Erlang.erlang.«//2»]
  cases a.div b <;> simp [eq_comm]

theorem sqrt_ok {a : FiniteFloat} {r : Term} :
    Erlang.math.«sqrt/1» (.float a) = .ok r ↔ ∃ s, a.sqrt = some s ∧ r = .float s := by
  rw [Erlang.math.sqrt_float]
  cases a.sqrt <;> simp [eq_comm]

/-- `term` is a number that stands for `x`: a float, or an integer that a float holds exactly. -/
def Num (term : Term) (x : Rat) : Prop :=
  (∃ f : FiniteFloat, term = .float f ∧ f.toRat = x) ∨
    ∃ n : Int, term = .integer n ∧ n.natAbs ≤ 2 ^ 53 ∧ (n : Rat) = x

theorem num_float (f : FiniteFloat) : Num (.float f) f.toRat := .inl ⟨f, rfl, rfl⟩

/-- One of them is a float, so that arithmetic gives a float. -/
def Floats (a b : Term) : Prop := (∃ f, a = .float f) ∨ ∃ f, b = .float f

theorem compare_num {a b : Term} {x y : Rat} (ha : Num a x) (hb : Num b y) :
    Term.compare (fuel a b) a b = compareOfLessAndEq x y := by
  rcases ha with ⟨f, rfl, rfl⟩ | ⟨n, rfl, -, rfl⟩ <;> rcases hb with ⟨g, rfl, rfl⟩ | ⟨m, rfl, -, rfl⟩ <;>
    rw [compare_step] <;> rfl

theorem max_num {a b : Term} {x y : Rat} (ha : Num a x) (hb : Num b y) :
    Erlang.erlang.«max/2» a b = .ok (if y ≤ x then a else b) := by
  simp only [Erlang.erlang.«max/2», compare_num ha hb, compareOfLessAndEq]
  by_cases l : x < y
  · simp [l, Rat.not_le.mpr l, Ordering.isGE]
  · by_cases e : x = y <;> simp [e, Rat.not_lt.mp l, l, Ordering.isGE, Rat.lt_irrefl]

theorem min_num {a b : Term} {x y : Rat} (ha : Num a x) (hb : Num b y) :
    Erlang.erlang.«min/2» a b = .ok (if x ≤ y then a else b) := by
  simp only [Erlang.erlang.«min/2», compare_num ha hb, compareOfLessAndEq]
  by_cases l : x < y
  · simp [l, Rat.le_of_lt l, Ordering.isLE]
  · by_cases e : x = y
    · simp [e, Ordering.isLE, Rat.lt_irrefl]
    · have : ¬ x ≤ y := by grind
      simp [l, e, this, Ordering.isLE]

theorem gt_num {a b : Term} {x y : Rat} (ha : Num a x) (hb : Num b y) :
    Erlang.erlang.«>/2» a b = .ok (if y < x then Term.true else Term.false) := by
  simp only [Erlang.erlang.«>/2», compare_num ha hb, compareOfLessAndEq]
  by_cases l : x < y
  · have : ¬ y < x := by grind
    simp [l, this, Ordering.isGT]
  · by_cases e : x = y
    · simp [e, Ordering.isGT, Rat.lt_irrefl]
    · have : y < x := by grind
      simp [l, e, this, Ordering.isGT]

theorem ge_num {a b : Term} {x y : Rat} (ha : Num a x) (hb : Num b y) :
    Erlang.erlang.«>=/2» a b = .ok (if y ≤ x then Term.true else Term.false) := by
  simp only [Erlang.erlang.«>=/2», compare_num ha hb, compareOfLessAndEq]
  by_cases l : x < y
  · simp [l, Rat.not_le.mpr l, Ordering.isGE]
  · by_cases e : x = y <;> simp [e, Rat.not_lt.mp l, l, Ordering.isGE, Rat.lt_irrefl]

theorem lt_num {a b : Term} {x y : Rat} (ha : Num a x) (hb : Num b y) :
    Erlang.erlang.«</2» a b = .ok (if x < y then Term.true else Term.false) := by
  simp only [Erlang.erlang.«</2», compare_num ha hb, compareOfLessAndEq]
  by_cases l : x < y
  · simp [l, Ordering.isLT]
  · by_cases e : x = y <;> simp [l, e, Rat.lt_irrefl, Ordering.isLT]

theorem le_num {a b : Term} {x y : Rat} (ha : Num a x) (hb : Num b y) :
    Erlang.erlang.«=</2» a b = .ok (if x ≤ y then Term.true else Term.false) := by
  simp only [Erlang.erlang.«=</2», compare_num ha hb, compareOfLessAndEq]
  by_cases l : x < y
  · simp [l, Rat.le_of_lt l, Ordering.isLE]
  · by_cases e : x = y
    · simp [e, Ordering.isLE, Rat.lt_irrefl]
    · have : ¬ x ≤ y := by grind
      simp [l, e, this, Ordering.isLE]

theorem neg_num {a r : Term} {x : Rat} (ha : Num a x) (h : Erlang.erlang.«-/1» a = .ok r) :
    Num r (-x) := by
  rcases ha with ⟨f, rfl, rfl⟩ | ⟨n, rfl, small, rfl⟩
  · cases h
    exact .inl ⟨_, rfl, neg_toRat f⟩
  · cases h
    exact .inr ⟨_, rfl, by omega, by rw [Rat.intCast_neg]⟩

/-- What an operator does with one float and one number, from what it does with two floats. -/
theorem add_num {a b r : Term} {x y : Rat} (ha : Num a x) (hb : Num b y) (mixed : Floats a b)
    (h : Erlang.erlang.«+/2» a b = .ok r) : ∃ s, r = .float s ∧ Rounds (x + y) s := by
  rcases ha with ⟨f, rfl, rfl⟩ | ⟨n, rfl, small, rfl⟩ <;>
    rcases hb with ⟨g, rfl, rfl⟩ | ⟨m, rfl, small', rfl⟩
  · obtain ⟨s, eq, rfl⟩ := add_ok.mp h
    exact ⟨s, rfl, add_rounds eq⟩
  · obtain ⟨g, eq, value⟩ := ofInt_exact m small'
    rw [← value]
    rw [Erlang.erlang.«+/2_float_integer», eq] at h
    simp only [Option.bind_eq_bind, Option.bind_some] at h
    cases sum : f.add g with
    | none => rw [sum] at h; cases h
    | some s => rw [sum] at h; cases h; exact ⟨s, rfl, add_rounds sum⟩
  · obtain ⟨f, eq, value⟩ := ofInt_exact n small
    rw [← value]
    rw [Erlang.erlang.«+/2_integer_float», eq] at h
    simp only [Option.bind_eq_bind, Option.bind_some] at h
    cases sum : f.add g with
    | none => rw [sum] at h; cases h
    | some s => rw [sum] at h; cases h; exact ⟨s, rfl, add_rounds sum⟩
  · rcases mixed with ⟨f, eq⟩ | ⟨f, eq⟩ <;> cases eq

theorem sub_num {a b r : Term} {x y : Rat} (ha : Num a x) (hb : Num b y) (mixed : Floats a b)
    (h : Erlang.erlang.«-/2» a b = .ok r) : ∃ s, r = .float s ∧ Rounds (x - y) s := by
  rcases ha with ⟨f, rfl, rfl⟩ | ⟨n, rfl, small, rfl⟩ <;>
    rcases hb with ⟨g, rfl, rfl⟩ | ⟨m, rfl, small', rfl⟩
  · obtain ⟨s, eq, rfl⟩ := sub_ok.mp h
    exact ⟨s, rfl, sub_rounds eq⟩
  · obtain ⟨g, eq, value⟩ := ofInt_exact m small'
    rw [← value]
    simp only [Erlang.erlang.«-/2», eq, Option.bind_eq_bind, Option.bind_some] at h
    cases sum : f.sub g with
    | none => rw [sum] at h; cases h
    | some s => rw [sum] at h; cases h; exact ⟨s, rfl, sub_rounds sum⟩
  · obtain ⟨f, eq, value⟩ := ofInt_exact n small
    rw [← value]
    simp only [Erlang.erlang.«-/2», eq, Option.bind_eq_bind, Option.bind_some] at h
    cases sum : f.sub g with
    | none => rw [sum] at h; cases h
    | some s => rw [sum] at h; cases h; exact ⟨s, rfl, sub_rounds sum⟩
  · rcases mixed with ⟨f, eq⟩ | ⟨f, eq⟩ <;> cases eq

theorem mul_num {a b r : Term} {x y : Rat} (ha : Num a x) (hb : Num b y) (mixed : Floats a b)
    (h : Erlang.erlang.«*/2» a b = .ok r) : ∃ s, r = .float s ∧ Rounds (x * y) s := by
  rcases ha with ⟨f, rfl, rfl⟩ | ⟨n, rfl, small, rfl⟩ <;>
    rcases hb with ⟨g, rfl, rfl⟩ | ⟨m, rfl, small', rfl⟩
  · obtain ⟨s, eq, rfl⟩ := mul_ok.mp h
    exact ⟨s, rfl, mul_rounds eq⟩
  · obtain ⟨g, eq, value⟩ := ofInt_exact m small'
    rw [← value]
    simp only [Erlang.erlang.«*/2», eq, Option.bind_eq_bind, Option.bind_some] at h
    cases sum : f.mul g with
    | none => rw [sum] at h; cases h
    | some s => rw [sum] at h; cases h; exact ⟨s, rfl, mul_rounds sum⟩
  · obtain ⟨f, eq, value⟩ := ofInt_exact n small
    rw [← value]
    simp only [Erlang.erlang.«*/2», eq, Option.bind_eq_bind, Option.bind_some] at h
    cases sum : f.mul g with
    | none => rw [sum] at h; cases h
    | some s => rw [sum] at h; cases h; exact ⟨s, rfl, mul_rounds sum⟩
  · rcases mixed with ⟨f, eq⟩ | ⟨f, eq⟩ <;> cases eq

/-- A quotient is always a float, also of two integers. -/
theorem div_num {a b r : Term} {x y : Rat} (ha : Num a x) (hb : Num b y)
    (h : Erlang.erlang.«//2» a b = .ok r) : y ≠ 0 ∧ ∃ s, r = .float s ∧ Rounds (x / y) s := by
  rcases ha with ⟨f, rfl, rfl⟩ | ⟨n, rfl, small, rfl⟩ <;>
    rcases hb with ⟨g, rfl, rfl⟩ | ⟨m, rfl, small', rfl⟩
  · obtain ⟨s, eq, rfl⟩ := div_ok.mp h
    exact ⟨(div_rounds eq).1, s, rfl, (div_rounds eq).2⟩
  · obtain ⟨g, eq, value⟩ := ofInt_exact m small'
    rw [← value]
    simp only [Erlang.erlang.«//2», eq, Option.bind_eq_bind, Option.bind_some] at h
    cases sum : f.div g with
    | none => rw [sum] at h; cases h
    | some s => rw [sum] at h; cases h; exact ⟨(div_rounds sum).1, s, rfl, (div_rounds sum).2⟩
  · obtain ⟨f, eq, value⟩ := ofInt_exact n small
    rw [← value]
    simp only [Erlang.erlang.«//2», eq, Option.bind_eq_bind, Option.bind_some] at h
    cases sum : f.div g with
    | none => rw [sum] at h; cases h
    | some s => rw [sum] at h; cases h; exact ⟨(div_rounds sum).1, s, rfl, (div_rounds sum).2⟩
  · obtain ⟨f, eq, value⟩ := ofInt_exact n small
    obtain ⟨g, eq', value'⟩ := ofInt_exact m small'
    rw [← value, ← value']
    simp only [Erlang.erlang.«//2», eq, eq', Option.bind_eq_bind, Option.bind_some] at h
    cases sum : f.div g with
    | none => rw [sum] at h; cases h
    | some s => rw [sum] at h; cases h; exact ⟨(div_rounds sum).1, s, rfl, (div_rounds sum).2⟩

/-- Dividing by the integer 1 only turns integers into floats. -/
theorem div_one {a r : Term} {x : Rat} (ha : Num a x)
    (h : Erlang.erlang.«//2» a (.integer 1) = .ok r) : ∃ s, r = .float s ∧ s.toRat = x := by
  obtain ⟨-, s, rfl, near⟩ := div_num ha (.inr ⟨1, rfl, by decide, rfl⟩) h
  have same : x / ((1 : Int) : Rat) = x := by
    show x / 1 = x
    grind
  rw [same] at near
  -- The number is a float itself.
  obtain ⟨f, rfl⟩ : ∃ f : FiniteFloat, f.toRat = x := by
    rcases ha with ⟨f, -, rfl⟩ | ⟨n, -, small, rfl⟩
    · exact ⟨f, rfl⟩
    · obtain ⟨f, -, value⟩ := ofInt_exact n small
      exact ⟨f, value⟩
  exact ⟨s, rfl, Rat.le_antisymm (below near.nearest Rat.le_refl) (above near.nearest Rat.le_refl)⟩

/-- An error of rounding for numbers of a known size. -/
theorem _root_.Lynx.Term.FiniteFloat.Rounds.error {x bound : Rat} {s : FiniteFloat} (near : Rounds x s)
    (big : 1 / 2 ^ 100 ≤ bound) (low : -bound ≤ x) (high : x ≤ bound) :
    x - bound / 2 ^ 53 ≤ s.toRat ∧ s.toRat ≤ x + bound / 2 ^ 53 := by
  have := near.close bound (Rat.le_trans tiny_lt big) low high
  grind

/-- Rounding keeps the sign. -/
theorem _root_.Lynx.Term.FiniteFloat.Rounds.nonneg {x : Rat} {s : FiniteFloat} (near : Rounds x s) (h : 0 ≤ x) : 0 ≤ s.toRat := by
  have := above (bound := ⟨false, 0, 0⟩) near.nearest (by simpa using h)
  simpa using this

theorem _root_.Lynx.Term.FiniteFloat.Rounds.nonpos {x : Rat} {s : FiniteFloat} (near : Rounds x s) (h : x ≤ 0) : s.toRat ≤ 0 := by
  have := below (bound := ⟨false, 0, 0⟩) near.nearest (by simpa using h)
  simpa using this

/-- `v` is `x` after at most one rounding. -/
structure Near (x v : Rat) : Prop where
  error : ∀ bound : Rat, 1 / 2 ^ 100 ≤ bound → -bound ≤ x → x ≤ bound →
    x - bound / 2 ^ 53 ≤ v ∧ v ≤ x + bound / 2 ^ 53
  below : ∀ f : FiniteFloat, x ≤ f.toRat → v ≤ f.toRat
  above : ∀ f : FiniteFloat, f.toRat ≤ x → f.toRat ≤ v

theorem _root_.Lynx.Term.FiniteFloat.Rounds.near {x : Rat} {s : FiniteFloat} (h : Rounds x s) : Near x s.toRat :=
  ⟨fun _ big low high => h.error big low high, fun _ => below h.nearest, fun _ => above h.nearest⟩

theorem near_same (x : Rat) : Near x x :=
  ⟨fun bound big _ _ => by
    have : 0 ≤ bound := Rat.le_trans (by grind) big
    grind, fun _ h => h, fun _ h => h⟩

/-- Every number that arithmetic takes is a float. -/
theorem Num.float {a : Term} {x : Rat} (h : Num a x) : ∃ f : FiniteFloat, f.toRat = x := by
  rcases h with ⟨f, -, rfl⟩ | ⟨n, -, small, rfl⟩
  · exact ⟨f, rfl⟩
  · obtain ⟨f, -, value⟩ := ofInt_exact n small
    exact ⟨f, value⟩

/-- Rounding never crosses a number. -/
theorem Near.le {x v y : Rat} {b : Term} (h : Near x v) (hb : Num b y) (le : x ≤ y) : v ≤ y := by
  obtain ⟨f, rfl⟩ := hb.float
  exact h.below f le

theorem Near.ge {x v y : Rat} {b : Term} (h : Near x v) (hb : Num b y) (le : y ≤ x) : y ≤ v := by
  obtain ⟨f, rfl⟩ := hb.float
  exact h.above f le

theorem num_zero : Num (.integer 0) 0 := .inr ⟨0, rfl, by decide, rfl⟩

theorem Near.nonneg {x v : Rat} (h : Near x v) (le : 0 ≤ x) : 0 ≤ v := h.ge num_zero le
theorem Near.nonpos {x v : Rat} (h : Near x v) (le : x ≤ 0) : v ≤ 0 := h.le num_zero le

/-- An integer that floats hold exactly. -/
theorem num_integer (n : Int) (low : -2 ^ 53 ≤ (n : Rat)) (high : (n : Rat) ≤ 2 ^ 53) :
    Num (.integer n) n := by
  refine .inr ⟨n, rfl, ?_, rfl⟩
  have limit : ((9007199254740992 : Int) : Rat) = 2 ^ 53 := by decide +kernel
  have a : ((-9007199254740992 : Int) : Rat) ≤ (n : Rat) := by
    rw [Rat.intCast_neg, limit]
    exact low
  have b : (n : Rat) ≤ ((9007199254740992 : Int) : Rat) := by
    rw [limit]
    exact high
  rw [Rat.intCast_le_intCast] at a b
  omega

theorem add_near {a b r : Term} {x y : Rat} (ha : Num a x) (hb : Num b y)
    (h : Erlang.erlang.«+/2» a b = .ok r) (low : -2 ^ 53 ≤ x + y) (high : x + y ≤ 2 ^ 53) :
    ∃ v, Num r v ∧ Near (x + y) v := by
  by_cases mixed : Floats a b
  · obtain ⟨s, rfl, rounds⟩ := add_num ha hb mixed h
    exact ⟨_, num_float s, rounds.near⟩
  · rcases ha with ⟨f, rfl, rfl⟩ | ⟨n, rfl, small, rfl⟩
    · exact absurd (.inl ⟨f, rfl⟩) mixed
    rcases hb with ⟨g, rfl, rfl⟩ | ⟨m, rfl, small', rfl⟩
    · exact absurd (.inr ⟨g, rfl⟩) mixed
    cases h
    rw [← Rat.intCast_add] at low high ⊢
    exact ⟨_, num_integer _ low high, near_same _⟩

theorem sub_near {a b r : Term} {x y : Rat} (ha : Num a x) (hb : Num b y)
    (h : Erlang.erlang.«-/2» a b = .ok r) (low : -2 ^ 53 ≤ x - y) (high : x - y ≤ 2 ^ 53) :
    ∃ v, Num r v ∧ Near (x - y) v := by
  by_cases mixed : Floats a b
  · obtain ⟨s, rfl, rounds⟩ := sub_num ha hb mixed h
    exact ⟨_, num_float s, rounds.near⟩
  · rcases ha with ⟨f, rfl, rfl⟩ | ⟨n, rfl, small, rfl⟩
    · exact absurd (.inl ⟨f, rfl⟩) mixed
    rcases hb with ⟨g, rfl, rfl⟩ | ⟨m, rfl, small', rfl⟩
    · exact absurd (.inr ⟨g, rfl⟩) mixed
    cases h
    rw [← Rat.intCast_sub] at low high ⊢
    exact ⟨_, num_integer _ low high, near_same _⟩

theorem mul_near {a b r : Term} {x y : Rat} (ha : Num a x) (hb : Num b y)
    (h : Erlang.erlang.«*/2» a b = .ok r) (low : -2 ^ 53 ≤ x * y) (high : x * y ≤ 2 ^ 53) :
    ∃ v, Num r v ∧ Near (x * y) v := by
  by_cases mixed : Floats a b
  · obtain ⟨s, rfl, rounds⟩ := mul_num ha hb mixed h
    exact ⟨_, num_float s, rounds.near⟩
  · rcases ha with ⟨f, rfl, rfl⟩ | ⟨n, rfl, small, rfl⟩
    · exact absurd (.inl ⟨f, rfl⟩) mixed
    rcases hb with ⟨g, rfl, rfl⟩ | ⟨m, rfl, small', rfl⟩
    · exact absurd (.inr ⟨g, rfl⟩) mixed
    cases h
    rw [← Rat.intCast_mul] at low high ⊢
    exact ⟨_, num_integer _ low high, near_same _⟩

theorem div_near {a b r : Term} {x y : Rat} (ha : Num a x) (hb : Num b y)
    (h : Erlang.erlang.«//2» a b = .ok r) : y ≠ 0 ∧ ∃ v, Num r v ∧ Near (x / y) v := by
  obtain ⟨nonzero, s, rfl, rounds⟩ := div_num ha hb h
  exact ⟨nonzero, _, num_float s, rounds.near⟩

/-- `v` is the square root of `x`, within a relative `2 ^ -53`. -/
structure Root (x v : Rat) : Prop where
  given : 0 ≤ x
  nonneg : 0 ≤ v
  low : (2 ^ 53 - 1) * (2 ^ 53 - 1) * x ≤ 2 ^ 106 * (v * v)
  high : 2 ^ 106 * (v * v) ≤ (2 ^ 53 + 1) * (2 ^ 53 + 1) * x
  -- It never crosses a number either.
  below : ∀ f : FiniteFloat, 0 ≤ f.toRat → x ≤ f.toRat * f.toRat → v ≤ f.toRat

theorem sqrt_root {a r : Term} {x : Rat} (ha : Num a x) (h : Erlang.math.«sqrt/1» a = .ok r) :
    ∃ v, Num r v ∧ Root x v := by
  obtain ⟨f, s, rfl, root, rfl⟩ : ∃ f s : FiniteFloat, f.toRat = x ∧ f.sqrt = some s ∧ r = .float s := by
    rcases ha with ⟨f, rfl, rfl⟩ | ⟨n, rfl, small, rfl⟩
    · obtain ⟨s, root, rfl⟩ := sqrt_ok.mp h
      exact ⟨f, s, rfl, root, rfl⟩
    · obtain ⟨f, eq, value⟩ := ofInt_exact n small
      rw [Erlang.math.sqrt_integer, eq] at h
      obtain ⟨s, root, rfl⟩ := sqrt_ok.mp h
      exact ⟨f, s, value, root, rfl⟩
  obtain ⟨low, high⟩ := sqrt_bounds root
  have given : 0 ≤ f.toRat := by
    apply Decidable.byContradiction
    intro negative
    rw [(sqrt_eq_none f).mpr (by grind)] at root
    cases root
  have nonneg : 0 ≤ s.toRat := by
    apply Decidable.byContradiction
    intro negative
    have positive : f.toRat ≠ 0 := fun zero => by
      have := (sqrt_sign root).2.mpr zero
      grind
    have near := (sqrt_nearest root { s with negative := !s.negative }
      (by rw [neg_toRat]; grind)).2 (by rw [neg_toRat]; grind)
    rw [neg_toRat] at near
    grind
  refine ⟨_, num_float s, given, nonneg, low, high, fun g positive le => ?_⟩
  apply Decidable.byContradiction
  intro far
  have near := (sqrt_nearest root g positive).1 (by grind)
  have := Rat.mul_pos (show 0 < s.toRat - g.toRat by grind) (show 0 < s.toRat - g.toRat by grind)
  have := Rat.mul_nonneg positive (show 0 ≤ s.toRat - g.toRat by grind)
  grind

theorem Num.ite {p : Prop} [Decidable p] {a b : Term} {x y : Rat} (ha : Num a x) (hb : Num b y) :
    Num (if p then a else b) (if p then x else y) := by
  split <;> assumption

theorem abs_num {a r : Term} {x : Rat} (ha : Num a x) (h : Erlang.erlang.«abs/1» a = .ok r) :
    ∃ v, Num r v ∧ 0 ≤ v ∧ (v = x ∨ v = -x) := by
  rcases ha with ⟨f, rfl, rfl⟩ | ⟨n, rfl, small, rfl⟩
  · cases h
    refine ⟨_, num_float _, ?_, ?_⟩
    · simp only [toRat, magnitude, Bool.false_eq_true, ite_false]
      split
      · split
        · exact Rat.le_refl
        · exact Rat.mul_nonneg Rat.natCast_nonneg (Rat.le_of_lt (Rat.zpow_pos (by decide)))
      · exact Rat.mul_nonneg Rat.natCast_nonneg (Rat.le_of_lt (Rat.zpow_pos (by decide)))
    · by_cases sign : f.negative
      · right
        rw [← neg_toRat, sign]
        rfl
      · left
        congr 1
        cases f
        simp_all
  · cases h
    refine ⟨((n.natAbs : Int) : Rat), .inr ⟨_, rfl, by simpa using small, rfl⟩, ?_, ?_⟩
    · exact Rat.intCast_nonneg.mpr (by omega)
    · by_cases sign : 0 ≤ n
      · left; congr 1; omega
      · right; rw [← Rat.intCast_neg]; congr 1; omega

theorem mul_abs_le {p e P E : Rat} (hp : -P ≤ p ∧ p ≤ P) (he : -E ≤ e ∧ e ≤ E) :
    -(P * E) ≤ p * e ∧ p * e ≤ P * E := by
  have a := Rat.mul_nonneg (show 0 ≤ P - p by grind) (show 0 ≤ E + e by grind)
  have b := Rat.mul_nonneg (show 0 ≤ P + p by grind) (show 0 ≤ E - e by grind)
  have c := Rat.mul_nonneg (show 0 ≤ P - p by grind) (show 0 ≤ E - e by grind)
  have d := Rat.mul_nonneg (show 0 ≤ P + p by grind) (show 0 ≤ E + e by grind)
  grind

theorem abs_le_of_square {p P : Rat} (positive : 0 ≤ P) (h : p * p ≤ P * P) : -P ≤ p ∧ p ≤ P := by
  constructor <;> apply Decidable.byContradiction <;> intro far
  · have := Rat.mul_pos (show 0 < -p - P by grind) (show 0 < -p - P by grind)
    have := Rat.mul_nonneg positive (show 0 ≤ -p - P by grind)
    grind
  · have := Rat.mul_pos (show 0 < p - P by grind) (show 0 < p - P by grind)
    have := Rat.mul_nonneg positive (show 0 ≤ p - P by grind)
    grind

theorem div_nonneg {a b : Rat} (ha : 0 ≤ a) (hb : 0 < b) : 0 ≤ a / b := by
  apply Decidable.byContradiction
  intro negative
  have q : a / b * b = a := Rat.div_mul_cancel (by grind)
  have := Rat.mul_pos (show 0 < -(a / b) by grind) hb
  grind

/-- A pattern reads several keys at once. -/
theorem Has.cons {map value next : Term} {key : String} {keys rest : List Term}
    (one : Has map key value) (others : getMapKeys keys map = next :: rest) :
    getMapKeys (.atom key :: keys) map = value :: next :: rest := by
  unfold Has at one
  cases map with
  | map entries =>
    rw [getMapKeys_map] at one others ⊢
    simp only [List.mapM_cons, List.mapM_nil] at one ⊢
    cases first : mapLookup entries (.atom key) with
    | none => simp [first] at one
    | some found =>
      cases all : keys.mapM (mapLookup entries) with
      | none => simp [all] at others
      | some values => simp_all
  | _ => simp [getMapKeys] at one

/-- A struct update puts the value there. -/
theorem Has.update {map old : Term} {key : String} (h : Has map key old) (value : Term) :
    ∃ next, Erlang.maps.«update/3» (.atom key) value map = .ok next ∧ Has next key value ∧
      Erlang.erlang.«is_map/1» map = .ok (.atom "true") := by
  unfold Has at h
  cases map with
  | map entries =>
    refine ⟨_, Erlang.maps.update_of_getMapKeys h, ?_, rfl⟩
    unfold Has
    rw [getMapKeys_mapPut]
    simp
  | _ => simp [getMapKeys] at h

/-- A struct update leaves the other fields alone. -/
theorem update_other {map value new r : Term} {key other : String} (different : other ≠ key)
    (h : Has map other value) (put : Erlang.maps.«update/3» (.atom key) new map = .ok r) :
    Has r other value := by
  unfold Has at h ⊢
  cases map with
  | map entries =>
    cases found : mapLookup entries (.atom key) with
    | none => simp [Erlang.maps.«update/3», found] at put
    | some old =>
      have matched : getMapKeys [.atom key] (.map entries) = [old] := by simp [getMapKeys_map, found]
      rw [Erlang.maps.update_of_getMapKeys matched] at put
      cases put
      rw [getMapKeys_mapPut, ite_eq_right]
      · exact h
      · rw [atom_compareExact_eq]
        intro same
        cases same
        exact different rfl
  | _ => simp [getMapKeys] at h

-- The floats that the code writes down. Give them another name with `generalize` before `grind`.
theorem num_one : Num (.float ⟨false, 1023, 0⟩) 1 := .inl ⟨_, rfl, by decide +kernel⟩
theorem num_half : Num (.float ⟨false, 1022, 0⟩) (1 / 2) := .inl ⟨_, rfl, by decide +kernel⟩
theorem num_nought : Num (.float ⟨false, 0, 0⟩) 0 := .inl ⟨_, rfl, by decide +kernel⟩
theorem num_integer_two : Num (.integer 2) 2 := .inr ⟨2, rfl, by decide, rfl⟩

theorem mul_le {a b c d : Rat} (ha : 0 ≤ a) (ab : a ≤ b) (hc : 0 ≤ c) (cd : c ≤ d) : a * c ≤ b * d :=
  Rat.le_trans (Rat.mul_le_mul_of_nonneg_right ab hc)
    (Rat.mul_le_mul_of_nonneg_left cd (Rat.le_trans ha ab))

theorem square_nonneg (a : Rat) : 0 ≤ a * a := by
  by_cases h : 0 ≤ a
  · exact Rat.mul_nonneg h h
  · have := Rat.mul_nonneg (show 0 ≤ -a by grind) (show 0 ≤ -a by grind)
    grind

/-- What the code asks of a value that counts as true: that it is neither nil nor false. -/
theorem truthy (a : Term) : ∃ c : Bool, Lynx.Except.andAlso (Erlang.erlang.«/=/2» a (.atom "nil"))
    (Erlang.erlang.«/=/2» a (.atom "false")) = .ok (.atom (if c then "true" else "false")) := by
  rw [Except.andAlso_eq]
  unfold Erlang.erlang.«/=/2»
  split
  · exact ⟨false, rfl⟩
  · split
    · exact ⟨false, rfl⟩
    · exact ⟨true, rfl⟩

/-- The first of the calls that a function makes, and the rest of it. -/
theorem peel {α β : Type} {first : Except Exception α} {next : α → Except Exception β} {r : β}
    (h : (first >>= next) = .ok r) : ∃ a, first = .ok a ∧ next a = .ok r :=
  (Except.bind_eq_ok _ _ _).mp h

theorem guard_true {α : Type} (body next : Unit → Except Exception α) :
    Lynx.Except.guard (.ok (.atom "true")) body next = body () := rfl
theorem guard_false {α : Type} (body next : Unit → Except Exception α) :
    Lynx.Except.guard (.ok (.atom "false")) body next = next () := rfl

/-- Whether a term is in a list is an answer of yes or no. -/
theorem member_flag (a : Term) (list : List Term) :
    ∃ c : Bool, isMember a list = .atom (if c then "true" else "false") := by
  induction list with
  | nil => exact ⟨Bool.false, rfl⟩
  | cons _ _ rest =>
    unfold isMember
    split
    · exact ⟨Bool.true, rfl⟩
    · exact rest

theorem true_member : isMember (.atom "true") [.atom "false", .atom "nil"] = .atom "false" := by rfl
theorem false_member : isMember (.atom "false") [.atom "false", .atom "nil"] = .atom "true" := by rfl

end Numbers
