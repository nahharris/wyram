module

public import Numbers
public import Elixir.Wyram.Character.Motion

-- No ability can make a creature faster than its body allows. This is about the functions that the
-- engine runs on every velocity: `limit/2`, and through it `integrate/3` and `redirect/7`.
@[expose] public section

namespace Limits

open Lynx Lynx.Term Lynx.Term.FiniteFloat Numbers

/-- What the body says about its speed. `most` limits it sideways and up, `fall` down. -/
structure Body (body : Term) (most fall : Rat) : Prop where
  speed : ∃ t, Has body "max_speed" t ∧ Num t most
  falling : ∃ t, Has body "max_fall_speed" t ∧ Num t fall
  -- `Wyram.Character.Body` checks both.
  range : 1 / 100 ≤ most ∧ most ≤ 100 ∧ 1 / 100 ≤ fall ∧ fall ≤ 100

/-- `to` is `y`, or the limit that `y` is beyond. -/
def Clamped (most fall y to : Rat) : Prop :=
  -fall ≤ to ∧ to ≤ most ∧ (to = y ∨ y < -fall ∧ to = -fall ∨ most < y ∧ to = most)

theorem clamp {body v r : Term} {most fall y : Rat} (limits : Body body most fall) (hv : Num v y)
    (h : Elixir.Wyram.Character.Motion.«clamp/2» v body = .ok r) :
    ∃ s, Num r s ∧ Clamped most fall y s := by
  obtain ⟨⟨m, hm, nm⟩, ⟨f, hf, nf⟩, range⟩ := limits
  unfold Has at hm hf
  simp only [Elixir.Wyram.Character.Motion.«clamp/2», hm, hf, Except.pure_eq_ok, Except.ok_bind,
    Except.bind_eq_ok] at h
  obtain ⟨n, hn, a, ha, b, hb, h⟩ := h
  have nn := neg_num nf hn
  rw [max_num hv nn] at ha
  cases ha
  rw [min_num (.ite hv nn) nm] at hb
  cases hb
  obtain ⟨s, rfl, value⟩ := div_one (.ite (.ite hv nn) nm) h
  refine ⟨_, num_float s, ?_⟩
  rw [value]
  unfold Clamped
  grind

/-- The squared speed that the root stands for is no more than the square of the root, nearly. -/
theorem size {x z a b s v : Rat} (ha : Near (x * x) a) (hb : Near (z * z) b)
    (hs : Near (a + b) s) (hv : Root s v) :
    x * x + z * z ≤ v * v * (1 + 1 / 2 ^ 50) + 1 / 2 ^ 99 := by
  have px := square_nonneg x
  have pz := square_nonneg z
  have ea := ha.error (x * x + z * z + 1 / 2 ^ 100) (by grind) (by grind) (by grind)
  have eb := hb.error (x * x + z * z + 1 / 2 ^ 100) (by grind) (by grind) (by grind)
  have es := hs.error (2 * (x * x + z * z + 1 / 2 ^ 100)) (by grind) (by grind) (by grind)
  have low := hv.low
  clear ha hb hs hv
  grind

