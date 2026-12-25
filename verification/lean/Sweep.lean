import Std

/-!
The sweep of `collision.rs` and `span.rs`, for any number of blocks.

Every finite `f64` is a whole number of units of 2^-1074, so lengths are integers here. Sums are
exact, and `fl` rounds them as the processor does. One step on the grid is `B` long (a block or a sixteenth) and `E` is `EPSILON`. Up to `W`
one rounding is off by at most `D`. For W = 2^20 blocks that is 2^-34 blocks, half of the distance
between two floats, and six times that is less than `EPSILON`.
-/
namespace Sweep
open Classical

structure Rounding (B E D W : Int) (fl : Int → Int) (isFloat : Int → Prop) : Prop where
  sizes : 0 < B ∧ 0 ≤ D ∧ 6 * D ≤ E
  near : ∀ x, -W ≤ x → x ≤ W → x - D ≤ fl x ∧ fl x ≤ x + D
  mono : ∀ x y, x ≤ y → fl x ≤ fl y
  rounded : ∀ x, isFloat (fl x)
  same : ∀ x, isFloat x → fl x = x
  zero : isFloat 0
  /-- Every grid edge is a float. -/
  whole : ∀ c, -W ≤ c * B → c * B ≤ W → isFloat (c * B)
  /-- Whether a body is in front of a block or behind it, the overlap asks in one way, and the limit
  and the search for cells in another. Kani checks on all floats up to `W` that both agree, in
  `both_ways_to_be_beside_a_block_agree` and `connecting_faces_agree_on_epsilon`. -/
  front : ∀ top c, isFloat top → -W ≤ top → top ≤ W → -W ≤ c * B → (c + 1) * B ≤ W →
    (top ≤ fl (c * B + E) ↔ fl (top - E) ≤ c * B)
  behind : ∀ low c, isFloat low → -W ≤ low → low ≤ W → -W ≤ c * B → (c + 1) * B ≤ W →
    (fl ((c + 1) * B - E) ≤ low ↔ (c + 1) * B ≤ fl (low + E))

/-- A contiguous run, including the first and last grid slots. On the sixteenth grid,
a whole block at n runs from 16*n to 16*n+15. An inset box uses a subinterval. -/
structure Interval where
  first : Int
  last : Int
  ordered : first ≤ last

theorem Interval.edges (c : Interval) {B : Int} (h : 0 < B) :
    c.first * B ≤ c.last * B ∧ (c.first + 1) * B ≤ (c.last + 1) * B ∧
    (c.last + 1) * B = c.last * B + B := by
  have := Int.mul_le_mul_of_nonneg_right c.ordered (Int.le_of_lt h)
  rw [Int.add_mul, Int.add_mul]
  omega

section
variable (B E : Int) (fl : Int → Int)

/-- What a body takes up along one axis, counted from its position. -/
structure Span where
  low : Int
  high : Int

/-- The two ways of not sharing space in `Span::overlaps`. -/
def InFront (s : Span) (p : Int) (c : Interval) : Prop := fl (p + s.high) ≤ fl (c.first * B + E)
def Behind (s : Span) (p : Int) (c : Interval) : Prop := fl ((c.last + 1) * B - E) ≤ fl (p + s.low)

/-- `Span::limit` -/
noncomputable def limit (s : Span) (p go : Int) (c : Interval) : Int :=
  if go > 0 ∧ c.first * B ≥ fl (fl (p + s.high) - E) ∧ c.first * B < fl (fl (p + s.high) + go) then
    max (fl (c.first * B - fl (p + s.high))) 0
  else if go < 0 ∧ (c.last + 1) * B ≤ fl (fl (p + s.low) + E) ∧
      (c.last + 1) * B > fl (fl (p + s.low) + go) then
    min (fl ((c.last + 1) * B - fl (p + s.low))) 0
  else go
end

/-- In the same direction and not further. -/
def Shorter (m x : Int) : Prop := (0 ≤ m ∧ m ≤ x) ∨ (x ≤ m ∧ m ≤ 0)

theorem Shorter.trans {a b c : Int} (h : Shorter a b) (k : Shorter b c) : Shorter a c := by
  unfold Shorter at *; omega

variable {B E D W : Int} {fl : Int → Int} {isFloat : Int → Prop}

