/-! Every column of a plain chunk counts. `plain::block` in Rust joins the parts of all
columns, one after the other. Kani proves `Step` for the real `join`, and that the loop
leaves out no column. Here is the induction over the loop. -/
namespace Columns

variable {Filling : Type}

/-- What fills a part, and the top of the ground or island there. -/
abbrev Part (Filling : Type) := Filling × Int

/-- `whole` has the filling of `part` and is at least as high. -/
def Covers (whole part : Part Filling) : Prop := whole.1 = part.1 ∧ part.2 ≤ whole.2

/-- What `joined_columns_agree` in Kani shows about `join`. -/
def Step (join : Part Filling → Option (Part Filling) → Option (Part Filling)) : Prop :=
  ∀ known other result, join known other = some result →
    Covers result known ∧ ∃ part, other = some part ∧ Covers result part

theorem all_count {join : Part Filling → Option (Part Filling) → Option (Part Filling)}
    (step : Step join) (rest : List (Option (Part Filling))) :
    ∀ first result, rest.foldlM join first = some result →
      Covers result first ∧ ∀ other ∈ rest, ∃ part, other = some part ∧ Covers result part := by
  induction rest with
  | nil =>
    intro first result h
    simp at h
    subst h
    exact ⟨⟨rfl, Int.le_refl _⟩, by simp⟩
  | cons next rest ih =>
    intro first result h
    rw [List.foldlM_cons] at h
    cases joined : join first next with
    | none => simp [joined] at h
    | some known =>
      simp only [joined, Option.bind_eq_bind, Option.bind_some] at h
      obtain ⟨⟨same, higher⟩, others⟩ := ih known result h
      obtain ⟨⟨s1, h1⟩, part, found, s2, h2⟩ := step first next known joined
      refine ⟨⟨same.trans s1, Int.le_trans h1 higher⟩, ?_⟩
      intro other member
      rcases List.mem_cons.mp member with rfl | member
      · exact ⟨part, found, same.trans s2, Int.le_trans h2 higher⟩
      · exact others other member

/-- The step can be made: joining equal fillings and taking the higher top. So the
theorem is not about nothing. -/
theorem step_exists [DecidableEq Filling] :
    Step (fun (known : Part Filling) other => other.bind fun part =>
      if known.1 = part.1 then some (known.1, max known.2 part.2) else none) := by
  intro known other result h
  cases other with
  | none => simp at h
  | some part =>
    simp only [Option.bind_some] at h
    split at h
    · rename_i same
      cases h
      exact ⟨⟨rfl, Int.le_max_left _ _⟩, part, rfl, same, Int.le_max_right _ _⟩
    · cases h

end Columns
