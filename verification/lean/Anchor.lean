module

public import Runner
public import Elixir.Wyram.Ability.Hook

-- When a hook holds on and when it lets go.
@[expose] public section

namespace Anchor

open Lynx Lynx.Term Numbers Runner

/-- A hook that is out is a map, and so not `nil`. -/
theorem out {rope value : Term} {key : String} (h : Has rope key value) : ∃ entries, rope = .map entries := by
  unfold Has at h
  cases rope with
  | map entries => exact ⟨entries, rfl⟩
  | _ => simp [getMapKeys] at h

/-- `Hook.follow/2` on an attached hook: it stays only while the terrain there is loaded and its block is
still the same. It doesn't move. -/
theorem sameBlock {rope turn answers anchor touch block found r : Term}
    (hs : Has rope "state" (.atom "attached")) (hb : Has rope "block" block)
    (ha : Has turn "answers" answers) (hn : Has answers "anchor" anchor) (ht : Has anchor "touch" touch)
    (hf : touch ≠ .atom "nil" → Has touch "block" found)
    (h : Elixir.Wyram.Ability.Hook.«follow/2» rope turn = .ok r) :
    r = .atom "nil" ∨
      r = rope ∧ touch ≠ .atom "nil" ∧ Erlang.erlang.«==/2» found block = .ok (.atom "true") ∧
      ∀ old new, Has rope "cell" old → Has anchor "cell" new →
        Erlang.erlang.«==/2» new old = .ok (.atom "true") := by
  have two := hb.cons hs
  obtain ⟨entries, rfl⟩ := out hs
  unfold Has at ha hn ht
  simp only [Elixir.Wyram.Ability.Hook.«follow/2», two, ha, hn, ht, Except.pure_eq_ok, Except.ok_bind] at h
  by_cases gone : touch = .atom "nil"
  · subst gone
    simp [differ_atoms, flag, Except.andAlso_eq] at h
    exact .inl h.symm
  · have hf := hf gone
    unfold Has at hf
    obtain ⟨there, first⟩ := differ_flag touch (.atom "nil")
    obtain ⟨same, second⟩ := equal_flag found block
    simp only [first, hf, second, Except.ok_bind, Except.andAlso_eq] at h
    cases there <;> cases same <;> simp [flag] at h
    · exact .inl h.symm
    · exact .inl h.symm
    · obtain ⟨newCell, newRead, h⟩ := peel h
      obtain ⟨oldCell, oldRead, h⟩ := peel h
      obtain ⟨sameCell, eq⟩ := equal_flag newCell oldCell
      cases sameCell <;> simp [eq, flag] at h <;> exact .inl h.symm
    · obtain ⟨newCell, newRead, h⟩ := peel h
      obtain ⟨oldCell, oldRead, h⟩ := peel h
      obtain ⟨sameCell, eq⟩ := equal_flag newCell oldCell
      cases sameCell <;> simp [eq, flag] at h
      · exact .inl h.symm
      · obtain ⟨connecting, -, h⟩ := peel h
        obtain ⟨holds, -, h⟩ := peel h
        split at h
        · cases h
          exact .inl rfl
        · cases h
          refine .inr ⟨rfl, gone, second, ?_⟩
          intro old new ho hn
          unfold Has at ho hn
          simp only [ho, Except.ok.injEq] at oldRead
          simp only [hn, Except.ok.injEq] at newRead
          subst oldCell
          subst newCell
          exact eq
        · cases h

/-- On a connecting block the reply must still name the exact tip. A remaining
core in the same cell does not hold a hook on a retracted arm. -/
theorem tip {rope turn answers anchor touch block found r old new tip point : Term}
    (hs : Has rope "state" (.atom "attached")) (hb : Has rope "block" block)
    (hc : Has rope "connecting" (.atom "true")) (ho : Has rope "cell" old)
    (hk : Has rope "hook" tip) (ha : Has turn "answers" answers)
    (hn : Has answers "anchor" anchor) (ht : Has anchor "touch" touch)
    (hf : Has touch "block" found) (hnc : Has anchor "cell" new)
    (hp : Has anchor "position" point)
    (h : Elixir.Wyram.Ability.Hook.«follow/2» rope turn = .ok r) (kept : r ≠ .atom "nil") :
    Erlang.erlang.«==/2» new old = .ok (.atom "true") ∧
    Erlang.erlang.«==/2» point tip = .ok (.atom "true") := by
  have two := hb.cons hs
  obtain ⟨entries, rfl⟩ := out hs
  obtain ⟨there, hthere⟩ := differ_flag touch (.atom "nil")
  obtain ⟨same, hsame⟩ := equal_flag found block
  obtain ⟨cell, hcell⟩ := equal_flag new old
  obtain ⟨atTip, hatTip⟩ := equal_flag point tip
  unfold Has at ha hn ht hf hc ho hk hnc hp
  simp only [Elixir.Wyram.Ability.Hook.«follow/2», two, ha, hn, ht, hf, hc, ho, hk, hnc, hp,
    hthere, hsame, hcell, hatTip, Except.pure_eq_ok, Except.ok_bind, Except.andAlso_eq] at h
  cases there <;> cases same <;> cases cell <;> cases atTip <;> simp [flag] at h
  all_goals first | exact False.elim (kept h.symm) | exact ⟨hcell, hatTip⟩

/-- The reply has a touch on the same block in the same cell. A connecting
block must still occupy the tip, even when the block itself did not change. -/
def Matches (rope anchor touch found block : Term) : Prop :=
  touch ≠ .atom "nil" ∧ Erlang.erlang.«==/2» found block = .ok (.atom "true") ∧
  ∀ old new, Has rope "cell" old → Has anchor "cell" new →
    Erlang.erlang.«==/2» new old = .ok (.atom "true") ∧
    ∀ hook point, Has rope "connecting" (.atom "true") → Has rope "hook" hook →
      Has anchor "position" point → Erlang.erlang.«==/2» point hook = .ok (.atom "true")

