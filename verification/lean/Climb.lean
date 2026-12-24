module

public import Limits
public import Elixir.Wyram.Ability.Hang

-- How fast the hands pull a creature up.
@[expose] public section

namespace Climb

open Lynx Lynx.Term Lynx.Term.FiniteFloat Numbers Limits

theorem false_member : isMember (.atom "false") [.atom "false", .atom "nil"] = .atom "true" := by rfl
theorem true_member : isMember (.atom "true") [.atom "false", .atom "nil"] = .atom "false" := by rfl

/-- `Hang.lift/1` out of a liquid: no faster than the pull, or than a jump that goes on. -/
theorem lift {turn creature settings state contact body dt a up c pull over gravity r : Term}
    {flow : Bool} {d u g s o : Rat}
    (hc : Has turn "creature" creature) (hd : Has turn "dt" dt) (hs : Has turn "settings" settings)
    (hst : Has turn "state" state) (hct : Has turn "contact" contact)
    (hb : Has creature "body" body) (hv : Has creature "velocity" (.tuple ⟨[a, up, c]⟩))
    (hf : Has state "flow" (.atom (if flow then "true" else "false")))
    (hp : Has settings "pull_speed" pull) (ho : Has settings "over_speed" over)
    (hg : Has body "gravity" gravity)
    (dry : Elixir.Wyram.Ability.Hang.«held/1» contact = .ok (.float ⟨false, 1023, 0⟩))
    (nd : Num dt d) (short : Short d) (nu : Num up u) (su : -1000 ≤ u ∧ u ≤ 1000)
    (ng : Num gravity g) (sg : 0 ≤ g ∧ g ≤ 1000)
    (np : Num pull s) (sp : 0 ≤ s ∧ s ≤ 1000) (no : Num over o) (so : 0 ≤ o ∧ o ≤ 1000)
    (h : Elixir.Wyram.Ability.Hang.«lift/1» turn = .ok r) :
    ∃ v, Num r v ∧ -2000 ≤ v ∧ v ≤ 2000 ∧
      (v ≤ (if flow then o else s) ∨ v ≤ u - g * d + slack) := by
  have three := hc.cons (hd.cons hs)
  have two := hb.cons hv
  unfold Has at hct hf hp ho hg hst
  unfold Short at short
  unfold slack
  simp only [Elixir.Wyram.Ability.Hang.«lift/1», three, two, hst, hct, hf, hg, dry,
    Except.pure_eq_ok, Except.ok_bind, Except.bind_eq_ok] at h
  have unit := num_one
  have nought := num_nought
  obtain ⟨start, nstart, sstart⟩ : ∃ e, Num (.float ⟨false, 1028, 3940649673949184⟩) e ∧ 0 ≤ e ∧ e ≤ 100 :=
    ⟨_, num_float _, by decide +kernel, by decide +kernel⟩
  generalize Term.float ⟨false, 1028, 3940649673949184⟩ = sixty at h nstart
  generalize Term.float ⟨false, 1023, 0⟩ = one at h unit dry
  generalize Term.float ⟨false, 0, 0⟩ = zero at h nought
  obtain ⟨speed, hspeed, h⟩ := h
  have speeds : speed = if flow then over else pull := by
    cases flow <;> simp [false_member, true_member, Except.guard_ok, hp, ho] at hspeed <;> simp [hspeed]
  have nspeed : Num speed (if flow then o else s) := by rw [speeds]; exact .ite no np
  have sspeed : 0 ≤ (if flow then o else s) ∧ (if flow then o else s) ≤ 1000 := by split <;> assumption
  generalize (if flow then o else s) = most at nspeed sspeed ⊢
  clear hspeed speeds
  obtain ⟨even, heven, rising, hrising, gain, hgain, gain', hgain', sum, hsum, faster, hfaster, h⟩ := h
  obtain ⟨-, even, neven, reven⟩ := div_near nspeed unit heven
  have less : even ≤ most := reven.le nspeed (by grind)
  have even0 : 0 ≤ even := reven.nonneg (by grind)
  rw [max_num nu nought] at hrising
  cases hrising
  have nrising := Num.ite (p := 0 ≤ u) nu nought
  have srising : 0 ≤ (if 0 ≤ u then u else 0) ∧ (if 0 ≤ u then u else 0) ≤ 1000 := by split <;> grind
  generalize (if 0 ≤ u then u else 0) = rising at nrising srising
  obtain ⟨-, gain, ngain, rgain⟩ := div_near nstart unit hgain
  have egain := rgain.error 100 (by grind) (by grind) (by grind)
  have size := mul_abs_le (p := gain) (e := d) (P := 101) (E := 1) (by grind) (by grind)
  obtain ⟨gain', ngain', rgain'⟩ := mul_near ngain nd hgain' (by grind) (by grind)
  have egain' := rgain'.error 101 (by grind) (by grind) (by grind)
  obtain ⟨sum, nsum, rsum⟩ := add_near nrising ngain' hsum (by grind) (by grind)
  have esum := rsum.error 1200 (by grind) (by grind) (by grind)
  have gain0 : 0 ≤ gain' := rgain'.nonneg (Rat.mul_nonneg (rgain.nonneg (by grind)) (by grind))
  have sum0 : 0 ≤ sum := rsum.nonneg (by grind)
  rw [min_num neven nsum] at hfaster
  cases hfaster
  have nfaster := Num.ite (p := even ≤ sum) neven nsum
  have sfaster : 0 ≤ (if even ≤ sum then even else sum) ∧ (if even ≤ sum then even else sum) ≤ even := by
    split <;> grind
  generalize (if even ≤ sum then even else sum) = faster at nfaster sfaster
  cases flow with
  | false =>
    simp [false_member, Except.guard_ok] at h
    subst h
    exact ⟨_, nfaster, by grind, by grind, .inl (by grind)⟩
  | true =>
    simp only [ite_true, true_member, guard_false] at h
    obtain ⟨pull, hpull, h⟩ := peel h
    obtain ⟨after, hafter, h⟩ := peel h
    have gd := mul_abs_le (p := g) (e := d) (P := 1000) (E := 1) (by grind) (by grind)
    obtain ⟨pull, npull, rpull⟩ := mul_near ng nd hpull (by grind) (by grind)
    have epull := rpull.error 1000 (by grind) (by grind) (by grind)
    obtain ⟨after, nafter, rafter⟩ := sub_near nu npull hafter (by grind) (by grind)
    have eafter := rafter.error 2100 (by grind) (by grind) (by grind)
    have gd0 := Rat.mul_nonneg sg.1 (show 0 ≤ d by grind)
    rw [max_num nfaster nafter] at h
    cases h
    refine ⟨_, .ite nfaster nafter, ?_, ?_, ?_⟩
    · split <;> grind
    · split <;> grind
    · split
      · left; grind
      · right; grind

