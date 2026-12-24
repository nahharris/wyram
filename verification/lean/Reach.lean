module

public import Limits
public import Elixir.Wyram.Ability.Edge
public import Elixir.Wyram.Ability.Hang
public import Elixir.Wyram.Ability.Scramble

-- How high jumping, scrambling and hanging can bring a creature from the ground.
@[expose] public section

namespace Reach

open Lynx Lynx.Term Lynx.Term.FiniteFloat Numbers Limits

theorem no_nil {a : Term} {x : Rat} (h : Num a x) :
    Erlang.erlang.«==/2» a (.atom "nil") = .ok (.atom "false") := by
  rcases h with ⟨f, rfl, -⟩ | ⟨n, rfl, -, -⟩ <;> rfl

theorem false_member : isMember (.atom "false") [.atom "false", .atom "nil"] = .atom "true" := by rfl
theorem true_member : isMember (.atom "true") [.atom "false", .atom "nil"] = .atom "false" := by rfl

/-- `Edge.ground/4`: standing counts anew, from exactly where the feet are. -/
theorem ground_standing {turn creature a c feet before reach r : Term} {y : Rat}
    (hc : Has turn "creature" creature) (hg : Has creature "grounded" (.atom "true"))
    (hp : Has creature "position" (.tuple ⟨[a, feet, c]⟩)) (_ : Num feet y)
    (h : Elixir.Wyram.Ability.Edge.«ground/4» turn before reach (.atom "false") = .ok r) :
    r = feet := by
  have both := hg.cons hp
  unfold Has at hc hp
  simp only [Elixir.Wyram.Ability.Edge.«ground/4», hc, both, Except.pure_eq_ok] at h
  exact (Except.ok.inj h).symm

/-- `Edge.ground/4` in the air, unless the ground threw the creature up: the height stays, or it is
no more than the reach below the feet. -/
theorem ground_air {turn creature a c feet before reach r : Term} {y b R : Rat}
    (hc : Has turn "creature" creature) (hg : Has creature "grounded" (.atom "false"))
    (hp : Has creature "position" (.tuple ⟨[a, feet, c]⟩)) (ny : Num feet y) (sy : Sane y)
    (nb : Num before b) (nR : Num reach R) (sR : 0 ≤ R ∧ R ≤ 8)
    (calm : Elixir.Wyram.Ability.Edge.«thrown?/1» turn = .ok (.atom "false"))
    (h : Elixir.Wyram.Ability.Edge.«ground/4» turn before reach (.atom "false") = .ok r) :
    ∃ s, Num r s ∧ (s = b ∨ s ≤ y - R + slack) := by
  have both := hg.cons hp
  unfold Has at hc hp
  unfold Sane at sy
  have away := no_nil nb
  simp only [Elixir.Wyram.Ability.Edge.«ground/4», hc, hp, both, calm, away, false_member,
    guard_true, guard_false, Except.orElse_false, Except.pure_eq_ok, Except.ok_bind, Except.bind_eq_ok] at h
  obtain ⟨low, hlow, h⟩ := peel h
  obtain ⟨low, nl, rl⟩ := sub_near ny nR hlow (by grind) (by grind)
  have el := rl.error 2000000 (by grind) (by grind) (by grind)
  rw [max_num nb nl] at h
  cases h
  refine ⟨_, .ite nb nl, ?_⟩
  unfold slack
  split
  · exact .inl rfl
  · right; grind

/-- `Hang.in_reach?/2`: the hands take no edge beyond the reach. -/
theorem in_reach {edge turn state settings top ground reach : Term} {t s R : Rat}
    (ht : Has edge "top" top) (hs : Has turn "state" state) (hset : Has turn "settings" settings)
    (hR : Has settings "reach" reach) (hg : Has state "ground" ground)
    (nt : Num top t) (ns : Num ground s) (sane : Sane s) (nR : Num reach R) (sR : 0 ≤ R ∧ R ≤ 8)
    (h : Elixir.Wyram.Ability.Hang.«in_reach?/2» edge turn = .ok (.atom "true")) :
    t ≤ s + R + 1 / 1000000 + slack := by
  have both := hset.cons hs
  unfold Has at ht hR hg
  unfold Sane at sane
  simp only [Elixir.Wyram.Ability.Hang.«in_reach?/2», ht, both, hR, hg, Except.bind_eq_ok] at h
  obtain ⟨e, ne, he⟩ : ∃ e, Num (.float ⟨false, 1003, 218766855499149⟩) e ∧ 0 ≤ e ∧
      e ≤ 1 / 1000000 + 1 / 2 ^ 60 := ⟨_, num_float _, by decide +kernel, by decide +kernel⟩
  generalize Term.float ⟨false, 1003, 218766855499149⟩ = same at h ne
  obtain ⟨a, ha, b, hb, h⟩ := h
  obtain ⟨a, na, ra⟩ := add_near ns nR ha (by grind) (by grind)
  have ea := ra.error 2000000 (by grind) (by grind) (by grind)
  obtain ⟨b, nb, rb⟩ := add_near na ne hb (by grind) (by grind)
  have eb := rb.error 2000000 (by grind) (by grind) (by grind)
  rw [le_num nt nb] at h
  unfold slack
  by_cases le : t ≤ b
  · grind
  · simp [le, Term.true, Term.false] at h

end Reach