theorem limitShorter (r : Rounding B E D W fl isFloat) (s : Span) {p go : Int} {c : Interval}
    (hgo : isFloat go) (lo : -W ≤ c.first * B) (hi : (c.last + 1) * B ≤ W) :
    Shorter (limit B E fl s p go c) go ∧ isFloat (limit B E fl s p go c) := by
  have ⟨hB, _, _⟩ := r.sizes
  have e := c.edges hB
  have w0 := r.same _ (r.whole c.first lo (by omega))
  have w1 := r.same _ (r.whole (c.last + 1) (by omega) hi)
  have g := r.same _ hgo
  have z := r.same _ r.zero
  unfold limit Shorter
  split
  case isTrue h =>
    -- Otherwise the end of the way would round to the side of the block at most.
    have : c.first * B < fl (p + s.high) + go := by
      have := r.mono (fl (p + s.high) + go) (c.first * B); omega
    have := r.mono (c.first * B - fl (p + s.high)) go (by omega)
    refine ⟨by omega, ?_⟩
    rcases Int.le_total (fl (c.first * B - fl (p + s.high))) 0 with k | k
    · rw [Int.max_eq_right k]; exact r.zero
    · rw [Int.max_eq_left k]; exact r.rounded _
  split
  case isTrue h =>
    have : fl (p + s.low) + go < (c.last + 1) * B := by
      have := r.mono ((c.last + 1) * B) (fl (p + s.low) + go); omega
    have := r.mono go ((c.last + 1) * B - fl (p + s.low)) (by omega)
    refine ⟨by omega, ?_⟩
    rcases Int.le_total (fl ((c.last + 1) * B - fl (p + s.low))) 0 with k | k
    · rw [Int.min_eq_left k]; exact r.rounded _
    · rw [Int.min_eq_right k]; exact r.zero
  · exact ⟨by omega, hgo⟩

/-- A body in front of a block stays there, however much other blocks shorten its way. `U` bounds
positions, `S` bounds sizes and ways, and no sum leaves the range of `Rounding.near`. -/
theorem staysInFront (r : Rounding B E D W fl isFloat) {U S : Int} (hU : U + 5 * S + 4 * E ≤ W)
    {s : Span} {p go m : Int} {c : Interval} (hp : isFloat p) (hgo : isFloat go)
    (up : -U ≤ p ∧ p ≤ U) (uh : -S ≤ s.high ∧ s.high ≤ S) (ug : -S ≤ go ∧ go ≤ S)
    (uc : -(U + 3 * S) ≤ c.first * B ∧ (c.last + 1) * B ≤ U + 3 * S)
    (h : InFront B E fl s p c) (hm : Shorter m (limit B E fl s p go c)) :
    InFront B E fl s (fl (p + m)) c := by
  have ⟨hB, hD, hE⟩ := r.sizes
  have e := c.edges hB
  have short := (limitShorter r s (p := p) (c := c) hgo (by omega) (by omega : (c.last + 1) * B ≤ W)).1
  have far := hm.trans short
  have pp := r.same _ hp
  unfold InFront at *
  have H := r.near (p + s.high) (by omega) (by omega)
  have C := r.near (c.first * B + E) (by omega) (by omega)
  by_cases back : m ≤ 0
  · -- Not moving forward can only add room.
    have := r.mono (p + m) p (by omega)
    have := r.mono (fl (p + m) + s.high) (p + s.high) (by omega)
    omega
  have seen := (r.front _ c.first (r.rounded (p + s.high)) (by omega) (by omega) (by omega) (by omega)).mp h
  have := r.near (p + m) (by unfold Shorter at far; omega) (by unfold Shorter at far; omega)
  have := r.near (fl (p + m) + s.high)
    (by unfold Shorter at far; omega) (by unfold Shorter at far; omega)
  unfold limit at hm
  unfold Shorter at hm far
  split at hm
  · have := r.near (fl (p + s.high) - E) (by omega) (by omega)
    have := r.near (fl (p + s.high) + go) (by omega) (by omega)
    have := r.near (c.first * B - fl (p + s.high)) (by omega) (by omega)
    omega
  · have := r.near (fl (p + s.high) + go) (by omega) (by omega)
    split at hm <;> omega