/-- `Hang.climb/1`: the feet go up to the edge, and no further. -/
theorem climb {turn creature state edge dt a feet c top lifted r : Term} {d y t l : Rat}
    (hc : Has turn "creature" creature) (hd : Has turn "dt" dt) (hst : Has turn "state" state)
    (hp : Has creature "position" (.tuple ⟨[a, feet, c]⟩)) (he : Has state "edge" edge)
    (ht : Has edge "top" top) (nd : Num dt d) (short : Short d)
    (ny : Num feet y) (sy : Sane y) (nt : Num top t) (st : Sane t)
    (hl : Elixir.Wyram.Ability.Hang.«lift/1» turn = .ok lifted) (nl : Num lifted l)
    (h : Elixir.Wyram.Ability.Hang.«climb/1» turn = .ok r) :
    ∃ x up z v zero, r = .tuple ⟨[.tuple ⟨[x, up, z]⟩, zero]⟩ ∧ zero = .float ⟨false, 0, 0⟩ ∧
      Num up v ∧ v ≤ l ∧ y + v * d ≤ t + slack := by
  unfold Has at hc hd hst hp he ht
  unfold Sane at sy st
  unfold Short at short
  unfold slack
  simp only [Elixir.Wyram.Ability.Hang.«climb/1», hc, hd, hst, hp, he, ht, hl, Except.pure_eq_ok,
    Except.ok_bind, Except.bind_eq_ok] at h
  obtain ⟨beside, -, h⟩ := h
  split at h
  · simp only [Except.bind_eq_ok] at h
    obtain ⟨placed, -, h⟩ := h
    split at h
    · simp only [hl, Except.ok_bind, Except.bind_eq_ok] at h
      obtain ⟨rest, hrest, _, -, side, -, way, hway, least, hleast, _, -, other, -, h⟩ := h
      cases h
      obtain ⟨rest, nrest, rrest⟩ := sub_near nt ny hrest (by grind) (by grind)
      have erest := rrest.error 2000000 (by grind) (by grind) (by grind)
      obtain ⟨-, way, nway, rway⟩ := div_near nrest nd hway
      have quotient : rest / d * d = rest := Rat.div_mul_cancel (by grind)
      generalize rest / d = part at rway quotient
      have wide : -300000000 ≤ part ∧ part ≤ 300000000 := by
        constructor <;> apply Decidable.byContradiction <;> intro far
        · have := Rat.mul_nonneg (show 0 ≤ -300000000 - part by grind) (show 0 ≤ d - 1 / 100 by grind)
          grind
        · have := Rat.mul_nonneg (show 0 ≤ part - 300000000 by grind) (show 0 ≤ d - 1 / 100 by grind)
          grind
      have eway := (rway.error 300000000 (by grind) (by grind) (by grind)).2
      rw [min_num nl nway] at hleast
      cases hleast
      refine ⟨_, _, _, _, _, rfl, rfl, .ite nl nway, ?_⟩
      have least : (if l ≤ way then l else way) ≤ l ∧ (if l ≤ way then l else way) ≤ way := by grind
      generalize (if l ≤ way then l else way) = v at least ⊢
      have := Rat.mul_le_mul_of_nonneg_right (Rat.le_trans least.2 eway) (show 0 ≤ d by grind)
      exact ⟨least.1, by grind⟩
    · cases h
  · cases h

