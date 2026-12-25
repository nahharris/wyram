module

public import Limits
public import Elixir.Wyram.Ability.Hang
public import Elixir.Wyram.Ability.Jump
public import Elixir.Wyram.Ability.Scramble

-- The speeds upward that jumping, hanging and scrambling propose, and how high they lead.
@[expose] public section

namespace Rise

open Lynx Lynx.Term Lynx.Term.FiniteFloat Numbers Limits

/-- The gravity of a body here. The player has 36. -/
def Heavy (g : Rat) : Prop := 1 ≤ g ∧ g ≤ 1000

/-- The root of `2 * g * h` leads up to `h`. -/
theorem speed_up {g two h p v : Rat} (sg : Heavy g) (sh : 0 ≤ h ∧ h ≤ 128)
    (rt : Near (2 * g) two) (rp : Near (two * h) p) (rv : Root p v) :
    v * v ≤ 2 * g * (h + 1 / 2 ^ 30) := by
  unfold Heavy at sg
  have et := rt.error (2 * g) (by grind) (by grind) (by grind)
  have m := mul_le (show 0 ≤ two by grind) et.2 sh.1 (Rat.le_refl (a := h))
  have m0 := Rat.mul_nonneg (show 0 ≤ two by grind) sh.1
  have gh := Rat.mul_nonneg (show 0 ≤ g by grind) sh.1
  have top := Rat.mul_le_mul_of_nonneg_left sh.2 (show 0 ≤ g by grind)
  have ep := rp.error (two * h + 1 / 2 ^ 100) (by grind) (by grind) (by grind)
  have high := rv.high
  clear rt rp rv
  grind

/-- How far the edge is above the feet, if it is. -/
def rest (y t : Rat) : Rat := if y ≤ t then t - y else 0

/-- `Hang.leap/1`: a leap from an edge ends below it. -/
theorem leap {turn creature settings state edge motion a feet c lh top gravity r : Term} {y t g l : Rat}
    (hc : Has turn "creature" creature) (hs : Has turn "settings" settings)
    (hst : Has turn "state" state) (hm : Has turn "motion" motion)
    (hp : Has creature "position" (.tuple ⟨[a, feet, c]⟩)) (he : Has state "edge" edge)
    (ht : Has edge "top" top) (hl : Has settings "leap_height" lh) (hg : Has motion "gravity" gravity)
    (ny : Num feet y) (sy : Sane y) (nt : Num top t) (st : Sane t) (ng : Num gravity g) (sg : Heavy g)
    (nl : Num lh l) (sl : 0 ≤ l ∧ l ≤ 100)
    (h : Elixir.Wyram.Ability.Hang.«leap/1» turn = .ok r) :
    ∃ v, Num r v ∧ 0 ≤ v ∧ v * v ≤ 2 * g * (rest y t + slack) := by
  have three := hc.cons (hs.cons hst)
  unfold Has at hc hs hst hm hp he ht hl hg
  unfold Sane at sy st
  have sg' := sg
  unfold Heavy at sg'
  simp only [Elixir.Wyram.Ability.Hang.«leap/1», three, hm, hp, he, ht, hl, hg, Except.pure_eq_ok,
    Except.ok_bind, Except.bind_eq_ok] at h
  obtain ⟨part, npart, spart⟩ : ∃ e, Num (.float ⟨false, 1022, 3602879701896397⟩) e ∧ 0 ≤ e ∧ e ≤ 1 :=
    ⟨_, num_float _, by decide +kernel, by decide +kernel⟩
  generalize Term.float ⟨false, 1022, 3602879701896397⟩ = ninety at h npart
  have nought := num_nought
  generalize Term.float ⟨false, 0, 0⟩ = zero at h nought
  obtain ⟨way, hway, some, hsome, low, hlow, height, hheight, pull, hpull, two, htwo, p, hp', h⟩ := h
  -- What a liquid leaves of the weight, which is more than nothing here.
  rw [max_num nought ng] at hpull
  cases hpull
  have ng := Num.ite (p := g ≤ 0) nought ng
  rw [show (if g ≤ 0 then 0 else g) = g by grind] at ng
  obtain ⟨way, nway, rway⟩ := sub_near nt ny hway (by grind) (by grind)
  have eway := rway.error 2000000 (by grind) (by grind) (by grind)
  have up := Rat.mul_nonneg spart.1 (show 0 ≤ 3000000 - way by grind)
  have down := Rat.mul_nonneg spart.1 (show 0 ≤ way + 3000000 by grind)
  obtain ⟨some, nsome, rsome⟩ := mul_near nway npart hsome (by grind) (by grind)
  have esome := rsome.error 3000000 (by grind) (by grind) (by grind)
  rw [min_num nl nsome] at hlow
  cases hlow
  rw [max_num (.ite nl nsome) nought] at hheight
  cases hheight
  have nheight := Num.ite (p := 0 ≤ if l ≤ some then l else some) (Num.ite (p := l ≤ some) nl nsome) nought
  have least : way * part ≤ rest y t + 1 / 2 ^ 31 := by
    unfold rest
    by_cases positive : 0 ≤ way
    · have := Rat.mul_nonneg positive (show 0 ≤ 1 - part by grind)
      split <;> grind
    · have := Rat.mul_nonneg spart.1 (show 0 ≤ -way by grind)
      split <;> grind
  have positive : 0 ≤ rest y t := by unfold rest; split <;> grind
  obtain ⟨sh, small⟩ : (0 ≤ (if 0 ≤ (if l ≤ some then l else some) then (if l ≤ some then l else some) else 0) ∧
      (if 0 ≤ (if l ≤ some then l else some) then (if l ≤ some then l else some) else 0) ≤ 128) ∧
      (if 0 ≤ (if l ≤ some then l else some) then (if l ≤ some then l else some) else 0) ≤
        rest y t + 1 / 2 ^ 30 := by
    clear nheight hp' h
    grind
  generalize (if 0 ≤ (if l ≤ some then l else some) then (if l ≤ some then l else some) else 0) = height
    at nheight sh small
  obtain ⟨two, ntwo, rtwo⟩ := mul_near num_integer_two ng htwo (by grind) (by grind)
  have etwo := rtwo.error 2000 (by grind) (by grind) (by grind)
  have size := mul_abs_le (p := two) (e := height) (P := 2001) (E := 128) (by grind) (by grind)
  obtain ⟨p, np, rp⟩ := mul_near ntwo nheight hp' (by grind) (by grind)
  obtain ⟨v, nv, rv⟩ := sqrt_root np h
  refine ⟨v, nv, rv.nonneg, ?_⟩
  have fast := speed_up sg sh rtwo rp rv
  have := Rat.mul_le_mul_of_nonneg_left small (show 0 ≤ g by grind)
  unfold slack
  grind

