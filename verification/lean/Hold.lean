module

public import Limits
public import Elixir.Wyram.Ability.Hook
public import Elixir.Wyram.Ability.Vector

-- Whatever moves a creature on an attached rope, it ends no step further from the hook than the rope is
-- long, or than it was before. `Hook.arrive/1` either keeps the place where a step ends, or asks for
-- another one, and `Wyram.Character.Step` leaves the creature where it was when there is none that
-- `arrive/1` keeps. See Swing and Rope for what a rope does to the speed of a swing.
@[expose] public section

namespace Hold

open Lynx Lynx.Term Lynx.Term.FiniteFloat Numbers Limits

/-- The squared distance of two places. -/
def apart (x y z a b c : Rat) : Rat := (x - a) * (x - a) + (y - b) * (y - b) + (z - c) * (z - c)

theorem close_square {e : Rat} {x v D : Rat} (error : -e ≤ v - x ∧ v - x ≤ e)
    (vD : -D ≤ v ∧ v ≤ D) : x * x ≤ v * v + 2 * (D * e) + e * e ∧ v * v ≤ x * x + 2 * (D * e) + e * e := by
  have a := mul_abs_le (p := v) (e := v - x) (P := D) (E := e) vD (by grind)
  have b := mul_abs_le (p := v - x) (e := v - x) (P := e) (E := e) (by grind) (by grind)
  constructor <;> grind

