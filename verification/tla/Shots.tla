------------------------------ MODULE Shots ------------------------------
EXTENDS Naturals
\* The key of the hook from the keyboard to Wyram.Ability.Hook. Packets carry how often it was pressed,
\* whether it is down, and whether a menu took the keys. A newer packet takes the place of one that waits,
\* so a step can see several presses at once, or none of a quick one but its count.
\* Hold counts steps of 20 ms. In the game it is 10; 3 has the same cases.
Hold == 3
Presses == 4
\* The ability's `key` when no press is still down for it.
None == [lets |-> FALSE, reels |-> FALSE, time |-> Hold]

\* count, down and menu are the keyboard. raised has the presses that the player ended, not a menu, and
\* noticed says whether a step saw the last menu, whose packet is no longer on its way. wire is the packet
\* that waits, and input what the owner has. seen, rope and key belong to the ability.
\* The rest watches: handled adds up the presses of all steps. Of the last press found says whether a hook
\* was out when it began, status what became of it, lasts for how many steps it was held, and thrown how
\* many hooks came from it. lost is a hook that went away without its terrain and without a tap by the
\* player, who let go of the key and opened no menu.
VARIABLES count, down, menu, raised, noticed, wire, input, seen, rope, key,
          handled, found, status, lasts, thrown, lost
keyboard == <<count, down, menu, raised>>
ability == <<seen, rope, key>>
watched == <<handled, found, status, lasts, thrown, lost>>
vars == <<keyboard, noticed, wire, input, ability, watched>>

Empty == [count |-> 0, down |-> FALSE, menu |-> FALSE]
Init == /\ count = 0 /\ down = FALSE /\ menu = FALSE /\ raised = {} /\ noticed = TRUE
        /\ wire = {} /\ input = Empty
        /\ seen = 0 /\ rope = "none" /\ key = None
        /\ handled = 0 /\ found = FALSE /\ status = "none" /\ lasts = 0 /\ thrown = 0
        /\ lost = FALSE

Send == wire' = {[count |-> count', down |-> down', menu |-> menu']}
\* A key that is pressed ends the menu. This assumes that a step saw the menu before: nobody opens one,
\* closes it and presses a key within a step.
Press == /\ ~down /\ count < Presses /\ (menu => noticed)
         /\ down' = TRUE /\ count' = count + 1 /\ menu' = FALSE /\ Send
         /\ UNCHANGED <<raised, noticed, input, ability, watched>>
Release == /\ down
           /\ down' = FALSE /\ raised' = raised \cup {count} /\ UNCHANGED <<count, menu>> /\ Send
           /\ UNCHANGED <<noticed, input, ability, watched>>
\* A menu, or another window, takes the keys. The packet then says that this one is up.
Menu == /\ ~menu
        /\ down' = FALSE /\ menu' = TRUE /\ noticed' = FALSE /\ UNCHANGED <<count, raised>> /\ Send
        /\ UNCHANGED <<input, ability, watched>>
\* Any other key ends the menu too.
Other == /\ menu /\ noticed
         /\ menu' = FALSE /\ UNCHANGED <<count, down, raised>> /\ Send
         /\ UNCHANGED <<noticed, input, ability, watched>>
Deliver == /\ wire # {}
           /\ input' \in wire /\ wire' = {}
           /\ UNCHANGED <<keyboard, noticed, ability, watched>>

\* What taps do one after the other, for those who watch: each shoots or lets go.
RECURSIVE After(_, _)
After(n, out) == IF n = 0 THEN out ELSE After(n - 1, ~out)

