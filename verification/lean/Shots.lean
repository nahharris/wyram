module

public import Numbers
public import Runner
public import Elixir.Wyram.Ability.Hook

-- The presses of the hook's key, proved on the functions that the game runs.
@[expose] public section

namespace Shots
open Lynx Numbers

def bool (b : Bool) : Term := if b then Term.true else Term.false

-- What one tap does. `out` says whether a hook is out, and `holds` whether a new one would hold.
-- Something that holds gets the next hook. At nothing a hook that is out comes back.
def press (holds out : Bool) : Bool := holds || !out

-- Any number of taps, one after the other.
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

-- After any number of taps in one step a hook is out exactly when it would be after the same taps in
-- steps of their own.
theorem taps (n : Nat) (out holds : Bool) :
    Elixir.Wyram.Ability.Hook.«out?/3» (.integer n) (bool out) (bool holds) =
      .ok (bool (after holds n out)) := by
  cases n with
  | zero =>
    change Elixir.Wyram.Ability.Hook.«out?/3» (.integer 0) _ _ = _
    simp [Elixir.Wyram.Ability.Hook.«out?/3», after]
  | succ n =>
    change Elixir.Wyram.Ability.Hook.«out?/3» (.integer ((n : Int) + 1)) _ _ = _
    have some : (n : Int) + 1 ≠ 0 := by omega
    cases holds
    · rw [afterNothing]
      have same : ((n : Int) + 1).tmod 2 = ((n : Int) + 1) % 2 :=
        Int.tmod_eq_emod_of_nonneg (by omega)
      have parity : (n + 1) % 2 = 0 ∧ ((n : Int) + 1).tmod 2 = 0 ∨
          (n + 1) % 2 = 1 ∧ ((n : Int) + 1).tmod 2 = 1 := by omega
      rcases parity with ⟨h, i⟩ | ⟨h, i⟩ <;> cases out <;>
        simp [Elixir.Wyram.Ability.Hook.«out?/3», bool, h, i, some]
    · rw [afterHolds]
      simp [Elixir.Wyram.Ability.Hook.«out?/3», bool, some]

-- How the taps are spread over steps changes nothing.
theorem split (holds : Bool) (n m : Nat) (out : Bool) :
    after holds (n + m) out = after holds m (after holds n out) := by
  induction n generalizing out with
  | zero => simp [after]
  | succ n ih =>
    rw [Nat.add_right_comm, after, ih, after]

-- What the last of n + 1 presses does. The ones before it were taps. Without a hook out it shoots.
-- Otherwise it waits while the key is down, and an ended one shoots if the look met something that holds.
theorem means (n : Nat) (out holds held : Bool) :
    Elixir.Wyram.Ability.Hook.«means/4» (.integer (n + 1)) (bool out) (bool holds) (bool held) =
      .ok (.atom (if after holds n out then
        (if held then "wait" else if holds then "shoot" else "let_go") else "shoot")) := by
  have one : (n : Int) + 1 - 1 = n := by omega
  have before := taps n out holds
  cases a : after holds n out <;> cases holds <;> cases held <;> rw [a] at before <;>
    simp [bool] at before <;>
    simp [Elixir.Wyram.Ability.Hook.«means/4», bool, one, before, Runner.differ_atoms, Runner.flag,
      Except.andAlso_eq]

-- So a press that found a hook out never shoots while the key is down.
theorem downThrowsNothing (n : Nat) (out holds : Bool) (found : after holds n out = true) :
    Elixir.Wyram.Ability.Hook.«means/4» (.integer (n + 1)) (bool out) (bool holds) (bool true) =
      .ok (.atom "wait") := by
  rw [means, found]
  rfl

-- A tap leaves the same whether it is over in the step of the press or later: one hook if the look met
-- something that holds, and otherwise none.
theorem tapThrows (n : Nat) (out holds : Bool) (found : after holds n out = true) :
    Elixir.Wyram.Ability.Hook.«means/4» (.integer (n + 1)) (bool out) (bool holds) (bool false) =
        .ok (.atom (if holds then "shoot" else "let_go")) ∧
      after holds (n + 1) out = holds := by
  constructor
  · rw [means, found]
    rfl
  · rw [split, found]
    cases holds <;> rfl

-- A key that goes up while the press waits makes a tap of it, however long the last step was.
theorem goesUp (time hold : Term) :
    Elixir.Wyram.Ability.Hook.«wait/3» Term.false time hold = .ok (.atom "tap") := by
  simp [Elixir.Wyram.Ability.Hook.«wait/3»]

-- With the floats of the game: a press never becomes a tap while the key is down. It is a hold once it was
-- held as long as the setting says, and not yet when it is two billionths of a second shorter.
theorem staysDown {time hold r : Term} {t h : Rat} (nt : Num time t) (nh : Num hold h)
    (sh : 0 ≤ h ∧ h ≤ 10)
    (done : Elixir.Wyram.Ability.Hook.«wait/3» Term.true time hold = .ok r) :
    (r = .atom "hold" ∨ r = .atom "wait") ∧ (h ≤ t → r = .atom "hold") ∧
      (t ≤ h - 1 / 500000000 → r = .atom "wait") := by
  obtain ⟨e, ne, he⟩ : ∃ e, Num (.float ⟨false, 993, 332103651088021⟩) e ∧ 1 / 2000000000 ≤ e ∧
      e ≤ 1 / 900000000 := ⟨_, num_float _, by decide +kernel, by decide +kernel⟩
  simp only [Elixir.Wyram.Ability.Hook.«wait/3»] at done
  generalize Term.float ⟨false, 993, 332103651088021⟩ = moment at done ne
  obtain ⟨m, hm, done⟩ := peel done
  obtain ⟨m, nm, rm⟩ := sub_near nh ne hm (by grind) (by grind)
  have em := rm.error 10 (by grind) (by grind) (by grind)
  rw [gt_num nt nm] at done
  by_cases long : m < t
  · rw [ite_eq_left long] at done
    simp at done
    subst done
    exact ⟨.inl rfl, fun _ => rfl, fun short => absurd long (by grind)⟩
  · rw [ite_eq_right long] at done
    simp at done
    subst done
    exact ⟨.inr rfl, fun far => absurd far (by grind), fun _ => rfl⟩

end Shots
