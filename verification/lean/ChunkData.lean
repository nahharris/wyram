import Packed
import Elixir.Wyram.Engine.ChunkData

/-! What the engine's `ChunkData.full/1` gives for any value at all. The definition comes
from the compiled Elixir module. -/
namespace ChunkData
open Lynx

/-- An Elixir binary: whole bytes only. -/
def data (bytes : ByteArray) : Term := .bitstring bytes 0 (Term.Bitstring.valid_aligned bytes)

/-- The two bytes at a place, as `World` and the native code find them in full data. -/
def block (bytes : ByteArray) (x y z : Nat) : UInt8 × UInt8 :=
  (bytes[2 * Packed.index x y z]!, bytes[2 * Packed.index x y z + 1]!)

theorem fullStays (bytes : ByteArray) (h : bytes.size = 8192) :
    Elixir.Wyram.Engine.ChunkData.«full/1» (data bytes) = .ok (data bytes) := by
  simp [Elixir.Wyram.Engine.ChunkData.«full/1», data, h, Erlang.erlang.«byte_size/1»]

private theorem repeated (a b : UInt8) (n i : Nat) (h : i < n) :
    (List.replicate n [a, b]).flatten[2 * i]? = some a ∧
    (List.replicate n [a, b]).flatten[2 * i + 1]? = some b := by
  induction n generalizing i with
  | zero => omega
  | succ n ih =>
    rw [List.replicate_succ, List.flatten_cons]
    cases i with
    | zero => simp
    | succ i =>
      have := ih i (by omega)
      simpa [Nat.mul_add] using this

/-- `count` copies of two bytes. -/
private def copies (a b : UInt8) (count : Nat) : ByteArray :=
  ⟨(List.replicate count [a, b]).flatten.toArray⟩

private theorem copies_size (a b : UInt8) (count : Nat) : (copies a b count).size = 2 * count := by
  simp [copies, ByteArray.size, Nat.mul_comm]

private theorem copies_block (a b : UInt8) {count i : Nat} (h : i < count) :
    (copies a b count)[2 * i]! = a ∧ (copies a b count)[2 * i + 1]! = b := by
  have size := copies_size a b count
  have both := repeated a b count i h
  rw [getElem!_pos _ _ (by omega), getElem!_pos _ _ (by omega)]
  simp only [ByteArray.getElem_eq_getElem_data, copies, List.getElem_toArray]
  exact ⟨(List.getElem?_eq_some_iff.mp both.1).2, (List.getElem?_eq_some_iff.mp both.2).2⟩

private theorem copy (a b : UInt8) (count : Nat) (some : 0 < count) (few : count < 2 ^ 32) :
    Erlang.binary.«copy/2» (data ⟨#[a, b]⟩) (.integer count) = .ok (data (copies a b count)) := by
  have limit : ¬ Lynx.Binary.copyLimit [a, b].length ≤ count := by
    simp [Lynx.Binary.copyLimit]; omega
  simp only [Erlang.binary.«copy/2», data, Lynx.Binary.bytes?]
  rw [ite_eq_right (by omega), ite_eq_right (by simp; omega), ite_eq_right (by simpa using limit)]
  rfl

/-- A single block turns into full data with that block at every place. -/
theorem singleFills (bytes : ByteArray) (h : bytes.size = 2) :
    ∃ full, Elixir.Wyram.Engine.ChunkData.«full/1» (data bytes) = .ok (data full) ∧
      full.size = 8192 ∧ ∀ x y z, x < 16 → y < 16 → z < 16 →
        block full x y z = (bytes[0]!, bytes[1]!) := by
  obtain ⟨⟨list⟩⟩ := bytes
  match list, h with
  | [a, b], h =>
    refine ⟨copies a b 4096, ?_, copies_size .., ?_⟩
    · have guard : Elixir.Wyram.Engine.ChunkData.«full/1» (data ⟨#[a, b]⟩) =
          Erlang.binary.«copy/2» (data ⟨#[a, b]⟩) (.integer 4096) := by
        simp [Elixir.Wyram.Engine.ChunkData.«full/1», data, Erlang.erlang.«byte_size/1»,
          Erlang.erlang.«is_binary/1», ByteArray.size]
      rw [guard]
      exact copy a b 4096 (by decide) (by decide)
    · intro x y z hx hy hz
      have := copies_block a b (Packed.roundTrip x y z hx hy hz).1
      simp only [block, this]
      rfl

/-- Nothing else is ever taken for chunk data: no other size, no data that ends within a
byte, and nothing that is not a binary. -/
theorem othersFail (value : Term)
    (h : ∀ bytes, value = data bytes → bytes.size ≠ 2 ∧ bytes.size ≠ 8192) (result : Term) :
    Elixir.Wyram.Engine.ChunkData.«full/1» value ≠ .ok result := by
  cases value with
  | bitstring bytes lastBits valid =>
    by_cases whole : lastBits = 0
    · subst whole
      have sizes := h bytes rfl
      have small : ((bytes.size : Nat) : Int) ≠ 2 := by omega
      have large : ((bytes.size : Nat) : Int) ≠ 8192 := by omega
      simp [Elixir.Wyram.Engine.ChunkData.«full/1», Erlang.erlang.«byte_size/1»,
        Erlang.erlang.«is_binary/1», Elixir.String.Chars.«to_string/1», Lynx.Except.cutoff, small, large]
    · simp [Elixir.Wyram.Engine.ChunkData.«full/1», Erlang.erlang.«byte_size/1»,
        Erlang.erlang.«is_binary/1», Elixir.String.Chars.«to_string/1», Lynx.Except.cutoff, whole]
  | _ =>
    simp [Elixir.Wyram.Engine.ChunkData.«full/1», Erlang.erlang.«byte_size/1»,
      Erlang.erlang.«is_binary/1»]

end ChunkData
