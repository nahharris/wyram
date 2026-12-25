import Noise

/-! How `Realms::air` in `worldgen/realms.rs` shares out the air among the realms, and
`Generator::air` in `worldgen/mod.rs` the share of each realm among its biomes. The sums in
the theorems are exact. The numbers in them are rounded after every operation, as in the
game. -/
namespace Air
open Noise

/-- The shares of the surface, the ocean, the underworld and the skies, from what `ramp`
gives for the last three. The surface takes over from an ocean or skies without biomes. -/
def shares (r : Rounding) (sea deep high : Rat) (ocean skies : Bool) : Rat × Rat × Rat × Rat :=
  let high := min high (r.round (1 - deep))
  let between := r.round (r.round (1 - deep) - high)
  let wet := min (r.round (between * sea)) between
  let surface := r.round (between - wet)
  let surface := if ocean then surface else r.round (surface + wet)
  let surface := if skies then surface else r.round (surface + high)
  (surface, if ocean then wet else 0, deep, if skies then high else 0)

/-- The computed sum of a list, which adds from the front. -/
def total (r : Rounding) : Rat → List Rat → Rat
  | sum, [] => sum
  | sum, e :: rest => total r (r.round (sum + e)) rest

/-- `weights` in Rust, after `exp` has told how near the climate of each biome is. -/
def weights (r : Rounding) (near : List Rat) : List Rat :=
  near.map fun e => r.round (e / total r 0 near)

/-- `air` in Rust: the part of the share of a realm that each of its biomes gets. -/
def parts (r : Rounding) (share : Rat) (near : List Rat) : List Rat :=
  if near.length = 1 then [share] else (weights r near).map fun w => r.round (w * share)

/-- The exact sum. -/
def sum : List Rat → Rat
  | [] => 0
  | e :: rest => e + sum rest

/-- What `exp` gives for a realm: numbers from 0 to 1. The nearest biome gets exactly 1,
as its own distance is taken from all of them. `Settings::valid` allows 32 biomes. -/
def Nearness (near : List Rat) : Prop :=
  near.length ≤ 32 ∧ (∀ e ∈ near, 0 ≤ e ∧ e ≤ 1) ∧ 1 ∈ near

variable (r : Rounding)

private theorem u_pos : 0 ≤ u := by unfold u; grind

private theorem inv_nonneg {s : Rat} (h : 0 ≤ s) : 0 ≤ s⁻¹ := by
  by_cases z : s = 0
  · subst z; rw [Rat.inv_zero]; exact Rat.le_refl
  · exact Rat.le_of_lt (Rat.inv_pos.mpr (by grind))

private theorem whole (k : Nat) (h : k ≤ 32) : r.round k = k := by
  have := r.coarse (k * 2 ^ 48) (by omega) (by omega)
  have same : (((k : Int) * 2 ^ 48 : Int) : Rat) / 2 ^ 48 = k := by
    have : ((k : Int) : Rat) = k := Rat.intCast_natCast k
    rw [Rat.intCast_mul, this]; grind
  rw [same] at this
  exact r.exact this

private theorem zero : r.round 0 = 0 := by simpa using whole r 0 (by decide)
private theorem one : r.round 1 = 1 := by simpa using whole r 1 (by decide)

private theorem total_near (near : List Rat) (fit : ∀ e ∈ near, 0 ≤ e ∧ e ≤ 1) :
    ∀ (k : Nat) (start : Rat), 0 ≤ start → start ≤ k → k + near.length ≤ 32 →
      Near (near.length * (2 * u)) (total r start near) (start + sum near) := by
  induction near with
  | nil => intro k start _ _ _; simp [total, sum, Near]; grind
  | cons e rest ih =>
    intro k start low high few
    have he := fit e (by simp)
    simp only [List.length_cons] at few ⊢
    have k32 : ((k + 1 : Nat) : Rat) ≤ (32 : Nat) := by exact_mod_cast (by omega : k + 1 ≤ 32)
    have c32 : ((32 : Nat) : Rat) = 32 := rfl
    have ck : ((k + 1 : Nat) : Rat) = k + 1 := by simp
    have cl : ((rest.length + 1 : Nat) : Rat) = rest.length + 1 := by simp
    have a := r.near_coarse (x := start + e) (by grind) (by grind)
    have low' := r.mono (x := 0) (y := start + e) (by grind)
    have high' := r.mono (x := start + e) (y := (k + 1 : Nat)) (by grind)
    rw [zero] at low'
    rw [whole r (k + 1) (by omega)] at high'
    have := ih (fun e h => fit e (by simp [h])) (k + 1) _ low' high' (by omega)
    simp only [total, sum]
    rw [cl]
    unfold Near at *; grind

