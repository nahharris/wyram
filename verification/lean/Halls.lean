/-! The beds of remains in the underworld, and remains on islands. Here are the facts about
numbers that `halls::reach` and `Bed::new` in `halls.rs` and `Site::find` in `structures.rs`
rely on. Kani shows the rounding to whole blocks and the heights around them, see
`verification/kani/halls.rs`.

All numbers are rationals. A heading is any pair with `c * c + s * s = 1`. The cosine and
the sine of a float are such a pair up to their rounding, which the Rust code leaves room
for. -/
namespace Halls

private theorem sq_nonneg (a : Rat) : 0 ≤ a * a := by
  by_cases h : 0 ≤ a
  · exact Rat.mul_nonneg h h
  · have := Rat.mul_nonneg (a := -a) (b := -a) (by grind) (by grind)
    grind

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

/-- An end of a part lies `d` blocks from the anchor at most, and is `r` blocks thick.
`Structure::reach` is the largest `(d + r) * most` of all ends, where `most` is the largest
size. Then at any size `k` up to that, the end with its thickness lies within the reach
along an axis. So do the corners between which `Instance::new` finds the solid parts. -/
theorem within {x z d r k most reach : Rat} (apart : x * x + z * z ≤ d * d) (d0 : 0 ≤ d)
    (r0 : 0 ≤ r) (k0 : 0 ≤ k) (size : k ≤ most) (far : (d + r) * most ≤ reach) :
    -reach ≤ (x - r) * k ∧ (x + r) * k ≤ reach := by
  have zz := sq_nonneg z
  have near : -d ≤ x ∧ x ≤ d := sq_le d0 (by grind)
  have := Rat.mul_nonneg (a := d + r) (b := most - k) (by grind) (by grind)
  have := Rat.mul_nonneg (a := d - x) (b := k) (by grind) k0
  have := Rat.mul_nonneg (a := x + d) (b := k) (by grind) k0
  grind

/-- The walls of a hall. `low` and `high` are the corners of the structure with its shell
along one axis, and `margin` is the widest margin. A hall around all of the structure has
`share = 1`. A hall around one end holds the share `END` of the length, at the side that
`side` names. Its walls lie within those of a hall around all of it. -/
theorem walls {low high margin share side far : Rat} (order : low ≤ high)
    (part : 0 ≤ share) (whole : share ≤ 1) (which : side = 1 ∨ side = -1)
    (first : -far ≤ low) (last : high ≤ far) :
    -(far + margin) ≤
        (low + high) * (1 / 2) + side * ((high - low) * (1 / 2)) * (1 - share) -
          ((high - low) * (1 / 2) * share + margin) ∧
      (low + high) * (1 / 2) + side * ((high - low) * (1 / 2)) * (1 - share) +
          ((high - low) * (1 / 2) * share + margin) ≤ far + margin := by
  have := Rat.mul_nonneg (a := high - low) (b := share) (by grind) part
  have := Rat.mul_nonneg (a := high - low) (b := 1 - share) (by grind) (by grind)
  rcases which with rfl | rfl <;> grind

/-- A corner that lies within `far` of the anchor along both axes of the structure lies
within 1.415 times `far` along both axes of the world, whichever way the structure is
turned: that is a little more than the square root of two. `Bed::world` turns a corner
this way. -/
theorem turned {x z c s far : Rat} (heading : c * c + s * s = 1)
    (hx : -far ≤ x ∧ x ≤ far) (hz : -far ≤ z ∧ z ≤ far) :
    (-(1415 / 1000 * far) ≤ x * c - z * s ∧ x * c - z * s ≤ 1415 / 1000 * far) ∧
      (-(1415 / 1000 * far) ≤ x * s + z * c ∧ x * s + z * c ≤ 1415 / 1000 * far) := by
  have xx : x * x ≤ far * far := sq_mono hx
  have zz : z * z ≤ far * far := sq_mono hz
  have along := sq_nonneg (x * c - z * s)
  have across := sq_nonneg (x * s + z * c)
  have wide := sq_nonneg far
  have whole : (x * x + z * z) * (c * c + s * s) = x * x + z * z := by
    rw [heading, Rat.mul_one]
  have sum : (x * c - z * s) * (x * c - z * s) + (x * s + z * c) * (x * s + z * c) =
      x * x + z * z := by grind
  have positive : 0 ≤ 1415 / 1000 * far := by grind
  exact ⟨sq_le positive (by grind), sq_le positive (by grind)⟩

