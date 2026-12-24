module

public import Limits
public import Elixir.Wyram.Ability.Bounce

-- What a bouncy side gives back.
@[expose] public section

namespace Bounce

open Lynx Lynx.Term Lynx.Term.FiniteFloat Numbers Limits

theorem not_nothing {a : Term} {x : Rat} (h : Num a x) :
    isMember a [.atom "false", .atom "nil"] = .atom "false" := by
  rcases h with ⟨f, rfl, -⟩ | ⟨n, rfl, -, -⟩ <;> rfl

/-- `Bounce.boosted/3`: a press adds no more than the boost. It leads to no more than `highest`, or to
less than the impact, and it never makes a bounce slower or faster than the body allows. -/
theorem boosted {plain impact turn creature settings body high boost limit r : Term} {p i H b M : Rat}
    (hc : Has turn "creature" creature) (hs : Has turn "settings" settings)
    (hb : Has creature "body" body) (hh : Has settings "highest" high)
    (hbo : Has settings "boost" boost) (hM : Has body "max_speed" limit)
    (np : Num plain p) (ni : Num impact i) (nH : Num high H) (nb : Num boost b) (nM : Num limit M)
    (sp : 0 ≤ p ∧ p ≤ 1000) (si : 0 ≤ i ∧ i ≤ 1000) (sb : 0 ≤ b ∧ b ≤ 100)
    (h : Elixir.Wyram.Ability.Bounce.«boosted/3» plain impact turn = .ok r) :
    ∃ v, Num r v ∧ p ≤ v ∧ v ≤ p + b + slack ∧ (p ≤ M → v ≤ M) ∧
      (v = p ∨ v ≤ H ∨ v ≤ 24 / 25 * i + slack) := by
  have two := hc.cons hs
  unfold Has at hb hh hbo hM
  unfold slack
  simp only [Elixir.Wyram.Ability.Bounce.«boosted/3», two, hb, hh, hbo, hM, Except.pure_eq_ok,
    Except.ok_bind, Except.bind_eq_ok] at h
  obtain ⟨part, npart, spart⟩ : ∃ e, Num (.float ⟨false, 1022, 4053239664633446⟩) e ∧ 0 ≤ e ∧
      e ≤ 951 / 1000 := ⟨_, num_float _, by decide +kernel, by decide +kernel⟩
  generalize Term.float ⟨false, 1022, 4053239664633446⟩ = kept at h npart
  obtain ⟨back, hback, most, hmost, top, htop, sum, hsum, less, hless, h⟩ := h
  have size := mul_abs_le (p := i) (e := part) (P := 1000) (E := 1) (by grind) (by grind)
  obtain ⟨back, nback, rback⟩ := mul_near ni npart hback (by grind) (by grind)
  have eback := rback.error 1000 (by grind) (by grind) (by grind)
  have part' := Rat.mul_le_mul_of_nonneg_left spart.2 si.1
  rw [max_num nH nback] at hmost
  cases hmost
  have nmost := Num.ite (p := back ≤ H) nH nback
  rw [min_num nmost nM] at htop
  cases htop
  have ntop := Num.ite (p := (if back ≤ H then H else back) ≤ M) nmost nM
  obtain ⟨sum, nsum, rsum⟩ := add_near np nb hsum (by grind) (by grind)
  have esum := rsum.error 1100 (by grind) (by grind) (by grind)
  rw [min_num nsum ntop] at hless
  cases hless
  rw [max_num (.ite nsum ntop) np] at h
  cases h
  refine ⟨_, .ite (.ite nsum ntop) np, ?_⟩
  clear nmost ntop nback rback rsum nsum hback hsum two hb hh hbo hM
  grind

