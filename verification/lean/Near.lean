import Elixir.Wyram.Engine.ChunkStream
import Elixir.Wyram.Engine.DistantTerrain

open Lynx

namespace Near

/-- The written rule for the ball. `x`, `y` and `z` count chunks from the player, and `low`
and `high` are the lowest and highest layer of the world. `verification/kani/src/near.rs`
checks the client against the same rule. -/
def InBall (low high cy radius x y z : Int) : Prop :=
  x * x + y * y + z * z ≤ radius * radius ∧ low ≤ cy + y ∧ cy + y ≤ high

private theorem floorDiv (p : Int) :
    Elixir.Integer.«floor_div/2» (.integer p) (.integer 16) = .ok (.integer (p / 16)) := by
  by_cases neg : p < 0 <;> by_cases exactDiv : p.tmod 16 = 0 <;>
    simp [Elixir.Integer.«floor_div/2», Erlang.erlang.«xor/2»,
      neg, exactDiv, Int.tdiv_eq_ediv, Int.dvd_iff_tmod_eq_zero,
      show 0 ≤ p ↔ ¬ p < 0 by omega, Int.sign_eq_one_of_pos (by decide : (0 : Int) < 16)]

theorem box (cx cy cz low high radius : Int) :
    Elixir.Wyram.Engine.ChunkStream.«box/4» (.atom "ball")
        (.tuple #[.integer cx, .integer cy, .integer cz])
        (.tuple #[.integer low, .integer high]) (.integer radius) =
      .ok (.tuple #[.tuple #[.integer (cx - radius), .integer (cx + radius)],
                    .tuple #[.integer (max (low / 16) (cy - radius)),
                             .integer (min (high / 16) (cy + radius))],
                    .tuple #[.integer (cz - radius), .integer (cz + radius)]]) := by
  simp [Elixir.Wyram.Engine.ChunkStream.«box/4», floorDiv]

theorem loaded (x y z radius : Int) :
    Elixir.Wyram.Engine.ChunkStream.«loaded?/3» (.atom "ball")
        (.tuple #[.integer x, .integer y, .integer z]) (.integer radius) =
      .ok (if x * x + y * y + z * z ≤ radius * radius then .atom "true" else .atom "false") := by
  simp [Elixir.Wyram.Engine.ChunkStream.«loaded?/3»]

-- Whoever is outside the box along one axis is outside the ball.
private theorem within {a rest radius : Int} (hr : 0 ≤ radius) (hs : 0 ≤ rest)
    (h : a * a + rest ≤ radius * radius) : -radius ≤ a ∧ a ≤ radius := by
  have grows (b : Int) (hb : radius + 1 ≤ b) : radius * radius < b * b := by
    have := Int.mul_le_mul hb hb (by omega) (by omega)
    have : (radius + 1) * (radius + 1) = radius * radius + 2 * radius + 1 := by grind
    omega
  constructor
  · refine Int.not_lt.mp fun out => ?_
    have := grows (-a) (by omega)
    rw [Int.neg_mul_neg] at this
    omega
  · refine Int.not_lt.mp fun out => ?_
    have := grows a (by omega)
    omega

/-- The chunks that `keys` lists: those in the box that `loaded?` accepts. -/
def Listed (cx cy cz low high radius x y z : Int) : Prop :=
  ∃ west east bottom top north south : Int,
    Elixir.Wyram.Engine.ChunkStream.«box/4» (.atom "ball")
        (.tuple #[.integer cx, .integer cy, .integer cz])
        (.tuple #[.integer low, .integer high]) (.integer radius) =
      .ok (.tuple #[.tuple #[.integer west, .integer east],
                    .tuple #[.integer bottom, .integer top],
                    .tuple #[.integer north, .integer south]]) ∧
    (west ≤ cx + x ∧ cx + x ≤ east) ∧ (bottom ≤ cy + y ∧ cy + y ≤ top) ∧
    (north ≤ cz + z ∧ cz + z ≤ south) ∧
    Elixir.Wyram.Engine.ChunkStream.«loaded?/3» (.atom "ball")
        (.tuple #[.integer x, .integer y, .integer z]) (.integer radius) =
      .ok (.atom "true")

/-- For a world from block `low` to block `high`, any player and any radius. -/
theorem ball (cx cy cz low high radius x y z : Int) (hr : 0 ≤ radius) :
    Listed cx cy cz low high radius x y z ↔
      InBall (low / 16) (high / 16) cy radius x y z := by
  have square (a : Int) : 0 ≤ a * a := by
    rcases Int.le_total 0 a with h | h
    · exact Int.mul_nonneg h h
    · exact Int.mul_nonneg_of_nonpos_of_nonpos h h
  have := square x
  have := square y
  have := square z
  simp only [Listed, InBall, box, loaded]
  constructor
  · rintro ⟨w, e, b, t, n, s, same, -, hy, -, inside⟩
    simp only [Except.ok.injEq, Term.tuple.injEq, Array.mk.injEq, List.cons.injEq,
      Term.integer.injEq, and_true] at same
    split at inside
    · omega
    · simp at inside
  · rintro ⟨inside, bottom, top⟩
    have hx := within (a := x) (rest := y * y + z * z) hr (by omega) (by omega)
    have hy := within (a := y) (rest := x * x + z * z) hr (by omega) (by omega)
    have hz := within (a := z) (rest := x * x + y * y) hr (by omega) (by omega)
    refine ⟨_, _, _, _, _, _, rfl, ?_, ?_, ?_, ?_⟩
    · omega
    · omega
    · omega
    · simp [inside]

/-- The written rule for rings: the smallest number from 1 to 4 that reaches 22 chunks. Each
ring reaches twice as far as the one before. -/
def Fewest (near : Int) (rings : Nat) : Prop :=
  1 ≤ rings ∧ rings ≤ 4 ∧ 22 ≤ near * 2 ^ rings ∧
    ∀ fewer, 1 ≤ fewer → fewer < rings → near * 2 ^ fewer < 22

theorem rings (near : Int) (h : 2 ≤ near ∧ near ≤ 11) :
    ∃ count, Fewest near count ∧
      Elixir.Wyram.Engine.DistantTerrain.«least_rings/1» (.integer near) =
        .ok (.integer (count : Int)) := by
  have fewest (count : Nat) (h : 1 ≤ count ∧ count ≤ 4) (reach : 22 ≤ near * 2 ^ count)
      (less : count = 1 ∨ near * 2 ^ (count - 1) < 22) : Fewest near count := by
    refine ⟨h.1, h.2, reach, fun fewer one fewer_lt => ?_⟩
    have : count = 2 ∨ count = 3 ∨ count = 4 := by omega
    have : fewer = 1 ∨ fewer = 2 ∨ fewer = 3 := by omega
    rcases ‹count = 2 ∨ _› with rfl | rfl | rfl <;>
      rcases ‹fewer = 1 ∨ _› with rfl | rfl | rfl <;> simp at * <;> omega
  by_cases one : 22 ≤ near * 2
  · exact ⟨1, fewest 1 (by decide) (by omega) (by simp),
      by simp [Elixir.Wyram.Engine.DistantTerrain.«least_rings/1», one]⟩
  by_cases two : 22 ≤ near * 4
  · exact ⟨2, fewest 2 (by decide) (by omega) (by omega),
      by simp [Elixir.Wyram.Engine.DistantTerrain.«least_rings/1», one, two]⟩
  by_cases three : 22 ≤ near * 8
  · exact ⟨3, fewest 3 (by decide) (by omega) (by omega),
      by simp [Elixir.Wyram.Engine.DistantTerrain.«least_rings/1», one, two, three]⟩
  · exact ⟨4, fewest 4 (by decide) (by omega) (by omega),
      by simp [Elixir.Wyram.Engine.DistantTerrain.«least_rings/1», one, two, three]⟩

/-- Only one number follows the rule, so the client and the engine agree. -/
theorem oneFewest (near : Int) (a b : Nat) (ha : Fewest near a) (hb : Fewest near b) :
    a = b := by
  obtain ⟨a1, -, reachA, leastA⟩ := ha
  obtain ⟨b1, -, reachB, leastB⟩ := hb
  rcases Nat.lt_trichotomy a b with h | h | h
  · have := leastB a a1 h; omega
  · exact h
  · have := leastA b b1 h; omega

end Near