/-- `Jump.takeoff/2`: a jump leads up to its height. -/
theorem takeoff {gravity height r : Term} {g h : Rat} (ng : Num gravity g) (sg : Heavy g)
    (nh : Num height h) (sh : 0 ≤ h ∧ h ≤ 128)
    (done : Elixir.Wyram.Ability.Jump.«takeoff/2» gravity height = .ok r) :
    ∃ v, Num r v ∧ 0 ≤ v ∧ v * v ≤ 2 * g * (h + slack) := by
  have sg' := sg
  unfold Heavy at sg'
  unfold Elixir.Wyram.Ability.Jump.«takeoff/2» at done
  obtain ⟨two, htwo, done⟩ := peel done
  obtain ⟨p, hp, done⟩ := peel done
  obtain ⟨two, ntwo, rtwo⟩ := mul_near num_integer_two ng htwo (by grind) (by grind)
  have etwo := rtwo.error 2000 (by grind) (by grind) (by grind)
  have size := mul_abs_le (p := two) (e := h) (P := 2001) (E := 128) (by grind) (by grind)
  obtain ⟨p, np, rp⟩ := mul_near ntwo nh hp (by grind) (by grind)
  obtain ⟨v, nv, rv⟩ := sqrt_root np done
  refine ⟨v, nv, rv.nonneg, ?_⟩
  have fast := speed_up sg sh rtwo rp rv
  unfold slack
  grind