/-- Scaling a velocity down by the limit over its size keeps it within the limit, nearly. -/
theorem scaled {x z v k most A C : Rat} (range : 1 / 100 ≤ most) (fast : most < v) (sane : v ≤ 2 ^ 22)
    (speed : x * x + z * z ≤ v * v * (1 + 1 / 2 ^ 50) + 1 / 2 ^ 99)
    (hk : Near (most / v) k) (hA : Near (x * k) A) (hC : Near (z * k) C) :
    A * A + C * C ≤ most * most * (1 + 1 / 2 ^ 47) := by
  have pv : 0 < v := by grind
  have q : most / v * v = most := Rat.div_mul_cancel (by grind)
  have q0 : 0 ≤ most / v := by
    exact div_nonneg (by grind) pv
  generalize most / v = w at hk q q0
  have k0 : 0 ≤ k := hk.nonneg q0
  have ek := (hk.error (w + 1 / 2 ^ 100) (by grind) (by grind) (by grind)).2
  have kv := Rat.mul_le_mul_of_nonneg_right ek (Rat.le_of_lt pv)
  have small : k * v ≤ most * (1 + 1 / 2 ^ 52) := by grind
  have kv0 : 0 ≤ k * v := Rat.mul_nonneg k0 (Rat.le_of_lt pv)
  have square := mul_le kv0 small kv0 small
  have k1 : k ≤ 2 := by
    apply Decidable.byContradiction
    intro big
    have := Rat.mul_pos (show 0 < k - 2 by grind) pv
    grind
  have kk := mul_le k0 k1 k0 k1
  have m2 := mul_le (show (0 : Rat) ≤ 1 / 100 by grind) range (show (0 : Rat) ≤ 1 / 100 by grind) range
  have total := Rat.mul_le_mul_of_nonneg_right speed (square_nonneg k)
  have bound : x * k * (x * k) + z * k * (z * k) ≤ most * most * (1 + 1 / 2 ^ 48) := by grind
  clear total kk square kv ek small hk speed
  have px := square_nonneg (x * k)
  have pz := square_nonneg (z * k)
  have lx := abs_le_of_square (p := x * k) (P := 2 * most) (by grind) (by grind)
  have lz := abs_le_of_square (p := z * k) (P := 2 * most) (by grind) (by grind)
  have eA := hA.error (2 * most) (by grind) (by grind) lx.2
  have eC := hC.error (2 * most) (by grind) (by grind) lz.2
  generalize x * k = p at *
  generalize z * k = r at *
  have a1 := mul_abs_le (p := p) (e := A - p) (P := 2 * most) (E := 2 * most / 2 ^ 53) (by grind) (by grind)
  have a2 := mul_abs_le (p := A - p) (e := A - p) (P := 2 * most / 2 ^ 53) (E := 2 * most / 2 ^ 53) (by grind) (by grind)
  have c1 := mul_abs_le (p := r) (e := C - r) (P := 2 * most) (E := 2 * most / 2 ^ 53) (by grind) (by grind)
  have c2 := mul_abs_le (p := C - r) (e := C - r) (P := 2 * most / 2 ^ 53) (E := 2 * most / 2 ^ 53) (by grind) (by grind)
  clear hA hC eA eC lx lz
  grind

/-- A velocity as abilities may give it: `Wyram.Character.Plain` lets no larger numbers through. -/
structure Vector (term : Term) (x y z : Rat) : Prop where
  parts : ∃ a b c, term = .tuple ⟨[a, b, c]⟩ ∧ Num a x ∧ Num b y ∧ Num c z

def Sane (x : Rat) : Prop := -1000000 ≤ x ∧ x ≤ 1000000

/-- A velocity that the body can have. -/
def Within (most fall x y z : Rat) : Prop :=
  -fall ≤ y ∧ y ≤ most ∧ x * x + z * z ≤ most * most * (1 + 1 / 2 ^ 47)