private theorem total_big (near : List Rat) (fit : ∀ e ∈ near, 0 ≤ e ∧ e ≤ 1) :
    ∀ start : Rat, 0 ≤ start → (1 ≤ start ∨ 1 ∈ near) → 1 ≤ total r start near := by
  induction near with
  | nil => intro start _ h; simpa [total] using h
  | cons e rest ih =>
    intro start low h
    have he := fit e (by simp)
    have low' := r.mono (x := 0) (y := start + e) (by grind)
    rw [zero] at low'
    refine ih (fun e h => fit e (by simp [h])) _ low' ?_
    by_cases last : 1 ≤ start + e
    · left
      have := r.mono last
      rwa [one] at this
    · right
      rcases h with h | h
      · grind
      · rcases List.mem_cons.mp h with h | h
        · grind
        · exact h

/-- Rounding each number of a list changes its sum by at most `u` for each. -/
private theorem sum_near (f g : Rat → Rat) (near : List Rat) (h : ∀ e ∈ near, Near u (f e) (g e)) :
    Near (near.length * u) (sum (near.map f)) (sum (near.map g)) := by
  induction near with
  | nil => simp [sum, Near]; grind
  | cons e rest ih =>
    have a := h e (by simp)
    have b := ih fun e h' => h e (by simp [h'])
    have cl : ((rest.length + 1 : Nat) : Rat) = rest.length + 1 := by simp
    simp only [List.map_cons, sum, List.length_cons]
    rw [cl]
    unfold Near at *; grind

private theorem sum_mul (c : Rat) (near : List Rat) : sum (near.map (· * c)) = sum near * c := by
  induction near with
  | nil => simp [sum]
  | cons e rest ih => simp only [List.map_cons, sum, ih]; grind

private theorem length_le {near : List Rat} (h : near.length ≤ 32) :
    (0 : Rat) ≤ near.length ∧ (near.length : Rat) ≤ 32 :=
  ⟨by exact_mod_cast Nat.zero_le _, by exact_mod_cast h⟩

/-- **The weights add up to 1**, give or take `96 / 2^50`, and none is negative. -/
theorem weights_add_up {near : List Rat} (h : Nearness near) :
    Near (96 * u) (sum (weights r near)) 1 ∧ ∀ w ∈ weights r near, 0 ≤ w ∧ w ≤ 1 := by
  obtain ⟨few, fit, nearest⟩ := h
  have u0 := u_pos
  have big := total_big r near fit 0 (by grind) (.inr nearest)
  have close := total_near r near fit 0 0 (by grind) (by simp) (by omega)
  unfold weights
  generalize total r 0 near = t at big close
  have ti : t * t⁻¹ = 1 := Rat.mul_inv_cancel _ (by grind)
  have i0 : 0 ≤ t⁻¹ := inv_nonneg (by grind)
  have i1 : t⁻¹ ≤ 1 := by
    have := Rat.mul_nonneg (a := t - 1) (by grind) i0
    grind
  have range : ∀ e ∈ near, 0 ≤ e / t ∧ e / t ≤ 1 := by
    intro e he
    have := fit e he
    have := Rat.mul_nonneg this.1 i0
    have := Rat.mul_nonneg (a := 1 - e) (by grind) i0
    rw [Rat.div_def]; grind
  constructor
  · have a := sum_near (fun e => r.round (e / t)) (· * t⁻¹) near fun e he => by
      have := range e he
      have := r.near (x := e / t) (by grind) (by grind)
      rw [Rat.div_def e t] at this ⊢
      exact this
    rw [sum_mul] at a
    have len := length_le few
    have nu := Rat.mul_nonneg (a := 32 - (near.length : Rat)) (by grind) u0
    have up := Rat.mul_nonneg (a := t + 64 * u - sum near) (by unfold Near at close; grind) i0
    have down := Rat.mul_nonneg (a := sum near - t + 64 * u) (by unfold Near at close; grind) i0
    have small := Rat.mul_nonneg (a := 1 - t⁻¹) (b := 64 * u) (by grind) (by grind)
    unfold Near at *; grind
  · intro w hw
    obtain ⟨e, he, rfl⟩ := List.mem_map.mp hw
    have := range e he
    have a := r.mono this.1
    have b := r.mono this.2
    rw [zero] at a
    rw [one] at b
    exact ⟨a, b⟩

