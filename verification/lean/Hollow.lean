import Runs

namespace Hollow

-- A site on land stands above sea level. At the shipped relief the upper
-- bounds are 140*(.72+.95) for geology, 16 for detail, one eight-block
-- shelf and 12*(.08+2.5) for roughness. Erosion only subtracts. This
-- leaves over a block for rounding. The mesa summit is only 111.
theorem land (geology shelf roughness erosion : Rat)
    (base : geology ≤ 140 * (72 / 100 + 95 / 100) + 16)
    (step : shelf ≤ 8) (fine : roughness ≤ 12 * (8 / 100 + 5 / 2))
    (valley : 0 ≤ erosion) :
    geology - erosion + shelf + roughness + 1 ≤ 290 := by
  grind

-- Scale here is in the designer's blocks (twice a stored coordinate).
theorem shaft_height (s ground high : Rat) (small : 84 / 100 ≤ s)
    (terrain : ground ≤ 290) (wood : high ≤ ground + 151 * s) :
    -32 * s < -26 ∧ high + 1 < 510 * s := by
  grind

-- The vertical projection in Placed::reaches_inside. The two ends use
-- the same ground sample. Between them only the horizontal distance counts.
theorem upright (a b y side : Rat) (up : a < b) (lo : a ≤ y) (hi : y ≤ b) :
    Wear.apart a b side y = side := by
  have pos := Rat.mul_pos (a := b - a) (b := b - a) (by grind) (by grind)
  have axis : a + (b - a) * Wear.share a b y = y := by
    unfold Wear.share
    split
    · by_cases h : a = y
      · grind
      · have := Rat.mul_pos (a := y - a) (b := b - a) (by grind) (by grind)
        grind
    · split
      · by_cases h : y = b
        · grind
        · have := Rat.mul_pos (a := b - y) (b := b - a) (by grind) (by grind)
          grind
      · have q : (y - a) * (b - a) / ((b - a) * (b - a)) * ((b - a) * (b - a)) =
            (y - a) * (b - a) := Rat.div_mul_cancel (by grind)
        have tie : (a + (b - a) * ((y - a) * (b - a) / ((b - a) * (b - a))) - y) *
            (b - a) = 0 := by grind
        rcases Rat.mul_eq_zero.mp tie with h | h <;> grind
  unfold Wear.apart
  rw [axis]
  grind

-- Kani checks the containing cell's sample is within half a cell on
-- each axis. Even a 16-wide corner fits the smallest bore. Leave 1/4
-- square block for numerical error in the projection and distance.
theorem shaft (x z radius : Rat) (hx : -8 ≤ x ∧ x ≤ 8) (hz : -8 ≤ z ∧ z ≤ 8)
    (wide : 47 / 4 ≤ radius) :
    x * x + z * z + 1 / 4 ≤ radius * radius := by
  have := Rat.mul_nonneg (a := 8 - x) (b := 8 + x) (by grind) (by grind)
  have := Rat.mul_nonneg (a := 8 - z) (b := 8 + z) (by grind) (by grind)
  have := Rat.mul_nonneg (a := radius - 47 / 4) (b := radius + 47 / 4) (by grind) (by grind)
  grind

-- local x is distance outwards along either rotated path. The dwarf
-- sweeps a square of half-width 3/8. Even including the half voxel on
-- each side its corner is less than 1.5 from the center of the path.
theorem body (x z : Rat) (hx : -7 / 8 ≤ x ∧ x ≤ 7 / 8) (hz : -7 / 8 ≤ z ∧ z ≤ 7 / 8) :
    x * x + z * z < (3 / 2) * (3 / 2) := by
  have := Rat.mul_nonneg (a := 7 / 8 - x) (b := 7 / 8 + x) (by grind) (by grind)
  have := Rat.mul_nonneg (a := 7 / 8 - z) (b := 7 / 8 + z) (by grind) (by grind)
  grind

