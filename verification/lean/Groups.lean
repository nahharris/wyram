/-! Rock lies between groups of rooms. Kani shows how far each part of a cave reaches from
the middle of its cell, see `verification/kani/caverns.rs`. Here is the rest: with that
reach, the parts of two groups never meet.

All lengths are in 120ths of a block, so every share of the spacing is a whole number. One
axis is enough, as two different groups differ along at least one. -/
namespace Groups

/-- The middle of the cell `key` moves by up to a 24th of its width, and by one unit for
rounding. -/
def Middle (spacing key middle : Int) : Prop :=
  60 * (spacing * (2 * key + 1)) - 5 * spacing - 1 ≤ middle ∧
    middle ≤ 60 * (spacing * (2 * key + 1)) + 5 * spacing + 1

/-- What `a_part_stays_close_to_its_ends` in Kani shows about all that is not open to the
sky: it lies between two middles in the same group, or less than the ring and ten blocks
beyond them. A room or a ramp has the same middle twice. -/
def Closed (spacing group place : Int) : Prop :=
  ∃ a b first last, a / 2 = group ∧ b / 2 = group ∧
    Middle spacing a first ∧ Middle spacing b last ∧
    min first last - 36 * spacing - 1200 ≤ place ∧ place ≤ max first last + 36 * spacing + 1200

/-- What a chasm opens deeper than a lid lies within the ring and 45 blocks of its middle. -/
def Chasm (spacing group place : Int) : Prop :=
  ∃ key middle, key / 2 = group ∧ Middle spacing key middle ∧
    middle - 36 * spacing - 5400 ≤ place ∧ place ≤ middle + 36 * spacing + 5400

private theorem inGroup {spacing key group middle : Int} (wide : 0 ≤ spacing)
    (own : key / 2 = group) (at_middle : Middle spacing key middle) :
    120 * (spacing * (2 * group)) + 55 * spacing - 1 ≤ middle ∧
      middle ≤ 120 * (spacing * (2 * group)) + 185 * spacing + 1 := by
  unfold Middle at at_middle
  have cases : key = 2 * group ∨ key = 2 * group + 1 := by omega
  have double : spacing * (2 * (2 * group)) = 2 * (spacing * (2 * group)) :=
    Int.mul_left_comm ..
  rcases cases with rfl | rfl
  · rw [Int.mul_add, double] at at_middle
    omega
  · rw [show 2 * (2 * group + 1) + 1 = 2 * (2 * group) + 3 by omega, Int.mul_add, double]
      at at_middle
    omega

private theorem next {spacing a b : Int} (wide : 0 ≤ spacing) (before : a < b) :
    spacing * (2 * a) + 2 * spacing ≤ spacing * (2 * b) := by
  have h := Int.mul_le_mul_of_nonneg_left (show 2 * a + 2 ≤ 2 * b by omega) wide
  rw [Int.mul_add] at h
  omega

private theorem closedReach {spacing group place : Int} (wide : 160 ≤ spacing)
    (h : Closed spacing group place) :
    120 * (spacing * (2 * group)) + 19 * spacing - 1201 ≤ place ∧
      place ≤ 120 * (spacing * (2 * group)) + 221 * spacing + 1201 := by
  obtain ⟨a, b, first, last, ha, hb, hfirst, hlast, low, high⟩ := h
  have h1 := inGroup (by omega) ha hfirst
  have h2 := inGroup (by omega) hb hlast
  omega

private theorem chasmReach {spacing group place : Int} (wide : 160 ≤ spacing)
    (h : Chasm spacing group place) :
    120 * (spacing * (2 * group)) + 19 * spacing - 5401 ≤ place ∧
      place ≤ 120 * (spacing * (2 * group)) + 221 * spacing + 5401 := by
  obtain ⟨key, middle, hkey, hmiddle, low, high⟩ := h
  have h1 := inGroup (by omega) hkey hmiddle
  omega

/-- At least 30 blocks lie between two groups, in every world that the settings allow. -/
theorem rockBetween {spacing one two p q : Int} (wide : 160 ≤ spacing) (before : one < two)
    (hp : Closed spacing one p) (hq : Closed spacing two q) : 30 * 120 ≤ q - p := by
  have h1 := closedReach wide hp
  have h2 := closedReach wide hq
  have h3 := next (spacing := spacing) (by omega) before
  omega

/-- With a spacing from 175, the depths of a chasm stay clear of other groups too. -/
theorem chasmsStayClear {spacing one two p q : Int} (wide : 175 ≤ spacing) (other : one ≠ two)
    (hp : Chasm spacing one p) (hq : Closed spacing two q) : p ≠ q := by
  have h1 := chasmReach (by omega) hp
  have h2 := closedReach (by omega) hq
  rcases Int.lt_or_gt_of_ne other with before | before
  · have h3 := next (spacing := spacing) (by omega) before
    omega
  · have h3 := next (spacing := spacing) (by omega) before
    omega

/-- Both kinds of places exist, so the theorems are not about nothing. -/
theorem placesExist : (∃ p, Closed 160 0 p) ∧ (∃ q, Closed 160 1 q) ∧ ∃ p, Chasm 175 0 p :=
  ⟨⟨9600, 0, 0, 9600, 9600, by decide, by decide, by unfold Middle; omega,
      by unfold Middle; omega, by omega, by omega⟩,
    ⟨48000, 2, 2, 48000, 48000, by decide, by decide, by unfold Middle; omega,
      by unfold Middle; omega, by omega, by omega⟩,
    ⟨10500, 0, 10500, by decide, by unfold Middle; omega, by omega, by omega⟩⟩

end Groups