private theorem least_of {a b : Rat} (ha : 0 ≤ a) (hb : 0 ≤ b) : 0 ≤ min a b ∧ min a b ≤ b := by
  rw [Rat.min_def]
  split <;> grind

private theorem plus {x y : Rat} (hx : 0 ≤ x ∧ x ≤ 3) (hy : 0 ≤ y ∧ y ≤ 3) :
    Near u (r.round (x + y)) (x + y) ∧ 0 ≤ r.round (x + y) := by
  have b := r.mono (x := 0) (y := x + y) (by grind)
  rw [zero] at b
  exact ⟨r.near (x := x + y) (by grind) (by grind), b⟩

/-- The last steps of `shares`: `left` is what the underworld leaves, `between` what the
skies leave of that. -/
private theorem shares_near {deep left high between wet : Rat} (hd : 0 ≤ deep ∧ deep ≤ 1)
    (hh : 0 ≤ high ∧ high ≤ 1) (hw : (0 ≤ wet ∧ wet ≤ between) ∧ between ≤ 1)
    (hl : Near u left (1 - deep)) (hb : Near u between (left - high)) (ocean skies : Bool) :
    let dry := r.round (between - wet)
    let a := if ocean then dry else r.round (dry + wet)
    let a := if skies then a else r.round (a + high)
    let b := if ocean then wet else 0
    let d := if skies then high else 0
    Near (8 * u) (a + b + deep + d) 1 ∧
      (0 ≤ a ∧ a ≤ 2) ∧ (0 ≤ b ∧ b ≤ 2) ∧ (0 ≤ deep ∧ deep ≤ 2) ∧ (0 ≤ d ∧ d ≤ 2) := by
  dsimp only
  have u0 := u_pos
  have u1 : 1048576 * u ≤ 1 := by unfold u; grind
  have dry0 := r.mono (x := 0) (y := between - wet) (by grind)
  rw [zero] at dry0
  have rounded := r.near (x := between - wet) (by grind) (by grind)
  generalize r.round (between - wet) = dry at rounded dry0 ⊢
  have small : dry ≤ 1 + u := by unfold Near at rounded; grind
  have a := plus r (x := dry) (y := wet) ⟨dry0, by grind⟩ (by grind)
  have b := plus r (x := dry) (y := high) ⟨dry0, by grind⟩ (by grind)
  have sum : r.round (dry + wet) ≤ 1 + 2 * u := by unfold Near at *; grind
  have c := plus r (x := r.round (dry + wet)) (y := high) ⟨a.2, by grind⟩ (by grind)
  generalize r.round (dry + wet) = both at a c sum ⊢
  unfold Near at *
  obtain ⟨l1, l2⟩ := hl
  obtain ⟨b1, b2⟩ := hb
  obtain ⟨d1, d2⟩ := rounded
  obtain ⟨⟨a1, a2⟩, a3⟩ := a
  obtain ⟨⟨h1, h2⟩, h3⟩ := b
  obtain ⟨⟨c1, c2⟩, c3⟩ := c
  cases ocean <;> cases skies <;>
    simp only [ite_true, ite_false, Bool.false_eq_true] <;>
    refine ⟨⟨?_, ?_⟩, ⟨?_, ?_⟩, ⟨?_, ?_⟩, ⟨?_, ?_⟩, ?_, ?_⟩ <;> grind

