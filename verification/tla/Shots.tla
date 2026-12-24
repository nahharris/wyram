------------------------------ MODULE Shots ------------------------------
EXTENDS Naturals
\* The key of the hook from the keyboard to Wyram.Ability.Hook. Packets carry how often it was pressed
\* and whether it is down. A newer packet takes the place of one that waits, so a step can see several
\* presses at once, or none of a quick one but its count.
\* Hold counts steps of 20 ms. In the game it is 13; 3 has the same cases.
Hold == 3
Presses == 4
Nil == Hold + 1

\* count and down are the keyboard, wire the packet that waits, and input what the owner has.
\* seen, rope and holding belong to the ability.
\* The rest watches: handled adds up the presses of all steps, shot is the press that the last hook came
\* from, and found, kept and held say of the last press whether it alone found a rope on a block, whether
\* the key was seen down since, and for how many steps. lost is a hook that went away without a reason.
VARIABLES count, down, wire, input, seen, rope, holding,
          handled, shot, found, kept, held, lost
keyboard == <<count, down>>
ability == <<seen, rope, holding>>
watched == <<handled, shot, found, kept, held, lost>>
vars == <<keyboard, wire, input, ability, watched>>

Empty == [count |-> 0, down |-> FALSE]
Init == /\ count = 0 /\ down = FALSE /\ wire = {} /\ input = Empty
        /\ seen = 0 /\ rope = "none" /\ holding = Nil
        /\ handled = 0 /\ shot = 0 /\ found = FALSE /\ kept = FALSE /\ held = 0
        /\ lost = FALSE

Key == /\ (~down => count < Presses)
       /\ down' = ~down
       /\ count' = IF down THEN count ELSE count + 1
       /\ wire' = {[count |-> count', down |-> down']}
       /\ UNCHANGED <<input, ability, watched>>
Deliver == /\ wire # {}
           /\ input' \in wire /\ wire' = {}
           /\ UNCHANGED <<keyboard, ability, watched>>

\* One step. holds says whether the look meets something that a hook would hold on to. The terrain
\* decides what becomes of the hook. A menu, or packets that stay away, let go of the keys.
Step(holds, terrain, released) ==
  LET key == input.down /\ ~released
      presses == input.count - seen
      out == rope # "none"
      \* Hook.shoots?
      shoots == /\ presses > 0 /\ ~released
                /\ holds \/ presses % 2 = (IF out THEN 0 ELSE 1)
      now == IF presses = 0 THEN rope ELSE IF shoots THEN "flying" ELSE "none"
      \* Hook.follow
      next == IF now = "none" \/ terrain = "ends" THEN "none"
              ELSE IF terrain = "holds" THEN "attached" ELSE now
      \* Hook.holding and Hook.lets_go?
      time == IF ~key THEN Nil
              ELSE IF presses = 0 THEN (IF holding = Nil THEN Nil ELSE holding + 1)
              ELSE IF presses = 1 /\ rope = "attached" THEN 0 ELSE Nil
      long == time # Nil /\ time >= Hold
      \* The observer
      finds == IF presses > 0 THEN presses = 1 /\ rope = "attached" ELSE found
      keeps == key /\ (presses > 0 \/ kept)
      lasts == IF presses > 0 THEN 0 ELSE IF held < Hold THEN held + 1 ELSE held
  IN  /\ seen' = input.count
      /\ rope' = IF long THEN "none" ELSE next
      /\ holding' = IF rope' = "none" THEN Nil ELSE time
      /\ handled' = handled + presses
      /\ shot' = IF shoots THEN input.count ELSE shot
      /\ found' = finds /\ kept' = keeps /\ held' = lasts
      /\ lost' = (lost \/ /\ out /\ rope' = "none" /\ presses = 0 /\ terrain # "ends"
                          /\ ~(finds /\ keeps /\ lasts >= Hold))
      /\ UNCHANGED <<keyboard, wire, input>>

Next == \/ Key \/ Deliver
        \/ \E holds, released \in BOOLEAN, terrain \in {"stays", "holds", "ends"} :
             Step(holds, terrain, released)

TypeOK == /\ rope \in {"none", "flying", "attached"} /\ holding \in 0..Nil
          /\ seen \in 0..Presses /\ held \in 0..Hold
\* No press is lost or counted twice.
EachPressOnce == handled = seen /\ seen <= count
\* A hook that is out came from the last press. So a press never keeps the old rope.
OneHook == rope # "none" => shot = seen
\* After a long press that found a rope on a block no hook is out, until the next press.
LongPressLetsGo == (found /\ kept /\ held >= Hold) => rope = "none"
\* A hook goes away only by a press, by its terrain or by such a long press.
NeverWithoutReason == ~lost
=============================================================================
