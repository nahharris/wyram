import Ray

/-!
Which chunks a straight line from the eye may reach, as `passages.rs` and `sight.rs` in the client
find them.

`Rooms` says what the search through one chunk does, and `Search` what the search from chunk to
chunk does. The Kani harnesses in `verification/kani/passages.rs` and `sight.rs` check their fields
on the real code, one step at a time. Here the steps are joined along a line of any length.
-/
namespace Sight

/-- The place of a block, or of a chunk. -/
abbrev Place := Fin 3 → Int

/-- A side of a block or chunk. -/
structure Side where
  axis : Fin 3
  up : Bool

/-- The same side seen from beyond, like `opposite`. -/
def Side.other (s : Side) : Side := ⟨s.axis, !s.up⟩

/-- One step along an axis. -/
def step (up : Bool) (v : Int) : Int := if up then v + 1 else v - 1

/-- The place beyond a side. -/
def next (p : Place) (s : Side) : Place := fun i => if i = s.axis then step s.up (p i) else p i

def chunk (p : Place) : Place := fun i => p i / 16

/-- The block lies at this side of its chunk. -/
def Touches (p : Place) (s : Side) : Prop := p s.axis % 16 = if s.up then 15 else 0

theorem next_same (p : Place) (s : Side) : next p s s.axis = step s.up (p s.axis) := by
  simp [next]

theorem next_else (p : Place) (s : Side) {i : Fin 3} (h : i ≠ s.axis) : next p s i = p i := by
  simp [next, h]

/-- A step from block to block stays in the chunk, or goes from its side to the next chunk. -/
theorem across (p : Place) (s : Side) :
    chunk (next p s) = chunk p ∨
      (Touches p s ∧ Touches (next p s) s.other ∧ chunk (next p s) = next (chunk p) s) := by
  by_cases h : p s.axis % 16 = if s.up then 15 else 0
  · refine .inr ⟨h, ?_, ?_⟩
    · show next p s s.axis % 16 = _
      rw [next_same]
      cases up : s.up <;> simp [up, step, Side.other] at h ⊢ <;> omega
    · funext i
      by_cases same : i = s.axis
      · subst same
        rw [next_same]
        show next p s s.axis / 16 = step s.up (p s.axis / 16)
        rw [next_same]
        cases up : s.up <;> simp [up, step] at h ⊢ <;> omega
      · rw [next_else _ _ same]
        show next p s i / 16 = p i / 16
        rw [next_else _ _ same]
  · refine .inl (funext fun i => ?_)
    show next p s i / 16 = p i / 16
    by_cases same : i = s.axis
    · subst same
      rw [next_same]
      cases up : s.up <;> simp [up, step] at h ⊢ <;> omega
    · rw [next_else _ _ same]

theorem next_back (p : Place) (s : Side) : next (next p s) s.other = p := by
  funext i
  by_cases same : i = s.axis
  · subst same
    show next (next p s) s.other s.other.axis = _
    rw [next_same]
    show step (!s.up) (next p s s.axis) = _
    rw [next_same]
    cases s.up <;> simp [step]
  · rw [next_else _ _ (show i ≠ s.other.axis from same), next_else _ _ same]

/-- From one block to another through blocks of one chunk that hide nothing. -/
inductive Way (hides : Place → Bool) : Place → Place → Prop
  | here {a} : hides a = false → Way hides a a
  | on {a b} (s : Side) : Way hides a b → chunk (next b s) = chunk b → hides (next b s) = false →
      Way hides a (next b s)

theorem Way.oneChunk {hides : Place → Bool} {a b : Place} (way : Way hides a b) :
    chunk b = chunk a := by
  induction way with
  | here _ => rfl
  | on s _ same _ ih => rw [same, ih]

theorem Way.ends {hides : Place → Bool} {a b : Place} (way : Way hides a b) :
    hides a = false ∧ hides b = false := by
  induction way with
  | here free => exact ⟨free, free⟩
  | on s _ _ free ih => exact ⟨ih.1, free⟩