theorem limit {velocity body r : Term} {most fall x y z : Rat} (limits : Body body most fall)
    (hv : Vector velocity x y z) (sx : Sane x) (sz : Sane z)
    (h : Elixir.Wyram.Character.Motion.«limit/2» velocity body = .ok r) :
    ∃ x' y' z', Vector r x' y' z' ∧ Within most fall x' y' z' ∧ Clamped most fall y y' := by
  obtain ⟨a, b, c, rfl, na, nb, nc⟩ := hv.parts
  have ⟨⟨m, hm, nm⟩, _, range⟩ := limits
  unfold Has at hm
  unfold Sane at sx sz
  have xx := mul_abs_le (P := 1000000) (E := 1000000) sx sx
  have zz := mul_abs_le (P := 1000000) (E := 1000000) sz sz
  simp only [Elixir.Wyram.Character.Motion.«limit/2», hm, Except.pure_eq_ok, Except.ok_bind,
    Except.bind_eq_ok] at h
  obtain ⟨aa, haa, cc, hcc, s, hs, v, hv, g, ⟨t, ht, hg⟩, A, hA, B, hB, C, hC, h⟩ := h
  cases h
  obtain ⟨aa, naa, raa⟩ := mul_near na na haa (by grind) (by grind)
  obtain ⟨cc, ncc, rcc⟩ := mul_near nc nc hcc (by grind) (by grind)
  have eaa := raa.error 1000000000000 (by grind) (by grind) (by grind)
  have ecc := rcc.error 1000000000000 (by grind) (by grind) (by grind)
  obtain ⟨s, ns, rs⟩ := add_near naa ncc hs (by grind) (by grind)
  have es := rs.error 3000000000000 (by grind) (by grind) (by grind)
  obtain ⟨v, nv, rv⟩ := sqrt_root ns hv
  have speed := size raa rcc rs rv
  obtain ⟨B, nB, clamped⟩ := clamp limits nb hB
  have sane := (abs_le_of_square (p := v) (P := 2 ^ 22) (by decide) (by have := rv.high; grind)).2
  rw [gt_num nv nm] at ht
  cases ht
  by_cases fast : most < v
  · simp only [fast, ite_true, Term.true, hm, Except.pure_eq_ok, Except.ok_bind] at hg
    obtain ⟨-, k, nk, rk⟩ := div_near nm nv hg
    have k1 : -2 ≤ k ∧ k ≤ 2 := by
      have pv : 0 < v := by grind
      have q : most / v * v = most := Rat.div_mul_cancel (by grind)
      have q0 : 0 ≤ most / v := div_nonneg (by grind) pv
      have q1 : most / v ≤ 1 := by
        apply Decidable.byContradiction
        intro big
        have := Rat.mul_pos (show 0 < most / v - 1 by grind) pv
        grind
      have := rk.error 1 (by grind) (by grind) q1
      grind
    have xk := mul_abs_le (P := 1000000) (E := 2) sx k1
    have zk := mul_abs_le (P := 1000000) (E := 2) sz k1
    obtain ⟨A, nA, rA⟩ := mul_near na nk hA (by grind) (by grind)
    obtain ⟨C, nC, rC⟩ := mul_near nc nk hC (by grind) (by grind)
    refine ⟨A, B, C, ⟨_, _, _, rfl, nA, nB, nC⟩, ⟨clamped.1, clamped.2.1, ?_⟩, clamped⟩
    exact scaled range.1 fast sane speed rk rA rC
  · simp only [fast, ite_false, Term.false] at hg
    cases hg
    have one := num_one
    generalize Term.float ⟨false, 1023, 0⟩ = unit at hA hC one
    obtain ⟨A, nA, rA⟩ := mul_near na one hA (by grind) (by grind)
    obtain ⟨C, nC, rC⟩ := mul_near nc one hC (by grind) (by grind)
    have eA : A = x := Rat.le_antisymm (rA.le na (by grind)) (rA.ge na (by grind))
    have eC : C = z := Rat.le_antisymm (rC.le nc (by grind)) (rC.ge nc (by grind))
    subst eA eC
    refine ⟨_, B, _, ⟨_, _, _, rfl, nA, nB, nC⟩, ⟨clamped.1, clamped.2.1, ?_⟩, clamped⟩
    have := mul_le rv.nonneg (Rat.not_lt.mp fast) rv.nonneg (Rat.not_lt.mp fast)
    have := mul_le (show (0 : Rat) ≤ 1 / 100 by grind) range.1 (show (0 : Rat) ≤ 1 / 100 by grind) range.1
    grind

/-- The length of a step, 0.02 seconds in the engine. -/
def Short (dt : Rat) : Prop := 1 / 100 ≤ dt ∧ dt ≤ 1 / 20

/-- How far rounding can put a height off in one step. -/
def slack : Rat := 1 / 2 ^ 26

