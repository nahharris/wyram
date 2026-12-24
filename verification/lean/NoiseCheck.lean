import Noise

/-! Runs the definitions of `Noise` with real 64-bit floats and compares every bit with
what the Rust code printed. This ties the theorems to `worldgen/noise.rs`. -/
open Noise

def float : Ops Float where
  add := (· + ·)
  sub := (· - ·)
  mul := (· * ·)
  div := (· / ·)
  ofInt i := Float.ofInt i
  floor x := x.floor.toInt64.toInt
  lt a b := a < b

/-- As `hash` and `unit` in Rust. -/
def corner (seed : UInt64) : Lattice Float := fun x y z =>
  let word (i : Int) : UInt64 := (Int32.ofInt i).toUInt32.toUInt64
  let v := seed ^^^ word x * 0x9e3779b97f4a7c15 ^^^ word y * 0xd6e8feb86659fd93
    ^^^ word z * 0xbf58476d1ce4e5b9
  let v := (v ^^^ v >>> 30) * 0xbf58476d1ce4e5b9
  let v := (v ^^^ v >>> 27) * 0x94d049bb133111eb
  let v := v ^^^ v >>> 31
  (v >>> 11).toFloat / 9007199254740992

/-- Whether one line agrees. Lines are described in `verification/noise/main.rs`. -/
def agrees (line : String) : Bool := Id.run do
  let words := (line.splitOn " ").filterMap String.toInt?
  let [seed, salt, count, scale, x0, x1, x, y0, y1, y, z0, z1, z, value, low, high] := words
    | false
  let bits (i : Int) := i.toNat.toUInt64
  let scale := Float.ofBits (bits scale)
  let corners := (List.range count.toNat).map fun i =>
    corner (bits seed ^^^ bits salt ^^^ i.toUInt64 * 0x517cc1b727220a95)
  let f := Float.ofInt
  let limits := limits float scale corners (f x0, f y0, f z0) (f x1, f y1, f z1)
  let sample := sample float scale corners (f x) (f y) (f z)
  return sample.toBits == bits value && limits.1.toBits == bits low && limits.2.toBits == bits high

def main (args : List String) : IO UInt32 := do
  let [path] := args | throw (.userError "expected the file with noise from Rust")
  let lines := (← IO.FS.lines path).filter (· ≠ "")
  let wrong := lines.filter (!agrees ·)
  if lines.size < 2000 || !wrong.isEmpty then
    IO.eprintln s!"Noise differs from Rust in {wrong.size} of {lines.size} cases: {wrong[0]?}"
    return 1
  IO.println s!"Noise agrees with Rust in all bits of {lines.size} cases"
  return 0
