import Packed
import Elixir.Wyram.Engine.World

namespace Address

-- Erlang division truncates towards zero. Elixir corrects the quotient
-- exactly when a negative dividend has a nonzero remainder.
private theorem chunk (p : Int) :
    Elixir.Integer.«floor_div/2» (.integer p) (.integer 16) =
      .ok (.integer (p / 16)) := by
  by_cases neg : p < 0 <;> by_cases exactDiv : p.tmod 16 = 0 <;>
    simp [Elixir.Integer.«floor_div/2», Erlang.erlang.«xor/2»,
      neg, exactDiv, Int.tdiv_eq_ediv, Int.dvd_iff_tmod_eq_zero,
      show 0 ≤ p ↔ ¬ p < 0 by omega, Int.sign_eq_one_of_pos (by decide : (0 : Int) < 16)]

private theorem offset (p : Int) :
    Elixir.Integer.«mod/2» (.integer p) (.integer 16) =
      .ok (.integer (p % 16)) := by
  -- A negative truncated remainder needs one chunk added back.
  have normal : ¬ (p % 16) * 16 < 0 := by omega
  have corrected : (p % 16 - 16) * 16 < 0 := by omega
  by_cases unchanged : 0 ≤ p ∨ p % 16 = 0 <;>
    simp [Elixir.Integer.«mod/2», Int.tmod_eq_emod, Int.dvd_iff_emod_eq_zero,
      unchanged, normal, corrected]

-- The actual tuple order matters. Swapping axes must fail even if each
-- individual quotient and remainder still lies in range.
theorem address (x y z : Int) :
    Elixir.Wyram.Engine.World.«address/1» (.tuple #[.integer x, .integer y, .integer z]) =
      .ok (.tuple #[.tuple #[.integer (x / 16), .integer (y / 16), .integer (z / 16)],
                    .tuple #[.integer (x % 16), .integer (y % 16), .integer (z % 16)]]) := by
  simp [Elixir.Wyram.Engine.World.«address/1», chunk, offset]

-- Construct world coordinates from arbitrary chunks and in-range local
-- offsets. Uniqueness in Packed.splitAxis recovers the original address.
theorem fromLocal (cx cy cz x y z : Int)
    (hx : 0 ≤ x ∧ x < 16) (hy : 0 ≤ y ∧ y < 16) (hz : 0 ≤ z ∧ z < 16) :
    Elixir.Wyram.Engine.World.«address/1»
        (.tuple #[.integer (16 * cx + x), .integer (16 * cy + y), .integer (16 * cz + z)]) =
      .ok (.tuple #[.tuple #[.integer cx, .integer cy, .integer cz],
                    .tuple #[.integer x, .integer y, .integer z]]) := by
  have recover (c r : Int) (h : 0 ≤ r ∧ r < 16) :=
    (Packed.splitAxis (16 * c + r)).2.2.2 c r h.1 h.2 rfl
  rw [address, ← (recover cx x hx).1, ← (recover cy y hy).1, ← (recover cz z hz).1,
    ← (recover cx x hx).2, ← (recover cy y hy).2, ← (recover cz z hz).2]

end Address
