module

public import Rise

-- How high a creature gets from the ground, over any sequence of jumping, falling, scrambling,
-- hanging and climbing. Each kind of step has just the bounds that `Limits.lean`, `Rise.lean`,
-- `Climb.lean` and `Reach.lean` prove of the functions that run in it.
@[expose] public section

namespace Trace

open Numbers Limits Rise

/-- What is above zero of a number. -/
def pos (x : Rat) : Rat := if 0 ≤ x then x else 0

theorem pos_nonneg (x : Rat) : 0 ≤ pos x := by unfold pos; split <;> grind
theorem le_pos (x : Rat) : x ≤ pos x := by unfold pos; split <;> grind
theorem pos_of_nonpos {x : Rat} (h : x ≤ 0) : pos x = 0 := by unfold pos; split <;> grind

theorem pos_square_le {a b : Rat} (h : pos a ≤ pos b) : pos a * pos a ≤ pos b * pos b :=
  mul_le (pos_nonneg a) h (pos_nonneg a) h

/-- The body, the length of a step, and the settings that count here. `k` is `1 / (2 * g)`, so that
`k * v * v` is how high the speed `v` leads. -/
structure World where
  g : Rat
  k : Rat
  d : Rat
  reach : Int
  heavy : 36 ≤ g ∧ g ≤ 1000
  inverse : 2 * g * k = 1
  short : Short d
  far : 2 ≤ (reach : Rat) ∧ (reach : Rat) ≤ 8

/-- The feet, the speed upward, the height that the reach is measured from, and the edge in the hands. -/
structure State where
  feet : Rat
  up : Rat
  ground : Rat
  edge : Option Int

/-- `Motion.integrate/3` with gravity, or more than that while a jump is cut short. `u` is the speed
upward at the start, `v` the one at the end, and `dy` the way. -/
def Free (w : World) (u v dy : Rat) : Prop :=
  u ≤ 100 ∧ dy ≤ (u + v) / 2 * w.d + slack ∧ (u ≤ 0 ∧ v ≤ 0 ∨ w.g * w.d ≤ u - v + slack)

/-- `Motion.integrate/3` without gravity. -/
def Straight (w : World) (u v dy : Rat) : Prop :=
  u ≤ 100 ∧ v ≤ u + slack ∧ dy ≤ (u + v) / 2 * w.d + slack

/-- The sweep never goes further than it was told. A side that stops the creature ends its speed. -/
def Swept (s t : State) (v dy : Rat) : Prop :=
  t.feet ≤ s.feet + dy + slack ∧ pos t.up ≤ pos v ∨ t.up ≤ 0 ∧ t.feet ≤ s.feet + pos dy + slack

/-- `Edge.ground/4` for a creature in the air. -/
def Ground (w : World) (s t : State) : Prop :=
  t.ground = s.ground ∨ t.ground ≤ s.feet - w.reach + slack

