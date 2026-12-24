import Elixir.Wyram.Ability.Hook

-- The presses of the hook's key, proved on the functions that the game runs.
namespace Shots
open Lynx

def bool (b : Bool) : Term := if b then Term.true else Term.false

-- What one press does. `out` says whether a hook is out, and `holds` whether a new one would hold.
-- Something that holds gets the next hook. At nothing a hook that is out comes back.
def press (holds out : Bool) : Bool := holds || !out

-- Any number of presses, one after the other.
def after (holds : Bool) : Nat → Bool → Bool
  | 0, out => out
  | n + 1, out => after holds n (press holds out)

-- The function counts what is new since the count of the step before.
theorem presses (count seen : Int) :
    Elixir.Wyram.Ability.Hook.«presses/2» (.integer count) (.integer seen) =
      .ok (.integer (max (count - seen) 0)) := by
  simp [Elixir.Wyram.Ability.Hook.«presses/2»]

-- What a creature handles over any steps, when it remembers the highest count so far.
def handled (seen : Int) : List Int → Int
  | [] => 0
  | count :: rest => max (count - seen) 0 + handled (max seen count) rest

-- However the packets come, late, twice or with several presses in one: each press counts exactly once.
theorem once (seen : Int) (counts : List Int) :
    handled seen counts = counts.foldl max seen - seen := by
  induction counts generalizing seen with
  | nil => simp [handled]
  | cons count rest ih =>
    simp only [handled, List.foldl_cons, ih]
    omega

private theorem afterHolds (n : Nat) (out : Bool) : after true (n + 1) out = true := by
  induction n generalizing out with
  | zero => simp [after, press]
  | succ n ih => rw [after, ih]

private theorem afterNothing (n : Nat) (out : Bool) :
    after false n out = (if n % 2 = 0 then out else !out) := by
  induction n generalizing out with
  | zero => simp [after]
  | succ n ih =>
    rw [after, ih]
    have : n % 2 = 0 ∨ n % 2 = 1 := by omega
    rcases this with h | h <;> cases out <;> simp [press, h, Nat.add_mod]

-- After any number of presses in one step a hook flies exactly when it would after the same presses in
-- steps of their own.
theorem shoots (n : Nat) (out holds : Bool) :
    Elixir.Wyram.Ability.Hook.«shoots?/3» (.integer (n + 1)) (bool out) (bool holds) =
      .ok (bool (after holds (n + 1) out)) := by
  have some : (n : Int) + 1 ≠ 0 := by omega
  cases holds
  · rw [afterNothing]
    have same : ((n : Int) + 1).tmod 2 = ((n : Int) + 1) % 2 :=
      Int.tmod_eq_emod_of_nonneg (by omega)
    have parity : (n + 1) % 2 = 0 ∧ ((n : Int) + 1).tmod 2 = 0 ∨
        (n + 1) % 2 = 1 ∧ ((n : Int) + 1).tmod 2 = 1 := by omega
    rcases parity with ⟨h, i⟩ | ⟨h, i⟩ <;> cases out <;>
      simp [Elixir.Wyram.Ability.Hook.«shoots?/3», bool, h, i, some]
  · rw [afterHolds]
    simp [Elixir.Wyram.Ability.Hook.«shoots?/3», bool, some]

-- Without a press nothing is shot.
theorem nothing (out holds : Term) :
    Elixir.Wyram.Ability.Hook.«shoots?/3» (.integer 0) out holds = .ok Term.false := by
  simp [Elixir.Wyram.Ability.Hook.«shoots?/3»]

-- How the presses are spread over steps changes nothing.
theorem split (holds : Bool) (n m : Nat) (out : Bool) :
    after holds (n + m) out = after holds m (after holds n out) := by
  induction n generalizing out with
  | zero => simp [after]
  | succ n ih =>
    rw [Nat.add_right_comm, after, ih, after]

-- A hold begins only with one press that found a rope on a block.
theorem found (n : Nat) (attached : Bool) (held dt : Term) :
    Elixir.Wyram.Ability.Hook.«holding/4» (.integer (n + 1)) (bool attached) held dt =
      .ok (if n = 0 ∧ attached then .float ⟨false, 0, 0⟩ else .atom "nil") := by
  have some : (n : Int) + 1 ≠ 0 := by omega
  by_cases one : n = 0
  · subst one
    cases attached <;> simp [Elixir.Wyram.Ability.Hook.«holding/4», bool]
  · have more : (n : Int) + 1 ≠ 1 := by omega
    cases attached <;> simp [Elixir.Wyram.Ability.Hook.«holding/4», bool, one, some, more]

-- Without a new press the time only goes on, and where no hold began none begins.
theorem holding (attached dt : Term) (held : Int) (step : Int) :
    Elixir.Wyram.Ability.Hook.«holding/4» (.integer 0) attached (.atom "nil") dt = .ok (.atom "nil") ∧
      Elixir.Wyram.Ability.Hook.«holding/4» (.integer 0) attached (.integer held) (.integer step) =
        .ok (.integer (held + step)) := by
  constructor <;> simp [Elixir.Wyram.Ability.Hook.«holding/4»]

-- So a press that found no rope on a block never lets go by being held, whatever the setting.
theorem firstShot (hold : Term) :
    Elixir.Wyram.Ability.Hook.«lets_go?/2» (.atom "nil") hold = .ok Term.false := by
  simp [Elixir.Wyram.Ability.Hook.«lets_go?/2»]

end Shots
