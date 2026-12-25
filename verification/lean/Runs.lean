import Std
import Noise

namespace Runs

-- The runs of a column from the bottom up, as in worldgen/runs.rs. Each has its
-- highest block and the kind of all its blocks. Zero is air.
abbrev Run := Int × Nat

-- What a reader finds at a height.
def value : List Run → Int → Option Nat
  | [], _ => none
  | (top, id) :: rest, y => if y ≤ top then some id else value rest y

-- Runs that start at `low`, rise, and always differ from the next one.
def Canon (low : Int) : List Run → Prop
  | [] => True
  | (top, id) :: rest => low ≤ top ∧ (∀ r ∈ rest.head?, r.2 ≠ id) ∧ Canon (top + 1) rest

-- The highest block of a column that starts at `low`.
def last (low : Int) : List Run → Int
  | [] => low - 1
  | (top, _) :: rest => last (top + 1) rest

-- `push` in Rust.
def push : List Run → Int → Nat → List Run
  | [], top, id => [(top, id)]
  | [(t, i)], top, id => if i = id then [(top, id)] else [(t, i), (top, id)]
  | r :: s :: rest, top, id => r :: push (s :: rest) top id

-- The inner loop of `change`, which asks for `n` blocks from `y` up.
def visit (f : Int → Nat) (out : List Run) (y : Int) : Nat → List Run
  | 0 => out
  | n + 1 => visit f (push out y (f y)) (y + 1) n

-- `change` in Rust. `first` is the lowest block of the next old run.
def changeLoop (lo hi : Int) (f : Int → Nat → Nat) (out : List Run) (first : Int) :
    List Run → List Run
  | [] => out
  | (top, id) :: rest =>
    let below := if first < lo then push out (min top (lo - 1)) id else out
    let inside := visit (fun y => f y id) below (max first lo)
      (min top hi + 1 - max first lo).toNat
    let above := if top > hi ∧ lo ≤ top then push inside top id else inside
    changeLoop lo hi f above (top + 1) rest

def change (low lo hi : Int) (f : Int → Nat → Nat) (runs : List Run) : List Run :=
  changeLoop lo hi f [] low runs

-- `cover` in Rust: blocks other than air replace what is there.
def coverLoop (out : List Run) : List Run → List Run → List Run
  | (t, i) :: rest, (u, j) :: above =>
    let out := push out (min t u) (if j > 0 then j else i)
    coverLoop out (if t ≤ u then rest else (t, i) :: rest)
      (if u ≤ t then above else (u, j) :: above)
  | _, _ => out
termination_by runs above => runs.length + above.length
decreasing_by all_goals (split <;> split <;> simp_all <;> omega)

-- `Layers::runs` in Rust: `next` names the end of each run of equal blocks.
def borderLoop (next : Int → Int) (block : Int → Nat) (high : Int) (out : List Run) (y : Int) :
    Nat → List Run
  | 0 => out
  | fuel + 1 =>
    if y < high then borderLoop next block high (push out (next y) (block (next y))) (next y) fuel
    else out

-- A column of `n` blocks visited one by one. This is the definition of a right answer.
def visited (low : Int) (n : Nat) (block : Int → Nat) : List Run := visit block [] low n

theorem last_ge (runs) : ∀ low, Canon low runs → low - 1 ≤ last low runs := by
  induction runs with
  | nil => intro low _; simp [last]
  | cons r rest ih =>
    intro low h
    have := ih _ h.2.2
    have := h.1
    simp only [last]; omega

theorem value_none (runs) : ∀ low y, Canon low runs → last low runs < y → value runs y = none := by
  induction runs with
  | nil => intros; rfl
  | cons r rest ih =>
    intro low y h above
    have := last_ge rest _ h.2.2
    simp only [last] at above
    have hy : ¬ y ≤ r.1 := by omega
    simp [value, hy, ih _ y h.2.2 above]

-- Pushing adds the block at every height up to `top` and changes nothing below.
theorem push_spec (runs) : ∀ low top id, Canon low runs → low ≤ top → last low runs < top →
    Canon low (push runs top id) ∧ last low (push runs top id) = top ∧
    (∀ y, low ≤ y → value (push runs top id) y =
      if y ≤ last low runs then value runs y else if y ≤ top then some id else none) ∧
    (∀ r ∈ (push runs top id).head?, ∀ s ∈ runs.head?, r.2 = s.2) := by
  induction runs with
  | nil =>
    intro low top id _ h _
    refine ⟨by simp [push, Canon, h], by simp [push, last], ?_, by simp⟩
    intro y hy
    simp [push, last, value, show ¬ y ≤ low - 1 by omega]
  | cons r rest ih =>
    obtain ⟨t, i⟩ := r
    intro low top id h hlow hlast
    cases rest with
    | nil =>
      simp only [last] at hlast
      have ht := h.1
      by_cases same : i = id
      · subst same
        refine ⟨by simp [push, Canon, hlow], by simp [push, last], ?_, by simp [push]⟩
        intro y hy
        by_cases a : y ≤ t <;> by_cases b : y ≤ top <;> simp [push, last, value, a, b] <;> omega
      · refine ⟨?_, by simp [push, last, same], ?_, by simp [push, same]⟩
        · simp only [push, same, ite_false, Canon]
          exact ⟨ht, by simpa using fun e => same e.symm, by omega, by simp, trivial⟩
        · intro y hy
          by_cases a : y ≤ t <;> by_cases b : y ≤ top <;> simp [push, last, value, same, a, b]
    | cons s rest =>
      have ge := last_ge _ _ h.2.2
      simp only [last] at hlast ge
      have ht := h.1
      have hs := h.2.2.1
      obtain ⟨canon, top', val, head⟩ :=
        ih (t + 1) top id h.2.2 (by omega) (by simpa only [last] using hlast)
      refine ⟨⟨ht, ?_, canon⟩, by simpa only [push, last] using top', ?_, by simp [push]⟩
      · intro r hr
        rw [head r hr s (by simp)]
        exact h.2.1 s (by simp)
      · intro y hy
        by_cases a : y ≤ t
        · have : y ≤ last (s.1 + 1) rest := by omega
          simp [push, value, last, a, this]
        · have e : value (push ((t, i) :: s :: rest) top id) y = value (push (s :: rest) top id) y := by
            simp [push, value, a]
          rw [e, val y (by omega)]
          show _ = if y ≤ last (t + 1) (s :: rest) then
            (if y ≤ t then some i else value (s :: rest) y) else _
          rw [ite_eq_right a]