/-- One step in the air. `p` is the speed upward that an ability proposes, and the limits of the body
make `u` of it. -/
inductive Step (w : World) (s t : State) : Prop
  /-- Falling, or flying up without help. -/
  | fly (ground : Ground w s t) (p u v dy : Rat) (own : pos p ≤ pos s.up) (cut : pos u ≤ pos p)
      (free : Free w u v dy) (swept : Swept s t v dy) (edge : t.edge = none)
  /-- `Jump.move/1`, a moment after the ground went away. It comes before the way up. -/
  | jump (ground : Ground w s t) (p u v dy height : Rat) (low : s.feet ≤ t.ground)
      (less : 0 ≤ height ∧ height ≤ w.reach) (speed : p * p ≤ 2 * w.g * (height + slack))
      (cut : pos u ≤ pos p) (free : Free w u v dy) (swept : Swept s t v dy) (edge : t.edge = none)
  /-- `Scramble.move/1`. -/
  | scramble (ground : Ground w s t) (p u v dy far : Rat)
      (room : far ≤ pos (t.ground + w.reach - s.feet) + slack)
      (speed : p ≤ 0 ∨ 2 * w.g * (p * w.d) + p * p ≤ 2 * w.g * (far + slack))
      (cut : pos u ≤ pos p) (straight : Straight w u v dy) (swept : Swept s t v dy)
      (edge : t.edge = none)
  /-- `Hang` on its way to an edge, over it, or still. The hands took it now (`Hang.in_reach?/2`) or
  before. It may be lost at the end of the step. -/
  | hang (ground : Ground w s t) (top : Int) (p u v dy : Rat)
      (able : s.up ≤ 100)
      (taken : s.edge = some top ∨ (top : Rat) ≤ t.ground + w.reach + 1 / 1000000 + slack)
      (speed : p ≤ 8 ∨ p ≤ s.up - w.g * w.d + slack)
      (below : p ≤ 0 ∨ s.feet + p * w.d ≤ top + slack)
      (cut : pos u ≤ pos p) (straight : Straight w u v dy) (swept : Swept s t v dy)
      (edge : t.edge = none ∨ t.edge = some top)
  /-- `Hang.leap/1`. -/
  | leap (ground : Ground w s t) (top : Int) (p u v dy : Rat) (held : s.edge = some top)
      (speed : p * p ≤ 2 * w.g * (rest s.feet top + slack))
      (cut : pos u ≤ pos p) (free : Free w u v dy) (swept : Swept s t v dy) (edge : t.edge = none)

/-- How high a flight goes from here. -/
def height (w : World) (s : State) : Rat := s.feet + w.k * (pos s.up * pos s.up)

theorem k_range (w : World) : 0 < w.k ∧ w.k ≤ 1 / 72 := by
  have h := w.heavy
  have e := w.inverse
  constructor <;> apply Decidable.byContradiction <;> intro bad
  · have := Rat.mul_nonneg (show 0 ≤ w.g by grind) (show 0 ≤ -w.k by grind)
    grind
  · have := Rat.mul_pos (show 0 < w.g by grind) (show 0 < w.k - 1 / 72 by grind)
    grind

theorem drop_range (w : World) : 9 / 25 ≤ w.g * w.d := by
  have := mul_le (show (0 : Rat) ≤ 36 by grind) w.heavy.1 (show (0 : Rat) ≤ 1 / 100 by grind) w.short.1
  grind

/-- From a bound on speeds to one on heights. -/
theorem unscale (w : World) {a b c : Rat} (h : 2 * w.g * a + b ≤ 2 * w.g * c) : a + w.k * b ≤ c := by
  have h := Rat.mul_le_mul_of_nonneg_left h (Rat.le_of_lt (k_range w).1)
  have height : ∀ x : Rat, w.k * (2 * w.g * x) = x := by
    intro x
    rw [← Rat.mul_assoc, show w.k * (2 * w.g) = 2 * w.g * w.k by grind, w.inverse, Rat.one_mul]
  rw [Rat.mul_add, height, height] at h
  exact h

/-- The speed that a height gives leads up to that height. -/
theorem leads (w : World) {p h : Rat} (speed : p * p ≤ 2 * w.g * h) : w.k * (pos p * pos p) ≤ h := by
  have k := k_range w
  have e := w.inverse
  have : pos p * pos p ≤ p * p := by unfold pos; split <;> grind [square_nonneg p]
  have := Rat.mul_le_mul_of_nonneg_left (Rat.le_trans this speed) (Rat.le_of_lt k.1)
  grind