theorem staysBehind (r : Rounding B E D W fl isFloat) {U S : Int} (hU : U + 5 * S + 4 * E ≤ W)
    {s : Span} {p go m : Int} {c : Interval} (hp : isFloat p) (hgo : isFloat go)
    (up : -U ≤ p ∧ p ≤ U) (ul : -S ≤ s.low ∧ s.low ≤ S) (ug : -S ≤ go ∧ go ≤ S)
    (uc : -(U + 3 * S) ≤ c.first * B ∧ (c.last + 1) * B ≤ U + 3 * S)
    (h : Behind B E fl s p c) (hm : Shorter m (limit B E fl s p go c)) :
    Behind B E fl s (fl (p + m)) c := by
  have ⟨hB, hD, hE⟩ := r.sizes
  have e := c.edges hB
  have short := (limitShorter r s (p := p) (c := c) hgo (by omega) (by omega : (c.last + 1) * B ≤ W)).1
  have far := hm.trans short
  have pp := r.same _ hp
  unfold Behind at *
  have L := r.near (p + s.low) (by omega) (by omega)
  have C := r.near ((c.last + 1) * B - E) (by omega) (by omega)
  by_cases ahead : 0 ≤ m
  · have := r.mono p (p + m) (by omega)
    have := r.mono (p + s.low) (fl (p + m) + s.low) (by omega)
    omega
  have seen := (r.behind _ c.last (r.rounded (p + s.low)) (by omega) (by omega) (by omega) (by omega)).mp h
  have := r.near (p + m) (by unfold Shorter at far; omega) (by unfold Shorter at far; omega)
  have := r.near (fl (p + m) + s.low)
    (by unfold Shorter at far; omega) (by unfold Shorter at far; omega)
  unfold limit at hm
  unfold Shorter at hm far
  split at hm
  · omega
  · split at hm
    · have := r.near (fl (p + s.low) + E) (by omega) (by omega)
      have := r.near (fl (p + s.low) + go) (by omega) (by omega)
      have := r.near ((c.last + 1) * B - fl (p + s.low)) (by omega) (by omega)
      omega
    · have := r.near (fl (p + s.low) + go) (by omega) (by omega)
      omega

/-- How far all blocks together let a body go: the `fold` in `sweep`. -/
noncomputable def allowed (B E : Int) (fl : Int → Int) (s : Span) (p : Int) (go : Int)
    (cells : List Interval) : Int :=
  cells.foldl (fun go c => limit B E fl s p go c) go

theorem Shorter.bounds {m x U : Int} (h : Shorter m x) (u : -U ≤ x ∧ x ≤ U) : -U ≤ m ∧ m ≤ U := by
  unfold Shorter at h; omega

