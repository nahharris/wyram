module

public import Limits
public import Elixir.Wyram.Ability.Swim

-- Swimming adds no speed beyond the pace. So a creature that comes back into the liquid and leaps
-- again doesn't get faster from leap to leap.
@[expose] public section

namespace Swim

open Lynx Lynx.Term Lynx.Term.FiniteFloat Numbers Limits

/-- `Swim.push/4` on the way up: `y` is what the liquid left of the speed `v`, `up` the part of the
stroke that points up and `kept` the part of a speed that the liquid leaves in one step. The new speed
is no more than the faster of the speed before and the `pace`. -/
theorem push {velocity way speed kept r : Term} {x y z a up c pace k v : Rat}
    (nv : Vector velocity x y z) (nw : Vector way a up c) (ns : Num speed pace) (nk : Num kept k)
    (sx : -1000 ≤ x ∧ x ≤ 1000) (sy : -1000 ≤ y ∧ y ≤ 1000) (sz : -1000 ≤ z ∧ z ≤ 1000)
    (sa : -1 ≤ a ∧ a ≤ 1) (su : -1 ≤ up ∧ up ≤ 1) (sc : -1 ≤ c ∧ c ≤ 1)
    (sp : 0 ≤ pace ∧ pace ≤ 1000) (sk : 0 ≤ k ∧ k ≤ 1)
    (left : y ≤ k * v + slack)
    (h : Elixir.Wyram.Ability.Swim.«push/4» velocity way speed kept = .ok r) :
    ∃ x' y' z', Vector r x' y' z' ∧ (y' ≤ v + 2 * slack ∨ y' ≤ pace + 2 * slack) := by
  obtain ⟨tx, ty, tz, rfl, nx, ny, nz⟩ := nv
  obtain ⟨ta, tu, tc, rfl, na, nu, nc⟩ := nw
  have one : Num (.integer 1) 1 := .inr ⟨1, rfl, by decide, rfl⟩
  simp only [Elixir.Wyram.Ability.Swim.«push/4», Except.pure_eq_ok, Except.bind_eq_ok] at h
  obtain ⟨gone, hgone, p, hp, px, hpx, x', hx', py, hpy, y', hy', pz, hpz, z', hz', h⟩ := h
  cases h
  obtain ⟨gone, ngone, rgone⟩ := sub_near one nk hgone (by grind) (by grind)
  have egone := rgone.error 1 (by grind) (by grind) (by grind)
  have gone0 : 0 ≤ gone := rgone.nonneg (by grind)
  have size := mul_abs_le (p := pace) (e := gone) (P := 1000) (E := 2) (by grind) (by grind)
  obtain ⟨p, np, rp⟩ := mul_near ns ngone hp (by grind) (by grind)
  have ep := rp.error 2000 (by grind) (by grind) (by grind)
  have p0 : 0 ≤ p := rp.nonneg (Rat.mul_nonneg sp.1 gone0)
  have sp' : -2001 ≤ p ∧ p ≤ 2001 := by grind
  have ax := mul_abs_le (p := a) (e := p) (P := 1) (E := 2001) sa sp'
  have ay := mul_abs_le (p := up) (e := p) (P := 1) (E := 2001) su sp'
  have az := mul_abs_le (p := c) (e := p) (P := 1) (E := 2001) sc sp'
  obtain ⟨px, npx, rpx⟩ := mul_near na np hpx (by grind) (by grind)
  obtain ⟨py, npy, rpy⟩ := mul_near nu np hpy (by grind) (by grind)
  obtain ⟨pz, npz, rpz⟩ := mul_near nc np hpz (by grind) (by grind)
  have epx := rpx.error 2001 (by grind) (by grind) (by grind)
  have epy := rpy.error 2001 (by grind) (by grind) (by grind)
  have epz := rpz.error 2001 (by grind) (by grind) (by grind)
  obtain ⟨x', nx', rx'⟩ := add_near nx npx hx' (by grind) (by grind)
  obtain ⟨y', ny', ry'⟩ := add_near ny npy hy' (by grind) (by grind)
  obtain ⟨z', nz', rz'⟩ := add_near nz npz hz' (by grind) (by grind)
  have ey' := ry'.error 4000 (by grind) (by grind) (by grind)
  refine ⟨x', y', z', ⟨_, _, _, rfl, nx', ny', nz'⟩, ?_⟩
  have less := Rat.mul_nonneg p0 (show 0 ≤ 1 - up by grind)
  have paces := Rat.mul_le_mul_of_nonneg_left egone.2 sp.1
  have upto : y' ≤ k * v + pace * (1 - k) + 2 * slack := by
    unfold slack at left ⊢
    grind
  by_cases faster : pace ≤ v
  · left
    have := Rat.mul_le_mul_of_nonneg_right faster (show 0 ≤ 1 - k by grind)
    grind
  · right
    have := Rat.mul_le_mul_of_nonneg_left (show v ≤ pace by grind) sk.1
    grind

end Swim
