import Elixir.Wyram.Engine.Region

namespace Region

/-- One entry of the idle filter, for either answer from MapSet.member?. -/
theorem keep (revision : Int) (asked : Bool) :
    Elixir.Wyram.Engine.Region.«keep_chunk?/2» (.integer revision)
        (if asked then .atom "true" else .atom "false") =
      .ok (if 0 < revision ∨ asked then .atom "true" else .atom "false") := by
  cases asked <;> by_cases h : 0 < revision <;>
    simp [Elixir.Wyram.Engine.Region.«keep_chunk?/2», Lynx.Except.orElse, h]

end Region