/-- The share of the radius that the outline of an island keeps at least, without the noise
of its edge: `OUTLINE[0]` in `islands.rs`. -/
def narrowest : Rat := 72 / 100

/-- How far the noise of an island may stray beyond 0 and 1: `Noise.slack`. -/
def slack : Rat := 1 / 34359738368

/-- An island holds what lies on it. `Site::find` takes an anchor on an island only if its
distance from the middle with the reach of the structure and one block more is no more than
`Isle::inner`, which is `radius * narrowest * (1 - wander)`. A column that a part reaches is
no further from the anchor than that reach. Then `Isle::rim` gives less than one there, so
the column belongs to the island, and it lies closer than `Isle::reach`.

`outline` and `wobble` are what `Isle::rim` makes of two noises. Both may stray by `slack`.
The one block is far more than that costs on an island of up to 8192 blocks. -/
theorem island_holds {anchor reach column radius wander first second outline wobble : Rat}
    (accepted : anchor + reach + 1 ≤ radius * narrowest * (1 - wander))
    (reached : column ≤ anchor + reach)
    (size : 0 < radius ∧ radius ≤ 8192) (edge : 0 ≤ wander ∧ wander ≤ 8 / 100)
    (noise : -slack ≤ first ∧ second ≤ 1 + slack)
    (shape : outline = narrowest + (128 / 100 - narrowest) * first)
    (moved : wobble = (second - 1 / 2) * 2 * wander) :
    column / (radius * outline) + wobble < 1 ∧
      column < radius * (128 / 100 * (1 + 8 / 100)) := by
  unfold narrowest at accepted shape
  unfold slack at noise
  have wide : 71 / 100 ≤ outline := by grind
  have ground : 0 < radius * outline := Rat.mul_pos size.1 (by grind)
  have scaled := Rat.mul_nonneg (a := radius) (b := wander) (by grind) edge.1
  have narrow := Rat.mul_nonneg (a := radius) (b := 8 / 100 - wander) (by grind) (by grind)
  have calm : wobble ≤ wander * (1 + 2 / 34359738368) := by
    have := Rat.mul_nonneg (a := 1 + 1 / 34359738368 - second) (b := wander) (by grind) edge.1
    grind
  -- The least that `(1 - wobble) * (radius * outline)` can be.
  have least : (1 - wander * (1 + 2 / 34359738368)) *
      (radius * (72 / 100 - 56 / 100 * (1 / 34359738368))) ≤
        (1 - wobble) * (radius * outline) := by
    have a := Rat.mul_nonneg (a := wander * (1 + 2 / 34359738368) - wobble)
      (b := radius * outline) (by grind) (Rat.le_of_lt ground)
    have b := Rat.mul_nonneg (a := 1 - wander * (1 + 2 / 34359738368))
      (b := radius * (outline - (72 / 100 - 56 / 100 * (1 / 34359738368))))
      (by grind) (Rat.mul_nonneg (by grind) (by grind))
    grind
  have room : radius * (72 / 100) * (1 - wander) - 1 <
      (1 - wander * (1 + 2 / 34359738368)) *
        (radius * (72 / 100 - 56 / 100 * (1 / 34359738368))) := by
    grind
  have inside : column < (1 - wobble) * (radius * outline) := by grind
  have share : column / (radius * outline) < 1 - wobble := by
    rw [Rat.div_lt_iff ground]
    grind
  constructor
  · grind
  · grind

end Halls