/-- Gravity takes at least as much speed as the way up costs. -/
theorem coast (w : World) {u v dy : Rat} (h : Free w u v dy) :
    dy + w.k * (pos v * pos v) ≤ w.k * (pos u * pos u) + 5 * slack ∧
      dy ≤ w.k * (pos u * pos u) + 5 * slack := by
  obtain ⟨fast, way, h⟩ := h
  have k := k_range w
  have e := w.inverse
  have short := w.short
  have gd := drop_range w
  unfold Short at short
  have pu := Rat.mul_nonneg (Rat.le_of_lt k.1) (square_nonneg (pos u))
  have pv := Rat.mul_nonneg (Rat.le_of_lt k.1) (square_nonneg (pos v))
  have falls : u ≤ 0 → v ≤ 0 → dy ≤ slack := fun a b => by
    have := Rat.mul_nonneg (show 0 ≤ -(u + v) by grind) (show 0 ≤ w.d by grind)
    grind
  have small : (0 : Rat) ≤ slack ∧ slack ≤ 1 / 1000 := by unfold slack; grind
  rcases h with ⟨a, b⟩ | slower
  · rw [pos_of_nonpos a, pos_of_nonpos b]
    have := falls a b
    grind
  by_cases a : u ≤ 0
  · have b : v ≤ 0 := by grind
    rw [pos_of_nonpos a, pos_of_nonpos b]
    have := falls a b
    grind
  have eu : pos u = u := by unfold pos; split <;> grind
  rw [eu] at pu ⊢
  by_cases sum : u + v ≤ 0
  · have := Rat.mul_nonneg (show 0 ≤ -(u + v) by grind) (show 0 ≤ w.d by grind)
    have ev : pos v = 0 := pos_of_nonpos (by grind)
    rw [ev]
    grind
  · have more := Rat.mul_nonneg (show 0 ≤ u + v by grind) (show 0 ≤ u - v + slack - w.g * w.d by grind)
    have more := Rat.mul_nonneg (Rat.le_of_lt k.1) more
    have half : w.k * ((u + v) * (w.g * w.d)) = (u + v) / 2 * w.d := by grind
    have error := mul_le (Rat.le_of_lt k.1) k.2 (show 0 ≤ (u + v) * slack from Rat.mul_nonneg (by grind) small.1)
      (Rat.mul_le_mul_of_nonneg_right (show u + v ≤ 200 by grind) small.1)
    have vv : pos v * pos v ≤ v * v := by unfold pos; split <;> grind [square_nonneg v]
    have vv := Rat.mul_le_mul_of_nonneg_left vv (Rat.le_of_lt k.1)
    have v2 := Rat.mul_nonneg (Rat.le_of_lt k.1) (square_nonneg v)
    constructor <;> grind

/-- After the sweep the creature flies no higher than the step allowed. -/
theorem sweep (w : World) {s t : State} {v dy high : Rat} (h : Swept s t v dy)
    (fly : s.feet + dy + w.k * (pos v * pos v) ≤ high) (way : s.feet + dy ≤ high)
    (here : s.feet ≤ high) : height w t ≤ high + slack := by
  have k := k_range w
  unfold height
  rcases h with ⟨feet, up⟩ | ⟨up, feet⟩
  · have := Rat.mul_le_mul_of_nonneg_left (pos_square_le up) (Rat.le_of_lt k.1)
    grind
  · rw [pos_of_nonpos up]
    have : pos dy = dy ∨ pos dy = 0 := by unfold pos; split <;> grind
    grind

/-- The same without gravity. -/
theorem level (w : World) {p u v dy high y : Rat} (cut : pos u ≤ pos p) (h : Straight w u v dy)
    (here : y ≤ high) (fly : 0 ≤ p → y + p * w.d + w.k * (p * p) ≤ high) :
    y + dy + w.k * (pos v * pos v) ≤ high + 5 * slack ∧ y + dy ≤ high + 5 * slack := by
  obtain ⟨fast, end', way⟩ := h
  have k := k_range w
  have short := w.short
  unfold Short at short
  have small : (0 : Rat) ≤ slack ∧ slack ≤ 1 / 1000 := by unfold slack; grind
  have pu := pos_nonneg u
  have pp := pos_nonneg p
  have lu := le_pos u
  have pu1 : pos u ≤ 100 := by unfold pos; split <;> grind
  have pv : pos v ≤ pos u + slack := by unfold pos; split <;> split <;> grind
  have vv := mul_le (pos_nonneg v) pv (pos_nonneg v) pv
  have uu := pos_square_le cut
  have total : pos v * pos v ≤ pos p * pos p + 201 * slack := by
    have := Rat.mul_le_mul_of_nonneg_right pu1 small.1
    have := Rat.mul_le_mul_of_nonneg_right small.2 small.1
    grind
  have total := Rat.mul_le_mul_of_nonneg_left total (Rat.le_of_lt k.1)
  have error := Rat.mul_le_mul_of_nonneg_right k.2 small.1
  have pv2 := Rat.mul_nonneg (Rat.le_of_lt k.1) (square_nonneg (pos v))
  have mean : (u + v) / 2 ≤ pos p + slack := by grind
  have mean := Rat.mul_le_mul_of_nonneg_right mean (show 0 ≤ w.d by grind)
  have sd := Rat.mul_le_mul_of_nonneg_left (show w.d ≤ 1 by grind) small.1
  have base : y + pos p * w.d + w.k * (pos p * pos p) ≤ high := by
    by_cases positive : 0 ≤ p
    · have e : pos p = p := by unfold pos; split <;> grind
      rw [e]
      exact fly positive
    · rw [pos_of_nonpos (by grind)]
      grind
  constructor <;> grind