/-- Each block had its say, and the ones after it only shortened the way. -/
theorem allowedByAll (r : Rounding B E D W fl isFloat) (s : Span) {p S K : Int} (hK : K ≤ W) :
    ∀ (cells : List Interval) (go : Int), isFloat go → (-S ≤ go ∧ go ≤ S) →
      (∀ c ∈ cells, -K ≤ c.first * B ∧ (c.last + 1) * B ≤ K) →
      Shorter (allowed B E fl s p go cells) go ∧
      ∀ c ∈ cells, ∃ go', isFloat go' ∧ (-S ≤ go' ∧ go' ≤ S) ∧
        Shorter (allowed B E fl s p go cells) (limit B E fl s p go' c) := by
  intro cells
  induction cells with
  | nil => intro go _ _ _; exact ⟨by unfold allowed Shorter; simp; omega, by simp⟩
  | cons c rest ih =>
    intro go hgo ug uc
    have ucc := uc c (by simp)
    have one := limitShorter r s (p := p) (c := c) hgo (by omega) (by omega : (c.last + 1) * B ≤ W)
    have next := ih (limit B E fl s p go c) one.2 (one.1.bounds ug)
      (fun d hd => uc d (by simp [hd]))
    refine ⟨next.1.trans one.1, fun d hd => ?_⟩
    rcases List.mem_cons.mp hd with rfl | hd
    · exact ⟨go, hgo, ug, next.1⟩
    · exact next.2 d hd

/-- `Span::cells`: a cell that a body shares space with anywhere on its way is not before the first one
nor after the last one. A whole number is up to a floor exactly when it is up to the number itself. -/
theorem everyCellIsLookedAt (r : Rounding B E D W fl isFloat) {U S : Int}
    (hU : U + 5 * S + 4 * E ≤ W) {s : Span} {p least most : Int} {c : Interval}
    (ul : -S ≤ s.low ∧ s.low ≤ S) (uh : -S ≤ s.high ∧ s.high ≤ S)
    (uc : -(U + 3 * S) ≤ c.first * B ∧ (c.last + 1) * B ≤ U + 3 * S)
    (up : -U ≤ least ∧ most ≤ U) (h : least ≤ p ∧ p ≤ most)
    (front : ¬ InFront B E fl s p c) (behind : ¬ Behind B E fl s p c) :
    ¬ (c.last + 1) * B ≤ fl (fl (least + s.low) + E) ∧ ¬ fl (fl (most + s.high) - E) < c.first * B := by
  have ⟨hB, hD, hE⟩ := r.sizes
  have e := c.edges hB
  have L := r.near (least + s.low) (by omega) (by omega)
  have H := r.near (most + s.high) (by omega) (by omega)
  constructor
  · intro before
    have := (r.behind (fl (least + s.low)) c.last (r.rounded _) (by omega) (by omega) (by omega) (by omega)).mpr before
    have := r.mono (least + s.low) (p + s.low) (by omega)
    unfold Behind at behind; omega
  · intro after
    have := (r.front (fl (most + s.high)) c.first (r.rounded _) (by omega) (by omega) (by omega) (by omega)).mpr (by omega)
    have := r.mono (p + s.high) (most + s.high) (by omega)
    unfold InFront at front; omega

/-- Collision gathers whole cells even when the narrow phase sees only an inset box.
If any part of that box overlaps, the containing cell passes both search bounds. -/
theorem containingCell (r : Rounding B E D W fl isFloat) {U S : Int}
    (hU : U + 5 * S + 4 * E ≤ W) {s : Span} {p least most n : Int} {c : Interval}
    (ul : -S ≤ s.low ∧ s.low ≤ S) (uh : -S ≤ s.high ∧ s.high ≤ S)
    (uc : -(U + 3 * S) ≤ c.first * B ∧ (c.last + 1) * B ≤ U + 3 * S)
    (up : -U ≤ least ∧ most ≤ U) (h : least ≤ p ∧ p ≤ most)
    (inside : n * 16 ≤ c.first ∧ c.last + 1 ≤ (n + 1) * 16)
    (front : ¬ InFront B E fl s p c) (behind : ¬ Behind B E fl s p c) :
    ¬ (n + 1) * (16 * B) ≤ fl (fl (least + s.low) + E) ∧
    ¬ fl (fl (most + s.high) - E) < n * (16 * B) := by
  have hB := Int.le_of_lt r.sizes.1
  have := Int.mul_le_mul_of_nonneg_right inside.1 hB
  have := Int.mul_le_mul_of_nonneg_right inside.2 hB
  have := everyCellIsLookedAt r hU ul uh uc up h front behind
  rw [← Int.mul_assoc, ← Int.mul_assoc]
  omega

/-- A way that was shortened ends with the body against a block: `Span::touches`. -/
theorem stoppedByABlock (r : Rounding B E D W fl isFloat) {U S : Int} (hU : U + 5 * S + 4 * E ≤ W)
    {s : Span} {p go : Int} {c : Interval} (hp : isFloat p) (hgo : isFloat go)
    (up : -U ≤ p ∧ p ≤ U) (ul : -S ≤ s.low ∧ s.low ≤ S) (uh : -S ≤ s.high ∧ s.high ≤ S)
    (ug : -S ≤ go ∧ go ≤ S) (uc : -(U + 3 * S) ≤ c.first * B ∧ (c.last + 1) * B ≤ U + 3 * S)
    (short : limit B E fl s p go c ≠ go) :
    let there := fl (p + limit B E fl s p go c)
    (go > 0 → (fl (c.first * B - fl (there + s.high))).natAbs ≤ 2 * E) ∧
    (go < 0 → (fl (fl (there + s.low) - (c.last + 1) * B)).natAbs ≤ 2 * E) := by
  have ⟨hB, hD, hE⟩ := r.sizes
  have e := c.edges hB
  have pp := r.same _ hp
  have way := (limitShorter r s (p := p) (c := c) hgo (by omega) (by omega : (c.last + 1) * B ≤ W)).1
  have T := r.near (p + limit B E fl s p go c)
    (by unfold Shorter at way; omega) (by unfold Shorter at way; omega)
  have H := r.near (p + s.high) (by omega) (by omega)
  have L := r.near (p + s.low) (by omega) (by omega)
  have H' := r.near (fl (p + limit B E fl s p go c) + s.high)
    (by unfold Shorter at way; omega) (by unfold Shorter at way; omega)
  have L' := r.near (fl (p + limit B E fl s p go c) + s.low)
    (by unfold Shorter at way; omega) (by unfold Shorter at way; omega)
  dsimp only
  constructor
  · intro ahead
    unfold limit at short
    split at short
    case isFalse h => split at short <;> omega
    case isTrue h =>
      have l : limit B E fl s p go c = max (fl (c.first * B - fl (p + s.high))) 0 := by
        unfold limit; rw [ite_eq_left h]
      have := r.near (fl (p + s.high) - E) (by omega) (by omega)
      have := r.near (fl (p + s.high) + go) (by omega) (by omega)
      have := r.near (c.first * B - fl (p + s.high)) (by omega) (by omega)
      have := r.near (c.first * B - fl (fl (p + limit B E fl s p go c) + s.high)) (by omega) (by omega)
      omega
  · intro back
    unfold limit at short
    split at short
    case isTrue h => omega
    case isFalse no =>
    split at short
    case isFalse h => omega
    case isTrue h =>
      have l : limit B E fl s p go c = min (fl ((c.last + 1) * B - fl (p + s.low))) 0 := by
        unfold limit; rw [ite_eq_right no, ite_eq_left h]
      have := r.near (fl (p + s.low) + E) (by omega) (by omega)
      have := r.near (fl (p + s.low) + go) (by omega) (by omega)
      have := r.near ((c.last + 1) * B - fl (p + s.low)) (by omega) (by omega)
      have := r.near (fl (fl (p + limit B E fl s p go c) + s.low) - (c.last + 1) * B) (by omega) (by omega)
      omega

/-- With any number of blocks, one of them decided the way. -/
theorem oneBlockDecides (s : Span) (p : Int) : ∀ (cells : List Interval) (go : Int),
    allowed B E fl s p go cells = go ∨ ∃ c ∈ cells, ∃ go',
      allowed B E fl s p go cells = limit B E fl s p go' c ∧ limit B E fl s p go' c ≠ go' := by
  intro cells
  induction cells with
  | nil => intro go; exact .inl rfl
  | cons c rest ih =>
    intro go
    rcases ih (limit B E fl s p go c) with same | ⟨d, hd, go', h⟩
    · by_cases k : limit B E fl s p go c = go
      · exact .inl (same.trans k)
      · exact .inr ⟨c, by simp, go, same, k⟩
    · exact .inr ⟨d, by simp [hd], go', h⟩

/-! The three axes. -/

abbrev Place := Fin 3 → Int
abbrev Box := Fin 3 → Interval

section
variable (B E : Int) (fl : Int → Int) (body : Fin 3 → Span)

/-- The body and a cell don't share space along one axis. -/
def Apart (p : Place) (c : Box) (i : Fin 3) : Prop :=
  InFront B E fl (body i) (p i) (c i) ∨ Behind B E fl (body i) (p i) (c i)

/-- The body is not inside of a block in this cell. -/
def Outside (p : Place) (c : Box) : Prop := ∃ i, Apart B E fl body p c i

def Beside (p : Place) (c : Box) (axis : Fin 3) : Prop := ∀ i, i ≠ axis → ¬ Apart B E fl body p c i

/-- One turn of the loop over the axes. -/
noncomputable def slide (reach : Place) (cells : List Box) (p : Place) (axis : Fin 3) : Place :=
  let blocks := (cells.filter fun c => decide (Beside B E fl body p c axis)).map (· axis)
  fun i => if i = axis then fl (p i + allowed B E fl (body i) (p i) (reach i) blocks) else p i

noncomputable def sweep (reach : Place) (cells : List Box) (p : Place) : Place :=
  [(0 : Fin 3), 2, 1].foldl (slide B E fl body reach cells) p
end

/-- What the checks at the start of the sweep give, and `within_world` for the way. -/
structure Ready (B E W U S : Int) (fl : Int → Int) (isFloat : Int → Prop) (body : Fin 3 → Span) (reach : Place)
    (cells : List Box) (start : Place) : Prop where
  room : 0 ≤ S ∧ U + 5 * S + 4 * E ≤ W
  sizes : ∀ i, (-S ≤ (body i).low ∧ (body i).low ≤ S) ∧ (-S ≤ (body i).high ∧ (body i).high ≤ S)
  way : ∀ i, isFloat (reach i) ∧ -S ≤ reach i ∧ reach i ≤ S
  begin' : ∀ i, isFloat (start i) ∧ -U ≤ start i ∧ start i ≤ U
  /-- `a_way_ends_inside_the_world` in Kani. -/
  arrive : ∀ i, -U ≤ fl (start i + reach i) ∧ fl (start i + reach i) ≤ U
  near : ∀ c ∈ cells, ∀ i, -(U + 3 * S) ≤ (c i).first * B ∧ ((c i).last + 1) * B ≤ U + 3 * S

variable {U S : Int} {body : Fin 3 → Span} {reach start : Place} {cells : List Box}

/-- On the axis it moves along, a body that starts beside a block stays on the same side of it. -/
theorem neverPasses (r : Rounding B E D W fl isFloat)
    (g : Ready B E W U S fl isFloat body reach cells start) {p : Place} {axis : Fin 3}
    (hp : isFloat (p axis) ∧ -U ≤ p axis ∧ p axis ≤ U)
    {c : Box} (hc : c ∈ cells) (hb : Beside B E fl body p c axis) :
    let next := slide B E fl body reach cells p axis
    (InFront B E fl (body axis) (p axis) (c axis) →
      InFront B E fl (body axis) (next axis) (c axis)) ∧
    (Behind B E fl (body axis) (p axis) (c axis) →
      Behind B E fl (body axis) (next axis) (c axis)) := by
  have ⟨hB, hD, hE⟩ := r.sizes
  have room := g.room
  have mem : c axis ∈ (cells.filter fun c => decide (Beside B E fl body p c axis)).map (· axis) :=
    List.mem_map.mpr ⟨c, List.mem_filter.mpr ⟨hc, by simpa using hb⟩, rfl⟩
  have all := allowedByAll r (body axis) (p := p axis) (S := S) (K := U + 3 * S) (by omega)
    ((cells.filter fun c => decide (Beside B E fl body p c axis)).map (· axis))
    (reach axis) (g.way axis).1 (g.way axis).2 (by
      intro d hd
      obtain ⟨c', hc', rfl⟩ := List.mem_map.mp hd
      exact g.near c' (List.mem_filter.mp hc').1 axis)
  obtain ⟨go, hgo, ug, short⟩ := all.2 _ mem
  have size := g.sizes axis
  simp only [slide, ite_true]
  exact ⟨fun h => staysInFront r room.2 hp.1 hgo hp.2 size.2 ug (g.near c hc axis) h short,
    fun h => staysBehind r room.2 hp.1 hgo hp.2 size.1 ug (g.near c hc axis) h short⟩