-- Visiting `n` blocks from the end of the column adds exactly those blocks.
theorem visit_spec (f) (n : Nat) : ∀ low out y, Canon low out → last low out = y - 1 → low ≤ y →
    Canon low (visit f out y n) ∧ last low (visit f out y n) = y - 1 + n ∧
    (∀ z, low ≤ z → value (visit f out y n) z =
      if z < y then value out z else if z < y + n then some (f z) else none) := by
  induction n with
  | zero =>
    intro low out y h hl _
    refine ⟨h, by simp [visit, hl], ?_⟩
    intro z _
    by_cases a : z < y
    · simp [visit, a]
    · simp [visit, a, value_none out low z h (by omega)]
  | succ n ih =>
    intro low out y h hl hy
    obtain ⟨canon, top, val, _⟩ := push_spec out low y (f y) h hy (by omega)
    obtain ⟨canon', top', val'⟩ := ih low _ (y + 1) canon (by omega) (by omega)
    refine ⟨canon', by simp only [visit, top']; omega, ?_⟩
    intro z hz
    simp only [visit, val' z hz]
    by_cases a : z < y
    · simp [show z < y + 1 by omega, a, val z hz, show z ≤ last low out by omega]
    · by_cases b : z = y
      · subst b
        rw [ite_eq_left (by omega), val z hz, ite_eq_right (by omega), ite_eq_left (by omega), ite_eq_right (by omega),
          ite_eq_left (by omega)]
      · simp only [show ¬ z < y + 1 by omega, a, ite_false]
        congr 1
        exact propext (by omega)

theorem changeLoop_spec (lo hi : Int) (f) (old) : ∀ low out first,
    Canon low out → last low out = first - 1 → low ≤ first → Canon first old →
    Canon low (changeLoop lo hi f out first old) ∧
    last low (changeLoop lo hi f out first old) = last first old ∧
    (∀ y, low ≤ y → value (changeLoop lo hi f out first old) y =
      if y < first then value out y
      else (value old y).map fun id => if lo ≤ y ∧ y ≤ hi then f y id else id) := by
  induction old with
  | nil =>
    intro low out first h hl _ _
    refine ⟨h, by simp [changeLoop, last, hl], ?_⟩
    intro y _
    by_cases a : y < first
    · simp [changeLoop, a]
    · simp [changeLoop, a, value, value_none out low y h (by omega)]
  | cons r rest ih =>
    obtain ⟨t, i⟩ := r
    intro low out first h hl hfirst hold
    have ht : first ≤ t := hold.1
    -- the part of this run below the changed range
    obtain ⟨below, hbelow⟩ : ∃ b, b = if first < lo then push out (min t (lo - 1)) i else out :=
      ⟨_, rfl⟩
    have hb : Canon low below ∧
        last low below = (if first < lo then min t (lo - 1) else first - 1) ∧
        ∀ y, low ≤ y → value below y = if y < first then value out y
          else if first < lo ∧ y ≤ min t (lo - 1) then some i else none := by
      by_cases a : first < lo
      · obtain ⟨c, l, v, _⟩ := push_spec out low (min t (lo - 1)) i h (by omega) (by omega)
        simp only [hbelow, a, ite_true, true_and]
        refine ⟨c, l, fun y hy => ?_⟩
        rw [v y hy, hl]
        congr 1
        exact propext (by omega)
      · simp only [hbelow, a, ite_false, false_and]
        refine ⟨h, hl, fun y hy => ?_⟩
        by_cases b : y < first
        · simp [b]
        · simp [b, value_none out low y h (by omega)]
    -- the changed part
    obtain ⟨n, hn⟩ : ∃ n, n = (min t hi + 1 - max first lo).toNat := ⟨_, rfl⟩
    obtain ⟨inside, hinside⟩ : ∃ s, s = visit (fun y => f y i) below (max first lo) n := ⟨_, rfl⟩
    have hi' : Canon low inside ∧ last low inside = max (last low below) (min t hi) ∧
        ∀ y, low ≤ y → value inside y = if y < max first lo then value below y
          else if y ≤ min t hi then some (f y i) else none := by
      by_cases empty : n = 0
      · rw [empty] at hinside
        rw [hinside]
        simp only [visit]
        refine ⟨hb.1, by rw [hb.2.1]; split <;> omega, fun y hy => ?_⟩
        by_cases a : y < max first lo
        · simp [a]
        · have : ¬ y ≤ min t hi := by omega
          simp only [a, this, ite_false]
          exact value_none below low y hb.1 (by rw [hb.2.1]; split <;> omega)
      · have start : last low below = max first lo - 1 := by
          rw [hb.2.1]; split <;> omega
        obtain ⟨c, l, v⟩ :=
          visit_spec (fun y => f y i) n low below (max first lo) hb.1 start (by omega)
        rw [hinside]
        refine ⟨c, by rw [l, start]; omega, fun y hy => ?_⟩
        rw [v y hy]
        by_cases a : y < max first lo
        · simp [a]
        · simp only [a, ite_false]
          congr 1
          exact propext (by omega)
    -- the part above the changed range
    obtain ⟨above, habove⟩ : ∃ a, a = if t > hi ∧ lo ≤ t then push inside t i else inside := ⟨_, rfl⟩
    have ha : Canon low above ∧ last low above = t ∧
        ∀ y, low ≤ y → value above y = if y < first then value out y
          else if y ≤ t then some (if lo ≤ y ∧ y ≤ hi then f y i else i) else none := by
      have lb := hb.2.1
      have li := hi'.2.1
      by_cases a : t > hi ∧ lo ≤ t
      · have : last low inside < t := by rw [li, lb]; split <;> omega
        obtain ⟨c, l, v, _⟩ := push_spec inside low t i hi'.1 (by omega) this
        rw [show above = push inside t i by rw [habove, ite_eq_left a]]
        refine ⟨c, l, fun y hy => ?_⟩
        rw [v y hy, hi'.2.2 y hy, hb.2.2 y hy, li, lb]
        repeat' split
        all_goals first | rfl | omega | (exfalso; omega)
      · simp only [habove, a, ite_false]
        refine ⟨hi'.1, by rw [li, lb]; split <;> omega, fun y hy => ?_⟩
        rw [hi'.2.2 y hy, hb.2.2 y hy]
        repeat' split
        all_goals first | rfl | omega | (exfalso; omega)
    obtain ⟨c, l, v⟩ := ih low above (t + 1) ha.1 (by omega) (by omega) hold.2.2
    have step : changeLoop lo hi f out first ((t, i) :: rest) =
        changeLoop lo hi f above (t + 1) rest := by
      rw [habove, hinside, hn, hbelow]; rfl
    rw [step]
    refine ⟨c, by rw [l]; rfl, fun y hy => ?_⟩
    rw [v y hy, ha.2.2 y hy]
    by_cases a : y < first
    · simp [a, show y < t + 1 by omega]
    · by_cases b : y ≤ t
      · simp [a, b, value, show y < t + 1 by omega]
      · simp [a, b, value, show ¬ y < t + 1 by omega]

-- Two columns with the same blocks have the same runs.
theorem unique (a) : ∀ b low, Canon low a → Canon low b → last low a = last low b →
    (∀ y, low ≤ y → value a y = value b y) → a = b := by
  induction a with
  | nil =>
    intro b low _ hb hl _
    cases b with
    | nil => rfl
    | cons s rest =>
      have := last_ge _ _ hb.2.2
      have := hb.1
      simp only [last] at hl; omega
  | cons r rest ih =>
    intro b low ha hb hl same
    cases b with
    | nil =>
      have := last_ge _ _ ha.2.2
      have := ha.1
      simp only [last] at hl; omega
    | cons s rest' =>
      obtain ⟨t, i⟩ := r
      obtain ⟨u, j⟩ := s
      have ht := ha.1
      have hu := hb.1
      have ids : i = j := by simpa [value, ht, hu] using same low (by omega)
      subst ids
      -- a run that ends earlier meets another block, or the end
      have next (q : List Run) (z : Int) (h : Canon z q) : value q z ≠ some i ∨
          ∃ r ∈ q.head?, r.2 = i := by
        cases q with
        | nil => left; simp [value]
        | cons r q => by_cases e : r.2 = i
                      · exact .inr ⟨r, rfl, e⟩
                      · left; simp [value, h.1, e]
      have tops : t = u := by
        rcases Int.lt_trichotomy t u with lt | eq | gt
        · have v := same (t + 1) (by omega)
          simp [value, show ¬ t + 1 ≤ t by omega, show t + 1 ≤ u by omega] at v
          rcases next rest _ ha.2.2 with n | ⟨r, hr, e⟩
          · exact absurd v n
          · exact absurd e (ha.2.1 r hr)
        · exact eq
        · have v := same (u + 1) (by omega)
          simp [value, show ¬ u + 1 ≤ u by omega, show u + 1 ≤ t by omega] at v
          rcases next rest' _ hb.2.2 with n | ⟨r, hr, e⟩
          · exact absurd v.symm n
          · exact absurd e (hb.2.1 r hr)
      subst tops
      have : rest = rest' := by
        refine ih rest' (t + 1) ha.2.2 hb.2.2 (by simpa only [last] using hl) ?_
        intro y hy
        have := same y (by omega)
        simpa [value, show ¬ y ≤ t by omega] using this
      rw [this]

theorem value_some (runs) : ∀ low y, Canon low runs → low ≤ y → y ≤ last low runs →
    ∃ id, value runs y = some id := by
  induction runs with
  | nil => intro low y _ hlow hy; simp only [last] at hy; omega
  | cons r rest ih =>
    intro low y h _ hy
    by_cases a : y ≤ r.1
    · exact ⟨r.2, by simp [value, a]⟩
    · simpa [value, a] using ih (r.1 + 1) y h.2.2 (by omega) hy

-- `change` gives exactly the changed blocks, and runs that need no joining.
theorem change_spec (low lo hi : Int) (f) (runs) (h : Canon low runs) :
    Canon low (change low lo hi f runs) ∧ last low (change low lo hi f runs) = last low runs ∧
    (∀ y, low ≤ y → value (change low lo hi f runs) y =
      (value runs y).map fun id => if lo ≤ y ∧ y ≤ hi then f y id else id) := by
  obtain ⟨c, l, v⟩ := changeLoop_spec lo hi f runs low [] low trivial (by simp [last]) (by omega) h
  refine ⟨c, l, fun y hy => ?_⟩
  rw [change, v y hy, ite_eq_right (by omega)]

-- Any column with the right blocks is the one that visiting each block gives.
theorem eq_visited (runs low) (n : Nat) (block) (h : Canon low runs) (top : last low runs = low - 1 + n)
    (blocks : ∀ y, low ≤ y → y < low + n → value runs y = some (block y)) :
    runs = visited low n block := by
  obtain ⟨c, l, v⟩ := visit_spec block n low [] low trivial (by simp [last]) (by omega)
  refine unique runs _ low h c (by rw [top]; exact l.symm) fun y hy => ?_
  rw [visited, v y hy]
  by_cases a : y < low + n
  · simp [blocks y hy a, a, show ¬ y < low by omega]
  · simp [a, show ¬ y < low by omega, value_none runs low y h (by omega)]

-- The promise: changing runs equals changing each block of the column and only then
-- making runs, at any height, for any range and any new blocks.
theorem change_is_visited (low lo hi : Int) (n : Nat) (block) (f) :
    change low lo hi f (visited low n block) =
      visited low n fun y => if lo ≤ y ∧ y ≤ hi then f y (block y) else block y := by
  obtain ⟨c, l, v⟩ := visit_spec block n low [] low trivial (by simp [last]) (by omega)
  obtain ⟨c', l', v'⟩ := change_spec low lo hi f _ c
  refine eq_visited _ low n _ c' (l'.trans l) fun y hy hn => ?_
  rw [visited, v' y hy, v y hy]
  simp [show ¬ y < low by omega, hn]

theorem cover_spec (n : Nat) : ∀ low out first (runs above : List Run), runs.length + above.length ≤ n →
    Canon low out → last low out = first - 1 → low ≤ first → Canon first runs →
    Canon first above → last first runs = last first above →
    Canon low (coverLoop out runs above) ∧
    last low (coverLoop out runs above) = last first runs ∧
    (∀ y, low ≤ y → value (coverLoop out runs above) y =
      if y < first then value out y
      else (value above y).bind fun new => if new > 0 then some new else value runs y) := by
  induction n with
  | zero =>
    intro low out first runs above size h hl hf hr ha ends
    cases runs <;> cases above <;> simp at size
    refine ⟨by simpa [coverLoop] using h, by simp [coverLoop, last, hl], fun y hy => ?_⟩
    by_cases a : y < first
    · simp [coverLoop, a]
    · simp [coverLoop, a, value, value_none out low y h (by omega)]
  | succ n ih =>
    intro low out first runs above size h hl hf hr ha ends
    match runs, above with
    | [], [] =>
      refine ⟨by simpa [coverLoop] using h, by simp [coverLoop, last, hl], fun y hy => ?_⟩
      by_cases a : y < first
      · simp [coverLoop, a]
      · simp [coverLoop, a, value, value_none out low y h (by omega)]
    | [], s :: above =>
      have := last_ge _ _ ha.2.2
      have := ha.1
      simp only [last] at ends; omega
    | r :: rest, [] =>
      have := last_ge _ _ hr.2.2
      have := hr.1
      simp only [last] at ends; omega
    | (t, i) :: rest, (u, j) :: above =>
      have ht : first ≤ t := hr.1
      have hu : first ≤ u := ha.1
      obtain ⟨c, l, v, _⟩ :=
        push_spec out low (min t u) (if j > 0 then j else i) h (by omega) (by omega)
      have cut (p : Int) (k : Nat) (q) (b : first ≤ p) (hq : Canon first ((p, k) :: q))
          (low' : min t u + 1 ≤ p) : Canon (min t u + 1) ((p, k) :: q) :=
        ⟨low', hq.2.1, hq.2.2⟩
      have hr' : Canon (min t u + 1) (if t ≤ u then rest else (t, i) :: rest) := by
        by_cases a : t ≤ u
        · simpa [a, Int.min_eq_left a] using hr.2.2
        · simpa [a] using cut t i rest ht hr (by omega)
      have ha' : Canon (min t u + 1) (if u ≤ t then above else (u, j) :: above) := by
        by_cases a : u ≤ t
        · simpa [a, Int.min_eq_right a] using ha.2.2
        · simpa [a] using cut u j above hu ha (by omega)
      have lr : last (min t u + 1) (if t ≤ u then rest else (t, i) :: rest) =
          last first ((t, i) :: rest) := by
        by_cases a : t ≤ u
        · simp [a, last, Int.min_eq_left a]
        · simp [a, last]
      have la : last (min t u + 1) (if u ≤ t then above else (u, j) :: above) =
          last first ((u, j) :: above) := by
        by_cases a : u ≤ t
        · simp [a, last, Int.min_eq_right a]
        · simp [a, last]
      obtain ⟨c', l', v'⟩ := ih low _ (min t u + 1) _ _
        (by simp only [List.length_cons] at size
            split <;> split <;> (try simp only [List.length_cons]) <;> omega)
        c (by omega) (by omega) hr' ha' (by rw [lr, la, ends])
      rw [coverLoop]
      refine ⟨c', by rw [l', lr], fun y hy => ?_⟩
      rw [v' y hy, v y hy, hl]
      by_cases a : y < first
      · simp [a, show y < min t u + 1 by omega, show y ≤ first - 1 by omega]
      · by_cases b : y ≤ min t u
        · have bt : y ≤ t := by omega
          have bu : y ≤ u := by omega
          simp only [a, show y < min t u + 1 by omega, show ¬ y ≤ first - 1 by omega, b, ite_true,
            ite_false, value, bt, bu, Option.bind_some]
          split <;> rfl
        · have er : value (if t ≤ u then rest else (t, i) :: rest) y = value ((t, i) :: rest) y := by
            by_cases d : t ≤ u
            · simp [d, value, show ¬ y ≤ t by omega]
            · simp [d]
          have ea : value (if u ≤ t then above else (u, j) :: above) y =
              value ((u, j) :: above) y := by
            by_cases d : u ≤ t
            · simp [d, value, show ¬ y ≤ u by omega]
            · simp [d]
          rw [er, ea]
          simp [a, show ¬ y < min t u + 1 by omega]

-- The same for laying one column over another, as structures are laid over the ground.
theorem cover_is_visited (low : Int) (n : Nat) (ground own) :
    coverLoop [] (visited low n ground) (visited low n own) =
      visited low n fun y => if own y > 0 then own y else ground y := by
  obtain ⟨c, l, v⟩ := visit_spec ground n low [] low trivial (by simp [last]) (by omega)
  obtain ⟨c', l', v'⟩ := visit_spec own n low [] low trivial (by simp [last]) (by omega)
  obtain ⟨d, m, w⟩ := cover_spec _ low [] low _ _ (Nat.le_refl _) trivial (by simp [last])
    (by omega) c c' (l.trans l'.symm)
  refine eq_visited _ low n _ d (m.trans l) fun y hy hn => ?_
  rw [visited, visited, w y hy, v y hy, v' y hy]
  simp only [show ¬ y < low by omega, hn, ite_true, ite_false, Option.bind_some]
  split <;> rfl

theorem borders_spec (next : Int → Int) (block high) (low : Int)
    (step : ∀ y, low - 1 ≤ y → y < high → y < next y ∧ next y ≤ high ∧
      ∀ z, y < z → z ≤ next y → block z = block (next y)) (fuel : Nat) : ∀ out y,
    Canon low out → last low out = y → low - 1 ≤ y → y ≤ high → high - y ≤ fuel →
    (∀ z, low ≤ z → z ≤ y → value out z = some (block z)) →
    Canon low (borderLoop next block high out y fuel) ∧
    last low (borderLoop next block high out y fuel) = high ∧
    (∀ z, low ≤ z → z ≤ high → value (borderLoop next block high out y fuel) z = some (block z)) := by
  induction fuel with
  | zero =>
    intro out y h hl _ hy fuel right
    exact ⟨h, by simp only [borderLoop]; omega, fun z a b => right z a (by omega)⟩
  | succ fuel ih =>
    intro out y h hl hlow hy enough right
    by_cases more : y < high
    · obtain ⟨up, most, same⟩ := step y hlow more
      obtain ⟨c, l, v, _⟩ := push_spec out low (next y) (block (next y)) h (by omega) (by omega)
      simp only [borderLoop, more, ite_true]
      refine ih _ _ c l (by omega) most (by omega) fun z a b => ?_
      rw [v z a, hl]
      by_cases d : z ≤ y
      · simp [d, right z a d]
      · simp [d, b, same z (by omega) b]
    · simp only [borderLoop, more, ite_false]
      exact ⟨h, by omega, fun z a b => right z a (by omega)⟩

-- Asking only for the end of each run of equal blocks gives the column of all blocks. Kani
-- shows for `Layers::next_top` and `Layers::carved_block` what `step` asks for.
theorem borders_are_visited (low : Int) (n : Nat) (next : Int → Int) (block)
    (step : ∀ y, low - 1 ≤ y → y < low - 1 + n → y < next y ∧ next y ≤ low - 1 + n ∧
      ∀ z, y < z → z ≤ next y → block z = block (next y)) :
    borderLoop next block (low - 1 + n) [] (low - 1) n = visited low n block := by
  obtain ⟨c, l, v⟩ := borders_spec next block (low - 1 + n) low step n [] (low - 1) trivial rfl
    (by omega) (by omega) (by omega) (fun z _ _ => by omega)
  exact eq_visited _ low n _ c l fun y a b => v y a (by omega)

end Runs

namespace Structure

-- One material (none is a cut) and all spans of a builder part, after
-- bending, repetition and mirroring. A span is opaque, so the equality
-- includes both endpoints and both radii, with no numerical assumptions.
variable {α : Type}
abbrev Part (α : Type) := Option Nat × List α

def segments (parts : List (Part α)) : List (Option Nat × α) :=
  parts.flatMap fun p => p.2.map fun span => (p.1, span)

-- Group adjacent equal keys from the right. A singleton stays unchanged.
def join (p : Part α) : List (Part α) → List (Part α)
  | [] => [p]
  | q :: rest =>
    if p.1 = q.1 then (p.1, p.2 ++ q.2) :: rest else p :: q :: rest

def compact (parts : List (Part α)) := parts.foldr join []

theorem expand (parts : List (Part α)) : segments (compact parts) = segments parts := by
  induction parts with
  | nil => rfl
  | cons p ps ih =>
    have h (tail : List (Part α)) : segments (join p tail) = segments (p :: tail) := by
      cases tail with
      | nil => rfl
      | cons q rest =>
        by_cases eq : p.1 = q.1
        · simp [join, eq, segments, List.map_append, List.append_assoc]
        · simp [join, eq]
    change segments (join p (compact ps)) = _
    rw [h]
    simp only [segments, List.flatMap_cons] at ih ⊢
    rw [ih]

theorem every_choice (choices : List (List (Part α))) :
    (choices.map compact).map segments = choices.map segments := by
  induction choices with
  | nil => rfl
  | cons ps rest ih => simp only [List.map_cons, expand, ih]

-- Part.compact_spans runs after the bends, repeats and mirrors. A grid
-- value denotes a float in units of 1/128, including positive zero.
-- Off-grid floats keep their bit pattern. Equality retains the number
-- type and the sign of zero, even when numerical comparison would not.
inductive Measure where
  | grid (ticks : Int)
  | integer (n : Int)
  | offGrid (bits : Nat)
  | negativeZero

-- Ordered fields x, y, z, a, b, c, r, s. Model each big-endian word by
-- its unsigned value. The audit also compares the actual bytes.
abbrev Span := Fin 8 → Measure
abbrev Record := Fin 8 → Fin 65536

def signed (w : Fin 65536) : Int :=
  if w.val < 32768 then (w.val : Int) else (w.val : Int) - 65536

def unpack (record : Record) : Span := fun i => .grid (signed (record i))

theorem signed_word (n : Int) (lo : -32768 ≤ n) (hi : n < 32768) :
    signed ⟨(n % 65536).toNat, by omega⟩ = n := by
  -- Expose the value of the bounded word to integer arithmetic.
  change (if (n % 65536).toNat < 32768 then ((n % 65536).toNat : Int)
          else ((n % 65536).toNat : Int) - 65536) = n
  split <;> omega

-- Allow ANY proposal, even one that wraps, loses precision, drops a
-- record or changes the order. Only an exact decoding may replace a list.
abbrev Stored := Sum (List Span) (List Record)

open Classical in
noncomputable def store (xs : List Span) (proposal : List Record) : Stored :=
  if proposal.map unpack = xs then .inr proposal else .inl xs

def read : Stored → List Span
  | .inl xs => xs
  | .inr records => records.map unpack

def Fits (m : Measure) : Prop :=
  ∃ n : Int, -32768 ≤ n ∧ n < 32768 ∧ m = .grid n

theorem fallback (xs : List Span) (proposal : List Record)
    (span : Span) (member : span ∈ xs) (i : Fin 8) (bad : ¬ Fits (span i)) :
    store xs proposal = .inl xs := by
  unfold store
  split
  · rename_i exactDecode
    rw [← exactDecode, List.mem_map] at member
    obtain ⟨record, _, rfl⟩ := member
    apply False.elim
    apply bad
    have limit := (record i).isLt
    refine ⟨signed (record i), ?_, ?_, rfl⟩ <;> unfold signed <;> split <;> omega
  · rfl

-- Validation checks length before decoding, even if the complete
-- prefix would be a valid list.
def complete (bytes : Nat) : Prop := bytes % 16 = 0

theorem record_boundary (records tail : Nat) (h : tail < 16) :
    complete (16 * records + tail) ↔ tail = 0 := by
  unfold complete
  omega

noncomputable def roundTrip (encode : List Span → List Record) (p : Part Span) : Part Span :=
  (p.1, read (store p.2 (encode p.2)))

theorem packed_choices (choices : List (List (Part Span))) (encode : List Span → List Record) :
    (choices.map fun ps => (compact ps).map (roundTrip encode)).map segments =
      choices.map segments := by
  have same : roundTrip encode = id := by
    funext p
    obtain ⟨key, xs⟩ := p
    change (key, read (store xs (encode xs))) = (key, xs)
    unfold store
    split
    · rename_i exactDecode
      simp only [read, exactDecode]
    · rfl
  simpa only [same, List.map_id] using every_choice choices

end Structure

namespace Crownbacks

-- Surface placement uses the maximum horizontal reach for both clipping
-- and slope sampling. Fix the other inputs (terrain, grid, preference,
-- seed and query). Any winner function then sees the same reach even if
-- every new form has a different extent.
def extend (old : Rat) (extra : List Rat) : Rat :=
  extra.foldl (fun radius next => if next ≤ radius then radius else next) old

theorem same_sites {α : Type} (winner : Rat → α) (old : Rat) (extra : List Rat)
    (within : ∀ r ∈ extra, r ≤ old) : winner (extend old extra) = winner old := by
  induction extra with
  | nil => rfl
  | cons r rs ih =>
    have bound := within r (by simp)
    have rest : ∀ x ∈ rs, x ≤ old := fun x hx => within x (by simp [hx])
    simpa only [extend, List.foldl_cons, bound, ite_true] using ih rest

-- Inverse in both directions between slots and (breed, form). This is
-- a count of choices, with no distribution assumption on the hash.
theorem thirds (k : Nat) (width : k = 3 ∨ k = 4) :
    (∀ slot : Nat, slot < 3 * k →
      slot / k < 3 ∧ slot % k < k ∧ slot / k * k + slot % k = slot) ∧
    (∀ breed form : Nat, breed < 3 → form < k →
      breed * k + form < 3 * k ∧ (breed * k + form) / k = breed ∧
      (breed * k + form) % k = form) := by
  rcases width with rfl | rfl <;> constructor <;> intros <;> omega

-- Instance::new draws with the same hash after the site has won. The
-- Sixpeak recipes occupy the original slots, followed by two more thirds.
theorem surviving_form {α : Type} (old extra : List α) (hash : Nat)
    (width : old.length = 3 ∨ old.length = 4) (count : extra.length = 2 * old.length)
    (kept : hash % (old ++ extra).length < old.length) :
    (old ++ extra)[hash % (old ++ extra).length]? = old[hash % old.length]? := by
  rw [List.getElem?_append_left kept]
  have index : hash % (old ++ extra).length = hash % old.length := by
    rw [List.length_append, count] at kept ⊢
    rcases width with h | h <;> rw [h] at kept ⊢ <;> omega
  rw [index]

end Crownbacks

namespace Wear

-- One world position on one placed part, after projection onto its axis.
-- depth is the capped field value before multiplication by the wear amount.
-- The same instance seed, position and taper give this input in every reader.
structure Sample where
  block : Nat
  radius : Rat
  distanceSq : Rat
  depth : Rat
  nonnegative : 0 ≤ depth

variable (r : Noise.Rounding)

def square (x : Rat) := r.round (x * x)

def width (cell : Rat) (p : Sample) :=
  if p.block = 0 ∨ cell ≤ p.radius then p.radius else cell

def inside (cell : Rat) (p : Sample) : Bool :=
  decide (p.distanceSq ≤ square r (width cell p))

-- Placed::reaches. Keep the outer rejection and the strict tip check.
def hit (cell amount : Rat) (p : Sample) : Bool :=
  let loss := r.round (amount * p.depth)
  inside r cell p && decide (p.block = 0 ∨ amount = 0 ∨
    (loss < p.radius ∧ p.distanceSq ≤ square r (r.round (width cell p - loss))))

theorem cut (cell amount : Rat) (p : Sample) (h : p.block = 0) :
    hit r cell amount p = inside r 0 p := by
  simp [hit, inside, width, h]

private theorem square_mono {x y : Rat} (hx : 0 ≤ x) (h : x ≤ y) :
    square r x ≤ square r y := by
  apply r.mono
  have := Rat.mul_nonneg (a := y - x) (b := y + x) (by grind) (by grind)
  grind

private theorem rounded_mono {x y : Rat} (hx : 0 ≤ x) (h : x ≤ y) :
    square r (r.round x) ≤ square r (r.round y) := by
  have zero : r.round 0 = 0 := by simpa using r.int (k := 0) (by decide) (by decide)
  exact square_mono r (by have := r.mono hx; grind) (r.mono h)

private theorem radius_le (cell : Rat) (p : Sample) : p.radius ≤ width cell p := by
  unfold width
  split <;> grind

theorem hit_mono (cell a b : Rat) (p : Sample) (ha : 0 ≤ a) (hab : a ≤ b)
    (h : hit r cell b p = true) : hit r cell a p = true := by
  simp only [hit, Bool.and_eq_true, decide_eq_true_eq] at h ⊢
  refine ⟨h.1, ?_⟩
  rcases h.2 with cutout | zero | ⟨tip, boundary⟩
  · exact .inl cutout
  · exact .inr (.inl (by grind))
  · have product : a * p.depth ≤ b * p.depth := by
      have := Rat.mul_nonneg (a := b - a) (by grind) p.nonnegative
      grind
    have loss := r.mono product
    have wide := radius_le cell p
    have bound := rounded_mono r (x := width cell p - r.round (b * p.depth))
      (y := width cell p - r.round (a * p.depth)) (by grind) (by grind)
    exact .inr (.inr ⟨by grind, Rat.le_trans boundary bound⟩)

-- A distant sample can widen a thin solid. Its loss is taken off the
-- widened outline and a completely eroded tip cannot come back.
theorem wider (cell amount : Rat) (p : Sample) (hc : 0 ≤ cell)
    (h : hit r 0 amount p = true) : hit r cell amount p = true := by
  have order : width 0 p ≤ width cell p := by unfold width; split <;> split <;> grind
  by_cases c : p.block = 0
  · rw [cut r cell amount p c, ← cut r 0 amount p c]
    exact h
  have base : 0 ≤ width 0 p := by unfold width; split <;> grind
  simp only [hit, inside, Bool.and_eq_true, decide_eq_true_eq] at h ⊢
  refine ⟨Rat.le_trans h.1 (square_mono r base order), ?_⟩
  rcases h.2 with first | second | ⟨tip, boundary⟩
  · exact .inl first
  · exact .inr (.inl second)
  · have wide := radius_le 0 p
    exact .inr (.inr ⟨tip, Rat.le_trans boundary (rounded_mono r (by grind) (by grind))⟩)

-- The forward writers replace an earlier block, including with zero.
def paint (test : Sample → Bool) (old : Nat) (p : Sample) :=
  if test p then p.block else old

-- The point reader stops at the first hit going backwards, even on a cut.
theorem readers (test : Sample → Bool) (parts : List Sample) (old : Nat) :
    parts.foldl (paint test) old =
      ((parts.reverse.find? test).map Sample.block).getD old := by
  induction parts generalizing old with
  | nil => rfl
  | cons p ps ih =>
    rw [List.foldl_cons, ih, List.reverse_cons, List.find?_append]
    cases ps.reverse.find? test <;> cases e : test p <;> simp [paint, e]

theorem zero_exact (cell : Rat) (parts : List Sample) :
    parts.foldl (paint (hit r cell 0)) 0 =
      ((parts.reverse.find? (inside r cell)).map Sample.block).getD 0 := by
  have plain : hit r cell 0 = inside r cell := by funext p; simp [hit]
  rw [plain, readers]

-- Arbitrary previous materials. The implication is on occupancy only:
-- a disappearing top layer can expose another material or an opening.
private theorem subset (f g : Sample → Bool)
    (less : ∀ p, g p = true → f p = true)
    (cuts : ∀ p, p.block = 0 → f p = g p)
    (parts : List Sample) (old new : Nat) (prior : old = 0 → new = 0) :
    parts.foldl (paint f) old = 0 → parts.foldl (paint g) new = 0 := by
  induction parts generalizing old new with
  | nil => exact prior
  | cons p ps ih =>
    simp only [List.foldl_cons]
    apply ih
    by_cases c : p.block = 0
    · unfold paint
      rw [cuts p c]
      split <;> grind
    · have same := less p
      unfold paint
      split <;> split <;> grind

theorem only_loses (cell a b : Rat) (ha : 0 ≤ a) (hab : a ≤ b) (parts : List Sample) :
    parts.foldl (paint (hit r cell a)) 0 = 0 →
    parts.foldl (paint (hit r cell b)) 0 = 0 := by
  apply subset _ _ (fun p => hit_mono r cell a b p ha hab) _ parts 0 0 (fun h => h)
  intro p c
  rw [cut r cell a p c, cut r cell b p c]

theorem tile_keeps_solid (cell amount : Rat) (hc : 0 ≤ cell) (parts : List Sample) :
    parts.foldl (paint (hit r cell amount)) 0 = 0 →
    parts.foldl (paint (hit r 0 amount)) 0 = 0 := by
  apply subset _ _ (fun p => wider r cell amount p hc) _ parts 0 0 (fun h => h)
  intro p c
  rw [cut r cell amount p c, cut r 0 amount p c]

/-! Layers around one axis, the cut that breaks them off, and distant columns. -/

-- Wear::depth before the amount, for a part with this half radius. The field
-- is capped at half the radius, or at one block for a part thinner than two.
def limit (half : Rat) : Rat := if half ≤ 1 then 1 else half

def capped (field half : Rat) : Rat :=
  if field ≤ limit half then field else limit half

-- Two parts at one place have the same field. The wider one loses at least
-- as much as the thinner one, and at most half of what lies between them more.
theorem outer_loses_more (amount field inner outer : Rat) (ha : 0 ≤ amount)
    (ha1 : amount ≤ 1) (order : inner ≤ outer) :
    amount * capped field inner ≤ amount * capped field outer ∧
    amount * capped field outer - amount * capped field inner ≤ outer - inner := by
  have caps : limit inner ≤ limit outer ∧ limit outer - limit inner ≤ outer - inner := by
    unfold limit
    split <;> split <;> grind
  have low : 0 ≤ capped field outer - capped field inner := by
    unfold capped
    split <;> split <;> grind
  have high : capped field outer - capped field inner ≤ outer - inner := by
    unfold capped
    split <;> split <;> grind
  have scaled := Rat.mul_nonneg ha low
  have rest := Rat.mul_nonneg (a := 1 - amount)
    (b := capped field outer - capped field inner) (by grind) low
  constructor <;> grind

-- Two solid layers around one axis, seen at one place: the same distance from
-- the axis in both. The rounded losses differ by no more than what lies
-- between the layers. outer_loses_more leaves half of that for the rounding.
-- Then the inner layer is left only where the outer one is left too.
theorem layers_keep_order (amount : Rat) (inner outer : Sample)
    (within : inner.block ≠ 0) (thick : 0 ≤ inner.radius)
    (order : inner.radius ≤ outer.radius) (same : inner.distanceSq = outer.distanceSq)
    (gap : r.round (amount * outer.depth) - r.round (amount * inner.depth) ≤
      outer.radius - inner.radius)
    (h : hit r 0 amount inner = true) : hit r 0 amount outer = true := by
  have wi : width 0 inner = inner.radius := by unfold width; split <;> grind
  have wo : width 0 outer = outer.radius := by unfold width; split <;> grind
  simp only [hit, inside, Bool.and_eq_true, decide_eq_true_eq, wi, wo] at h ⊢
  refine ⟨?_, ?_⟩
  · rw [← same]
    exact Rat.le_trans h.1 (square_mono r thick order)
  · rcases h.2 with cutout | zero | ⟨tip, boundary⟩
    · exact absurd cutout within
    · exact .inr (.inl zero)
    · refine .inr (.inr ⟨by grind, ?_⟩)
      rw [← same]
      exact Rat.le_trans boundary (rounded_mono r (by grind) (by grind))

-- Placed::reaches projects a place onto the axis. For an upright axis from
-- height a to height b this is the share of the way, kept between the ends.
def share (a b y : Rat) : Rat :=
  if (y - a) * (b - a) ≤ 0 then 0
  else if (b - a) * (b - a) ≤ (y - a) * (b - a) then 1
  else (y - a) * (b - a) / ((b - a) * (b - a))

-- The squared distance of a place from that axis. `side` is the squared
-- distance from its column.
def apart (a b side y : Rat) : Rat :=
  side + (y - (a + (b - a) * share a b y)) * (y - (a + (b - a) * share a b y))

-- At the height of its top and above, an upright layer measures from its top.
-- So does a cut that begins at that top and runs down, however short it is.
theorem same_end (foot top below side y : Rat) (stands : foot < top) (down : below < top)
    (above : top ≤ y) :
    apart foot top side y = side + (y - top) * (y - top) ∧
    apart top below side y = side + (y - top) * (y - top) := by
  have up := Rat.mul_nonneg (a := y - top) (b := top - foot) (by grind) (by grind)
  have long := Rat.mul_pos (a := top - foot) (b := top - foot) (by grind) (by grind)
  have back := Rat.mul_nonneg (a := y - top) (b := top - below) (by grind) (by grind)
  constructor
  · have one : share foot top y = 1 := by
      unfold share
      split
      · grind
      · split <;> grind
    unfold apart
    rw [one]
    grind
  · have zero : share top below y = 0 := by
      unfold share
      split <;> grind
    unfold apart
    rw [zero]
    grind

-- A cut that is at least as wide as a layer is drawn, both measured from one
-- point as in same_end. Whatever is left of the layer there, at any wear and
-- any cell size, the cut takes. No dome stays above a break.
theorem break_takes_the_end (cell amount other : Rat) (layer opening : Sample)
    (empty : opening.block = 0) (drawn : 0 ≤ width cell layer)
    (wide : width cell layer ≤ opening.radius)
    (same : opening.distanceSq = layer.distanceSq)
    (h : hit r cell amount layer = true) : hit r 0 other opening = true := by
  have reach : width 0 opening = opening.radius := by unfold width; split <;> grind
  rw [cut r 0 other opening empty]
  simp only [hit, inside, Bool.and_eq_true, decide_eq_true_eq] at h ⊢
  rw [reach, same]
  exact Rat.le_trans h.1 (square_mono r drawn wide)

-- add_column. Over an earlier solid block of the same structure, a solid part
-- of another block is kept back unless it also shows inside.
def layered (test shows : Sample → Bool) (old : Nat) (p : Sample) : Nat :=
  if old ≠ 0 ∧ paint test old p ≠ 0 ∧ paint test old p ≠ old ∧ shows p = false then old
  else paint test old p

private theorem layered_solid (test shows : Sample → Bool) (a b : Nat) (p : Sample)
    (h : a = 0 ↔ b = 0) : layered test shows a p = 0 ↔ paint test b p = 0 := by
  unfold layered paint
  by_cases t : test p = true <;> by_cases s : shows p = true <;> grind

-- The rule for layers changes which block a cell shows, and never whether
-- the cell is solid. `shows` is arbitrary.
theorem layers_keep_solid (test shows : Sample → Bool) (parts : List Sample) (old : Nat) :
    parts.foldl (layered test shows) old = 0 ↔ parts.foldl (paint test) old = 0 := by
  suffices general : ∀ a b : Nat, (a = 0 ↔ b = 0) →
      (parts.foldl (layered test shows) a = 0 ↔ parts.foldl (paint test) b = 0) from
    general old old Iff.rfl
  induction parts with
  | nil => intro a b h; exact h
  | cons p ps ih =>
    intro a b h
    simp only [List.foldl_cons]
    exact ih _ _ (layered_solid test shows a b p h)

-- So what is proven of solid cells holds with the rule: where a distant
-- column is open, the world is open.
theorem layered_tile_keeps_solid (cell amount : Rat) (hc : 0 ≤ cell)
    (shows : Sample → Bool) (parts : List Sample) :
    parts.foldl (layered (hit r cell amount) shows) 0 = 0 →
    parts.foldl (paint (hit r 0 amount)) 0 = 0 := by
  intro h
  exact tile_keeps_solid r cell amount hc parts ((layers_keep_solid _ shows parts 0).mp h)

-- A cell shows an inner layer only a whole cell inside what is drawn of it.
-- `x` and `z` lead from the axis of an upright part to the sample of the cell,
-- and the sample of the cell beside it is one cell further along x. That one
-- is inside what is drawn of the outer layer, which is at least as wide. The
-- other three sides are the same after turning or mirroring the part. So a
-- cell with an open side keeps the block of the outer layer.
theorem shown_has_no_open_side (x z cell inner outer : Rat) (hc : 0 ≤ cell)
    (order : inner ≤ outer) (deep : cell ≤ inner)
    (shows : x * x + z * z ≤ (inner - cell) * (inner - cell)) :
    (x + cell) * (x + cell) + z * z ≤ outer * outer := by
  have zz : 0 ≤ z * z := by
    by_cases s : 0 ≤ z
    · exact Rat.mul_nonneg s s
    · have := Rat.mul_nonneg (a := -z) (b := -z) (by grind) (by grind)
      grind
  have near : x ≤ inner - cell := by
    by_cases c : x ≤ inner - cell
    · exact c
    · have := Rat.mul_pos (a := x - (inner - cell)) (b := x + (inner - cell))
        (by grind) (by grind)
      grind
  have along := Rat.mul_nonneg (a := inner - cell - x) (b := cell) (by grind) hc
  have spread := Rat.mul_nonneg (a := outer - inner) (b := outer + inner) (by grind) (by grind)
  grind

end Wear