/-- How far the bounds have crept up after `n` steps, through rounding. -/
def crept (n : Nat) : Rat := 20 * slack * n

/-- What holds after every step. The feet, even if they fly on, stay below the reach and 8/9 of a
block. The reach moves along by no more than that. And the hands hold no edge beyond the reach. -/
structure Bounded (w : World) (from' : Int) (n : Nat) (s : State) : Prop where
  high : height w s ≤ from' + w.reach + 8 / 9 + crept n
  ground : s.ground ≤ from' + 8 / 9 + crept n
  edge : ∀ top, s.edge = some top → top ≤ from' + w.reach

/-- The longest time in the air that is covered here, in steps: more than an hour and a half. -/
def longest : Nat := 300000

theorem creeps {n : Nat} (short : n ≤ longest) : 0 ≤ crept n ∧ crept n ≤ 1 / 10 := by
  have least : (0 : Rat) ≤ slack ∧ slack ≤ 1 / 60000000 := by unfold slack; grind
  have a : (0 : Rat) ≤ n := Rat.natCast_nonneg
  have b : (n : Rat) ≤ 300000 := by
    have : (n : Rat) ≤ ((300000 : Nat) : Rat) := Rat.natCast_le_natCast.mpr short
    simpa using this
  have := Rat.mul_nonneg a least.1
  have := mul_le least.1 least.2 a b
  unfold crept
  constructor <;> grind

theorem step (w : World) {from' : Int} {n : Nat} (short : n < longest) {s t : State}
    (h : Bounded w from' n s) (move : Step w s t) : Bounded w from' (n + 1) t := by
  have k := k_range w
  have e := w.inverse
  have far := w.far
  have heavy := w.heavy
  have sd := w.short
  unfold Short at sd
  have more : crept (n + 1) = crept n + 20 * slack := by
    unfold crept
    have : ((n + 1 : Nat) : Rat) = n + 1 := by simp
    rw [this]
    grind
  have least : (0 : Rat) ≤ slack ∧ slack ≤ 1 / 60000000 := by unfold slack; grind
  have creep := creeps (Nat.le_of_lt short)
  obtain ⟨high, low, edge⟩ := h
  have square := Rat.mul_nonneg (Rat.le_of_lt k.1) (square_nonneg (pos s.up))
  unfold height at high
  have here : s.feet ≤ from' + w.reach + 8 / 9 + crept n := by grind
  have settle : Ground w s t → t.ground ≤ from' + 8 / 9 + crept n + slack := by
    rintro (same | less) <;> grind
  -- An edge in reach is a whole number of blocks above the ground.
  have whole : ∀ top : Int, s.edge = some top ∨ (top : Rat) ≤ t.ground + w.reach + 1 / 1000000 + slack →
      Ground w s t → top ≤ from' + w.reach := by
    rintro top (held | near) ground
    · exact edge top held
    · have := settle ground
      have : (top : Rat) < ((from' + w.reach + 1 : Int) : Rat) := by
        rw [Rat.intCast_add, Rat.intCast_add]
        have : ((1 : Int) : Rat) = 1 := rfl
        grind
      have := Rat.intCast_lt_intCast.mp this
      omega
  have cast : ∀ top : Int, top ≤ from' + w.reach → (top : Rat) ≤ from' + w.reach := by
    intro top le
    rw [← Rat.intCast_add]
    exact Rat.intCast_le_intCast.mpr le
  have finish : height w t ≤ from' + w.reach + 8 / 9 + crept n + 10 * slack → Ground w s t →
      (∀ top, t.edge = some top → top ≤ from' + w.reach) → Bounded w from' (n + 1) t :=
    fun a b c => ⟨by grind, by have := settle b; grind, c⟩
  cases move with
  | fly ground p u v dy own cut free swept none' =>
    have c := coast w free
    have uu := Rat.mul_le_mul_of_nonneg_left (pos_square_le (Rat.le_trans cut own)) (Rat.le_of_lt k.1)
    refine finish ?_ ground (by simp [none'])
    have := sweep w swept (high := from' + w.reach + 8 / 9 + crept n + 5 * slack) (by grind) (by grind) (by grind)
    grind
  | jump ground p u v dy height' below less speed cut free swept none' =>
    have c := coast w free
    have uu := Rat.mul_le_mul_of_nonneg_left (pos_square_le cut) (Rat.le_of_lt k.1)
    have led := leads w speed
    have := settle ground
    refine finish ?_ ground (by simp [none'])
    have := sweep w swept (high := from' + w.reach + 8 / 9 + crept n + 8 * slack) (by grind) (by grind) (by grind)
    grind
  | scramble ground p u v dy far' room speed cut straight swept none' =>
    have := settle ground
    have c := level w (high := from' + w.reach + 8 / 9 + crept n + 3 * slack) (y := s.feet) cut straight
      (by grind) (fun positive => by
        rcases speed with still | speed
        · have : p = 0 := by grind
          subst this
          grind
        · have := unscale w speed
          have : pos (t.ground + w.reach - s.feet) = t.ground + w.reach - s.feet ∨
              pos (t.ground + w.reach - s.feet) = 0 := by unfold pos; split <;> grind
          grind)
    refine finish ?_ ground (by simp [none'])
    have := sweep w swept (high := from' + w.reach + 8 / 9 + crept n + 8 * slack) (by grind) (by grind) (by grind)
    grind
  | hang ground top p u v dy able taken speed below cut straight swept edge' =>
    have reached := whole top taken ground
    have reached' := cast top reached
    have c := level w (high := from' + w.reach + 8 / 9 + crept n + 3 * slack) (y := s.feet) cut straight
      (by grind) (fun positive => by
        by_cases still : p = 0
        · subst still
          grind
        have below : s.feet + p * w.d ≤ top + slack := by grind
        rcases speed with slow | slower
        · have := mul_le positive slow positive slow
          have := mul_le (Rat.le_of_lt k.1) k.2 (show 0 ≤ p * p from square_nonneg p) this
          grind
        · -- The jump goes on, and the way up costs its speed.
          have gd := Rat.mul_nonneg (show 0 ≤ w.g by grind) (show 0 ≤ w.d by grind)
          have q : p + w.g * w.d ≤ pos s.up + slack := by have := le_pos s.up; grind
          have := mul_le (show 0 ≤ p + w.g * w.d by grind) q (show 0 ≤ p + w.g * w.d by grind) q
          have := square_nonneg (w.g * w.d)
          have : pos s.up ≤ 100 := by unfold pos; split <;> grind
          have := Rat.mul_le_mul_of_nonneg_right this least.1
          have := Rat.mul_le_mul_of_nonneg_right (show slack ≤ 1 by grind) least.1
          have total : 2 * w.g * (p * w.d) + p * p ≤ pos s.up * pos s.up + 201 * slack := by grind
          have same : 2 * w.g * (w.k * (pos s.up * pos s.up + 201 * slack)) =
              pos s.up * pos s.up + 201 * slack := by
            rw [← Rat.mul_assoc, e, Rat.one_mul]
          rw [← same] at total
          have := unscale w total
          have := Rat.mul_le_mul_of_nonneg_right k.2 least.1
          grind)
    refine finish ?_ ground (fun other held => by
      rcases edge' with none' | some'
      · simp [none'] at held
      · rw [some'] at held
        cases held
        exact reached)
    have := sweep w swept (high := from' + w.reach + 8 / 9 + crept n + 8 * slack) (by grind) (by grind) (by grind)
    grind
  | leap ground top p u v dy held speed cut free swept none' =>
    have c := coast w free
    have uu := Rat.mul_le_mul_of_nonneg_left (pos_square_le cut) (Rat.le_of_lt k.1)
    have led := leads w speed
    have := cast top (edge top held)
    unfold rest at led
    refine finish ?_ ground (by simp [none'])
    have := sweep w swept (high := from' + w.reach + 8 / 9 + crept n + 8 * slack) (by grind) (by grind) (by grind)
    grind

/-- Any number of steps in the air. -/
inductive Steps (w : World) (start : State) : Nat → State → Prop
  | none : Steps w start 0 start
  | more {n s t} (before : Steps w start n s) (next : Step w s t) : Steps w start (n + 1) t

/-- A creature that stands on whole blocks, as `Edge.ground/4` sees it there. -/
structure Stands (from' : Int) (s : State) : Prop where
  feet : s.feet = from'
  up : s.up ≤ 0
  ground : s.ground = from'
  edge : s.edge = none

theorem always (w : World) {from' : Int} {start s : State} {n : Nat} (stands : Stands from' start)
    (steps : Steps w start n s) (short : n ≤ longest) : Bounded w from' n s := by
  induction steps with
  | none =>
    obtain ⟨feet, up, ground, edge⟩ := stands
    have far := w.far
    have zero : crept 0 = 0 := by unfold crept; simp
    refine ⟨?_, ?_, by simp [edge]⟩
    · unfold height
      rw [pos_of_nonpos up, zero, feet]
      grind
    · rw [zero, ground]
      grind
  | more before next ih => exact step w (by omega) (ih (by omega)) next

/-- From the ground, the hands never hold an edge beyond the reach, and the feet never come to stand
on one: they stay less than a block above the reach, however the creature got there. -/
theorem reach (w : World) {from' : Int} {start s : State} {n : Nat} (stands : Stands from' start)
    (steps : Steps w start n s) (short : n ≤ longest) :
    s.feet < from' + w.reach + 1 ∧ ∀ top, s.edge = some top → top ≤ from' + w.reach := by
  have h := always w stands steps short
  refine ⟨?_, h.edge⟩
  have k := k_range w
  have := Rat.mul_nonneg (Rat.le_of_lt k.1) (square_nonneg (pos s.up))
  have high := h.high
  have := (creeps short).2
  unfold height at high
  grind

/-- The player: gravity 36, 50 steps in a second and a reach of 4 blocks. -/
def player : World where
  g := 36
  k := 1 / 72
  d := 1 / 50
  reach := 4
  heavy := by grind
  inverse := by grind
  short := by unfold Short; grind
  far := ⟨by decide +kernel, by decide +kernel⟩

/-- The steps really bring the hands to an edge at the reach, so that no smaller bound would hold. -/
theorem reached : ∃ s, Steps player ⟨0, 0, 0, none⟩ 1 s ∧ s.edge = some 4 := by
  have small : (0 : Rat) ≤ slack := by unfold slack; grind
  have four : ((4 : Int) : Rat) = 4 := rfl
  refine ⟨⟨0, 0, 0, some 4⟩, .more .none (.hang (.inl rfl) 4 0 0 0 0 (by grind) (.inr ?_)
    (.inl (by grind)) (.inl (by grind)) (by grind) ⟨by grind, by grind, ?_⟩
    (.inl ⟨by grind, by grind⟩) (.inr rfl)), rfl⟩
  · show ((4 : Int) : Rat) ≤ 0 + ((4 : Int) : Rat) + 1 / 1000000 + slack
    grind
  · show (0 : Rat) ≤ (0 + 0) / 2 * (1 / 50) + slack
    grind

end Trace
