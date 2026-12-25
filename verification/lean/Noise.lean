import Std

/-! The noise of the world generator and the limits that `noise::limits` gives for a box.
The definitions follow `worldgen/noise.rs` line by line. They work with any numbers:
`NoiseCheck` runs them with real 64-bit floats against the Rust code, and the theorems
below use exact numbers that are rounded after every operation. -/
namespace Noise

structure Ops (α : Type) where
  add : α → α → α
  sub : α → α → α
  mul : α → α → α
  div : α → α → α
  ofInt : Int → α
  floor : α → Int
  lt : α → α → Bool

variable {α : Type} (o : Ops α)

def fade (v : α) : α :=
  o.mul (o.mul (o.mul v v) v)
    (o.add (o.mul v (o.sub (o.mul v (o.ofInt 6)) (o.ofInt 15))) (o.ofInt 10))

def mix (a b t : α) : α := o.add a (o.mul (o.sub b a) t)

/-- Random numbers at the corners of a lattice. -/
abbrev Lattice (α : Type) := Int → Int → Int → α

def blend (c : Lattice α) (i j k : Int) (tx ty tz : α) : α :=
  mix o
    (mix o (mix o (c i j k) (c (i + 1) j k) tx) (mix o (c i j (k + 1)) (c (i + 1) j (k + 1)) tx) tz)
    (mix o (mix o (c i (j + 1) k) (c (i + 1) (j + 1) k) tx)
      (mix o (c i (j + 1) (k + 1)) (c (i + 1) (j + 1) (k + 1)) tx) tz)
    ty

def part (x : α) : α := fade o (o.sub x (o.ofInt (o.floor x)))

def value (c : Lattice α) (x y z : α) : α :=
  blend o c (o.floor x) (o.floor y) (o.floor z) (part o x) (part o y) (part o z)

structure Octave (α : Type) where
  scale : α
  amplitude : α
  corner : Lattice α

def half : α := o.div (o.ofInt 1) (o.ofInt 2)

def octaves : α → α → List (Lattice α) → List (Octave α)
  | _, _, [] => []
  | scale, amplitude, c :: rest =>
    ⟨scale, amplitude, c⟩ :: octaves (o.mul scale (half o)) (o.mul amplitude (half o)) rest

def sampleSum (x y z : α) : α → α → List (Octave α) → α
  | sum, total, [] => o.div sum total
  | sum, total, l :: rest =>
    let v := value o l.corner (o.div x l.scale) (o.div y l.scale) (o.div z l.scale)
    sampleSum x y z (o.add sum (o.mul v l.amplitude)) (o.add total l.amplitude) rest

def sample (scale : α) (corners : List (Lattice α)) (x y z : α) : α :=
  sampleSum o x y z (o.ofInt 0) (o.ofInt 0) (octaves o scale (o.ofInt 1) corners)

/-- Both ends of the box and the planes of the lattice between them. Integers beyond
`floor to` cannot lie below `to`, so this list ends like `take_while` in Rust. -/
def cut (first last : α) : List α :=
  let planes := (List.range (o.floor last - o.floor first).toNat).map
    fun (i : Nat) => o.ofInt (o.floor first + 1 + i)
  first :: (planes.filter (o.lt · last) ++ if o.lt first last then [last] else [])

def axis (scale low high : α) : List α := cut o (o.div low scale) (o.div high scale)

def least (values : List α) : α :=
  values.foldl (fun m v => if o.lt v m then v else m) (o.ofInt 1)
def most (values : List α) : α :=
  values.foldl (fun m v => if o.lt m v then v else m) (o.ofInt 0)

def octaveLimits (l : Octave α) (low high : α × α × α) : α × α :=
  let xs := axis o l.scale low.1 high.1
  let ys := axis o l.scale low.2.1 high.2.1
  let zs := axis o l.scale low.2.2 high.2.2
  if xs.length * ys.length * zs.length ≤ 512 then
    let values := xs.flatMap fun x => ys.flatMap fun y => zs.map fun z => value o l.corner x y z
    (least o values, most o values)
  else (o.ofInt 0, o.ofInt 1)

def limitSums (low high : α × α × α) : α × α → α → List (Octave α) → α × α
  | sums, total, [] => (o.div sums.1 total, o.div sums.2 total)
  | sums, total, l :: rest =>
    let own := octaveLimits o l low high
    limitSums low high
      (o.add sums.1 (o.mul own.1 l.amplitude), o.add sums.2 (o.mul own.2 l.amplitude))
      (o.add total l.amplitude) rest

def limits (scale : α) (corners : List (Lattice α)) (low high : α × α × α) : α × α :=
  limitSums o low high (o.ofInt 0, o.ofInt 0) (o.ofInt 0) (octaves o scale (o.ofInt 1) corners)

/-! ## Rounding -/

/-- What IEEE 754 says about rounding to the nearest `f64`, as far as it is needed: the
result is a double and no double is nearer. The doubles include all multiples of `2^-49`
up to 16 and of `2^-48` up to 32, as they have 53 bits. How ties are broken does not
matter. -/
structure Rounding where
  round : Rat → Rat
  double : Rat → Prop
  isDouble : ∀ x, double (round x)
  nearest : ∀ x d, double d → (round x - x) * (round x - x) ≤ (d - x) * (d - x)
  grid : ∀ k : Int, -2 ^ 53 ≤ k → k ≤ 2 ^ 53 → double (k / 2 ^ 49)
  coarse : ∀ k : Int, -2 ^ 53 ≤ k → k ≤ 2 ^ 53 → double (k / 2 ^ 48)

/-- Exact numbers, rounded after each operation. Integers in the generator stay far
below `2^53`, so they are exact, and so are `floor` and comparisons. -/
def rounded (r : Rounding) : Ops Rat where
  add a b := r.round (a + b)
  sub a b := r.round (a - b)
  mul a b := r.round (a * b)
  div a b := r.round (a / b)
  ofInt i := i
  floor := Rat.floor
  lt a b := decide (a < b)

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

