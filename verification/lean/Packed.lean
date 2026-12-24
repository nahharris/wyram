import Std

namespace Packed

-- World.address splits each signed axis before the packed lookup.
theorem splitAxis (p : Int) :
    0 ≤ p % 16 ∧ p % 16 < 16 ∧ 16 * (p / 16) + p % 16 = p ∧
    ∀ c r : Int, 0 ≤ r → r < 16 → 16 * c + r = p → c = p / 16 ∧ r = p % 16 := by
  refine ⟨by omega, by omega, by omega, ?_⟩
  intro c r lo hi eq
  omega

-- Independent inverse for Wyram's X-fastest, then Z, then Y layout.
def decode (i : Nat) : Nat × Nat × Nat :=
  (i % 16, i / 256, (i / 16) % 16)

def index (x y z : Nat) : Nat := (y * 16 + z) * 16 + x

theorem roundTrip (x y z : Nat) (hx : x < 16) (hy : y < 16) (hz : z < 16) :
    index x y z < 4096 ∧ decode (index x y z) = (x, y, z) := by
  simp [decode, index]
  omega

theorem distinct (x y z a b c : Nat)
    (hx : x < 16) (hy : y < 16) (hz : z < 16)
    (ha : a < 16) (hb : b < 16) (hc : c < 16)
    (hne : (x, y, z) ≠ (a, b, c)) : index x y z ≠ index a b c := by
  intro same
  apply hne
  rw [← (roundTrip x y z hx hy hz).2, ← (roundTrip a b c ha hb hc).2, same]

end Packed