theorem slideStaysOutside (r : Rounding B E D W fl isFloat)
    (g : Ready B E W U S fl isFloat body reach cells start) {p : Place} {axis : Fin 3}
    (hp : isFloat (p axis) ∧ -U ≤ p axis ∧ p axis ≤ U)
    (free : ∀ c ∈ cells, Outside B E fl body p c) :
    ∀ c ∈ cells, Outside B E fl body (slide B E fl body reach cells p axis) c := by
  intro c hc
  by_cases hb : Beside B E fl body p c axis
  · obtain ⟨i, hi⟩ := free c hc
    have : i = axis := Classical.byContradiction fun ne => hb i ne hi
    subst this
    have side := neverPasses r g hp hc hb
    exact ⟨i, hi.imp side.1 side.2⟩
  · unfold Beside at hb
    simp only [Classical.not_forall, Classical.not_not] at hb
    obtain ⟨i, ne, hi⟩ := hb
    exact ⟨i, by simpa [Apart, slide, ne] using hi⟩

/-- The way on an axis that has had no turn yet is still inside the world. -/
theorem slideStaysInWorld (r : Rounding B E D W fl isFloat)
    (g : Ready B E W U S fl isFloat body reach cells start) {p : Place} (axis : Fin 3)
    (hp : p axis = start axis) :
    let next := slide B E fl body reach cells p axis
    isFloat (next axis) ∧ -U ≤ next axis ∧ next axis ≤ U := by
  have room := g.room
  have ⟨hB, hD, hE⟩ := r.sizes
  have way := (allowedByAll r (body axis) (p := p axis) (S := S) (K := U + 3 * S) (by omega)
    ((cells.filter fun c => decide (Beside B E fl body p c axis)).map (· axis))
    (reach axis) (g.way axis).1 (g.way axis).2 (by
      intro d hd
      obtain ⟨c', hc', rfl⟩ := List.mem_map.mp hd
      exact g.near c' (List.mem_filter.mp hc').1 axis)).1
  have s := g.begin' axis
  have a := g.arrive axis
  simp only [slide, ite_true]
  have low : -U ≤ fl (start axis) := by rw [r.same _ s.1]; exact s.2.1
  have high : fl (start axis) ≤ U := by rw [r.same _ s.1]; exact s.2.2
  refine ⟨r.rounded _, ?_⟩
  unfold Shorter at way
  rcases way with way | way
  · exact ⟨Int.le_trans low (r.mono _ _ (by omega)), Int.le_trans (r.mono _ _ (by omega)) a.2⟩
  · exact ⟨Int.le_trans a.1 (r.mono _ _ (by omega)), Int.le_trans (r.mono _ _ (by omega)) high⟩