/-- Simple rounding to a grid. Shows that the assumptions can be met. -/
theorem roundingExists : Nonempty Rounding := by
  refine ⟨⟨fun x => ((x * 2 ^ 49 + 1 / 2).floor : Int) / 2 ^ 49,
    fun d => ∃ k : Int, d = k / 2 ^ 49, fun x => ⟨_, rfl⟩, ?_, fun k _ _ => ⟨k, rfl⟩,
    fun k _ _ => ⟨2 * k, by rw [Rat.intCast_mul]; grind⟩⟩⟩
  rintro x _ ⟨k, rfl⟩
  have low := Rat.floor_le (x * 2 ^ 49 + 1 / 2)
  have high := Rat.lt_floor_add_one (x * 2 ^ 49 + 1 / 2)
  generalize (x * 2 ^ 49 + 1 / 2).floor = n at low high
  by_cases same : k = n
  · subst same; exact Rat.le_refl
  · by_cases above : n < k
    · have : (n : Rat) + 1 ≤ k := by exact_mod_cast above
      have := sq_mono (a := (n : Rat) / 2 ^ 49 - x) (b := (k : Rat) / 2 ^ 49 - x) (by grind)
      exact this
    · have : (k : Rat) + 1 ≤ n := by exact_mod_cast (by omega : k + 1 ≤ n)
      have := sq_mono (a := (n : Rat) / 2 ^ 49 - x) (b := -((k : Rat) / 2 ^ 49 - x)) (by grind)
      grind

namespace Rounding
variable (r : Rounding)

theorem exact {d : Rat} (h : r.double d) : r.round d = d := by
  have := sq_le (b := 0) (by decide) (a := r.round d - d) (by have := r.nearest d d h; grind)
  grind

theorem mono {x y : Rat} (h : x ≤ y) : r.round x ≤ r.round y := by
  by_cases c : r.round x ≤ r.round y
  · exact c
  · by_cases e : x = y
    · subst e; exact Rat.le_refl
    · have a := r.nearest x _ (r.isDouble y)
      have b := r.nearest y _ (r.isDouble x)
      have : 0 < (y - x) * (r.round x - r.round y) := Rat.mul_pos (by grind) (by grind)
      grind

theorem int {k : Int} (low : -16 ≤ k) (high : k ≤ 16) : r.round k = k := by
  have := r.grid (k * 2 ^ 49) (by omega) (by omega)
  have same : ((k * 2 ^ 49 : Int) : Rat) / 2 ^ 49 = k := by
    rw [Rat.intCast_mul]; grind
  rw [same] at this
  exact r.exact this

end Rounding

/-- `x` and `y` differ by at most `e`. -/
def Near (e x y : Rat) : Prop := y - e ≤ x ∧ x ≤ y + e

/-- The largest error of one operation on numbers up to 16. -/
def u : Rat := 1 / 2 ^ 50

private theorem u_pos : 0 ≤ u := by unfold u; grind
private theorem u_small : 1048576 * u ≤ 1 := by unfold u; grind

theorem Rounding.near (r : Rounding) {x : Rat} (low : -16 ≤ x) (high : x ≤ 16) :
    Near u (r.round x) x := by
  have a := Rat.floor_le (x * 2 ^ 49 + 1 / 2)
  have b := Rat.lt_floor_add_one (x * 2 ^ 49 + 1 / 2)
  generalize (x * 2 ^ 49 + 1 / 2).floor = k at a b
  have k1 : -2 ^ 53 ≤ k := by
    have : ((-2 ^ 53 - 1 : Int) : Rat) < k := by
      have : ((-2 ^ 53 - 1 : Int) : Rat) = -2 ^ 53 - 1 := by simp; grind
      grind
    have : -2 ^ 53 - 1 < k := by exact_mod_cast this
    omega
  have k2 : k ≤ 2 ^ 53 := by
    have : (k : Rat) < ((2 ^ 53 + 1 : Int) : Rat) := by
      have : ((2 ^ 53 + 1 : Int) : Rat) = 2 ^ 53 + 1 := by simp; grind
      grind
    have : k < 2 ^ 53 + 1 := by exact_mod_cast this
    omega
  have n := r.nearest x _ (r.grid k k1 k2)
  have s := sq_mono (a := (k : Rat) / 2 ^ 49 - x) (b := u) (by unfold u; grind)
  have := sq_le (b := u) (by unfold u; grind) (Rat.le_trans n s)
  unfold Near; grind

/-- The same for numbers up to 32. -/
theorem Rounding.near_coarse (r : Rounding) {x : Rat} (low : -32 ≤ x) (high : x ≤ 32) :
    Near (2 * u) (r.round x) x := by
  have a := Rat.floor_le (x * 2 ^ 48 + 1 / 2)
  have b := Rat.lt_floor_add_one (x * 2 ^ 48 + 1 / 2)
  generalize (x * 2 ^ 48 + 1 / 2).floor = k at a b
  have k1 : -2 ^ 53 ≤ k := by
    have : ((-2 ^ 53 - 1 : Int) : Rat) < k := by
      have : ((-2 ^ 53 - 1 : Int) : Rat) = -2 ^ 53 - 1 := by simp; grind
      grind
    have : -2 ^ 53 - 1 < k := by exact_mod_cast this
    omega
  have k2 : k ≤ 2 ^ 53 := by
    have : (k : Rat) < ((2 ^ 53 + 1 : Int) : Rat) := by
      have : ((2 ^ 53 + 1 : Int) : Rat) = 2 ^ 53 + 1 := by simp; grind
      grind
    have : k < 2 ^ 53 + 1 := by exact_mod_cast this
    omega
  have n := r.nearest x _ (r.coarse k k1 k2)
  have s := sq_mono (a := (k : Rat) / 2 ^ 48 - x) (b := 2 * u) (by unfold u; grind)
  have := sq_le (b := 2 * u) (by unfold u; grind) (Rat.le_trans n s)
  unfold Near; grind

/-! ## Errors of one octave -/

private theorem mul_abs {x y X Y : Rat} (hx : -X ≤ x ∧ x ≤ X) (hy : -Y ≤ y ∧ y ≤ Y) :
    -(X * Y) ≤ x * y ∧ x * y ≤ X * Y := by
  have a := Rat.mul_nonneg (a := X - x) (b := Y - y) (by grind) (by grind)
  have b := Rat.mul_nonneg (a := X + x) (b := Y + y) (by grind) (by grind)
  have c := Rat.mul_nonneg (a := X - x) (b := Y + y) (by grind) (by grind)
  have d := Rat.mul_nonneg (a := X + x) (b := Y - y) (by grind) (by grind)
  grind

