------------------------------ MODULE Press ------------------------------
EXTENDS Naturals
\* One jump key that two abilities read in every step: Hook first, then Jump.
\* Times count steps of 20 ms. Late and Early are 0.1 seconds in the game.
Late == 5
Early == 5
Presses == 3

\* held is what both abilities remember of the key, and press counts its presses.
\* late and early are the timers of Jump, buffered the press that early waits for.
\* air and swings belong to Hook. rope says whether a hook holds.
VARIABLES grounded, held, press, late, early, buffered, air, swings, rope,
          jumped, released
vars == <<grounded, held, press, late, early, buffered, air, swings, rope,
          jumped, released>>

Init == /\ grounded \in BOOLEAN /\ rope \in BOOLEAN
        /\ held = FALSE /\ press = 0
        /\ late = (IF grounded THEN Late ELSE 0) /\ early = 0 /\ buffered = 0
        /\ air = 0 /\ swings = FALSE
        /\ jumped = {} /\ released = {}

Least(a, b) == IF a < b THEN a ELSE b
Less(a) == IF a > 0 THEN a - 1 ELSE 0

\* One step of the engine, with update of both abilities, then move, then settle.
\* The player decides key. Terrain and the other abilities decide the rest: whether
\* another action goes on, whether the creature still rises, whether the rope is tight,
\* where the step ends and whether a hook holds after it. Any mix may happen, so the
\* model has more schedules than the game.
Step(key, other, rises, tight, lands, holds) ==
  LET pressed == key /\ ~held
      number == IF pressed THEN press + 1 ELSE press
      free == ~grounded /\ ~other
      \* Hook.update
      inAir == IF free THEN Least(air + 1, Late + 1) ELSE 0
      carried == swings /\ free /\ rope
      release == pressed /\ carried /\ inAir >= Late
      \* Jump.update sees the action that a release starts.
      action == other \/ release
      launch == IF grounded THEN pressed \/ (~action /\ early > 0)
                ELSE pressed /\ ~action /\ ~rises /\ late > 0
      by == IF pressed THEN number ELSE buffered
      \* Hook.move leaves the step of a press to the jump.
      swinging == rope /\ free /\ ~pressed /\ (carried \/ tight)
  IN  /\ number <= Presses
      /\ grounded' = lands
      /\ held' = key
      /\ press' = number
      /\ late' = IF lands THEN Late
                 ELSE IF launch \/ action THEN 0
                 ELSE IF grounded THEN late ELSE Less(late)
      /\ early' = IF launch \/ action THEN 0
                  ELSE IF pressed THEN Early ELSE Less(early)
      /\ buffered' = IF pressed THEN number ELSE buffered
      /\ air' = inAir
      /\ swings' = swinging
      /\ rope' = (holds /\ ~release)
      /\ jumped' = IF launch THEN jumped \cup {by} ELSE jumped
      /\ released' = IF release THEN released \cup {number} ELSE released

Next == \/ \E key, other, rises, tight, lands, holds \in BOOLEAN :
             Step(key, other, rises, tight, lands, holds)
        \/ (press = Presses /\ UNCHANGED vars)

\* No press both jumps and lets go, whether at once or when it waits for the ground.
OnePressOneThing == jumped \cap released = {}
\* The timers stay in their ranges.
TypeOK == /\ air \in 0..(Late + 1) /\ late \in 0..Late /\ early \in 0..Early
          /\ jumped \subseteq 1..Presses /\ released \subseteq 1..Presses
=============================================================================