/-- `Rope.distance/2` is the distance, up to rounding. -/
theorem distance {p q r : Term} {x y z a b c : Rat} (np : Vector p x y z) (nq : Vector q a b c)
    (sx : Sane x) (sy : Sane y) (sz : Sane z) (sa : Sane a) (sb : Sane b) (sc : Sane c)
    (h : Elixir.Wyram.Ability.Rope.«distance/2» p q = .ok r) :
    ∃ d, Num r d ∧ 0 ≤ d ∧ d ≤ 4000000 ∧ apart x y z a b c ≤ (d + slack) * (d + slack) ∧
      ∀ m, 0 ≤ m → apart x y z a b c ≤ m * m → d ≤ m + slack := by
  obtain ⟨tx, ty, tz, rfl, nx, ny, nz⟩ := np
  obtain ⟨ta, tb, tc, rfl, na, nb, nc⟩ := nq
  unfold Sane at sx sy sz sa sb sc
  unfold Elixir.Wyram.Ability.Rope.«distance/2» at h
  obtain ⟨u, hu, h⟩ := peel h
  obtain ⟨v, hv, h⟩ := peel h
  obtain ⟨w, hw, h⟩ := peel h
  obtain ⟨t, ht, h⟩ := peel h
  unfold Elixir.Wyram.Ability.Rope.«square/1» Elixir.Wyram.Ability.Vector.«dot/2» at ht
  obtain ⟨uu, huu, ht⟩ := peel ht
  obtain ⟨vv, hvv, ht⟩ := peel ht
  obtain ⟨s, hs, ht⟩ := peel ht
  obtain ⟨ww, hww, ht⟩ := peel ht
  obtain ⟨u, nu, ru⟩ := sub_near nx na hu (by grind) (by grind)
  obtain ⟨v, nv, rv⟩ := sub_near ny nb hv (by grind) (by grind)
  obtain ⟨w, nw, rw'⟩ := sub_near nz nc hw (by grind) (by grind)
  have eu := ru.error 2000000 (by grind) (by grind) (by grind)
  have ev := rv.error 2000000 (by grind) (by grind) (by grind)
  have ew := rw'.error 2000000 (by grind) (by grind) (by grind)
  have pu := square_nonneg u
  have pv := square_nonneg v
  have pw := square_nonneg w
  have mu := mul_abs_le (p := u) (e := u) (P := 2000001) (E := 2000001) (by grind) (by grind)
  have mv := mul_abs_le (p := v) (e := v) (P := 2000001) (E := 2000001) (by grind) (by grind)
  have mw := mul_abs_le (p := w) (e := w) (P := 2000001) (E := 2000001) (by grind) (by grind)
  obtain ⟨uu, nuu, ruu⟩ := mul_near nu nu huu (by grind) (by grind)
  obtain ⟨vv, nvv, rvv⟩ := mul_near nv nv hvv (by grind) (by grind)
  obtain ⟨ww, nww, rww⟩ := mul_near nw nw hww (by grind) (by grind)
  generalize total : u * u + v * v + w * w = S at *
  have euu := ruu.error (S + 1 / 2 ^ 100) (by grind) (by grind) (by grind)
  have evv := rvv.error (S + 1 / 2 ^ 100) (by grind) (by grind) (by grind)
  have eww := rww.error (S + 1 / 2 ^ 100) (by grind) (by grind) (by grind)
  obtain ⟨s, ns, rs⟩ := add_near nuu nvv hs (by grind) (by grind)
  have es := rs.error (2 * (S + 1 / 2 ^ 100)) (by grind) (by grind) (by grind)
  obtain ⟨t, nt, rt⟩ := add_near ns nww ht (by grind) (by grind)
  have et := rt.error (2 * (S + 1 / 2 ^ 100)) (by grind) (by grind) (by grind)
  obtain ⟨d, nd, rd⟩ := sqrt_root nt h
  have d0 := rd.nonneg
  have low := rd.low
  have high := rd.high
  have S0 : 0 ≤ S := by grind
  have bottom : S ≤ d * d + d * d / 2 ^ 49 + 1 / 2 ^ 90 := by
    clear eu ev ew mu mv mw ru rv rw' ruu rvv rww rs rt rd high
    grind
  have top : d * d ≤ S + S / 2 ^ 49 + 1 / 2 ^ 90 := by
    clear eu ev ew mu mv mw ru rv rw' ruu rvv rww rs rt rd low bottom
    grind
  have wide : S ≤ 12000013000000 := by grind
  clear low high euu evv eww es et ruu rvv rww rs rt rd mu mv mw
  have dmax := (abs_le_of_square (p := d) (P := 4000000) (by grind) (by grind)).2
  have dd := Rat.mul_le_mul_of_nonneg_right dmax d0
  have DD : S ≤ (2 * d + 1 / 2 ^ 40) * (2 * d + 1 / 2 ^ 40) := by grind
  have cu := close_square (x := x - a) (v := u) (e := 1 / 2 ^ 32) (D := 2 * d + 1 / 2 ^ 40)
    (by grind) (abs_le_of_square (by grind) (by grind))
  have cv := close_square (x := y - b) (v := v) (e := 1 / 2 ^ 32) (D := 2 * d + 1 / 2 ^ 40)
    (by grind) (abs_le_of_square (by grind) (by grind))
  have cw := close_square (x := z - c) (v := w) (e := 1 / 2 ^ 32) (D := 2 * d + 1 / 2 ^ 40)
    (by grind) (abs_le_of_square (by grind) (by grind))
  clear ru rv rw' eu ev ew DD
  refine ⟨d, nd, d0, dmax, ?_, fun m m0 le => ?_⟩
  · unfold apart slack
    generalize (x - a) * (x - a) = xx at *
    generalize (y - b) * (y - b) = yy at *
    generalize (z - c) * (z - c) = zz at *
    grind
  · unfold apart at le
    unfold slack
    apply Decidable.byContradiction
    intro far
    have := Rat.mul_nonneg (show 0 ≤ d - m - 1 / 2 ^ 26 by grind) (show 0 ≤ d + m by grind)
    generalize (x - a) * (x - a) = xx at *
    generalize (y - b) * (y - b) = yy at *
    generalize (z - c) * (z - c) = zz at *
    grind

/-- Changing the destination is all that `Turn.redirect/2` and `Turn.stay/1` do. -/
theorem redirected {turn place old r : Term} (hd : Has turn "destination" old)
    (h : Elixir.Wyram.Character.Turn.«redirect/2» turn place = .ok r) : Has r "destination" place := by
  obtain ⟨next, put, has, map⟩ := hd.update place
  simp only [Elixir.Wyram.Character.Turn.«redirect/2», map, put, Except.guard_ok] at h
  cases h
  exact has

theorem stayed {turn old r : Term} (hd : Has turn "destination" old)
    (h : Elixir.Wyram.Character.Turn.«stay/1» turn = .ok r) : Has r "destination" (.atom "stay") := by
  obtain ⟨next, put, has, map⟩ := hd.update (.atom "stay")
  simp only [Elixir.Wyram.Character.Turn.«stay/1», map, put, Except.guard_ok] at h
  cases h
  exact has

/-- Another end for the step: a place, or staying. The engine doesn't keep the arrival then. -/
def Elsewhere (r : Term) : Prop :=
  ∃ place, Has r "destination" place ∧ (place = .atom "stay" ∨ ∃ parts, place = .tuple parts)