/-- The error of a product, before it is rounded. -/
private theorem near_mul {x y x' y' a b X Y : Rat} (hx : Near a x' x) (hy : Near b y' y)
    (bx : -X ≤ x' ∧ x' ≤ X) (yb : -Y ≤ y ∧ y ≤ Y) : Near (X * b + Y * a) (x' * y') (x * y) := by
  unfold Near at *
  have p := mul_abs (x := x') (y := y' - y) (X := X) (Y := b) bx (by grind)
  have q := mul_abs (x := y) (y := x' - x) (X := Y) (Y := a) yb (by grind)
  grind

private theorem Rounding.step (r : Rounding) {e e' x y : Rat} (h : Near e x y)
    (small : -16 ≤ x ∧ x ≤ 16) (sum : e + u ≤ e') : Near e' (r.round x) y := by
  have := r.near small.1 small.2
  unfold Near at *; grind

/-- The exact curve between two planes. -/
def curve (t : Rat) : Rat := t * t * t * (t * (t * 6 - 15) + 10)

private theorem sq_nonneg (a : Rat) : 0 ≤ a * a := by
  by_cases h : 0 ≤ a
  · exact Rat.mul_nonneg h h
  · have := Rat.mul_nonneg (a := -a) (b := -a) (by grind) (by grind)
    grind

/-- The slope between two points is a sum of squares. -/
theorem curve_mono {a b : Rat} (h : a ≤ b) : curve a ≤ curve b := by
  let p := a * (1 - a)
  let q := b * (1 - b)
  let m := (a + b) / 2 * (1 - (a + b) / 2)
  have slope : 0 ≤ (p - q) * (p - q) + 3 * ((p + 2 / 3 * m) * (p + 2 / 3 * m))
      + 3 * ((q + 2 / 3 * m) * (q + 2 / 3 * m)) + 40 / 3 * (m * m) := by
    have := sq_nonneg (p - q)
    have := sq_nonneg (p + 2 / 3 * m)
    have := sq_nonneg (q + 2 / 3 * m)
    have := sq_nonneg m
    grind
  have := Rat.mul_nonneg (a := b - a) (by grind) slope
  have same : curve b - curve a = (b - a) * ((p - q) * (p - q)
      + 3 * ((p + 2 / 3 * m) * (p + 2 / 3 * m)) + 3 * ((q + 2 / 3 * m) * (q + 2 / 3 * m))
      + 40 / 3 * (m * m)) := by
    simp only [curve, p, q, m]; grind
  grind

theorem curve_range {t : Rat} (h : 0 ≤ t ∧ t ≤ 1) : 0 ≤ curve t ∧ curve t ≤ 1 := by
  have a := curve_mono h.1
  have b := curve_mono h.2
  have : curve 0 = 0 := by unfold curve; grind
  have : curve 1 = 1 := by unfold curve; grind
  grind

private theorem fade_near (r : Rounding) {t' t : Rat} (ht : 0 ≤ t ∧ t ≤ 1)
    (ht' : 0 ≤ t' ∧ t' ≤ 1) (h : Near u t' t) : Near (111 * u) (fade (rounded r) t') (curve t) := by
  have u0 := u_pos
  have u1 := u_small
  have n6 : ((6 : Int) : Rat) = 6 := rfl
  have n15 : ((15 : Int) : Rat) = 15 := rfl
  have n10 : ((10 : Int) : Rat) = 10 := rfl
  have tt := mul_abs (x := t) (y := t) (X := 1) (Y := 1) (by grind) (by grind)
  have tt0 := Rat.mul_nonneg ht.1 ht.1
  have ttt := mul_abs (x := t * t) (y := t) (X := 1) (Y := 1) (by grind) (by grind)
  have a1 := near_mul h h (X := 1) (Y := 1) (by grind) (by grind)
  have a1' := r.step a1 (by unfold Near at a1; grind) (e' := 3 * u) (by grind)
  have a2 := near_mul a1' h (X := 2) (Y := 1) (by unfold Near at a1'; grind) (by grind)
  have a2' := r.step a2 (by unfold Near at a2; grind) (e' := 6 * u) (by grind)
  have b1 : Near (6 * u) (t' * 6) (t * 6) := by unfold Near at *; grind
  have b1' := r.step b1 (by grind) (e' := 7 * u) (by grind)
  have b2 : Near (7 * u) (r.round (t' * 6) - 15) (t * 6 - 15) := by unfold Near at *; grind
  have b2' := r.step b2 (by unfold Near at b2; grind) (e' := 8 * u) (by grind)
  have b3 := near_mul h b2' (X := 1) (Y := 15) (by grind) (by grind)
  have tb := mul_abs (x := t) (y := t * 6 - 15) (X := 1) (Y := 15) (by grind) (by grind)
  have b3' := r.step b3 (by unfold Near at b3; grind) (e' := 24 * u) (by grind)
  have down := Rat.mul_nonneg ht.1 (b := 15 - t * 6) (by grind)
  have b4 : Near (24 * u) (r.round (t' * r.round (r.round (t' * 6) - 15)) + 10)
      (t * (t * 6 - 15) + 10) := by unfold Near at *; grind
  have b4' := r.step b4 (by unfold Near at b4; grind) (e' := 25 * u) (by grind)
  have whole := near_mul a2' b4' (X := 2) (Y := 10) (by unfold Near at a2'; grind)
    (by grind)
  have c := curve_range ht
  have := r.step whole (by unfold Near at whole; unfold curve at c; grind) (e' := 111 * u) (by grind)
  have same : fade (rounded r) t' = r.round (r.round (r.round (t' * t') * t') *
      r.round (r.round (t' * r.round (r.round (t' * 6) - 15)) + 10)) := rfl
  rw [same]
  exact this

/-- Exact numbers without rounding. -/
def exact : Ops Rat where
  add := (· + ·)
  sub := (· - ·)
  mul := (· * ·)
  div := (· / ·)
  ofInt i := i
  floor := Rat.floor
  lt a b := decide (a < b)

private theorem mix_range {a b t : Rat} (ha : 0 ≤ a ∧ a ≤ 1) (hb : 0 ≤ b ∧ b ≤ 1)
    (ht : 0 ≤ t ∧ t ≤ 1) : 0 ≤ mix exact a b t ∧ mix exact a b t ≤ 1 := by
  have := Rat.mul_nonneg hb.1 ht.1
  have := Rat.mul_nonneg ha.1 (b := 1 - t) (by grind)
  have := Rat.mul_nonneg (a := 1 - b) (by grind) ht.1
  have := Rat.mul_nonneg (a := 1 - a) (b := 1 - t) (by grind) (by grind)
  simp only [mix, exact]; grind