-- Each point is in the bore or one of the three vertical cuts, with
-- room for the body, touched voxels and an extra quarter block.
theorem gate (s x : Rat) (small : 84 / 100 ≤ s) (start : 0 ≤ x) (stop : x ≤ 37 * s) :
    (-(14 * s - 7 / 4) ≤ x ∧ x + 7 / 4 ≤ 14 * s) ∨
    ∃ c : Rat, (c = 15 ∨ c = 24 ∨ c = 33) ∧
      -(8 * s - 7 / 4) ≤ x - c * s ∧ x - c * s ≤ 8 * s - 7 / 4 := by
  by_cases h : x ≤ 10 * s
  · left; grind
  right
  by_cases a : x ≤ 20 * s
  · exact ⟨15, Or.inl rfl, by grind, by grind⟩
  by_cases b : x ≤ 29 * s
  · exact ⟨24, Or.inr (Or.inl rfl), by grind, by grind⟩
  exact ⟨33, Or.inr (Or.inr rfl), by grind, by grind⟩

-- Feet relative to the relevant ground samples. Includes voxel centers
-- half a block below the feet and half a block above the standing head.
theorem headroom (s feet y : Rat) (small : 84 / 100 ≤ s)
    (low : -18 ≤ feet) (high : feet ≤ 4)
    (bottom : feet - 1 / 2 ≤ y) (top : y ≤ feet + 11 / 8 + 1 / 2) :
    -24 * s < y ∧ y < 8 * s ∧ y < 10 * s := by
  grind

-- A cut tapers between 9s and 8s. The bore has constant radius.
-- Leave the quarter block from gate as slack for projection error.
theorem taper (s t : Rat) (small : 84 / 100 ≤ s) (endPoint : t ≤ 1) :
    8 * s ≤ 9 * s + (8 * s - 9 * s) * t := by
  have := Rat.mul_nonneg (a := s) (b := 1 - t) (by grind) (by grind)
  grind

-- Earlier parts can include widened leaves. Later parts are cuts only.
-- Read the same answer in a chunk, a point lookup and a layered column.
theorem opening (r : Noise.Rounding) (cell amount : Rat) (shows : Wear.Sample → Bool)
    (earlier later : List Wear.Sample) (p : Wear.Sample)
    (empty : p.block = 0) (d : Rat) (measured : p.distanceSq ≤ r.round d)
    (clear : d ≤ p.radius * p.radius)
    (last : ∀ q ∈ later, q.block = 0) :
    let parts := earlier ++ p :: later
    let test := Wear.hit r cell amount
    parts.foldl (Wear.paint test) 0 = 0 ∧
    ((parts.reverse.find? test).map Wear.Sample.block).getD 0 = 0 ∧
    parts.foldl (Wear.layered test shows) 0 = 0 := by
  let test := Wear.hit r cell amount
  have yes : test p = true := by
    unfold test
    rw [Wear.cut r cell amount p empty]
    have inside : p.distanceSq ≤ Wear.square r p.radius := Rat.le_trans measured (r.mono clear)
    simp [Wear.inside, Wear.width, empty, inside]
  have remains : later.foldl (Wear.paint test) 0 = 0 := by
    induction later with
    | nil => rfl
    | cons q qs ih =>
      have cut := last q (by simp)
      have step : Wear.paint test 0 q = 0 := by simp [Wear.paint, cut]
      rw [List.foldl_cons, step]
      exact ih (fun t ht => last t (by simp [ht]))
  have result : (earlier ++ p :: later).foldl (Wear.paint test) 0 = 0 := by
    rw [List.foldl_append, List.foldl_cons]
    simp only [Wear.paint, yes, ite_true, empty]
    exact remains
  exact ⟨result, (Wear.readers test _ 0).symm.trans result,
    (Wear.layers_keep_solid test shows _ 0).mpr result⟩

-- One slot for each form in every complete group of five. The last
-- u64 is an extra draw of slot zero. This says nothing about frequency
-- in a given world after site selection.
theorem fifths (hash : Nat) (word : hash < 2^64) :
    (∀ q i : Nat, i < 5 → (5 * q + i) % 5 = i) ∧
    (hash < 5 * 3689348814741910323 ∨ hash = 2^64 - 1 ∧ hash % 5 = 0) ∧
    [0, 0, 0, 1, 0][hash % 5]? = some (if hash % 5 = 3 then 1 else (0 : Nat)) := by
  refine ⟨by intros; omega, by omega, ?_⟩
  have slots : hash % 5 = 0 ∨ hash % 5 = 1 ∨ hash % 5 = 2 ∨ hash % 5 = 3 ∨
      hash % 5 = 4 := by omega
  rcases slots with h | h | h | h | h <;> rw [h] <;> decide

end Hollow