/-- **The shares of the realms add up to 1**, give or take `8 / 2^50`, and none is
negative. -/
theorem shares_add_up {sea deep high : Rat} (hs : 0 ≤ sea ∧ sea ≤ 1) (hd : 0 ≤ deep ∧ deep ≤ 1)
    (hh : 0 ≤ high ∧ high ≤ 1) (ocean skies : Bool) :
    let (a, b, c, d) := shares r sea deep high ocean skies
    Near (8 * u) (a + b + c + d) 1 ∧
      (0 ≤ a ∧ a ≤ 2) ∧ (0 ≤ b ∧ b ≤ 2) ∧ (0 ≤ c ∧ c ≤ 2) ∧ (0 ≤ d ∧ d ≤ 2) := by
  have rest0 := r.mono (x := 0) (y := 1 - deep) (by grind)
  have rest1 := r.mono (x := 1 - deep) (y := 1) (by grind)
  rw [zero] at rest0
  rw [one] at rest1
  have rest := r.near (x := 1 - deep) (by grind) (by grind)
  simp only [shares]
  generalize r.round (1 - deep) = left at rest rest0 rest1 ⊢
  have top := least_of hh.1 rest0
  generalize min high left = high at top ⊢
  have mid0 := r.mono (x := 0) (y := left - high) (by grind)
  have mid1 := r.mono (x := left - high) (y := 1) (by grind)
  rw [zero] at mid0
  rw [one] at mid1
  have mid := r.near (x := left - high) (by grind) (by grind)
  generalize r.round (left - high) = between at mid mid0 mid1 ⊢
  have wet0 := r.mono (Rat.mul_nonneg mid0 hs.1)
  rw [zero] at wet0
  have low := least_of wet0 mid0
  generalize min (r.round (between * sea)) between = wet at low ⊢
  clear wet0 hs hh
  exact shares_near r hd (by grind) (by grind) rest mid ocean skies

/-- **The biomes of a realm get its whole share**, give or take `224 / 2^50`, and none gets
a negative part. -/
theorem parts_add_up {near : List Rat} (h : Nearness near) {share : Rat}
    (hs : 0 ≤ share ∧ share ≤ 2) :
    Near (224 * u) (sum (parts r share near)) share ∧ ∀ w ∈ parts r share near, 0 ≤ w := by
  have u0 := u_pos
  unfold parts
  split
  · simp [sum, Near]; grind
  obtain ⟨close, range⟩ := weights_add_up r h
  have few : (weights r near).length ≤ 32 := by simpa [weights] using h.1
  generalize weights r near = ws at close range few
  constructor
  · have a := sum_near (fun w => r.round (w * share)) (· * share) ws fun w hw => by
      have := range w hw
      have := Rat.mul_nonneg this.1 hs.1
      have := Rat.mul_nonneg (a := 1 - w) (b := share) (by grind) hs.1
      exact r.near (by grind) (by grind)
    rw [sum_mul] at a
    have len := length_le few
    have nu := Rat.mul_nonneg (a := 32 - (ws.length : Rat)) (by grind) u0
    have up := Rat.mul_nonneg (a := 1 + 96 * u - sum ws) (by unfold Near at close; grind) hs.1
    have down := Rat.mul_nonneg (a := sum ws - 1 + 96 * u) (by unfold Near at close; grind) hs.1
    have small := Rat.mul_nonneg (a := 2 - share) (b := 96 * u) (by grind) (by grind)
    unfold Near at *; grind
  · intro w hw
    obtain ⟨e, he, rfl⟩ := List.mem_map.mp hw
    have := r.mono (Rat.mul_nonneg (range e he).1 hs.1)
    rwa [zero] at this

/-- The realms with their shares and biomes, as `air` lists them. -/
def all (realms : List (Rat × List Rat)) : List Rat :=
  realms.flatMap fun (share, near) => parts r share near

private theorem sum_append (a b : List Rat) : sum (a ++ b) = sum a + sum b := by
  induction a with
  | nil => simp [sum, Rat.zero_add]
  | cons e rest ih => simp only [List.cons_append, sum, ih]; grind