private theorem mix_near (r : Rounding) {a' b' t' a b t e : Rat} (ha : 0 ≤ a ∧ a ≤ 1)
    (hb : 0 ≤ b ∧ b ≤ 1) (ht : 0 ≤ t ∧ t ≤ 1) (_ : 0 ≤ e) (small : e ≤ 1000 * u)
    (na : Near e a' a) (nb : Near e b' b) (nt : Near (111 * u) t' t) :
    Near (3 * e + 225 * u) (mix (rounded r) a' b' t') (mix exact a b t) := by
  have := u_pos
  have := u_small
  have d : Near (2 * e) (b' - a') (b - a) := by unfold Near at *; grind
  have d' := r.step d (by unfold Near at d; grind) (e' := 2 * e + u) (by grind)
  have m := near_mul d' nt (X := 2) (Y := 1) (by unfold Near at d'; grind) (by grind)
  have mt := mul_abs (x := b - a) (y := t) (X := 1) (Y := 1) (by grind) (by grind)
  have m' := r.step m (by unfold Near at m; grind) (e' := 2 * e + 224 * u) (by grind)
  have s : Near (3 * e + 224 * u) (a' + r.round (r.round (b' - a') * t')) (a + (b - a) * t) := by
    unfold Near at *; grind
  have := r.step s (by unfold Near at s; grind) (e' := 3 * e + 225 * u) (by grind)
  exact this

/-- Random numbers from 0 to 1, as `noise::unit` gives them. -/
def Unit (c : Lattice Rat) : Prop := ∀ i j k, 0 ≤ c i j k ∧ c i j k ≤ 1

private theorem blend_near (r : Rounding) {c : Lattice Rat} (hc : Unit c) (i j k : Int)
    {tx ty tz tx' ty' tz' : Rat} (hx : 0 ≤ tx ∧ tx ≤ 1) (hy : 0 ≤ ty ∧ ty ≤ 1)
    (hz : 0 ≤ tz ∧ tz ≤ 1) (nx : Near (111 * u) tx' tx) (ny : Near (111 * u) ty' ty)
    (nz : Near (111 * u) tz' tz) :
    Near (2925 * u) (blend (rounded r) c i j k tx' ty' tz') (blend exact c i j k tx ty tz) ∧
    0 ≤ blend exact c i j k tx ty tz ∧ blend exact c i j k tx ty tz ≤ 1 := by
  have u0 := u_pos
  have same (a : Rat) : Near 0 a a := by unfold Near; grind
  have one (i' j' k' i'' j'' k'' : Int) := mix_near r (hc i' j' k') (hc i'' j'' k'') hx
    (e := 0) (by grind) (by grind) (same _) (same _) nx
  have oneR (i' j' k' i'' j'' k'' : Int) := mix_range (hc i' j' k') (hc i'' j'' k'') hx
  have two (j' : Int) := mix_near r (oneR i j' k (i + 1) j' k) (oneR i j' (k + 1) (i + 1) j' (k + 1))
    hz (by grind) (by grind) (one ..) (one ..) nz
  have twoR (j' : Int) := mix_range (oneR i j' k (i + 1) j' k)
    (oneR i j' (k + 1) (i + 1) j' (k + 1)) hz
  have three := mix_near r (twoR j) (twoR (j + 1)) hy (by grind) (by grind) (two j) (two (j + 1)) ny
  refine ⟨?_, mix_range (twoR j) (twoR (j + 1)) hy⟩
  have : 3 * (3 * (3 * (0 : Rat) + 225 * u) + 225 * u) + 225 * u = 2925 * u := by grind
  rw [this] at three
  exact three

/-- The exact noise of a place, without any rounding, in the lattice of one octave. -/
def smooth (c : Lattice Rat) (x y z : Rat) : Rat :=
  blend exact c x.floor y.floor z.floor
    (curve (x - x.floor)) (curve (y - y.floor)) (curve (z - z.floor))

private theorem part_near (r : Rounding) (x : Rat) :
    Near (111 * u) (part (rounded r) x) (curve (x - x.floor)) := by
  have a := Rat.floor_le x
  have b := Rat.lt_floor_add_one x
  have low := r.mono (x := 0) (y := x - x.floor) (by grind)
  have high := r.mono (x := x - x.floor) (y := 1) (by grind)
  have zero : r.round 0 = 0 := by simpa using r.int (k := 0) (by decide) (by decide)
  have one : r.round 1 = 1 := by simpa using r.int (k := 1) (by decide) (by decide)
  show Near _ (fade (rounded r) (r.round (x - x.floor))) _
  exact fade_near r (by grind) (by grind) (r.near (by grind) (by grind))

/-- Rounding changes the noise of one octave by less than `2925 / 2^50`. -/
theorem value_near (r : Rounding) {c : Lattice Rat} (hc : Unit c) (x y z : Rat) :
    Near (2925 * u) (value (rounded r) c x y z) (smooth c x y z) ∧
    0 ≤ smooth c x y z ∧ smooth c x y z ≤ 1 := by
  have range (x : Rat) : 0 ≤ curve (x - x.floor) ∧ curve (x - x.floor) ≤ 1 := by
    have a := Rat.floor_le x
    have b := Rat.lt_floor_add_one x
    exact curve_range (by grind)
  exact blend_near r hc _ _ _ (range x) (range y) (range z)
    (part_near r x) (part_near r y) (part_near r z)

/-! ## Extremes lie at corners -/

/-- Neighboring cells agree on the plane between them. -/
private theorem smooth_cell (c : Lattice Rat) {x y z : Rat} {i j k : Int}
    (hx : i ≤ x ∧ x ≤ i + 1) (hy : j ≤ y ∧ y ≤ j + 1) (hz : k ≤ z ∧ z ≤ k + 1) :
    smooth c x y z = blend exact c i j k (curve (x - i)) (curve (y - j)) (curve (z - k)) := by
  have zero : curve 0 = 0 := by unfold curve; grind
  have one : curve 1 = 1 := by unfold curve; grind
  have cell {x : Rat} {i : Int} (h : i ≤ x ∧ x ≤ i + 1) :
      (x.floor = i ∧ curve (x - x.floor) = curve (x - i) ∧ curve (x - i) = curve (x - i)) ∨
      (x.floor = i + 1 ∧ curve (x - x.floor) = 0 ∧ curve (x - i) = 1) := by
    by_cases top : x = i + 1
    · right
      have : x.floor = i + 1 := by
        have : x = ((i + 1 : Int) : Rat) := by rw [Rat.intCast_add]; exact top
        rw [this, Rat.floor_intCast]
      refine ⟨this, ?_, ?_⟩
      · rw [this, top, Rat.intCast_add, ← zero]; congr 1; grind
      · rw [top, ← one]; congr 1; grind
    · left
      have a : i ≤ x.floor := Rat.le_floor_iff.mpr h.1
      have b : x.floor < i + 1 := by
        apply Rat.floor_lt_iff.mpr
        rw [Rat.intCast_add]; grind
      have : x.floor = i := by omega
      exact ⟨this, by rw [this], rfl⟩
  unfold smooth
  rcases cell hx with ⟨h, a, b⟩ | ⟨h, a, b⟩ <;> rcases cell hy with ⟨h', a', b'⟩ | ⟨h', a', b'⟩ <;>
    rcases cell hz with ⟨h'', a'', b''⟩ | ⟨h'', a'', b''⟩ <;>
    rw [a, a', a'', h, h', h'', b, b', b''] <;> simp only [blend, mix, exact] <;> grind

private theorem line_le {A B s t v M : Rat} (h : s ≤ t ∧ t ≤ v) (a : A + B * s ≤ M)
    (b : A + B * v ≤ M) : A + B * t ≤ M := by
  by_cases p : 0 ≤ B
  · have := Rat.mul_nonneg p (b := v - t) (by grind); grind
  · have := Rat.mul_nonneg (a := -B) (b := t - s) (by grind) (by grind); grind

private theorem line_ge {A B s t v M : Rat} (h : s ≤ t ∧ t ≤ v) (a : M ≤ A + B * s)
    (b : M ≤ A + B * v) : M ≤ A + B * t := by
  have := line_le (A := -A) (B := -B) (M := -M) h (by grind) (by grind); grind

/-- The blend is a line along each axis, so it lies between its values at both ends. -/
private theorem blend_between (c : Lattice Rat) (i j k : Int) {m M a b tx a' b' ty a'' b'' tz : Rat}
    (hx : a ≤ tx ∧ tx ≤ b) (hy : a' ≤ ty ∧ ty ≤ b') (hz : a'' ≤ tz ∧ tz ≤ b'')
    (ends : ∀ x, x = a ∨ x = b → ∀ y, y = a' ∨ y = b' → ∀ z, z = a'' ∨ z = b'' →
      m ≤ blend exact c i j k x y z ∧ blend exact c i j k x y z ≤ M) :
    m ≤ blend exact c i j k tx ty tz ∧ blend exact c i j k tx ty tz ≤ M := by
  have alongX (x y z : Rat) : blend exact c i j k x y z = blend exact c i j k 0 y z +
      (blend exact c i j k 1 y z - blend exact c i j k 0 y z) * x := by
    simp only [blend, mix, exact]; grind
  have alongY (x y z : Rat) : blend exact c i j k x y z = blend exact c i j k x 0 z +
      (blend exact c i j k x 1 z - blend exact c i j k x 0 z) * y := by
    simp only [blend, mix, exact]; grind
  have alongZ (x y z : Rat) : blend exact c i j k x y z = blend exact c i j k x y 0 +
      (blend exact c i j k x y 1 - blend exact c i j k x y 0) * z := by
    simp only [blend, mix, exact]; grind
  have first (y z) (hy : y = a' ∨ y = b') (hz : z = a'' ∨ z = b'') :
      m ≤ blend exact c i j k tx y z ∧ blend exact c i j k tx y z ≤ M := by
    have p := ends a (.inl rfl) y hy z hz
    have q := ends b (.inr rfl) y hy z hz
    rw [alongX] at p q ⊢
    exact ⟨line_ge hx p.1 q.1, line_le hx p.2 q.2⟩
  have second (z) (hz : z = a'' ∨ z = b'') :
      m ≤ blend exact c i j k tx ty z ∧ blend exact c i j k tx ty z ≤ M := by
    have p := first a' z (.inl rfl) hz
    have q := first b' z (.inr rfl) hz
    rw [alongY] at p q ⊢
    exact ⟨line_ge hy p.1 q.1, line_le hy p.2 q.2⟩
  have p := second a'' (.inl rfl)
  have q := second b'' (.inr rfl)
  rw [alongZ] at p q ⊢
  exact ⟨line_ge hz p.1 q.1, line_le hz p.2 q.2⟩

/-- Around every place between the ends, the list holds both ends of a piece of a cell. -/
theorem cut_covers (r : Rounding) {first last x : Rat} (h : first ≤ x ∧ x ≤ last) :
    ∃ a ∈ cut (rounded r) first last, ∃ b ∈ cut (rounded r) first last, ∃ i : Int,
      (i : Rat) ≤ a ∧ a ≤ x ∧ x ≤ b ∧ b ≤ i + 1 := by
  have fx := Rat.floor_le x
  have fx' := Rat.lt_floor_add_one x
  simp only [cut, rounded]
  have plane (k : Int) (above : first < k) (below : (k : Rat) < last) :
      (k : Rat) ∈ (((List.range (last.floor - first.floor).toNat).map
        fun (i : Nat) => ((first.floor + 1 + i : Int) : Rat)).filter fun p => decide (p < last)) := by
    have a : first.floor < k := Rat.floor_lt_iff.mpr above
    have b : k ≤ last.floor := Rat.le_floor_iff.mpr (by grind)
    simp only [List.mem_filter, List.mem_map, List.mem_range, decide_eq_true_eq]
    exact ⟨⟨(k - first.floor - 1).toNat, by omega, by congr 1; omega⟩, below⟩
  have cast : ((x.floor + 1 : Int) : Rat) = x.floor + 1 := by rw [Rat.intCast_add]; rfl
  have lower : ∃ a, a ∈ first :: (((List.range (last.floor - first.floor).toNat).map
      fun (i : Nat) => ((first.floor + 1 + i : Int) : Rat)).filter (fun p => decide (p < last)) ++
        if first < last then [last] else []) ∧ (x.floor : Rat) ≤ a ∧ a ≤ x := by
    by_cases p : (x.floor : Rat) ≤ first
    · exact ⟨first, by simp, p, h.1⟩
    · by_cases q : (x.floor : Rat) < last
      · exact ⟨x.floor, by
          have := plane x.floor (by grind) q
          exact List.mem_cons_of_mem _ (List.mem_append_left _ this), Rat.le_refl, fx⟩
      · exact ⟨last, by rw [ite_eq_left (by grind)]; simp, by grind, by grind⟩
  have upper : ∃ b, b ∈ first :: (((List.range (last.floor - first.floor).toNat).map
      fun (i : Nat) => ((first.floor + 1 + i : Int) : Rat)).filter (fun p => decide (p < last)) ++
        if first < last then [last] else []) ∧ x ≤ b ∧ b ≤ x.floor + 1 := by
    by_cases p : ((x.floor + 1 : Int) : Rat) < last
    · exact ⟨((x.floor + 1 : Int) : Rat), by
        have := plane (x.floor + 1) (by grind) p
        exact List.mem_cons_of_mem _ (List.mem_append_left _ this), by grind, by grind⟩
    · by_cases q : first < last
      · exact ⟨last, by rw [ite_eq_left q]; simp, h.2, by grind⟩
      · exact ⟨first, by simp, by grind, by grind⟩
  obtain ⟨a, ha, a1, a2⟩ := lower
  obtain ⟨b, hb, b1, b2⟩ := upper
  simp only [decide_eq_true_eq]
  exact ⟨a, ha, b, hb, x.floor, a1, a2, b1, b2⟩

/-- If the values at all corners of the pieces lie between two numbers, so does the
exact noise everywhere in the box. -/
private theorem smooth_between (r : Rounding) (c : Lattice Rat) {scale m M x y z : Rat}
    {low high : Rat × Rat × Rat}
    (hx : r.round (low.1 / scale) ≤ x ∧ x ≤ r.round (high.1 / scale))
    (hy : r.round (low.2.1 / scale) ≤ y ∧ y ≤ r.round (high.2.1 / scale))
    (hz : r.round (low.2.2 / scale) ≤ z ∧ z ≤ r.round (high.2.2 / scale))
    (corners : ∀ x ∈ axis (rounded r) scale low.1 high.1,
      ∀ y ∈ axis (rounded r) scale low.2.1 high.2.1,
      ∀ z ∈ axis (rounded r) scale low.2.2 high.2.2, m ≤ smooth c x y z ∧ smooth c x y z ≤ M) :
    m ≤ smooth c x y z ∧ smooth c x y z ≤ M := by
  obtain ⟨a, ha, b, hb, i, a1, a2, a3, a4⟩ := cut_covers r hx
  obtain ⟨a', ha', b', hb', j, b1, b2, b3, b4⟩ := cut_covers r hy
  obtain ⟨a'', ha'', b'', hb'', k, c1, c2, c3, c4⟩ := cut_covers r hz
  rw [smooth_cell c (i := i) (j := j) (k := k) (by grind) (by grind) (by grind)]
  have inside {a x b : Rat} {i : Int} (h : a ≤ x ∧ x ≤ b) :
      curve (a - i) ≤ curve (x - i) ∧ curve (x - i) ≤ curve (b - i) :=
    ⟨curve_mono (by grind), curve_mono (by grind)⟩
  apply blend_between c i j k (inside ⟨a2, a3⟩) (inside ⟨b2, b3⟩) (inside ⟨c2, c3⟩)
  have at_ (p q s : Rat) (hp : p = a ∨ p = b) (hq : q = a' ∨ q = b') (hs : s = a'' ∨ s = b'') :
      m ≤ blend exact c i j k (curve (p - i)) (curve (q - j)) (curve (s - k)) ∧
      blend exact c i j k (curve (p - i)) (curve (q - j)) (curve (s - k)) ≤ M := by
    rw [← smooth_cell c (by grind) (by grind) (by grind)]
    exact corners p (by rcases hp with rfl | rfl <;> first | exact ha | exact hb)
      q (by rcases hq with rfl | rfl <;> first | exact ha' | exact hb') s (by rcases hs with rfl | rfl <;> first | exact ha'' | exact hb'')
  rintro x hx y hy z hz
  rcases hx with rfl | rfl <;> rcases hy with rfl | rfl <;> rcases hz with rfl | rfl <;>
    exact at_ _ _ _ (by simp) (by simp) (by simp)

/-! ## The limits of a whole sum -/

private theorem fold_keeps {f : Rat → Rat → Rat} (pick : ∀ m v, f m v = m ∨ f m v = v)
    {P : Rat → Prop} (values : List Rat) (first : Rat) (h : P first) (all : ∀ v ∈ values, P v) :
    P (values.foldl f first) := by
  induction values generalizing first with
  | nil => exact h
  | cons v rest ih =>
    apply ih
    · rcases pick first v with e | e <;> rw [e]
      · exact h
      · exact all v (by simp)
    · exact fun w hw => all w (by simp [hw])

private theorem most_ge (r : Rounding) (values : List Rat) :
    ∀ v ∈ values, v ≤ most (rounded r) values := by
  unfold most
  generalize (rounded r).ofInt 0 = first
  suffices first ≤ values.foldl (fun m v => if (rounded r).lt m v then v else m) first ∧
      ∀ v ∈ values, v ≤ values.foldl (fun m v => if (rounded r).lt m v then v else m) first from
    this.2
  induction values generalizing first with
  | nil => simp
  | cons w rest ih =>
    simp only [List.foldl_cons]
    have := ih (if (rounded r).lt first w then w else first)
    simp only [rounded, decide_eq_true_eq] at this ⊢
    refine ⟨by grind, ?_⟩
    intro v hv
    rcases List.mem_cons.mp hv with rfl | hv
    · grind
    · exact this.2 v hv

private theorem least_le (r : Rounding) (values : List Rat) :
    ∀ v ∈ values, least (rounded r) values ≤ v := by
  unfold least
  generalize (rounded r).ofInt 1 = first
  suffices values.foldl (fun m v => if (rounded r).lt v m then v else m) first ≤ first ∧
      ∀ v ∈ values, values.foldl (fun m v => if (rounded r).lt v m then v else m) first ≤ v from
    this.2
  induction values generalizing first with
  | nil => simp
  | cons w rest ih =>
    simp only [List.foldl_cons]
    have := ih (if (rounded r).lt w first then w else first)
    simp only [rounded, decide_eq_true_eq] at this ⊢
    refine ⟨by grind, ?_⟩
    intro v hv
    rcases List.mem_cons.mp hv with rfl | hv
    · grind
    · exact this.2 v hv

/-- One octave: the noise anywhere in the box passes its limits by less than
`5850 / 2^50`, and all numbers stay small. -/
private theorem octave_between (r : Rounding) (l : Octave Rat) (hc : Unit l.corner)
    {low high : Rat × Rat × Rat} {x y z : Rat}
    (hx : r.round (low.1 / l.scale) ≤ x ∧ x ≤ r.round (high.1 / l.scale))
    (hy : r.round (low.2.1 / l.scale) ≤ y ∧ y ≤ r.round (high.2.1 / l.scale))
    (hz : r.round (low.2.2 / l.scale) ≤ z ∧ z ≤ r.round (high.2.2 / l.scale)) :
    let own := octaveLimits (rounded r) l low high
    let v := value (rounded r) l.corner x y z
    own.1 - 5850 * u ≤ v ∧ v ≤ own.2 + 5850 * u ∧
      -1 ≤ own.1 ∧ own.1 ≤ 2 ∧ -1 ≤ own.2 ∧ own.2 ≤ 2 ∧ -1 ≤ v ∧ v ≤ 2 := by
  have := u_pos
  have := u_small
  have small (x y z : Rat) := value_near r hc x y z
  have here := small x y z
  simp only [octaveLimits]
  split
  · generalize hv : (List.flatMap _ _) = values
    have mem : ∀ x ∈ axis (rounded r) l.scale low.1 high.1,
        ∀ y ∈ axis (rounded r) l.scale low.2.1 high.2.1,
        ∀ z ∈ axis (rounded r) l.scale low.2.2 high.2.2,
        value (rounded r) l.corner x y z ∈ values := by
      intro x hx y hy z hz
      rw [← hv]
      simp only [List.mem_flatMap, List.mem_map]
      exact ⟨x, hx, y, hy, z, hz, rfl⟩
    have all : ∀ v ∈ values, -1 ≤ v ∧ v ≤ 2 := by
      intro v h
      rw [← hv] at h
      simp only [List.mem_flatMap, List.mem_map] at h
      obtain ⟨x, -, y, -, z, -, rfl⟩ := h
      have := small x y z
      unfold Near at this; grind
    have between := smooth_between r l.corner (scale := l.scale)
      (m := least (rounded r) values - 2925 * u) (M := most (rounded r) values + 2925 * u) hx hy hz (by
        intro x hx y hy z hz
        have a := most_ge r values _ (mem x hx y hy z hz)
        have b := least_le r values _ (mem x hx y hy z hz)
        have := (small x y z).1
        unfold Near at this; grind)
    have p : -1 ≤ least (rounded r) values ∧ least (rounded r) values ≤ 2 :=
      fold_keeps (P := fun v => -1 ≤ v ∧ v ≤ 2) (by intro m v; split <;> simp) values _
        (by simp only [rounded]; grind) all
    have q : -1 ≤ most (rounded r) values ∧ most (rounded r) values ≤ 2 :=
      fold_keeps (P := fun v => -1 ≤ v ∧ v ≤ 2) (by intro m v; split <;> simp) values _
        (by simp only [rounded]; grind) all
    unfold Near at here
    dsimp only
    grind
  · have n0 : (rounded r).ofInt 0 = 0 := rfl
    have n1 : (rounded r).ofInt 1 = 1 := rfl
    rw [n0, n1]
    unfold Near at here
    dsimp only
    grind

private theorem octaves_fit (r : Rounding) (corners : List (Lattice Rat))
    (units : ∀ c ∈ corners, Unit c) (scale amplitude : Rat) (hs : 0 ≤ scale)
    (ha : 0 ≤ amplitude ∧ amplitude ≤ 1) :
    ∀ l ∈ octaves (rounded r) scale amplitude corners,
      0 ≤ l.scale ∧ (0 ≤ l.amplitude ∧ l.amplitude ≤ 1) ∧ Unit l.corner := by
  have zero : r.round 0 = 0 := by simpa using r.int (k := 0) (by decide) (by decide)
  have one : r.round 1 = 1 := by simpa using r.int (k := 1) (by decide) (by decide)
  have h : 0 ≤ half (rounded r) ∧ half (rounded r) ≤ 1 := by
    have a := r.mono (x := 0) (y := 1 / 2) (by grind)
    have b := r.mono (x := 1 / 2) (y := 1) (by grind)
    have : half (rounded r) = r.round (1 / 2) := rfl
    grind
  induction corners generalizing scale amplitude with
  | nil => simp [octaves]
  | cons c rest ih =>
    intro l hl
    simp only [octaves, List.mem_cons] at hl
    rcases hl with rfl | hl
    · exact ⟨hs, ha, units c (by simp)⟩
    · refine ih (fun c hc => units c (by simp [hc])) _ _ ?_ ?_ l hl
      · have := r.mono (Rat.mul_nonneg hs h.1)
        show 0 ≤ r.round _
        grind
      · have p := Rat.mul_nonneg ha.1 h.1
        have q := Rat.mul_nonneg ha.1 (b := 1 - half (rounded r)) (by grind)
        have a := r.mono p
        have b := r.mono (x := amplitude * half (rounded r)) (y := 1) (by grind)
        show 0 ≤ r.round _ ∧ r.round _ ≤ 1
        grind

/-- `sum` lies between two sums of limits, up to an error `D`, and all stay within `B`. -/
private def Between (D B sum low high : Rat) : Prop :=
  low - D ≤ sum ∧ sum ≤ high + D ∧
    (-B ≤ sum ∧ sum ≤ B) ∧ (-B ≤ low ∧ low ≤ B) ∧ (-B ≤ high ∧ high ≤ B)

private theorem between_step (r : Rounding) {D B sum low high v least most a : Rat} (hB : B ≤ 12)
    (h : Between D B sum low high) (ha : 0 ≤ a ∧ a ≤ 1)
    (own : least - 5850 * u ≤ v ∧ v ≤ most + 5850 * u ∧
      -1 ≤ least ∧ least ≤ 2 ∧ -1 ≤ most ∧ most ≤ 2 ∧ -1 ≤ v ∧ v ≤ 2) :
    Between (D + 5854 * u) (B + 3) (r.round (sum + r.round (v * a)))
      (r.round (low + r.round (least * a))) (r.round (high + r.round (most * a))) := by
  have u0 := u_pos
  have := u_small
  have p := Rat.mul_nonneg (a := most + 5850 * u - v) (by grind) ha.1
  have q := Rat.mul_nonneg (a := v + 5850 * u - least) (by grind) ha.1
  have s := Rat.mul_nonneg u0 (b := 1 - a) (by grind)
  have product {w : Rat} (hw : -1 ≤ w ∧ w ≤ 2) := mul_abs (x := w) (y := a) (X := 2) (Y := 1)
    (by grind) (by grind)
  have v' := product (w := v) (by grind)
  have least' := product (w := least) (by grind)
  have most' := product (w := most) (by grind)
  have nv := r.near (x := v * a) (by grind) (by grind)
  have nl := r.near (x := least * a) (by grind) (by grind)
  have nm := r.near (x := most * a) (by grind) (by grind)
  unfold Between Near at *
  have sv := r.near (x := sum + r.round (v * a)) (by grind) (by grind)
  have sl := r.near (x := low + r.round (least * a)) (by grind) (by grind)
  have sm := r.near (x := high + r.round (most * a)) (by grind) (by grind)
  unfold Near at *
  grind

private theorem inv_nonneg {s : Rat} (h : 0 ≤ s) : 0 ≤ s⁻¹ := by
  by_cases zero : s = 0
  · subst zero; simp
  · exact Rat.le_of_lt (Rat.inv_pos.mpr (by grind))

private theorem div_mono {p q s : Rat} (hs : 0 ≤ s) (h : p ≤ q) : p / s ≤ q / s := by
  have := Rat.mul_nonneg (a := q - p) (b := s⁻¹) (by grind) (inv_nonneg hs)
  rw [Rat.div_def, Rat.div_def]; grind

/-- How far noise can pass the limits of its box: `2^-35`, about `0.00000000003`. -/
def slack : Rat := 1 / 2 ^ 35

private theorem sums_hold (r : Rounding) {low high : Rat × Rat × Rat} {x y z : Rat}
    (hx : low.1 ≤ x ∧ x ≤ high.1) (hy : low.2.1 ≤ y ∧ y ≤ high.2.1)
    (hz : low.2.2 ≤ z ∧ z ≤ high.2.2) (ls : List (Octave Rat))
    (fit : ∀ l ∈ ls, 0 ≤ l.scale ∧ (0 ≤ l.amplitude ∧ l.amplitude ≤ 1) ∧ Unit l.corner)
    (D B sum total : Rat) (sums : Rat × Rat) (ht : 1 ≤ total) (hD : 0 ≤ D)
    (h : Between D B sum sums.1 sums.2)
    (roomD : D + ls.length * (5854 * u) ≤ 29270 * u) (roomB : B + ls.length * 3 ≤ 15) :
    (limitSums (rounded r) low high sums total ls).1 - slack ≤
        sampleSum (rounded r) x y z sum total ls ∧
      sampleSum (rounded r) x y z sum total ls ≤
        (limitSums (rounded r) low high sums total ls).2 + slack := by
  have u0 := u_pos
  induction ls generalizing D B sum total sums with
  | nil =>
    have hi : 0 ≤ total⁻¹ := inv_nonneg (by grind)
    have ti : total * total⁻¹ = 1 := Rat.mul_inv_cancel _ (by grind)
    have small : slack = 32768 * u := by unfold slack u; grind
    simp only [List.length_nil] at roomD roomB
    have cast0 : ((0 : Nat) : Rat) = 0 := rfl
    rw [cast0] at roomD roomB
    obtain ⟨a, b, c, d, e⟩ := h
    have Dt := Rat.mul_nonneg hD (b := total - 1) (by grind)
    have cancel : D * total * total⁻¹ = D := by rw [Rat.mul_assoc, ti, Rat.mul_one]
    have up := Rat.mul_nonneg (a := sums.2 + D * total - sum) (by grind) hi
    have down := Rat.mul_nonneg (a := sum + D * total - sums.1) (by grind) hi
    have bound {w : Rat} (hw : -B ≤ w ∧ w ≤ B) : -16 ≤ w / total ∧ w / total ≤ 16 := by
      have := Rat.mul_nonneg (a := 16 * total - w) (by grind) hi
      have := Rat.mul_nonneg (a := 16 * total + w) (by grind) hi
      rw [Rat.div_def]; grind
    have n1 := r.near (bound c).1 (bound c).2
    have n2 := r.near (bound d).1 (bound d).2
    have n3 := r.near (bound e).1 (bound e).2
    simp only [limitSums, sampleSum, rounded]
    unfold Near at n1 n2 n3
    rw [Rat.div_def] at n1 n2 n3 ⊢
    rw [Rat.div_def, Rat.div_def]
    grind
  | cons l rest ih =>
    obtain ⟨hs, ha, hc⟩ := fit l (by simp)
    simp only [List.length_cons] at roomD roomB
    have castS : ((rest.length + 1 : Nat) : Rat) = rest.length + 1 := by simp
    rw [castS] at roomD roomB
    have len : (0 : Rat) ≤ rest.length := by exact_mod_cast Nat.zero_le _
    have within {p q : Rat} (h : p ≤ q) : r.round (p / l.scale) ≤ r.round (q / l.scale) :=
      r.mono (div_mono hs h)
    have own := octave_between r l hc
      ⟨within hx.1, within hx.2⟩ ⟨within hy.1, within hy.2⟩ ⟨within hz.1, within hz.2⟩
    have next := between_step r (by grind) h ha own
    have total' : 1 ≤ r.round (total + l.amplitude) := by
      have := r.mono (x := 1) (y := total + l.amplitude) (by grind)
      have : r.round 1 = 1 := by simpa using r.int (k := 1) (by decide) (by decide)
      grind
    have uu := Rat.mul_nonneg len u0
    exact ih (fun l hl => fit l (by simp [hl])) _ _ _ _ (_, _) total' (by grind) next
      (by grind) (by grind)

/-- **The limits hold.** For one to five octaves with any random numbers from 0 to 1, any
scale, any box and any place in it, the computed noise passes the computed limits by at
most `slack`. This includes all rounding, in both computations. -/
theorem limits_hold (r : Rounding) (scale : Rat) (corners : List (Lattice Rat))
    (low high : Rat × Rat × Rat) (x y z : Rat) (hs : 0 ≤ scale) (some : corners ≠ [])
    (few : corners.length ≤ 5) (units : ∀ c ∈ corners, Unit c)
    (hx : low.1 ≤ x ∧ x ≤ high.1) (hy : low.2.1 ≤ y ∧ y ≤ high.2.1)
    (hz : low.2.2 ≤ z ∧ z ≤ high.2.2) :
    (limits (rounded r) scale corners low high).1 - slack ≤ sample (rounded r) scale corners x y z ∧
      sample (rounded r) scale corners x y z ≤
        (limits (rounded r) scale corners low high).2 + slack := by
  match corners, some with
  | c :: rest, _ =>
    have u0 := u_pos
    have one : r.round 1 = 1 := by simpa using r.int (k := 1) (by decide) (by decide)
    have n0 : (rounded r).ofInt 0 = 0 := rfl
    have n1 : (rounded r).ofInt 1 = 1 := rfl
    have fit := octaves_fit r (c :: rest) units scale 1 hs (by grind)
    have length (s a : Rat) (cs : List (Lattice Rat)) :
        (octaves (rounded r) s a cs).length = cs.length := by
      induction cs generalizing s a with
      | nil => rfl
      | cons _ _ ih => simp [octaves, ih]
    simp only [sample, limits, octaves, n0, n1, sampleSum, limitSums] at fit ⊢
    have within {p q : Rat} (h : p ≤ q) : r.round (p / scale) ≤ r.round (q / scale) :=
      r.mono (div_mono hs h)
    have own := octave_between r ⟨scale, 1, c⟩ (units c (by simp))
      ⟨within hx.1, within hx.2⟩ ⟨within hy.1, within hy.2⟩ ⟨within hz.1, within hz.2⟩
    have start : Between 0 0 0 0 0 := by unfold Between; grind
    have next := between_step r (by grind) start (a := 1) (by grind) own
    have len : ((rest.length : Nat) : Rat) ≤ 4 := by
      have : rest.length ≤ 4 := by simpa using few
      exact_mod_cast this
    have uu := Rat.mul_nonneg (a := 4 - (rest.length : Rat)) (by grind) u0
    refine sums_hold r hx hy hz _ (fun l hl => fit l (by simp [hl])) _ _ _ _ (_, _) ?_ ?_ next ?_ ?_
    · show 1 ≤ r.round (0 + 1)
      grind
    · grind
    · rw [length]; grind
    · rw [length]; grind

end Noise
