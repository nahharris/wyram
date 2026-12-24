import Std

-- The rope of Wyram.Ability.Rope in exact numbers. Every definition follows the code of the same name.
-- A square root appears as a number whose square is given, so nothing here rounds. The game rounds each
-- operation to the nearest double; character_swing_test.exs measures how far that gets from these rules.
namespace Swing

structure Vec where
  x : Rat
  y : Rat
  z : Rat

def dot (a b : Vec) : Rat := a.x * b.x + a.y * b.y + a.z * b.z
def add (a b : Vec) : Vec := ⟨a.x + b.x, a.y + b.y, a.z + b.z⟩
def scale (a : Vec) (by' : Rat) : Vec := ⟨a.x * by', a.y * by', a.z * by'⟩
def square (a : Vec) : Rat := dot a a

-- Twice the energy of a unit of mass. Y points up.
def energy (v : Vec) (height gravity : Rat) : Rat := square v + 2 * gravity * height
def left (e height gravity : Rat) : Rat := e - 2 * gravity * height

theorem square_nonneg (a : Rat) : 0 ≤ a * a := by
  rcases Rat.le_total (a := 0) (b := a) with h | h
  · exact Rat.mul_nonneg h h
  · have : 0 ≤ -a := by grind
    have := Rat.mul_nonneg this this
    grind

-- Free flight on a slack rope: `fly` and `fall` with the gravity of the body.
theorem flight (v : Vec) (height gravity dt : Rat) :
    energy ⟨v.x, v.y - gravity * dt, v.z⟩ (height + v.y * dt - gravity * dt * dt / 2) gravity =
      energy v height gravity := by
  simp only [energy, square, dot]
  grind

-- The end of a tight rope is exactly `length` from its center, in any direction `out`.
theorem place (center out : Vec) (length : Rat) (unit : square out = 1) :
    let there := add center (scale out length)
    square (add there (scale center (-1))) = length * length := by
  simp only [square, dot, add, scale] at *
  grind

-- `along`: what goes around the center is never faster than all of it.
theorem along (v out : Vec) (unit : square out = 1) :
    let around := add v (scale out (-dot v out))
    square around = square v - dot v out * dot v out ∧ dot around out = 0 := by
  simp only [square, dot, add, scale] at *
  constructor <;> grind

-- `caught`: a rope that gets tight turns the part `turned` of the speed away from the center sideways,
-- and gives as much as it gets longer. `aside` is the speed around the center.
theorem caught (v out : Vec) (rate turned aside faster : Rat)
    (unit : square out = 1) (rate0 : 0 ≤ rate) (away : rate ≤ dot v out)
    (turned0 : 0 ≤ turned) (turned1 : turned ≤ 1)
    (root : aside * aside = square (add v (scale out (-dot v out))))
    (more : (faster * aside) * (faster * aside) =
      aside * aside + (turned * (dot v out - rate)) * (turned * (dot v out - rate))) :
    square (add (scale (add v (scale out (-dot v out))) faster) (scale out rate)) ≤ square v := by
  have parts := along v out unit
  simp only at parts
  obtain ⟨around, level⟩ := parts
  generalize add v (scale out (-dot v out)) = w at *
  generalize dot v out = a at *
  have sum : square (add (scale w faster) (scale out rate)) =
      faster * faster * square w + 2 * (faster * rate) * dot w out + rate * rate * square out := by
    simp only [square, dot, add, scale]
    grind
  have excess : 0 ≤ a - rate := by grind
  -- turned² (a - rate)² + rate² ≤ (a - rate)² + rate² ≤ a²
  have t2 : turned * turned ≤ 1 := by
    have := Rat.mul_nonneg turned0 (show 0 ≤ 1 - turned by grind)
    grind
  have first := Rat.mul_nonneg (square_nonneg (a - rate)) (show 0 ≤ 1 - turned * turned by grind)
  have second := Rat.mul_nonneg rate0 excess
  have fast : faster * faster * square w =
      aside * aside + turned * turned * ((a - rate) * (a - rate)) := by
    rw [← root]
    grind
  rw [sum, level, unit, fast]
  clear more fast sum
  grind

-- `around` on a tight rope that keeps its length: the speed is what the energy leaves at the new height.
-- So such a step keeps all of the energy.
theorem around (w : Vec) (e height gravity factor : Rat)
    (root : factor * factor * square w = left e height gravity) :
    energy (scale w factor) height gravity = e := by
  simp only [energy, left, square, dot, scale] at *
  grind

-- `at_most`: any other step ends with no more than the energy leaves.
def atMost (v : Vec) (most factor : Rat) : Vec :=
  if square v ≤ most then v else scale v factor

theorem atMost_le (v : Vec) (most factor : Rat)
    (root : ¬ square v ≤ most → factor * factor * square v = most) :
    square (atMost v most factor) ≤ most := by
  unfold atMost
  split
  · assumption
  · rename_i more
    have same : square (scale v factor) = factor * factor * square v := by
      simp only [square, dot, scale]
      grind
    rw [same, root more]
    exact Rat.le_refl

theorem step (v w : Vec) (h0 h1 gravity factor : Rat)
    (root : ¬ square w ≤ left (energy v h0 gravity) h1 gravity →
      factor * factor * square w = left (energy v h0 gravity) h1 gravity) :
    energy (atMost w (left (energy v h0 gravity) h1 gravity) factor) h1 gravity ≤
      energy v h0 gravity := by
  have := atMost_le w (left (energy v h0 gravity) h1 gravity) factor root
  simp only [energy, left] at *
  grind

-- `pump`: a push never makes a creature faster than `most`, or than it was.
theorem pump (v push : Vec) (most factor : Rat)
    (root : ¬ square (add v push) ≤ max (square v) most →
      factor * factor * square (add v push) = max (square v) most) :
    square (atMost (add v push) (max (square v) most) factor) ≤ max (square v) most :=
  atMost_le _ _ factor root

-- `most`: pumped this way, a creature has at most the energy of `speed` at the lowest point of its rope,
-- unless it had more before.
theorem pumped (v w : Vec) (height low speed gravity : Rat)
    (bound : square w ≤ max (square v) (left (speed * speed) (height - low) gravity)) :
    energy w height gravity ≤
      max (energy v height gravity) (speed * speed + 2 * gravity * low) := by
  simp only [energy, left] at *
  grind

-- Any number of steps, each with an error of at most `slack`: free swinging gains no more than their sum.
theorem swinging (e : Nat → Rat) (slack : Rat) (each : ∀ n, e (n + 1) ≤ e n + slack) :
    ∀ n : Nat, e n ≤ e 0 + n * slack := by
  intro n
  induction n with
  | zero => grind
  | succ n ih =>
    have := each n
    have : ((n + 1 : Nat) : Rat) = n + 1 := by simp [Rat.natCast_add]
    grind

-- The same with pumping: never above the start or `most`, whichever is more, but for the errors.
theorem pumping (e : Nat → Rat) (most slack : Rat) (slack0 : 0 ≤ slack)
    (each : ∀ n, e (n + 1) ≤ max (e n) most + slack) :
    ∀ n : Nat, e n ≤ max (e 0) most + n * slack := by
  intro n
  induction n with
  | zero => grind
  | succ n ih =>
    have := each n
    have : ((n + 1 : Nat) : Rat) = n + 1 := by simp [Rat.natCast_add]
    have : 0 ≤ (n : Rat) * slack := Rat.mul_nonneg Rat.natCast_nonneg slack0
    grind

-- `pulled`: a reel turns the speed around the center into `next` and adds its own speed `rate` along the
-- rope. The two never mix, so the reel gives a creature its own speed once, and not again in each step.
theorem reel (w out : Vec) (next factor rate : Rat) (unit : square out = 1) (level : dot w out = 0)
    (root : factor * factor * square w = next * next) :
    square (add (scale w factor) (scale out rate)) = next * next + rate * rate := by
  have sum : square (add (scale w factor) (scale out rate)) =
      factor * factor * square w + 2 * (factor * rate) * dot w out + rate * rate * square out := by
    simp only [square, dot, add, scale]
    grind
  rw [sum, level, unit, root]
  grind

-- Pulled straight in from `length` to `shorter`, a creature rises by no more than that.
theorem lift (center out : Vec) (length shorter : Rat) (unit : square out = 1) (less : shorter ≤ length) :
    (add center (scale out shorter)).y ≤ (add center (scale out length)).y + (length - shorter) := by
  have a := square_nonneg out.x
  have b := square_nonneg out.z
  have low : -1 ≤ out.y := by
    simp only [square, dot] at unit
    apply Decidable.byContradiction
    intro far
    have := Rat.mul_pos (show 0 < -1 - out.y by grind) (show 0 < 1 - out.y by grind)
    grind
  have := Rat.mul_nonneg (show 0 ≤ out.y + 1 by grind) (show 0 ≤ length - shorter by grind)
  simp only [add, scale]
  grind

-- The work of one step. `Reel.spun` says that the speed around the center ends below `fastest`, which is
-- that of `spin` on the longest rope, or below what it was. `top` is the highest place on the rope.
theorem work (speed next fastest height raised top taken gravity : Rat) (gravity0 : 0 ≤ gravity)
    (next0 : 0 ≤ next) (low : height ≤ top) (rise : raised ≤ height + taken)
    (slower : next ≤ fastest ∨ next ≤ speed) :
    next * next + 2 * gravity * raised ≤
      max (speed * speed + 2 * gravity * height) (fastest * fastest + 2 * gravity * top) +
        2 * gravity * taken := by
  have lifted := Rat.mul_le_mul_of_nonneg_left rise gravity0
  have high := Rat.mul_le_mul_of_nonneg_left low gravity0
  have square : next * next ≤ fastest * fastest ∨ next * next ≤ speed * speed := by
    rcases slower with h | h
    · left
      have := Rat.mul_nonneg (show 0 ≤ fastest - next by grind) (show 0 ≤ fastest + next by grind)
      grind
    · right
      have := Rat.mul_nonneg (show 0 ≤ speed - next by grind) (show 0 ≤ speed + next by grind)
      grind
  grind

-- Any number of steps, reeling or not. `e` is the energy without the speed of the reel itself, and
-- `length` the rope. However a player reels, all the work together brings a creature no higher than
-- `most` and the rope that was taken in, but for the errors.
theorem reeling (e length : Nat → Rat) (most gravity slack : Rat) (slack0 : 0 ≤ slack)
    (gravity0 : 0 ≤ gravity) (shorter : ∀ n, length (n + 1) ≤ length n)
    (each : ∀ n, e (n + 1) ≤
      max (e n) most + 2 * gravity * (length n - length (n + 1)) + slack) :
    ∀ n : Nat, e n ≤ max (e 0) most + 2 * gravity * (length 0 - length n) + n * slack := by
  intro n
  have less : length n ≤ length 0 := by
    induction n with
    | zero => grind
    | succ n ih => have := shorter n; grind
  induction n with
  | zero => grind
  | succ n ih =>
    have less' : length n ≤ length 0 := by
      clear ih less
      induction n with
      | zero => grind
      | succ n ih => have := shorter n; grind
    have := ih less'
    have := each n
    have : ((n + 1 : Nat) : Rat) = n + 1 := by simp [Rat.natCast_add]
    have : 0 ≤ (n : Rat) * slack := Rat.mul_nonneg Rat.natCast_nonneg slack0
    have : 0 ≤ gravity * (length 0 - length n) := Rat.mul_nonneg gravity0 (by grind)
    grind

-- The hypotheses can hold: a fall of 5 below and beside the hook turns fully into 4 sideways and more.
example : ∃ (v out : Vec) (aside faster : Rat), square out = 1 ∧ 0 < dot v out ∧
    aside * aside = square (add v (scale out (-dot v out))) ∧
    (faster * aside) * (faster * aside) = aside * aside + dot v out * dot v out :=
  ⟨⟨0, -5, 0⟩, ⟨3 / 5, -4 / 5, 0⟩, 3, 5 / 3, by
    simp only [square, dot, add, scale]; grind⟩

end Swing