private theorem realms_add_up (realms : List (Rat × List Rat)) (few : realms.length ≤ 4)
    (fit : ∀ s ∈ realms, (0 ≤ s.1 ∧ s.1 ≤ 2) ∧ Nearness s.2)
    (shares : Near (8 * u) (sum (realms.map (·.1))) 1) :
    Near (1 / 2 ^ 40) (sum (all r realms)) 1 ∧ ∀ w ∈ all r realms, 0 ≤ w := by
  have u0 := u_pos
  have close : Near (realms.length * (224 * u)) (sum (all r realms)) (sum (realms.map (·.1))) := by
    clear shares few
    induction realms with
    | nil => simp [all, sum, Near]; grind
    | cons s rest ih =>
      have a := (parts_add_up r (fit s (by simp)).2 (fit s (by simp)).1).1
      have b := ih fun s h => fit s (by simp [h])
      have cl : ((rest.length + 1 : Nat) : Rat) = rest.length + 1 := by simp
      simp only [all, List.flatMap_cons, List.map_cons, sum, sum_append, List.length_cons] at b ⊢
      rw [cl]
      unfold Near at *; grind
  constructor
  · have len : (realms.length : Rat) ≤ 4 := by exact_mod_cast few
    have nu := Rat.mul_nonneg (a := 4 - (realms.length : Rat)) (by grind) u0
    have : (1 : Rat) / 2 ^ 40 = 1024 * u := by unfold u; grind
    rw [this]
    clear this
    unfold Near at *; grind
  · intro w hw
    obtain ⟨s, hs, hw⟩ := List.mem_flatMap.mp hw
    exact (parts_add_up r (fit s hs).2 (fit s hs).1).2 w hw

/-- **The air is shared out completely.** The parts of all biomes add up to 1, give or take
`2^-40`, and none is negative. A realm without biomes is `none`. The surface always has
some. Without an underworld its ramp is 0. -/
theorem adds_up {sea deep high : Rat} (hs : 0 ≤ sea ∧ sea ≤ 1) (hd : 0 ≤ deep ∧ deep ≤ 1)
    (hh : 0 ≤ high ∧ high ≤ 1) (surface : List Rat) (ocean underworld skies : Option (List Rat))
    (h0 : Nearness surface) (h1 : ∀ n ∈ ocean, Nearness n) (h2 : ∀ n ∈ underworld, Nearness n)
    (h3 : ∀ n ∈ skies, Nearness n) (none : underworld = none → deep = 0) :
    let (a, b, c, d) := shares r sea deep high ocean.isSome skies.isSome
    let air := all r ([(a, surface)] ++ (ocean.map (b, ·)).toList ++
      (underworld.map (c, ·)).toList ++ (skies.map (d, ·)).toList)
    Near (1 / 2 ^ 40) (sum air) 1 ∧ ∀ w ∈ air, 0 ≤ w := by
  have shared := shares_add_up r hs hd hh ocean.isSome skies.isSome
  have b0 : ocean = .none → (shares r sea deep high ocean.isSome skies.isSome).2.1 = 0 := by
    rintro rfl; simp [shares]
  have c0 : (shares r sea deep high ocean.isSome skies.isSome).2.2.1 = deep := rfl
  have d0 : skies = .none → (shares r sea deep high ocean.isSome skies.isSome).2.2.2 = 0 := by
    rintro rfl; simp [shares]
  generalize shares r sea deep high ocean.isSome skies.isSome = s at shared b0 c0 d0 ⊢
  obtain ⟨a, b, c, d⟩ := s
  simp only at shared b0 c0 d0 ⊢
  apply realms_add_up
  · cases ocean <;> cases underworld <;> cases skies <;> simp
  · cases ocean <;> cases underworld <;> cases skies <;> simp_all
  · cases ocean <;> cases underworld <;> cases skies <;>
      simp only [Option.map, Option.toList, List.append_nil, List.nil_append, List.cons_append,
        List.map_cons, List.map_nil, sum] <;> unfold Near at * <;> grind

/-- Such realms exist. -/
theorem some_realms : Nearness [1, 1 / 2] := by
  refine ⟨by decide, ?_, by simp⟩
  intro e he
  simp only [List.mem_cons, List.not_mem_nil, or_false] at he
  rcases he with rfl | rfl <;> grind

end Air