\* One step. The terrain decides what becomes of the hook. stale are packets that stay away, or terrain that
\* isn't loaded.
Step(terrain, stale) ==
  LET stopped == input.menu \/ stale
      held == input.down /\ ~stopped
      presses == input.count - seen
      \* Hook.begun. Another press shows that the one before has ended.
      tapped == key # None /\ key.lets /\ ~key.reels
      before == IF tapped THEN "none" ELSE rope
      \* Hook.out?
      Out(taps) == IF taps % 2 = 0 THEN before # "none" ELSE before = "none"
      \* Hook.means
      means == IF ~Out(presses - 1) THEN "shoot" ELSE IF held THEN "grip" ELSE "let_go"
      \* Hook.wait
      time == key.time + 1
      wait == IF ~held THEN "tap" ELSE IF time >= Hold THEN "hold" ELSE "wait"
      \* Hook.key
      does == IF stopped THEN "nothing" ELSE IF presses > 0 THEN means
              ELSE IF key = None THEN "nothing" ELSE IF key.reels THEN "reel" ELSE wait
      now == CASE does = "shoot" -> "flying"
               [] does = "grip" -> IF presses > 1 THEN "flying" ELSE before
               [] does = "let_go" -> "none"
               [] does = "tap" -> IF key.lets THEN "none" ELSE rope
               [] OTHER -> rope
      \* Hook.follow
      next == IF now = "none" \/ terrain = "ends" THEN "none"
              ELSE IF terrain = "holds" THEN "attached" ELSE now
      \* Those who watch. A press that ended before it was a hold was a tap.
      long == IF presses > 0 THEN 0 ELSE IF lasts < Hold THEN lasts + 1 ELSE lasts
      out == rope # "none" /\ ~(status = "down" /\ found)
      finds == IF presses > 0 THEN After(presses - 1, out) ELSE found
      ended == (status = "down" /\ found /\ seen \in raised)
               \/ \E n \in (seen + 1)..input.count : n \in raised
  IN  /\ seen' = input.count
      /\ rope' = next
      /\ key' = CASE does = "shoot" /\ held -> [lets |-> FALSE, reels |-> FALSE, time |-> 0]
                  [] does = "grip" -> [lets |-> TRUE, reels |-> FALSE, time |-> 0]
                  [] does = "wait" -> [key EXCEPT !.time = time]
                  [] does = "hold" -> [key EXCEPT !.reels = TRUE, !.time = Hold]
                  [] does = "reel" /\ held -> key
                  [] OTHER -> None
      /\ noticed' = (noticed \/ (input.menu /\ wire = {}))
      /\ handled' = handled + presses
      /\ found' = finds /\ lasts' = long
      /\ status' = IF presses = 0 /\ status \notin {"down", "hold"} THEN status
                   ELSE IF stopped THEN "stopped"
                   ELSE IF ~held THEN (IF presses = 0 /\ status = "hold" THEN "done" ELSE "tap")
                   ELSE IF long >= Hold THEN "hold" ELSE "down"
      /\ thrown' = (IF presses > 0 THEN 0 ELSE thrown) + (IF does = "shoot" THEN 1 ELSE 0)
      /\ lost' = (lost \/ (rope # "none" /\ next = "none" /\ terrain # "ends" /\ ~ended))
      /\ UNCHANGED <<keyboard, wire, input>>

Next == \/ Press \/ Release \/ Menu \/ Other \/ Deliver
        \/ \E stale \in BOOLEAN, terrain \in {"stays", "holds", "ends"} : Step(terrain, stale)

TypeOK == /\ rope \in {"none", "flying", "attached"} /\ seen \in 0..Presses /\ lasts \in 0..Hold
          /\ key \in [lets : BOOLEAN, reels : BOOLEAN, time : 0..Hold]
          /\ status \in {"none", "down", "tap", "hold", "done", "stopped"}
\* No press is lost or counted twice.
EachPressOnce == handled = seen /\ seen <= count
\* A press shoots at most one hook, and never when it found one out.
OneHook == thrown <= 1 /\ (found => thrown = 0)
\* A press without a hook out shoots at once.
FirstShot == (seen > 0 /\ ~found /\ status # "stopped") => thrown = 1
\* A tap that found a hook out leaves none.
TapLetsGo == (found /\ status = "tap") => rope = "none"
\* The key reels exactly while it is held for long enough. So a press is a tap or a hold, never both.
ReelsWhileHeld == key.reels <=> status = "hold"
\* A hook goes away only by its terrain, or by a tap that its player ended.
NeverWithoutReason == ~lost
=============================================================================