/-- `Hang.ease/2`: on the way to a place that hands hold on to, no faster than 8 blocks per second and
not past it. -/
theorem ease {way turn dt r : Term} {w d : Rat} (hd : Has turn "dt" dt) (nd : Num dt d) (short : Short d)
    (nw : Num way w) (sw : -2000000 ≤ w ∧ w ≤ 2000000)
    (h : Elixir.Wyram.Ability.Hang.«ease/2» way turn = .ok r) :
    ∃ v, Num r v ∧ -8 ≤ v ∧ v ≤ 8 ∧ (v ≤ 0 ∨ v * d ≤ w + slack) := by
  unfold Has at hd
  unfold Short at short
  unfold slack
  simp only [Elixir.Wyram.Ability.Hang.«ease/2», hd] at h
  have eight : Num (.float ⟨false, 1026, 0⟩) 8 := .inl ⟨_, rfl, by decide +kernel⟩
  obtain ⟨least, nleast, sleast⟩ : ∃ e, Num (.float ⟨false, 1023, 2251799813685248⟩) e ∧ 0 ≤ e :=
    ⟨_, num_float _, by decide +kernel⟩
  obtain ⟨pull, npull, spull⟩ : ∃ e, Num (.float ⟨false, 1026, 3377699720527872⟩) e ∧ 0 ≤ e ∧ e ≤ 14 :=
    ⟨_, num_float _, by decide +kernel, by decide +kernel⟩
  generalize Term.float ⟨false, 1026, 0⟩ = most at h eight
  generalize Term.float ⟨false, 1023, 2251799813685248⟩ = slowest at h nleast
  generalize Term.float ⟨false, 1026, 3377699720527872⟩ = strength at h npull
  obtain ⟨far, hfar, h⟩ := peel h
  obtain ⟨fast, hfast, h⟩ := peel h
  obtain ⟨some', hsome, h⟩ := peel h
  obtain ⟨less, hless, h⟩ := peel h
  obtain ⟨far', hfar', h⟩ := peel h
  obtain ⟨last, hlast, h⟩ := peel h
  obtain ⟨speed, hspeed, h⟩ := peel h
  obtain ⟨back, hback, h⟩ := peel h
  rw [hfar] at hfar'
  cases hfar'
  obtain ⟨far, nfar, far0, side⟩ := abs_num nw hfar
  have size := mul_abs_le (p := far) (e := pull) (P := 2000000) (E := 14) (by grind) (by grind)
  obtain ⟨fast, nfast, rfast⟩ := mul_near nfar npull hfast (by grind) (by grind)
  have fast0 := rfast.nonneg (Rat.mul_nonneg far0 spull.1)
  rw [max_num nfast nleast] at hsome
  cases hsome
  have nsome := Num.ite (p := least ≤ fast) nfast nleast
  rw [min_num nsome eight] at hless
  cases hless
  have nless := Num.ite (p := (if least ≤ fast then fast else least) ≤ 8) nsome eight
  obtain ⟨-, last, nlast, rlast⟩ := div_near nfar nd hlast
  have quotient : far / d * d = far := Rat.div_mul_cancel (by grind)
  have part0 : 0 ≤ far / d := div_nonneg far0 (by grind)
  generalize far / d = part at rlast quotient part0
  have last0 := rlast.nonneg part0
  have wide : part ≤ 200000000 := by
    apply Decidable.byContradiction
    intro far
    have := Rat.mul_nonneg (show 0 ≤ part - 200000000 by grind) (show 0 ≤ d - 1 / 100 by grind)
    grind
  have elast := (rlast.error 200000000 (by grind) (by grind) wide).2
  have elast := Rat.mul_le_mul_of_nonneg_right elast (show 0 ≤ d by grind)
  rw [min_num nless nlast] at hspeed
  cases hspeed
  have nspeed := Num.ite (p := (if (if least ≤ fast then fast else least) ≤ 8 then
    (if least ≤ fast then fast else least) else 8) ≤ last) nless nlast
  have sspeed : 0 ≤ (if (if (if least ≤ fast then fast else least) ≤ 8 then
      (if least ≤ fast then fast else least) else 8) ≤ last then (if (if least ≤ fast then fast else least) ≤ 8 then
      (if least ≤ fast then fast else least) else 8) else last) ∧ (if (if (if least ≤ fast then fast else least) ≤ 8 then
      (if least ≤ fast then fast else least) else 8) ≤ last then (if (if least ≤ fast then fast else least) ≤ 8 then
      (if least ≤ fast then fast else least) else 8) else last) ≤ 8 ∧ (if (if (if least ≤ fast then fast else least) ≤ 8 then
      (if least ≤ fast then fast else least) else 8) ≤ last then (if (if least ≤ fast then fast else least) ≤ 8 then
      (if least ≤ fast then fast else least) else 8) else last) ≤ last := by
    clear nspeed elast rlast size quotient
    grind
  generalize (if (if (if least ≤ fast then fast else least) ≤ 8 then
      (if least ≤ fast then fast else least) else 8) ≤ last then (if (if least ≤ fast then fast else least) ≤ 8 then
      (if least ≤ fast then fast else least) else 8) else last) = v at nspeed sspeed
  rw [lt_num nw num_zero] at hback
  cases hback
  by_cases left : w < 0
  · simp only [left, ite_true, Term.true] at h
    exact ⟨-v, neg_num nspeed h, by grind, by grind, .inl (by grind)⟩
  · simp only [left, ite_false, Term.false] at h
    cases h
    have := Rat.mul_le_mul_of_nonneg_right sspeed.2.2 (show 0 ≤ d by grind)
    exact ⟨v, nspeed, by grind, sspeed.2.1, .inr (by grind)⟩

end Climb