/-- `Bounce.speed/3` of a fall: never more than the impact, and no more than what the creature has where
it meets the ground. `up` and `from` are its speed and height before the step. -/
theorem fall {turn contact state creature body a impact c x feet z from' up gravity r : Term}
    {i y f u g : Rat} (hc : Has turn "contact" contact) (hs : Has turn "state" state)
    (hcr : Has turn "creature" creature) (hb : Has creature "body" body)
    (hf : Has state "from" (.tuple ⟨[from', up]⟩)) (hp : Has contact "position" (.tuple ⟨[x, feet, z]⟩))
    (hg : Has body "gravity" gravity) (ni : Num impact i) (si : -1000 ≤ i ∧ i < 0)
    (ny : Num feet y) (sy : Sane y) (nf : Num from' f) (sf : Sane f) (nu : Num up u)
    (su : -1000 ≤ u ∧ u ≤ 1000) (ng : Num gravity g) (sg : 0 ≤ g ∧ g ≤ 1000)
    (h : Elixir.Wyram.Ability.Bounce.«speed/3» (.integer 1) (.tuple ⟨[a, impact, c]⟩) turn = .ok r) :
    ∃ s, Num r s ∧ 0 ≤ s ∧ s ≤ -i ∧
      s * s ≤ u * u + 2 * g * ((if y ≤ f then f - y else 0) + slack) + slack := by
  have two := hc.cons hs
  unfold Has at hcr hb hf hp hg
  unfold Sane at sy sf
  unfold slack
  have below : i < 0 := si.2
  simp only [Elixir.Wyram.Ability.Bounce.«speed/3», two, hf, lt_num ni num_zero, below, ite_true, Term.true,
    Except.guard_ok, hcr, hb, hp, hg, Except.pure_eq_ok, Except.ok_bind, Except.bind_eq_ok] at h
  have nought := num_nought
  generalize Term.float ⟨false, 0, 0⟩ = zero at h nought
  obtain ⟨hit, hhit, uu, huu, two', htwo, way, hway, drop, hdrop, gain, hgain, sum, hsum, root, hroot, h⟩ := h
  have nhit := neg_num ni hhit
  have su2 := mul_abs_le su su
  obtain ⟨uu, nuu, ruu⟩ := mul_near nu nu huu (by grind) (by grind)
  have u0 := square_nonneg u
  have euu := ruu.error 1000000 (by grind) (by grind) (by grind)
  have uu0 := ruu.nonneg u0
  obtain ⟨two', ntwo, rtwo⟩ := mul_near num_integer_two ng htwo (by grind) (by grind)
  have etwo := rtwo.error (2 * g + 1 / 2 ^ 100) (by grind) (by grind) (by grind)
  have two0 := rtwo.nonneg (by grind)
  obtain ⟨way, nway, rway⟩ := sub_near nf ny hway (by grind) (by grind)
  have eway := rway.error 2000000 (by grind) (by grind) (by grind)
  rw [max_num nought nway] at hdrop
  cases hdrop
  have ndrop := Num.ite (p := way ≤ 0) nought nway
  have sdrop : 0 ≤ (if way ≤ 0 then 0 else way) ∧ (if way ≤ 0 then 0 else way) ≤ 2000001 ∧
      (if way ≤ 0 then 0 else way) ≤ (if y ≤ f then f - y else 0) + 1 / 2 ^ 31 := by grind
  generalize (if way ≤ 0 then 0 else way) = drop at ndrop sdrop
  generalize (if y ≤ f then f - y else 0) = far at sdrop ⊢
  have size := mul_abs_le (p := two') (e := drop) (P := 2001) (E := 2000001) (by grind) (by grind)
  obtain ⟨gain, ngain, rgain⟩ := mul_near ntwo ndrop hgain (by grind) (by grind)
  have product := Rat.mul_nonneg two0 sdrop.1
  have egain := rgain.error (two' * drop + 1 / 2 ^ 100) (by grind) (by grind) (by grind)
  have gain0 := rgain.nonneg product
  obtain ⟨sum, nsum, rsum⟩ := add_near nuu ngain hsum (by grind) (by grind)
  have esum := rsum.error (uu + gain + 1 / 2 ^ 100) (by grind) (by grind) (by grind)
  have sum0 := rsum.nonneg (by grind)
  obtain ⟨root, nroot, rroot⟩ := sqrt_root nsum hroot
  rw [min_num nhit nroot] at h
  cases h
  have root0 := rroot.nonneg
  have least : 0 ≤ (if -i ≤ root then -i else root) ∧ (if -i ≤ root then -i else root) ≤ root := by grind
  refine ⟨_, .ite nhit nroot, least.1, by grind, ?_⟩
  have square := mul_le least.1 least.2 least.1 least.2
  generalize (if -i ≤ root then -i else root) = s at square
  have high := rroot.high
  -- The size of the errors, for a drop of up to 2,000,000 blocks.
  have g1 := Rat.mul_le_mul_of_nonneg_left sdrop.2.2 (show 0 ≤ 2 * g by grind)
  have g2 := mul_le two0 etwo.2 sdrop.1 (Rat.le_refl (a := drop))
  have g3 := mul_le sg.1 (Rat.le_refl (a := g)) sdrop.1 sdrop.2.1
  clear ruu rtwo rway rgain rsum rroot eway size least two hcr hb hf hp hg nought
  have a1 : gain ≤ 2 * (g * drop) + g * drop / 2 ^ 50 + 1 / 2 ^ 60 := by grind
  have a2 : sum ≤ uu + gain + (uu + gain) / 2 ^ 52 + 1 / 2 ^ 90 := by grind
  clear egain esum etwo g2
  have a3 : sum ≤ u * u + 2 * (g * drop) + g * drop / 2 ^ 49 + 1 / 2 ^ 31 := by grind
  have a4 : root * root ≤ sum + sum / 2 ^ 51 := by grind
  clear a1 a2 euu high
  grind

/-- A side that was hit, as `Bounce.bounces/1` sees it: it throws back less than it got, and nothing
that is slower than `least`. -/
theorem side {axis impact settings turn touched rest creature body bounciness speed least limit r : Term}
    {n : Int} {b s L M : Rat} (hax : axis = .integer n)
    (ht : Has touched "bounciness" bounciness) (hcr : Has turn "creature" creature)
    (hb : Has creature "body" body) (hM : Has body "max_speed" limit) (hL : Has settings "least" least)
    (nb : Num bounciness b) (sb : 0 ≤ b ∧ b ≤ 9 / 10) (nL : Num least L) (nM : Num limit M)
    (hs : Elixir.Wyram.Ability.Bounce.«speed/3» axis impact turn = .ok speed) (ns : Num speed s)
    (ss : 0 ≤ s ∧ s ≤ 1000)
    (h : Elixir.Wyram.Ability.Bounce.«-bounces/1-fun-0-/6» axis impact settings turn touched rest = .ok r) :
    r = rest ∨ ∃ away plain boosted p, r = .cons (.map [(.atom "axis", axis), (.atom "away", away),
        (.atom "plain", plain), (.atom "boosted", boosted)]) rest ∧
      (away = .integer 1 ∨ away = .integer (-1)) ∧ Num plain p ∧ L ≤ p ∧ p ≤ s ∧ p ≤ M ∧
      p ≤ 9 / 10 * s + slack ∧
      (boosted = .atom "nil" ∨ Elixir.Wyram.Ability.Bounce.«boosted/3» plain speed turn = .ok boosted) := by
  subst hax
  unfold Has at ht hcr hb hM hL
  unfold slack
  simp only [Elixir.Wyram.Ability.Bounce.«-bounces/1-fun-0-/6», ht, gt_num nb num_zero, Except.ok_bind] at h
  by_cases bouncy : 0 < b
  · simp only [bouncy, ite_true, Term.true, hs, Except.ok_bind, not_nothing ns, guard_false, hcr, hb, hM, hL,
      Except.pure_eq_ok] at h
    obtain ⟨back, hback, h⟩ := peel h
    obtain ⟨plain, hplain, h⟩ := peel h
    have size := mul_abs_le (p := s) (e := b) (P := 1000) (E := 1) (by grind) (by grind)
    obtain ⟨back, nback, rback⟩ := mul_near ns nb hback (by grind) (by grind)
    have eback := rback.error 1000 (by grind) (by grind) (by grind)
    have part := Rat.mul_le_mul_of_nonneg_left sb.2 ss.1
    have less := rback.le ns (by grind)
    rw [min_num nback nM] at hplain
    cases hplain
    have nplain := Num.ite (p := back ≤ M) nback nM
    have splain : (if back ≤ M then back else M) ≤ back ∧ (if back ≤ M then back else M) ≤ M := by grind
    generalize (if back ≤ M then back else M) = p at nplain splain
    simp only [not_nothing nplain, guard_false, ge_num nplain nL, Except.ok_bind] at h
    by_cases enough : L ≤ p
    · right
      simp only [enough, ite_true, Term.true] at h
      obtain ⟨place, hplace, h⟩ := peel h
      obtain ⟨way, hway, h⟩ := peel h
      obtain ⟨away, haway, h⟩ := peel h
      obtain ⟨high, hhigh, h⟩ := peel h
      obtain ⟨boosted, hboosted, h⟩ := peel h
      cases h
      refine ⟨away, _, boosted, p, rfl, ?_, nplain, enough, by grind, splain.2, by grind, ?_⟩
      · obtain ⟨sign, hsign, haway⟩ := peel haway
        split at haway
        · cases haway; exact .inl rfl
        · cases haway; exact .inr rfl
        · cases haway
      · split at hboosted
        · cases hboosted; exact .inl rfl
        · exact .inr hboosted
        · cases hboosted
    · left
      simp only [enough, ite_false, Term.false] at h
      cases h
      rfl
  · left
    simp only [bouncy, ite_false, Term.false] at h
    cases h
    rfl

/-- Impacts that follow each other without a press, each no harder than the bounce before let it be.
The flight between them may add a twentieth through rounding and the length of a step. -/
inductive Row (least : Rat) : Nat → Rat → Rat → Prop
  | first (s : Rat) (fast : s ≤ 100) : Row least 0 s s
  | next {n first s} (before : Row least n first s) (p s' : Rat) (bounce : least ≤ p)
      (back : p ≤ 9 / 10 * s + slack) (flight : s' ≤ 21 / 20 * p) : Row least (n + 1) first s'

/-- They end: a creature that nobody pushes bounces less than 200 times on level ground. -/
theorem ends {least first s : Rat} {n : Nat} (settings : 1 / 100 ≤ least) (row : Row least n first s) :
    n < 200 := by
  have decay : ∀ {n first s}, Row least n first s →
      s ≤ 100 * (19 / 20) ^ n + 1 / 2 ^ 20 := by
    intro n first s row
    induction row with
    | first s fast => simp; grind
    | next before p s' bounce back flight ih =>
      rw [Rat.pow_succ]
      unfold slack at back
      grind
  have falling : ∀ n : Nat, 0 ≤ ((19 : Rat) / 20) ^ n ∧ ((19 : Rat) / 20) ^ (n + 1) ≤ (19 / 20) ^ n := by
    intro n
    have positive : 0 ≤ ((19 : Rat) / 20) ^ n := Rat.pow_nonneg (by grind)
    rw [Rat.pow_succ]
    grind
  have later : ∀ k : Nat, ((19 : Rat) / 20) ^ (199 + k) ≤ (19 / 20) ^ 199 := by
    intro k
    induction k with
    | zero => exact Rat.le_refl
    | succ k ih => exact Rat.le_trans (falling (199 + k)).2 ih
  apply Decidable.byContradiction
  intro long
  cases row with
  | first => omega
  | @next m _ s before p s' bounce back flight =>
    have d := decay before
    have l := later (m - 199)
    rw [show 199 + (m - 199) = m by omega] at l
    have small : ((19 : Rat) / 20) ^ 199 ≤ 1 / 20000 := by decide +kernel
    unfold slack at back
    grind

end Bounce