/-- The original hypotheses suffice, including replies without a touch. -/
theorem attached {rope turn answers anchor touch block found r : Term}
    (hs : Has rope "state" (.atom "attached")) (hb : Has rope "block" block)
    (ha : Has turn "answers" answers) (hn : Has answers "anchor" anchor) (ht : Has anchor "touch" touch)
    (hf : touch ≠ .atom "nil" → Has touch "block" found)
    (h : Elixir.Wyram.Ability.Hook.«follow/2» rope turn = .ok r) :
    r = .atom "nil" ∨ r = rope ∧ Matches rope anchor touch found block := by
  by_cases dropped : r = .atom "nil"
  · exact .inl dropped
  obtain ⟨same, there, blockEq, cellEq⟩ := (sameBlock hs hb ha hn ht hf h).resolve_left dropped
  refine .inr ⟨same, there, blockEq, ?_⟩
  intro old new ho hnc
  refine ⟨cellEq old new ho hnc, ?_⟩
  intro hook point hc hk hp
  exact (tip hs hb hc ho hk ha hn ht (hf there) hnc hp h dropped).2

/-- Losing the touch, block, cell or required contact releases the rope. -/
theorem release {rope turn answers anchor touch block found r : Term}
    (hs : Has rope "state" (.atom "attached")) (hb : Has rope "block" block)
    (ha : Has turn "answers" answers) (hn : Has answers "anchor" anchor) (ht : Has anchor "touch" touch)
    (hf : touch ≠ .atom "nil" → Has touch "block" found)
    (h : Elixir.Wyram.Ability.Hook.«follow/2» rope turn = .ok r)
    (lost : ¬ Matches rope anchor touch found block) : r = .atom "nil" :=
  (attached hs hb ha hn ht hf h).resolve_right (fun kept => lost kept.2)

/-- `Hook.follow/2` on a hook in flight, which has no block yet: where the terrain isn't loaded, or where
it meets a block that holds no hook, it is gone. Only one that met nothing flies on. -/
theorem flying {rope turn answers settings ray old missing touch position r : Term} {holds : Bool}
    (hs : Has rope "state" (.atom "flying")) (hb : getMapKeys [.atom "block", .atom "state"] rope = [])
    (ho : Has rope "hook" old) (ha : Has turn "answers" answers) (hse : Has turn "settings" settings)
    (hf : Has answers "flight" ray) (hu : Has ray "unavailable" missing) (ht : Has ray "touch" touch)
    (hp : Has ray "position" position) (hk : touch ≠ .atom "nil" → Has touch "hooks" (flag holds))
    (h : Elixir.Wyram.Ability.Hook.«follow/2» rope turn = .ok r) :
    r = .atom "nil" ∨ touch ≠ .atom "nil" ∧ holds = Bool.true ∨
      touch = .atom "nil" ∧ Has r "hook" position ∧ Has r "state" (.atom "flying") := by
  have two := ha.cons hse
  obtain ⟨next, put, has, map⟩ := ho.update position
  have flies := update_other (by decide) hs put
  obtain ⟨entries, rfl⟩ := out hs
  obtain ⟨blind, hblind⟩ := truthy missing
  have nothing : Erlang.erlang.«/=/2» (.atom "nil") (.atom "nil") = .ok (.atom "false") := by
    simp [differ_atoms, flag]
  have short : ∀ other, Lynx.Except.andAlso (.ok (.atom "false")) other = .ok (.atom "false") := fun _ => rfl
  unfold Has at hs hf hu ht hp
  by_cases gone : touch = .atom "nil"
  · subst gone
    simp only [Elixir.Wyram.Ability.Hook.«follow/2», hb, hs, two, hf, hu, ht, hp, hblind, nothing, short,
      false_truth, map, put, guard_true, guard_false, Except.pure_eq_ok, Except.ok_bind] at h
    cases blind with
    | true =>
      simp only [ite_true, guard_true] at h
      cases h
      exact .inl rfl
    | false =>
      simp only [Bool.false_eq_true, ite_false, guard_false] at h
      obtain ⟨far, -, h⟩ := peel h
      split at h
      · cases h
        exact .inl rfl
      · cases h
        exact .inr (.inr ⟨rfl, has, flies⟩)
      · cases h
  · cases holds with
    | true => exact .inr (.inl ⟨gone, rfl⟩)
    | false =>
      have hk := hk gone
      obtain ⟨block, rfl⟩ := out hk
      have there : Erlang.erlang.«/=/2» (.map block) (.atom "nil") = .ok (.atom "true") := by
        unfold Erlang.erlang.«/=/2»
        rw [equal_eq_decide, compare_step]
        rfl
      have both : Lynx.Except.andAlso (.ok (.atom "true")) (.ok (.atom "false")) = .ok (.atom "false") := rfl
      have either : ∀ other, Lynx.Except.orElse (.ok (.atom "true")) other = .ok (.atom "true") := fun _ => rfl
      unfold Has flag at hk
      simp only [Bool.false_eq_true, ite_false] at hk
      simp only [Elixir.Wyram.Ability.Hook.«follow/2», hb, hs, two, hf, hu, ht, hk, hblind, there, both,
        either, false_truth, guard_false, Except.pure_eq_ok, Except.ok_bind] at h
      cases blind with
      | true =>
        simp only [ite_true, guard_true] at h
        cases h
        exact .inl rfl
      | false =>
        simp only [Bool.false_eq_true, ite_false, guard_false] at h
        cases h
        exact .inl rfl

end Anchor