/-- The velocity after a step is within the limits, and the way up fits it: it follows the mean of
the speeds before and after, and gravity takes its part unless that would pass the fall limit. -/
theorem integrate {motion body velocity gravity dt r : Term} {most fall x y z g d : Rat}
    (limits : Body body most fall)
    (hm : getMapKeys [.atom "__struct__"] motion = [.atom "Elixir.Wyram.Character.Motion"])
    (hb : getMapKeys [.atom "__struct__"] body = [.atom "Elixir.Wyram.Character.Body"])
    (hv : Has motion "velocity" velocity) (hg : Has motion "gravity" gravity)
    (nv : Vector velocity x y z) (sx : Sane x) (sz : Sane z)
    (ng : Num gravity g) (sg : Sane g) (nd : Num dt d) (short : Short d)
    (h : Elixir.Wyram.Character.Motion.«integrate/3» motion body dt = .ok r) :
    ∃ v by' x' y' z' dx dy dz start, r = .tuple ⟨[v, by']⟩ ∧ Vector v x' y' z' ∧
      Within most fall x' y' z' ∧ Vector by' dx dy dz ∧
      Clamped most fall y start ∧
      (∃ free, start - g * d - slack ≤ free ∧ free ≤ start - g * d + slack ∧
        Clamped most fall free y') ∧
      (start + y') / 2 * d - slack ≤ dy ∧ dy ≤ (start + y') / 2 * d + slack := by
  have range := limits.range
  unfold Has at hv hg
  unfold Sane at sx sz sg
  unfold Short at short
  unfold slack
  simp only [Elixir.Wyram.Character.Motion.«integrate/3», hm, hb, hv, hg, Except.pure_eq_ok,
    Except.ok_bind, Except.bind_eq_ok] at h
  obtain ⟨limited, hl, h⟩ := h
  obtain ⟨x', start, z', ⟨a, b, c, rfl, na, nb, nc⟩, within, clamped⟩ := limit limits nv sx sz hl
  simp only [Except.bind_eq_ok] at h
  have nhalf := num_half
  generalize Term.float ⟨false, 1022, 0⟩ = one_half at h nhalf
  obtain ⟨pull, hpull, free, hfree, v, hv', dx, hdx, sum, hsum, half, hhalf, dy, hdy, dz, hdz, h⟩ := h
  cases h
  have gd := mul_abs_le (P := 1000000) (E := 1) sg (show -1 ≤ d ∧ d ≤ 1 by grind)
  obtain ⟨pull, npull, rpull⟩ := mul_near ng nd hpull (by grind) (by grind)
  have epull := rpull.error 1000000 (by grind) (by grind) (by grind)
  have ws := within.1
  have ws' := within.2.1
  obtain ⟨free, nfree, rfree⟩ := sub_near nb npull hfree (by grind) (by grind)
  have efree := rfree.error 2000000 (by grind) (by grind) (by grind)
  obtain ⟨y', ny, cy⟩ := clamp limits nfree hv'
  have big := mul_le (Rat.le_refl (a := (0 : Rat))) (show 0 ≤ most by grind) Rat.le_refl (show (0:Rat) ≤ most by grind)
  have xz := within.2.2
  have p1 := square_nonneg x'
  have p2 := square_nonneg z'
  have mm := mul_le (show 0 ≤ most by grind) range.2.1 (show 0 ≤ most by grind) range.2.1
  have lx := abs_le_of_square (p := x') (P := 200) (by grind) (by grind)
  have lz := abs_le_of_square (p := z') (P := 200) (by grind) (by grind)
  have xd := mul_abs_le (P := 200) (E := 1) lx (show -1 ≤ d ∧ d ≤ 1 by grind)
  have zd := mul_abs_le (P := 200) (E := 1) lz (show -1 ≤ d ∧ d ≤ 1 by grind)
  obtain ⟨dx, ndx, -⟩ := mul_near na nd hdx (by grind) (by grind)
  obtain ⟨dz, ndz, -⟩ := mul_near nc nd hdz (by grind) (by grind)
  have cy' : -fall ≤ y' ∧ y' ≤ most := ⟨cy.1, cy.2.1⟩
  obtain ⟨sum, nsum, rsum⟩ := add_near nb ny hsum (by grind) (by grind)
  have esum := rsum.error 200 (by grind) (by grind) (by grind)
  obtain ⟨half, nh, rhalf⟩ := mul_near nsum nhalf hhalf (by grind) (by grind)
  have ehalf := rhalf.error 200 (by grind) (by grind) (by grind)
  have hd := mul_abs_le (P := 200) (E := 1) (show -200 ≤ half ∧ half ≤ 200 by grind) (show -1 ≤ d ∧ d ≤ 1 by grind)
  obtain ⟨dy, ndy, rdy⟩ := mul_near nh nd hdy (by grind) (by grind)
  have edy := rdy.error 200 (by grind) (by grind) (by grind)
  have off := mul_abs_le (p := half - (start + y') / 2) (e := d) (P := 1 / 2 ^ 40) (E := 1) (by grind) (by grind)
  refine ⟨_, _, x', y', z', dx, dy, dz, start, rfl, ⟨_, _, _, rfl, na, ny, nc⟩, ⟨cy.1, cy.2.1, xz⟩,
    ⟨_, _, _, rfl, ndx, ndy, ndz⟩, clamped, ⟨free, by grind, by grind, cy⟩, ?_, ?_⟩ <;> grind

/-- `Motion.redirect/7`: a step that ends elsewhere, such as on a rope, keeps the limits too. The place
is within 1000 blocks. -/
theorem redirect {vx old vz e by' f x y z to_x to_y to_z contact body dt hx hy hz ax ay az r : Term}
    {most fall u v w b px py pz tx ty tz d : Rat} (limits : Body body most fall)
    (hb : Has contact "blocked" (.tuple ⟨[hx, hy, hz]⟩))
    (hp : Has contact "position" (.tuple ⟨[ax, ay, az]⟩))
    (nu : Num vx u) (nv : Num old v) (nw : Num vz w) (within : Within most fall u v w)
    (nb : Num by' b) (sb : -100 ≤ b ∧ b ≤ 100)
    (nx : Num x px) (ny : Num y py) (nz : Num z pz) (ntx : Num to_x tx) (nty : Num to_y ty) (ntz : Num to_z tz)
    (near : (-1000 ≤ tx - px ∧ tx - px ≤ 1000) ∧ (-1000 ≤ ty - py ∧ ty - py ≤ 1000) ∧
      (-1000 ≤ tz - pz ∧ tz - pz ≤ 1000))
    (nd : Num dt d) (short : Short d)
    (h : Elixir.Wyram.Character.Motion.«redirect/7» (.tuple ⟨[vx, old, vz]⟩) (.tuple ⟨[e, by', f]⟩)
      (.tuple ⟨[x, y, z]⟩) (.tuple ⟨[to_x, to_y, to_z]⟩) contact body dt = .ok r) :
    ∃ velocity way x' y' z', r = .tuple ⟨[velocity, way]⟩ ∧ Vector velocity x' y' z' ∧
      Within most fall x' y' z' := by
  have range := limits.range
  unfold Short at short
  unfold Has at hb hp
  have mm := mul_le (show 0 ≤ most by grind) range.2.1 (show 0 ≤ most by grind) range.2.1
  have su := abs_le_of_square (p := u) (P := 200) (by grind) (by have := within.2.2; grind [square_nonneg w])
  have sw := abs_le_of_square (p := w) (P := 200) (by grind) (by have := within.2.2; grind [square_nonneg u])
  have pace : ∀ {a b' q q' : Term} {i j : Rat}, Num a i → Num b' j → -1000 ≤ i - j → i - j ≤ 1000 →
      Erlang.erlang.«-/2» a b' = .ok q → Erlang.erlang.«//2» q dt = .ok q' →
      ∃ k, Num q' k ∧ -200000 ≤ k ∧ k ≤ 200000 := by
    intro a b' q q' i j na nb' low high hq hq'
    obtain ⟨q, nq, rq⟩ := sub_near na nb' hq (by grind) (by grind)
    have eq := rq.error 1000 (by grind) low high
    obtain ⟨-, k, nk, rk⟩ := div_near nq nd hq'
    have quotient : q / d * d = q := Rat.div_mul_cancel (by grind)
    generalize q / d = part at rk quotient
    have wide : -150000 ≤ part ∧ part ≤ 150000 := by
      constructor <;> apply Decidable.byContradiction <;> intro far
      · have := Rat.mul_nonneg (show 0 ≤ -150000 - part by grind) (show 0 ≤ d - 1 / 100 by grind)
        grind
      · have := Rat.mul_nonneg (show 0 ≤ part - 150000 by grind) (show 0 ≤ d - 1 / 100 by grind)
        grind
    have ek := rk.error 150000 (by grind) wide.1 wide.2
    exact ⟨k, nk, by grind, by grind⟩
  simp only [Elixir.Wyram.Character.Motion.«redirect/7», hb, hp, Except.pure_eq_ok, Except.ok_bind,
    Except.bind_eq_ok] at h
  obtain ⟨vx', hvx, vz', hvz, way, hway, up, hup, limited, hl, h⟩ := h
  obtain ⟨u', nu', su'⟩ : ∃ k, Num vx' k ∧ -200000 ≤ k ∧ k ≤ 200000 := by
    obtain ⟨kept, -, hvx⟩ := hvx
    simp only [Except.guard_ok] at hvx
    split at hvx
    · simp only [Except.bind_eq_ok] at hvx
      obtain ⟨q, hq, hvx⟩ := hvx
      exact pace ntx nx near.1.1 near.1.2 hq hvx
    · cases hvx
      exact ⟨u, nu, by grind, by grind⟩
  obtain ⟨w', nw', sw'⟩ : ∃ k, Num vz' k ∧ -200000 ≤ k ∧ k ≤ 200000 := by
    obtain ⟨kept, -, hvz⟩ := hvz
    simp only [Except.guard_ok] at hvz
    split at hvz
    · simp only [Except.bind_eq_ok] at hvz
      obtain ⟨q, hq, hvz⟩ := hvz
      exact pace ntz nz near.2.2.1 near.2.2.2 hq hvz
    · cases hvz
      exact ⟨w, nw, by grind, by grind⟩
  obtain ⟨up', nup, sup⟩ := pace nty ny near.2.1.1 near.2.1.2 hway hup
  obtain ⟨x', y', z', ⟨a, b', c, rfl, na, nb', nc⟩, inside, -⟩ :=
    limit limits ⟨_, _, _, rfl, nu', nup, nw'⟩ (by unfold Sane; grind) (by unfold Sane; grind) hl
  simp only [Except.bind_eq_ok] at h
  obtain ⟨⟨vy, dy⟩, hvy, p, -, q, -, h⟩ := h
  cases h
  obtain ⟨y'', nvy, low, high⟩ : ∃ k, Num vy k ∧ -fall ≤ k ∧ k ≤ most := by
    obtain ⟨kept, -, hvy⟩ := hvy
    have same : -fall ≤ v ∧ v ≤ most := ⟨within.1, within.2.1⟩
    obtain ⟨c, hc⟩ := truthy kept
    simp only [hc, Except.guard_ok] at hvy
    cases c with
    | true =>
      cases hvy
      exact ⟨v, nv, same⟩
    | false =>
      obtain ⟨below, -, hvy⟩ := peel hvy
      obtain ⟨c, hc⟩ := truthy below
      simp only [hc, Except.guard_ok] at hvy
      cases c with
      | true =>
        obtain ⟨_, -, hvy⟩ := peel hvy
        obtain ⟨_, -, hvy⟩ := peel hvy
        cases hvy
        exact ⟨v, nv, same⟩
      | false =>
        obtain ⟨sum, hsum, hvy⟩ := peel hvy
        obtain ⟨rate, hrate, hvy⟩ := peel hvy
        obtain ⟨rest, hrest, hvy⟩ := peel hvy
        obtain ⟨clamped, hclamped, hvy⟩ := peel hvy
        obtain ⟨_, -, hvy⟩ := peel hvy
        cases hvy
        have up1 := inside.1
        have up2 := inside.2.1
        obtain ⟨sum, nsum, rsum⟩ := add_near nv nb' hsum (by grind) (by grind)
        have esum := rsum.error 200 (by grind) (by grind) (by grind)
        obtain ⟨-, rate, nrate, rrate⟩ := div_near nb nd hrate
        have quotient : b / d * d = b := Rat.div_mul_cancel (by grind)
        generalize b / d = part at rrate quotient
        have wide : -10000 ≤ part ∧ part ≤ 10000 := by
          constructor <;> apply Decidable.byContradiction <;> intro far
          · have := Rat.mul_nonneg (show 0 ≤ -10000 - part by grind) (show 0 ≤ d - 1 / 100 by grind)
            grind
          · have := Rat.mul_nonneg (show 0 ≤ part - 10000 by grind) (show 0 ≤ d - 1 / 100 by grind)
            grind
        have erate := rrate.error 10000 (by grind) wide.1 wide.2
        obtain ⟨rest, nrest, -⟩ := sub_near nsum nrate hrest (by grind) (by grind)
        obtain ⟨k, nk, ck⟩ := clamp limits nrest hclamped
        exact ⟨k, nk, ck.1, ck.2.1⟩
  exact ⟨_, _, x', y'', z', rfl, ⟨_, _, _, rfl, na, nvy, nc⟩, low, high, inside.2.2⟩

end Limits
