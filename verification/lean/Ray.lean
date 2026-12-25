import Std

/-!
The walk of `ray` in `collision.rs` from cell to cell.

A cell is named by how many cells the line went on along each axis since its start. `leave i k` is the
part of the line at which it leaves the k-th cell of axis i: the float `(edge - from) / by` that
`crossing` compares, as a whole number of units of 2^-1074. An axis that the line doesn't move along is
left after its end. `Line.order` and `Line.bounded` are what `timesGrow` and `roomIsEnough` say about
any rounding that keeps the order of numbers.
-/
namespace Ray

/-- The edges of the cells lie further and further away, so the parts of the line up to them grow. -/
theorem timesGrow {fl : Rat → Rat} (mono : ∀ x y, x ≤ y → fl x ≤ fl y) {near far length : Rat}
    (h : near ≤ far) (some' : 0 < length) : fl (fl near / length) ≤ fl (fl far / length) := by
  apply mono
  rw [Rat.div_def, Rat.div_def]
  exact Rat.mul_le_mul_of_nonneg_right (mono _ _ h) (Rat.le_of_lt (Rat.inv_pos.mpr some'))

/-- A line of up to `most` blocks is over before an edge that is one more block away. The game has 8 for
abilities and 64 for the hint of the hook, and 9 / 8 and 65 / 64 are floats. -/
theorem roomIsEnough {fl : Rat → Rat} (mono : ∀ x y, x ≤ y → fl x ≤ fl y) {far length most : Rat}
    (float : fl ((most + 1) / most) = (most + 1) / most)
    (some' : 0 < length) (short : length ≤ most) (h : most + 1 ≤ far) : 1 < fl (far / length) := by
  have pos : 0 < most := by grind
  have more : 1 < (most + 1) / most := by rw [Rat.lt_div_iff pos]; grind
  have : (most + 1) / most ≤ far / length := by
    have a := Rat.mul_le_mul_of_nonneg_left short (show 0 ≤ (most + 1) / most by grind)
    rw [Rat.div_mul_cancel (by grind)] at a
    refine Rat.not_lt.mp fun less => ?_
    rw [Rat.div_lt_iff some'] at less
    grind
  have := mono _ _ this
  grind

abbrev Cell := Fin 3 → Nat

structure Line where
  leave : Fin 3 → Nat → Int
  /-- The end of the line, which is 1.0. -/
  last : Int
  /-- How many cells an axis has room for: one more than the most blocks of a line. -/
  room : Nat
  start : ∀ i, 0 ≤ leave i 0
  length : 0 ≤ last
  order : ∀ i k, leave i k ≤ leave i (k + 1)
  bounded : ∀ i, last < leave i room

variable (l : Line)

/-- The part of the line at which it comes into the k-th cell of an axis. -/
def Line.enter (i : Fin 3) : Nat → Int
  | 0 => 0
  | k + 1 => l.leave i k

/-- `crossing`: the axis that is left first, and of equal ones the first of them. -/
def Line.crossing (c : Cell) : Fin 3 :=
  if l.leave 0 (c 0) ≤ l.leave 1 (c 1) ∧ l.leave 0 (c 0) ≤ l.leave 2 (c 2) then 0
  else if l.leave 1 (c 1) ≤ l.leave 2 (c 2) then 1 else 2

inductive Result
  | hit (cell : Cell) (at' : Int)
  | theEnd
  | stillGoing

/-- The loop of `ray`, with a number of turns after which this model gives up. -/
def Line.walk (l : Line) (solid : Cell → Bool) : Nat → Cell → Int → Result
  | 0, _, _ => .stillGoing
  | turns + 1, c, at' =>
    if solid c then .hit c at'
    else
      let axis := l.crossing c
      let next := l.leave axis (c axis)
      if next ≤ l.last then
        l.walk solid turns (fun i => if i = axis then c i + 1 else c i) next
      else .theEnd

/-- The line is in this cell at `t`, its sides included. -/
def Line.In (c : Cell) (t : Int) : Prop := ∀ i, l.enter i (c i) ≤ t ∧ t ≤ l.leave i (c i)

/-- The line goes through the inside of this cell at `t`. -/
def Line.Through (c : Cell) (t : Int) : Prop :=
  t ≤ l.last ∧ ∀ i, l.enter i (c i) < t ∧ t < l.leave i (c i)

theorem Line.grows (i : Fin 3) {j k : Nat} (h : j ≤ k) : l.leave i j ≤ l.leave i k := by
  induction h with
  | refl => omega
  | step _ ih => have := l.order i; exact Int.le_trans ih (this _)

/-- The inside of a cell and another cell are never passed at the same time. -/
theorem Line.oneCell {c d : Cell} {t : Int} (hc : l.In c t) (hd : l.Through d t) : c = d := by
  funext i
  have hc := hc i
  have hd := hd.2 i
  rcases Nat.lt_trichotomy (c i) (d i) with h | h | h
  · obtain ⟨k, hk⟩ : ∃ k, d i = k + 1 := ⟨d i - 1, by omega⟩
    have := l.grows i (show c i ≤ k by omega)
    rw [hk] at hd; simp only [Line.enter] at hd; omega
  · exact h
  · obtain ⟨k, hk⟩ : ∃ k, c i = k + 1 := ⟨c i - 1, by omega⟩
    have := l.grows i (show d i ≤ k by omega)
    rw [hk] at hc; simp only [Line.enter] at hc; omega

theorem Line.crossingIsFirst (c : Cell) (i : Fin 3) :
    l.leave (l.crossing c) (c (l.crossing c)) ≤ l.leave i (c i) := by
  unfold Line.crossing
  split
  · match i with | 0 => omega | 1 => omega | 2 => omega
  · split
    · match i with | 0 => omega | 1 => omega | 2 => omega
    · match i with | 0 => omega | 1 => omega | 2 => omega

/-- What a walk from a cell promises. -/
def Line.Right (solid : Cell → Bool) (since : Int) : Result → Prop
  | .hit c at' => solid c ∧ l.In c at' ∧ at' ≤ l.last ∧
      ∀ d t, l.Through d t → since ≤ t → solid d → at' ≤ t
  | .theEnd => ∀ d t, l.Through d t → since ≤ t → ¬ solid d
  | .stillGoing => False

theorem Line.walkIsRight (solid : Cell → Bool) : ∀ (turns : Nat) (c : Cell) (t : Int),
    l.In c t → t ≤ l.last → (∀ i, c i ≤ l.room) →
    (l.room - c 0) + (l.room - c 1) + (l.room - c 2) < turns →
    l.Right solid t (l.walk solid turns c t) := by
  intro turns
  induction turns with
  | zero => intro c t _ _ _ h; omega
  | succ turns ih =>
    intro c t hin ht hroom hturns
    unfold Line.walk
    split
    case isTrue block => exact ⟨block, hin, ht, fun d t' _ since _ => since⟩
    case isFalse free =>
    have first := l.crossingIsFirst c
    have here := hin (l.crossing c)
    -- Until it leaves this cell the line goes through no other.
    have quiet : ∀ d t', l.Through d t' → t ≤ t' → t' ≤ l.leave (l.crossing c) (c (l.crossing c)) →
        ¬ solid d := by
      intro d t' hd since until' block
      have same : c = d := l.oneCell (fun i => by have := hin i; have := first i; omega) hd
      exact free (same ▸ block)
    dsimp only
    split
    case isFalse over =>
      intro d t' hd since
      exact quiet d t' hd since (by have := hd.1; omega)
    case isTrue goes =>
    have left' : c (l.crossing c) < l.room := by
      rcases Nat.lt_or_ge (c (l.crossing c)) l.room with h | h
      · exact h
      · have := l.grows (l.crossing c) h; have := l.bounded (l.crossing c); omega
    have rest := ih (fun i => if i = l.crossing c then c i + 1 else c i)
      (l.leave (l.crossing c) (c (l.crossing c))) (by
        intro i
        by_cases h : i = l.crossing c
        · subst h; simp only [ite_true, Line.enter]
          exact ⟨by omega, l.order _ _⟩
        · simp only [h, ite_false]
          exact ⟨by have := hin i; omega, first i⟩) goes (by
        intro i
        by_cases h : i = l.crossing c
        · subst h; simp only [ite_true]; omega
        · simp only [h, ite_false]; exact hroom i) (by
        generalize l.crossing c = axis at *
        have := hroom 0; have := hroom 1; have := hroom 2
        match axis with
        | 0 => simp; omega
        | 1 => simp; omega
        | 2 => simp; omega)
    -- What the line goes through later, the rest of the walk finds.
    generalize l.walk solid turns _ _ = found at rest
    match found, rest with
    | .hit d at', ⟨block, hd, hl, before⟩ =>
      refine ⟨block, hd, hl, fun e t' he since solid' => ?_⟩
      rcases Int.le_total t' (l.leave (l.crossing c) (c (l.crossing c))) with h | h
      · exact absurd solid' (quiet e t' he since h)
      · exact before e t' he h solid'
    | .theEnd, none' =>
      intro e t' he since
      rcases Int.le_total t' (l.leave (l.crossing c) (c (l.crossing c))) with h | h
      · exact quiet e t' he since h
      · exact none' e t' he h

/-- **A ray ends after at most three times `room` steps. It ends at a block that the line is at, and
the line goes through the inside of no block before that. Without a hit it goes through none.** -/
theorem firstBlock (solid : Cell → Bool) :
    l.Right solid 0 (l.walk solid (3 * l.room + 1) (fun _ => 0) 0) :=
  l.walkIsRight solid _ _ 0 (fun i => ⟨Int.le_refl _, l.start i⟩) l.length (fun _ => Nat.zero_le _) (by omega)

/-- In `ray_with`, mark a partial cell solid precisely when clipping the line to its
box succeeds. Reporting the later box contact instead of the cell crossing cannot skip
the interior of another solid cell. As in `firstBlock`, exact grazes are excluded. -/
theorem firstBox (solid : Cell → Bool) {c : Cell} {entered contact : Int}
    (found : l.walk solid (3 * l.room + 1) (fun _ => 0) 0 = .hit c entered)
    (within : l.In c contact) :
    ∀ d t, d ≠ c → l.Through d t → 0 ≤ t → solid d → contact ≤ t := by
  have right := firstBlock l solid
  rw [found] at right
  obtain ⟨_, start, _, earliest⟩ := right
  intro d t other through nonneg block
  have before := earliest d t through nonneg block
  rcases Int.le_total contact t with done | later
  · exact done
  · have middle : l.In c t := fun i =>
      ⟨Int.le_trans (start i).1 before, Int.le_trans later (within i).2⟩
    exact absurd (l.oneCell middle through).symm other

/-- A line that leaves its first cell in the middle and ends in the second one. The block there is
found, so the theorem is about something. -/
def example' : Line where
  leave i k := if i = 0 then 2 * k + 1 else 9
  last := 2
  room := 1
  start i := by split <;> omega
  length := by omega
  order i k := by split <;> omega
  bounded i := by split <;> omega

theorem anExample : ∃ c, example'.walk (fun c => c 0 == 1) 4 (fun _ => 0) 0 = .hit c 1 :=
  ⟨_, rfl⟩

end Ray