/-- `Rooms`: open blocks are taken from a chunk, one room after the other. `left k` are those that
belong to none of the first `k` rooms. -/
structure Rooms (hides : Place → Bool) (home : Place) (passes : Side → Side → Prop) where
  left : Nat → Place → Prop
  all : ∀ a, chunk a = home → hides a = false → left 0 a
  fewer : ∀ k a, left (k + 1) a → left k a
  /-- Of two open blocks side by side a room takes both or none. -/
  whole : ∀ k a s, chunk a = home → chunk (next a s) = home → left k a → left k (next a s) →
    (left (k + 1) a ↔ left (k + 1) (next a s))
  joined : ∀ k a b s t, chunk a = home → chunk b = home → left k a → ¬ left (k + 1) a →
    left k b → ¬ left (k + 1) b → Touches a s → Touches b t → passes s t
  /-- Every open block at a side was taken, or all sides are connected anyway. -/
  done : (∃ k, ∀ a s, chunk a = home → Touches a s → ¬ left k a) ∨ ∀ s t, passes s t

/-- Blocks with a way between them are in the same room. -/
theorem Rooms.together {hides : Place → Bool} {home : Place} {passes : Side → Side → Prop}
    (r : Rooms hides home passes) {a b : Place} (way : Way hides a b) (inside : chunk a = home)
    (k : Nat) : r.left k a ↔ r.left k b := by
  induction way with
  | here _ => exact Iff.rfl
  | @on b s way same free ih =>
    refine ih.trans ?_
    have at' : chunk b = home := way.oneChunk.trans inside
    have beside : chunk (next b s) = home := same.trans at'
    clear ih
    induction k with
    | zero => exact ⟨fun _ => r.all _ beside free, fun _ => r.all _ at' way.ends.2⟩
    | succ k ih =>
      exact ⟨fun h => (r.whole k b s at' beside (r.fewer _ _ h) (ih.mp (r.fewer _ _ h))).mp h,
        fun h => (r.whole k b s at' beside (ih.mpr (r.fewer _ _ h)) (r.fewer _ _ h)).mpr h⟩

/-- **If there is a way through a chunk, its sides are connected.** -/
theorem Rooms.found {hides : Place → Bool} {home : Place} {passes : Side → Side → Prop}
    (r : Rooms hides home passes) {a b : Place} {s t : Side} (way : Way hides a b)
    (inside : chunk a = home) (comes : Touches a s) (goes : Touches b t) : passes s t := by
  rcases r.done with ⟨k, none'⟩ | all
  · have taken : ∀ k, ¬ r.left k a → ∃ j, r.left j a ∧ ¬ r.left (j + 1) a := by
      intro k
      induction k with
      | zero => exact fun h => absurd (r.all a inside way.ends.1) h
      | succ k ih =>
        intro h
        by_cases before : r.left k a
        · exact ⟨k, before, h⟩
        · exact ih before
    obtain ⟨j, before, after⟩ := taken k (none' a s inside comes)
    exact r.joined j a b s t inside (way.oneChunk.trans inside) before after
      ((r.together way inside j).mp before)
      (fun h => after ((r.together way inside (j + 1)).mpr h)) comes goes
  · exact all s t

/-- The side faces the chunk of the eye, so lines come in through it. -/
def Faces (eye c : Place) (s : Side) : Prop :=
  if s.up then c s.axis < eye s.axis else eye s.axis < c s.axis

/-- A line from the eye may leave through the side, because it never turns back. -/
def Onward (eye c : Place) (s : Side) : Prop :=
  if s.up then eye s.axis ≤ c s.axis else c s.axis ≤ eye s.axis

/-- `Cube::search`. A chunk that nobody knows lets everything through. An old search may find more
than these rules ask for. -/
structure Search (hides : Place → Bool) (eye : Place) where
  passes : Place → Side → Side → Prop
  rooms : ∀ c, Rooms hides c (passes c)
  leaves : Place → Side → Prop
  reached : Place → Prop
  starts : reached (chunk eye)
  begins : ∀ s t, passes (chunk eye) s t → leaves (chunk eye) t
  enters : ∀ c s, Faces (chunk eye) c s → leaves (next c s) s.other →
    reached c ∧ ∀ t, passes c s t → Onward (chunk eye) c t → leaves c t

/-- The blocks that a line comes to before it is stopped, and the one that stops it. Along each axis
it goes on in one direction. -/
inductive Seen (hides : Place → Bool) (along : Fin 3 → Bool) (eye : Place) : Place → Prop
  | eye : Seen hides along eye eye
  | on {b} (i : Fin 3) : Seen hides along eye b → hides b = false →
      Seen hides along eye (next b ⟨i, along i⟩)

variable {hides : Place → Bool} {along : Fin 3 → Bool} {eye : Place}

theorem Seen.ahead {b : Place} (seen : Seen hides along eye b) (i : Fin 3) :
    if along i then eye i ≤ b i else b i ≤ eye i := by
  induction seen with
  | eye => split <;> exact Int.le_refl _
  | @on b j _ _ ih =>
    by_cases same : i = j
    · subst same
      rw [show next b ⟨i, along i⟩ i = step (along i) (b i) from next_same b ⟨i, along i⟩]
      cases up : along i <;> simp [up, step] at ih ⊢ <;> omega
    · rw [next_else b ⟨j, along j⟩ same]
      exact ih

/-- How a line came into the chunk of a block. -/
def Search.Entry (w : Search hides eye) (b : Place) : Prop :=
  chunk b = chunk eye ∨ ∃ s a, Faces (chunk eye) (chunk b) s ∧ w.leaves (next (chunk b) s) s.other ∧
    Touches a s ∧ chunk a = chunk b ∧ (hides b = false → Way hides a b)

theorem Search.follows (w : Search hides eye) {b : Place} (seen : Seen hides along eye b) :
    w.reached (chunk b) ∧ w.Entry b := by
  induction seen with
  | eye => exact ⟨w.starts, .inl rfl⟩
  | @on b i seen free ih =>
    obtain ⟨reached, entry⟩ := ih
    have ahead := seen.ahead i
    generalize side : (⟨i, along i⟩ : Side) = t
    have axis : t.axis = i := by rw [← side]
    have up : t.up = along i := by rw [← side]
    rcases across b t with same | ⟨out, into, over⟩
    · refine ⟨same ▸ reached, ?_⟩
      unfold Search.Entry
      rw [same]
      rcases entry with home | ⟨s, a, faces, leaves, touches, within, way⟩
      · exact .inl home
      · exact .inr ⟨s, a, faces, leaves, touches, within, fun clear => .on t (way free) same clear⟩
    · have leaves : w.leaves (chunk b) t := by
        rcases entry with home | ⟨s, a, faces, leaves, touches, within, way⟩
        · have through := (w.rooms (chunk b)).found (.here free) rfl out out
          rw [home] at through ⊢
          exact w.begins t t through
        · refine (w.enters _ s faces leaves).2 t ((w.rooms _).found (way free) within touches out) ?_
          unfold Onward
          rw [axis, up]
          show if along i then eye i / 16 ≤ b i / 16 else b i / 16 ≤ eye i / 16
          cases h : along i <;> simp [h] at ahead ⊢ <;> omega
      have faces : Faces (chunk eye) (chunk (next b t)) t.other := by
        rw [over]
        show if !t.up then next (chunk b) t t.axis < chunk eye t.axis
          else chunk eye t.axis < next (chunk b) t t.axis
        rw [next_same, axis, up]
        show if !along i then step (along i) (b i / 16) < eye i / 16
          else eye i / 16 < step (along i) (b i / 16)
        cases h : along i <;> simp [h, step] at ahead ⊢ <;> omega
      have back : w.leaves (next (chunk (next b t)) t.other) t.other.other := by
        rw [over, next_back]
        have twice : t.other.other = t := by cases t; simp [Side.other]
        rw [twice]
        exact leaves
      exact ⟨(w.enters _ _ faces back).1, .inr ⟨_, _, faces, back, into, rfl, .here⟩⟩

/-- **If all blocks before a face hide nothing, the chunk of the face is drawn.** -/
theorem Search.finds (w : Search hides eye) {b : Place} (seen : Seen hides along eye b) :
    w.reached (chunk b) :=
  (w.follows seen).1

/-- The block that `Ray` names by how many blocks the line went on along each axis. -/
def named (eye : Place) (along : Fin 3 → Bool) (c : Ray.Cell) : Place :=
  fun i => if along i then eye i + c i else eye i - c i

theorem named_next (c : Ray.Cell) (axis : Fin 3) :
    next (named eye along c) ⟨axis, along axis⟩ =
      named eye along (fun i => if i = axis then c i + 1 else c i) := by
  funext i
  by_cases same : i = axis
  · subst same
    rw [show next (named eye along c) ⟨i, along i⟩ i = step (along i) (named eye along c i) from
      next_same _ ⟨i, along i⟩]
    cases h : along i <;> simp [named, step, h] <;> omega
  · rw [next_else _ ⟨axis, along axis⟩ same]
    simp [named, same]

theorem walked (l : Ray.Line) : ∀ (turns : Nat) (c : Ray.Cell) (t : Int) {d : Ray.Cell} {at' : Int},
    Seen hides along eye (named eye along c) →
    l.walk (fun c => hides (named eye along c)) turns c t = .hit d at' →
    Seen hides along eye (named eye along d) := by
  intro turns
  induction turns with
  | zero => intro c t d at' _ h; simp [Ray.Line.walk] at h
  | succ turns ih =>
    intro c t d at' seen h
    unfold Ray.Line.walk at h
    split at h
    · cases h; exact seen
    · rename_i free
      dsimp only at h
      split at h
      · refine ih _ _ ?_ h
        rw [← named_next]
        exact .on _ seen (by simpa using free)
      · cases h

/-- **The first block that stops a straight line from the eye lies in a chunk that is drawn.**
`Ray.firstBlock` says that this walk finds it. -/
theorem firstBlockIsDrawn (w : Search hides eye) (l : Ray.Line) {c : Ray.Cell} {at' : Int}
    (hit : l.walk (fun c => hides (named eye along c)) (3 * l.room + 1) (fun _ => 0) 0 = .hit c at') :
    w.reached (chunk (named eye along c)) := by
  refine w.finds (along := along) (walked l _ _ 0 ?_ hit)
  have start : named eye along (fun _ => 0) = eye := by funext i; simp [named]
  rw [start]
  exact .eye

/-- The only block that hides nothing in the example, where three sides of its chunk meet. -/
def corner : Place := fun _ => 0

/-- All other blocks of the example hide what lies behind them. -/
def rock (p : Place) : Bool := !(p 0 == 0 && p 1 == 0 && p 2 == 0)

theorem gap {p : Place} (free : rock p = false) : p = corner := by
  simp [rock] at free
  funext i
  match i with
  | 0 => show p 0 = 0; omega
  | 1 => show p 1 = 0; omega
  | 2 => show p 2 = 0; omega

/-- The rules can be met, also where blocks hide others: here lines leave the chunk only through the
three sides at the gap. -/
def example' : Search rock corner where
  passes _ s t := s.up = false ∧ t.up = false
  rooms c := {
    left := fun k p => k = 0 ∧ p = corner
    all := fun _ _ free => ⟨rfl, gap free⟩
    fewer := fun k a h => absurd h.1 (by omega)
    whole := fun k a s _ _ _ _ => ⟨fun h => absurd h.1 (by omega), fun h => absurd h.1 (by omega)⟩
    joined := by
      intro k a b s t _ _ ha _ hb _ hs ht
      rw [ha.2] at hs
      rw [hb.2] at ht
      unfold Touches corner at hs ht
      constructor
      · cases up : s.up
        · rfl
        · simp [up] at hs
      · cases up : t.up
        · rfl
        · simp [up] at ht
    done := .inl ⟨1, fun a s _ _ h => absurd h.1 (by omega)⟩ }
  leaves _ t := t.up = false
  reached _ := True
  starts := trivial
  begins _ _ h := h.2
  enters _ _ _ _ := ⟨trivial, fun _ h _ => h.2⟩

theorem anExample : ∃ w : Search rock corner, ¬ w.leaves (chunk corner) ⟨0, true⟩ :=
  ⟨example', fun h => Bool.noConfusion h⟩

end Sight