/-- `Jump.brake/4`: letting go never makes a jump higher, since the gravity is then that of the body or
more. It is at most four times that, and never turns the way up into a fall. -/
theorem cut {gravity up rest dt r : Term} {g u l d : Rat} (ng : Num gravity g) (sg : Heavy g)
    (nu : Num up u) (su : 0 ≤ u ∧ u ≤ 100) (nl : Num rest l) (sl : -1000 ≤ l ∧ l ≤ 1000)
    (nd : Num dt d) (short : Short d)
    (done : Elixir.Wyram.Ability.Jump.«brake/4» gravity up rest dt = .ok r) :
    ∃ v, Num r v ∧ g ≤ v ∧ v ≤ 4 * g + slack ∧ (v = g ∨ v * d ≤ u + slack) := by
  have sg' := sg
  unfold Heavy at sg'
  unfold Short at short
  have nquad : Num (.float ⟨false, 1025, 0⟩) 4 := .inl ⟨_, rfl, by decide +kernel⟩
  unfold Elixir.Wyram.Ability.Jump.«brake/4» at done
  generalize Term.float ⟨false, 1025, 0⟩ = quad at done nquad
  obtain ⟨wanted, hwanted, done⟩ := peel done
  obtain ⟨four, hfour, done⟩ := peel done
  obtain ⟨low, hlow, done⟩ := peel done
  obtain ⟨still, hstill, done⟩ := peel done
  obtain ⟨some, hsome, done⟩ := peel done
  obtain ⟨four, nfour, rfour⟩ := mul_near nquad ng hfour (by grind) (by grind)
  have efour := rfour.error 4000 (by grind) (by grind) (by grind)
  obtain ⟨wanted, nwanted⟩ : ∃ w, Num wanted w := by
    obtain ⟨t, ht, hw⟩ := peel hwanted
    rw [gt_num nl num_zero] at ht
    cases ht
    by_cases positive : 0 < l
    · simp only [positive, ite_true, Term.true] at hw
      obtain ⟨square, hsquare, hw⟩ := peel hw
      obtain ⟨twice, htwice, hw⟩ := peel hw
      have size := mul_abs_le (p := u) (e := u) (P := 100) (E := 100) (by grind) (by grind)
      obtain ⟨_, nsquare, -⟩ := mul_near nu nu hsquare (by grind) (by grind)
      obtain ⟨_, ntwice, -⟩ := mul_near num_integer_two nl htwice (by grind) (by grind)
      obtain ⟨-, w, nw, -⟩ := div_near nsquare ntwice hw
      exact ⟨w, nw⟩
    · simp only [positive, ite_false, Term.false] at hw
      obtain ⟨w, nw, -⟩ := mul_near nquad ng hw (by grind) (by grind)
      exact ⟨w, nw⟩
  obtain ⟨-, still, nstill, rstill⟩ := div_near nu nd hstill
  have quotient : u / d * d = u := Rat.div_mul_cancel (by grind)
  have part0 : 0 ≤ u / d := div_nonneg su.1 (by grind)
  generalize u / d = part at rstill quotient part0
  have part1 := Rat.mul_nonneg part0 (show 0 ≤ d - 1 / 100 by grind)
  have estill := (rstill.error 10000 (by grind) (by grind) (by grind)).2
  have near := Rat.mul_le_mul_of_nonneg_right estill (show 0 ≤ d by grind)
  rw [min_num nwanted nfour] at hlow
  cases hlow
  rw [min_num (.ite nwanted nfour) nstill] at hsome
  cases hsome
  rw [max_num (.ite (.ite nwanted nfour) nstill) ng] at done
  cases done
  refine ⟨_, .ite (.ite (.ite nwanted nfour) nstill) ng, ?_⟩
  generalize small : (if wanted ≤ four then wanted else four) = low
  have least : low ≤ four := by grind
  generalize smaller : (if low ≤ still then low else still) = some
  have most : some ≤ low ∧ some ≤ still := by grind
  have way := Rat.mul_le_mul_of_nonneg_right most.2 (show 0 ≤ d by grind)
  unfold slack
  by_cases more : g ≤ some
  · rw [ite_eq_left more]
    exact ⟨more, by grind, .inr (by grind)⟩
  · rw [ite_eq_right more]
    exact ⟨by grind, by grind, .inl rfl⟩