/-- **A body that starts outside of all blocks ends outside of all blocks, and inside the world.** -/
theorem sweepStaysOutside (r : Rounding B E D W fl isFloat)
    (g : Ready B E W U S fl isFloat body reach cells start)
    (free : ∀ c ∈ cells, Outside B E fl body start c) :
    let there := sweep B E fl body reach cells start
    (∀ c ∈ cells, Outside B E fl body there c) ∧ ∀ i, -U ≤ there i ∧ there i ≤ U := by
  let p1 := slide B E fl body reach cells start 0
  let p2 := slide B E fl body reach cells p1 2
  have f1 : ∀ c ∈ cells, Outside B E fl body p1 c := slideStaysOutside r g (g.begin' 0) free
  have e2 : p1 2 = start 2 := by simp [p1, slide]
  have f2 : ∀ c ∈ cells, Outside B E fl body p2 c :=
    slideStaysOutside r g (by rw [e2]; exact g.begin' 2) f1
  have e1 : p2 1 = start 1 := by simp [p2, p1, slide]
  refine ⟨slideStaysOutside r g (p := p2) (by rw [e1]; exact g.begin' 1) f2, ?_⟩
  have w0 := slideStaysInWorld r g (p := start) 0 rfl
  have w2 := slideStaysInWorld r g 2 e2
  have w1 := slideStaysInWorld r g 1 e1
  intro i
  match i with
  | 0 => exact w0.2
  | 1 => exact w1.2
  | 2 => exact w2.2

/-- The constants of the game fulfill `sizes` and `room`: the world ends 1,000,000
blocks out, no body or way is longer than 8, `EPSILON` is the float that 1e-9 stands for, and below
2^20 blocks a rounding is off by at most 2^-34. One is 2^-82 blocks here. Smaller units multiply all
sides alike. -/
theorem numbersFit :
    let B : Int := 2 ^ 82
    let E : Int := 4835703278458517
    let D : Int := 2 ^ 48
    (0 < B ∧ B = 16 * (2 ^ 78) ∧ 0 ≤ D ∧ 6 * D ≤ E) ∧ 0 ≤ 8 * B ∧ 1000000 * B + 5 * (8 * B) + 4 * E ≤ 2 ^ 20 * B := by
  decide

/-- The assumptions about rounding contradict nothing. -/
theorem roundingExists : Rounding 8 1 0 100 id fun _ => True := by
  constructor <;> simp <;> omega

end Sweep