/-- `Hook.hold/3` always gives the step another end. -/
theorem hold {turn arrival creature a from' b to' x y z length old r : Term}
    (hd : Has turn "destination" old) (ha : Has turn "arrival" arrival) (hc : Has turn "creature" creature)
    (hp : Has creature "position" (.tuple ⟨[a, from', b]⟩)) (ht : Has arrival "position" to')
    (h : Elixir.Wyram.Ability.Hook.«hold/3» turn (.tuple ⟨[x, y, z]⟩) length = .ok r) : Elsewhere r := by
  have two := ha.cons hc
  unfold Has at hp ht
  have put : ∀ {parts}, Elixir.Wyram.Character.Turn.«redirect/2» turn (.tuple parts) = .ok r → Elsewhere r :=
    fun h => ⟨_, redirected hd h, .inr ⟨_, rfl⟩⟩
  have rests : Elixir.Wyram.Character.Turn.«stay/1» turn = .ok r → Elsewhere r :=
    fun h => ⟨_, stayed hd h, .inl rfl⟩
  simp only [Elixir.Wyram.Ability.Hook.«hold/3», two, hp, ht, Except.pure_eq_ok, Except.ok_bind] at h
  split at h
  · simp only [Except.bind_eq_ok] at h
    obtain ⟨_, -, _, -, _, -, _, -, _, -, _, -, _, -, reached, -, _, -, _, -, _, -, _, -, _, -, _, -, _, -,
      _, -, _, -, _, -, _, -, fits, -, h⟩ := h
    obtain ⟨c, hc'⟩ := truthy fits
    simp only [hc', Except.guard_ok] at h
    cases c with
    | true => exact put h
    | false =>
      obtain ⟨some', -, h⟩ := peel h
      split at h
      · simp only [Except.bind_eq_ok] at h
        obtain ⟨_, -, _, -, _, -, _, -, _, -, _, -, _, -, h⟩ := h
        exact put h
      · exact rests h
      · cases h
  · cases h

/-- `Turn.stop/1` ends an action and nothing else. The place where the step ends stays. -/
theorem stopped {turn old r : Term} (hd : Has turn "destination" old)
    (h : Elixir.Wyram.Character.Turn.«stop/1» turn = .ok r) : Has r "destination" old := by
  obtain ⟨-, -, -, map⟩ := hd.update old
  unfold Elixir.Wyram.Character.Turn.«stop/1» at h
  obtain ⟨acting, -, h⟩ := peel h
  obtain ⟨c, hc⟩ := member_flag acting [.atom "false", .atom "nil"]
  simp only [hc, map] at h
  cases c with
  | true =>
    simp only [ite_true, guard_true] at h
    cases h
    exact hd
  | false =>
    simp only [Bool.false_eq_true, ite_false, guard_false, guard_true] at h
    exact update_other (by decide) hd h

/-- `Rope.reaches?/2` allows a millionth of a block more than the length, up to rounding. -/
theorem reaches {length far t : Term} {l f : Rat} (nl : Num length l) (nf : Num far f)
    (size : 0 ≤ l ∧ l ≤ 4000000) (h : Elixir.Wyram.Ability.Rope.«reaches?/2» length far = .ok t) :
    ∃ most, most ≤ l + 1 / 900000 ∧ l + 1 / 2000000 ≤ most ∧ t = .atom (if f ≤ most then "true" else "false") := by
  obtain ⟨near, nnear, snear⟩ : ∃ e, Num (.float ⟨false, 1003, 218766855499149⟩) e ∧ 1 / 1500000 ≤ e ∧
      e ≤ 1 / 1000000 + 1 / 2 ^ 60 := ⟨_, num_float _, by decide +kernel, by decide +kernel⟩
  unfold Elixir.Wyram.Ability.Rope.«reaches?/2» at h
  generalize Term.float ⟨false, 1003, 218766855499149⟩ = close at h nnear
  obtain ⟨most, hmost, h⟩ := peel h
  obtain ⟨most, nmost, rmost⟩ := add_near nl nnear hmost (by grind) (by grind)
  have emost := rmost.error 4000001 (by grind) (by grind) (by grind)
  rw [le_num nf nmost] at h
  cases h
  refine ⟨most, by grind, by grind, ?_⟩
  split <;> rfl

/-- `Hook.arrive/1` on an attached rope. If it keeps the place, that is no further from the hook than
the rope is long, or than the creature was. `m` is any bound of both. It always keeps a place within the
length `l` of the rope, so a rope that isn't tight leaves the creature alone. -/
theorem arrive {turn creature state rope arrival center length old a from' b start to' r : Term}
    {x y z tx ty tz cx cy cz l m : Rat}
    (hd : Has turn "destination" old) (ha : Has turn "arrival" arrival) (hc : Has turn "creature" creature)
    (hs : Has turn "state" state) (hr : Has state "rope" rope) (hat : Has rope "state" (.atom "attached"))
    (hl : Has rope "length" length) (hp : Has creature "position" start) (ht : Has arrival "position" to')
    (shape : start = .tuple ⟨[a, from', b]⟩)
    (hcen : Elixir.Wyram.Ability.Hook.«center/2» rope creature = .ok center)
    (np : Vector start x y z) (nt : Vector to' tx ty tz) (nc : Vector center cx cy cz) (nl : Num length l)
    (sx : Sane x) (sy : Sane y) (sz : Sane z) (stx : Sane tx) (sty : Sane ty) (stz : Sane tz)
    (scx : Sane cx) (scy : Sane cy) (scz : Sane cz) (sl : 0 ≤ l ∧ l ≤ 100)
    (long : l ≤ m) (before : apart x y z cx cy cz ≤ m * m)
    (h : Elixir.Wyram.Ability.Hook.«arrive/1» turn = .ok r) :
    (Has r "destination" old ∧ apart tx ty tz cx cy cz ≤ (m + 1 / 400000) * (m + 1 / 400000) ∨
      Elsewhere r) ∧ (apart tx ty tz cx cy cz ≤ l * l → Has r "destination" old) := by
  have two := hc.cons hs
  have hold' := fun {x y z length} => @hold turn arrival creature a from' b to' x y z length old r hd ha hc
    (shape ▸ hp) ht
  obtain ⟨p, q, s, rfl, -, -, -⟩ := nc.parts
  unfold Has at ha hr hat hl hp ht
  simp only [Elixir.Wyram.Ability.Hook.«arrive/1», two, hr, hat, hcen, hp, hl, ha, ht, Except.pure_eq_ok,
    Except.ok_bind, Except.bind_eq_ok] at h
  obtain ⟨tight, htight, used, hused, far, hfar, t, hfits, h⟩ := h
  obtain ⟨tight, ntight, t0, tmax, -, tbound⟩ := distance np nc sx sy sz scx scy scz htight
  obtain ⟨far, nfar, f0, fmax, fbound, loose⟩ := distance nt nc stx sty stz scx scy scz hfar
  have tbound := tbound m (by grind) before
  obtain ⟨used, nused, u0, umax, ubound, least⟩ :
      ∃ u, Num used u ∧ 0 ≤ u ∧ u ≤ 4000000 ∧ u ≤ m + slack ∧ l ≤ u := by
    obtain ⟨c, hc, hused⟩ := hused
    obtain ⟨_, _, _, rfl⟩ := reaches nl ntight (by grind) hc
    unfold slack at tbound ⊢
    split at hused
    · simp only [true_member, guard_false] at hused
      cases hused
      exact ⟨_, nl, by grind, by grind, by grind, by grind⟩
    · simp only [false_member, guard_true] at hused
      cases hused
      exact ⟨_, ntight, by grind, by grind, by grind, by grind⟩
  obtain ⟨most, bound, room, rfl⟩ := reaches nused nfar (by grind) hfits
  by_cases fits : far ≤ most
  · simp only [fits, ite_true] at h
    have kept : Has r "destination" old := by
      obtain ⟨ground, -, h⟩ := peel h
      obtain ⟨c, hc⟩ := truthy ground
      simp only [hc] at h
      cases c with
      | true => exact stopped hd h
      | false =>
        cases h
        exact hd
    refine ⟨.inl ⟨kept, Rat.le_trans fbound ?_⟩, fun _ => kept⟩
    unfold slack at ubound ⊢
    exact mul_le (by grind) (by grind) (by grind) (by grind)
  · simp only [fits, ite_false] at h
    refine ⟨.inr (hold' h), fun near => absurd ?_ fits⟩
    have := loose l sl.1 near
    unfold slack at this
    grind

end Hold