/-- A creature that ends a step at the speed `v`, having gone up by `v * d`, gets no higher than `far`
from where it was, however it comes down. -/
theorem brake {d g far two q dd sum root w v : Rat} (short : Short d) (sg : Heavy g)
    (sf : 0 ≤ far ∧ far ≤ 5000) (rdd : Near (d * d) dd) (rtwo : Near (2 * far) two)
    (rq : Near (two / g) q) (rsum : Near (dd + q) sum) (rroot : Root sum root)
    (rw' : Near (root - d) w) (rv : Near (g * w) v) :
    v ≤ 0 ∨ 2 * g * (v * d) + v * v ≤ 2 * g * (far + slack) := by
  unfold Heavy at sg
  unfold Short at short
  have pg : 0 < g := by grind
  have d2 := mul_le (show 0 ≤ d by grind) short.2 (show 0 ≤ d by grind) short.2
  have d0 := square_nonneg d
  have edd := rdd.error (d * d + 1 / 2 ^ 100) (by grind) (by grind) (by grind)
  have etwo := rtwo.error (2 * far + 1 / 2 ^ 100) (by grind) (by grind) (by grind)
  have quotient : two / g * g = two := Rat.div_mul_cancel (by grind)
  have two0 : 0 ≤ two := rtwo.nonneg (by grind)
  have q0 : 0 ≤ two / g := div_nonneg two0 pg
  generalize two / g = part at rq quotient q0
  have part1 := Rat.mul_nonneg q0 (show 0 ≤ g - 1 by grind)
  have eq := rq.error (part + 1 / 2 ^ 100) (by grind) (by grind) (by grind)
  have dd0 : 0 ≤ dd := rdd.nonneg d0
  have q0' : 0 ≤ q := rq.nonneg q0
  have esum := rsum.error (dd + q + 1 / 2 ^ 100) (by grind) (by grind) (by grind)
  have high := rroot.high
  have square : root * root ≤ d * d + part + 1 / 2 ^ 37 := by grind
  have r0 := rroot.nonneg
  have r1 := (abs_le_of_square (p := root) (P := 128) (by grind) (by grind)).2
  have ew := rw'.error 128 (by grind) (by grind) (by grind)
  have g2 := Rat.mul_le_mul_of_nonneg_left (show two ≤ 2 * far + 1 / 2 ^ 38 by grind) (show 0 ≤ g by grind)
  clear rdd rtwo rq rsum rroot rw' high esum eq edd etwo
  by_cases still : w ≤ 0
  · left
    have := Rat.mul_nonneg (show 0 ≤ g by grind) (show 0 ≤ -w by grind)
    exact rv.nonpos (by grind)
  right
  have gw := Rat.mul_nonneg (show 0 ≤ g by grind) (show 0 ≤ w by grind)
  have gw' := Rat.mul_nonneg (show 0 ≤ g by grind) (show 0 ≤ 129 - w by grind)
  have ev := (rv.error (129 * g) (by grind) (by grind) (by grind)).2
  have v0 : 0 ≤ v := rv.nonneg gw
  -- In units of gravity the speed is `w`, nearly.
  have most : v ≤ g * (w + 129 / 2 ^ 53) := by grind
  have wide : w + 129 / 2 ^ 53 + d ≤ root + 257 / 2 ^ 53 := by grind
  generalize w + 129 / 2 ^ 53 = u at most wide
  have u0 : 0 ≤ u := by
    apply Decidable.byContradiction
    intro negative
    have := Rat.mul_pos pg (show 0 < -u by grind)
    grind
  have vv := mul_le v0 most v0 most
  have vd := mul_le v0 most (show 0 ≤ d by grind) (Rat.le_refl (a := d))
  have gvd := Rat.mul_le_mul_of_nonneg_left vd (show 0 ≤ g by grind)
  have ww := mul_le (show 0 ≤ u + d by grind) wide (show 0 ≤ u + d by grind) wide
  have inner : u * u + 2 * (u * d) ≤ part + 1 / 2 ^ 35 := by grind
  have gg := Rat.mul_le_mul_of_nonneg_left inner (Rat.mul_nonneg (show 0 ≤ g by grind) (show 0 ≤ g by grind))
  have gg' := Rat.mul_nonneg (show 0 ≤ g by grind) (show 0 ≤ 1000 - g by grind)
  have same : g * g * part = g * two := by rw [← quotient]; grind
  unfold slack
  clear ww wide inner vd most
  grind

/-- `Scramble.highest/1`: the speed after which a creature that lets go gets no higher than the reach. -/
theorem highest {turn creature settings state body dt a feet c ground reach gravity r : Term}
    {d y s R g : Rat} (hc : Has turn "creature" creature) (hd : Has turn "dt" dt)
    (hs : Has turn "settings" settings) (hst : Has turn "state" state) (hb : Has creature "body" body)
    (hp : Has creature "position" (.tuple ⟨[a, feet, c]⟩)) (hg : Has body "gravity" gravity)
    (hgr : Has state "ground" ground) (hR : Has settings "reach" reach)
    (nd : Num dt d) (short : Short d) (ny : Num feet y) (sy : Sane y) (ns : Num ground s) (ss : Sane s)
    (nR : Num reach R) (sR : 0 ≤ R ∧ R ≤ 8) (ng : Num gravity g) (sg : Heavy g)
    (close : s + R - y ≤ 4000)
    (h : Elixir.Wyram.Ability.Scramble.«highest/1» turn = .ok r) :
    ∃ v far, Num r v ∧ far ≤ rest y (s + R) + slack ∧
      (v ≤ 0 ∨ 2 * g * (v * d) + v * v ≤ 2 * g * (far + slack)) := by
  have four := hc.cons (hd.cons (hs.cons hst))
  unfold Has at hb hp hg hgr hR
  unfold Sane at sy ss
  have sg' := sg
  unfold Heavy at sg'
  have short' := short
  unfold Short at short'
  simp only [Elixir.Wyram.Ability.Scramble.«highest/1», four, hb, hp, hg, hgr, hR, Except.pure_eq_ok,
    Except.ok_bind, Except.bind_eq_ok] at h
  have nought := num_nought
  generalize Term.float ⟨false, 0, 0⟩ = zero at h nought
  obtain ⟨top, htop, way, hway, far, hfar, dd, hdd, two, htwo, q, hq, sum, hsum, root, hroot, w, hw, h⟩ := h
  obtain ⟨top, ntop, rtop⟩ := add_near ns nR htop (by grind) (by grind)
  have etop := rtop.error 2000000 (by grind) (by grind) (by grind)
  obtain ⟨way, nway, rway⟩ := sub_near ntop ny hway (by grind) (by grind)
  have eway := rway.error 3000000 (by grind) (by grind) (by grind)
  rw [max_num nway nought] at hfar
  cases hfar
  have nfar := Num.ite (p := 0 ≤ way) nway nought
  have sfar : (0 ≤ (if 0 ≤ way then way else 0) ∧ (if 0 ≤ way then way else 0) ≤ 5000) ∧
      (if 0 ≤ way then way else 0) ≤ rest y (s + R) + slack := by
    unfold rest slack
    grind
  generalize (if 0 ≤ way then way else 0) = far at nfar sfar
  clear rtop etop rway eway close nway ntop
  have pg : 0 < g := by grind
  have d2 := mul_le (show 0 ≤ d by grind) short'.2 (show 0 ≤ d by grind) short'.2
  have d0 := square_nonneg d
  obtain ⟨dd, ndd, rdd⟩ := mul_near nd nd hdd (by grind) (by grind)
  have edd := rdd.error 1 (by grind) (by grind) (by grind)
  obtain ⟨two, ntwo, rtwo⟩ := mul_near num_integer_two nfar htwo (by grind) (by grind)
  have etwo := rtwo.error 10000 (by grind) (by grind) (by grind)
  have two0 := rtwo.nonneg (by grind)
  obtain ⟨-, q, nq, rq⟩ := div_near ntwo ng hq
  have quotient : two / g * g = two := Rat.div_mul_cancel (by grind)
  have part0 : 0 ≤ two / g := div_nonneg two0 pg
  have part1 := Rat.mul_nonneg part0 (show 0 ≤ g - 1 by grind)
  have eq := rq.error 10001 (by grind) (by grind) (by grind)
  obtain ⟨sum, nsum, rsum⟩ := add_near ndd nq hsum (by grind) (by grind)
  have esum := rsum.error 10003 (by grind) (by grind) (by grind)
  obtain ⟨root, nroot, rroot⟩ := sqrt_root nsum hroot
  have root0 := rroot.nonneg
  have root1 := (abs_le_of_square (p := root) (P := 128) (by grind) (by have := rroot.high; grind)).2
  obtain ⟨w, nw, rw'⟩ := sub_near nroot nd hw (by grind) (by grind)
  have ew := rw'.error 128 (by grind) (by grind) (by grind)
  have size := mul_abs_le (p := g) (e := w) (P := 1000) (E := 129) (by grind) (by grind)
  obtain ⟨v, nv, rv⟩ := mul_near ng nw h (by grind) (by grind)
  exact ⟨v, far, nv, sfar.2, brake short sg sfar.1 rdd rtwo rq rsum rroot rw' rv⟩

end Rise
