------------------------------ MODULE Shots ------------------------------
EXTENDS Naturals
\* The key of the hook from the keyboard to Wyram.Ability.Hook. Packets carry how often it was pressed,
\* whether it is down, and whether a menu took the keys. A newer packet takes the place of one that waits,
\* so a step can see several presses at once, or none of a quick one but its count.
\* Hold counts steps of 20 ms. In the game it is 13; 3 has the same cases.
Hold == 3
Presses == 4
\* The ability's `waiting` when no press can still become a tap.
None == [place |-> FALSE, time |-> Hold]

\* count, down and menu are the keyboard. raised has the presses that the player ended, not a menu, and
\* noticed says whether a step saw the last menu, whose packet is no longer on its way. wire is the packet
\* that waits, and input what the owner has. seen, rope and waiting belong to the ability.
\* The rest watches: handled adds up the presses of all steps. Of the last press found says whether a hook
\* was out when it began, met whether the look met something that holds, status what became of it, lasts
\* for how many steps it was held, and thrown how many hooks came from it.
\* stray is a hook that flew before its player let go of the key, though it had found one out. lost is one
\* that went away without a press and without its terrain.
VARIABLES count, down, menu, raised, noticed, wire, input, seen, rope, waiting,
          handled, found, met, status, lasts, thrown, stray, lost
keyboard == <<count, down, menu, raised>>
ability == <<seen, rope, waiting>>
watched == <<handled, found, met, status, lasts, thrown, stray, lost>>
vars == <<keyboard, noticed, wire, input, ability, watched>>

Empty == [count |-> 0, down |-> FALSE, menu |-> FALSE]
Init == /\ count = 0 /\ down = FALSE /\ menu = FALSE /\ raised = {} /\ noticed = TRUE
        /\ wire = {} /\ input = Empty
        /\ seen = 0 /\ rope = "none" /\ waiting = None
        /\ handled = 0 /\ found = FALSE /\ met = FALSE /\ status = "none" /\ lasts = 0 /\ thrown = 0
        /\ stray = FALSE /\ lost = FALSE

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

\* What presses do one after the other, for those who watch: something that holds gets the next hook, and
\* at nothing a hook that is out comes back.
RECURSIVE After(_, _, _)
After(n, out, holds) == IF n = 0 THEN out ELSE After(n - 1, holds \/ ~out, holds)

\* One step. holds says whether the look meets something that a hook would hold on to. The terrain
\* decides what becomes of the hook. stale are packets that stay away, or terrain that isn't loaded.
Step(holds, terrain, stale) ==
  LET stopped == input.menu \/ stale
      key == input.down /\ ~stopped
      presses == input.count - seen
      out == rope # "none" \/ waiting.place
      \* Hook.out?
      Out(taps) == IF taps = 0 THEN out ELSE holds \/ taps % 2 = (IF out THEN 0 ELSE 1)
      \* Hook.means
      means == IF ~Out(presses - 1) THEN "shoot"
               ELSE IF key THEN "wait" ELSE IF holds THEN "shoot" ELSE "let_go"
      \* Hook.wait
      time == waiting.time + 1
      wait == IF ~key THEN "tap" ELSE IF time >= Hold THEN "hold" ELSE "wait"
      \* Hook.key
      does == IF stopped THEN "nothing" ELSE IF presses > 0 THEN means
              ELSE IF waiting = None THEN "nothing" ELSE wait
      shoots == does = "shoot" \/ (does = "tap" /\ waiting.place)
      now == IF shoots THEN "flying" ELSE IF presses = 0 THEN rope ELSE "none"
      \* Hook.follow
      next == IF now = "none" \/ terrain = "ends" THEN "none"
              ELSE IF terrain = "holds" THEN "attached" ELSE now
      \* Those who watch
      long == IF presses > 0 THEN 0 ELSE IF lasts < Hold THEN lasts + 1 ELSE lasts
      finds == IF presses > 0 THEN After(presses - 1, out, holds) ELSE found
  IN  /\ seen' = input.count
      /\ rope' = next
      /\ waiting' = IF does # "wait" THEN None
                    ELSE IF presses > 0 THEN [place |-> holds, time |-> 0]
                    ELSE [waiting EXCEPT !.time = time]
      /\ noticed' = (noticed \/ (input.menu /\ wire = {}))
      /\ handled' = handled + presses
      /\ found' = finds /\ met' = (IF presses > 0 THEN holds ELSE met) /\ lasts' = long
      /\ status' = IF presses = 0 /\ status # "down" THEN status
                   ELSE IF stopped THEN "stopped" ELSE IF ~key THEN "tap"
                   ELSE IF long >= Hold THEN "hold" ELSE "down"
      /\ thrown' = (IF presses > 0 THEN 0 ELSE thrown) + (IF shoots THEN 1 ELSE 0)
      /\ stray' = (stray \/ (shoots /\ finds /\ input.count \notin raised))
      /\ lost' = (lost \/ (rope # "none" /\ next = "none" /\ presses = 0 /\ terrain # "ends"))
      /\ UNCHANGED <<keyboard, wire, input>>

Next == \/ Press \/ Release \/ Menu \/ Other \/ Deliver
        \/ \E holds, stale \in BOOLEAN, terrain \in {"stays", "holds", "ends"} :
             Step(holds, terrain, stale)

TypeOK == /\ rope \in {"none", "flying", "attached"} /\ seen \in 0..Presses /\ lasts \in 0..Hold
          /\ waiting = None \/ waiting \in [place : BOOLEAN, time : 0..(Hold - 1)]
          /\ status \in {"none", "down", "tap", "hold", "stopped"}
\* No press is lost or counted twice.
EachPressOnce == handled = seen /\ seen <= count
\* A press throws at most one hook, and a hook that is out came from the last press.
OneHook == thrown <= 1 /\ (rope # "none" => thrown = 1)
\* A press without a hook out throws at once.
FirstShot == (seen > 0 /\ ~found /\ status # "stopped") => thrown = 1
\* A press that found a hook out lets go of it, and throws nothing while the key is down, nor after a hold,
\* nor when a menu or lost packets end it.
HoldThrowsNothing == (found /\ status \in {"down", "hold", "stopped"}) => (thrown = 0 /\ rope = "none")
\* A tap throws one hook if the look met something at the press, and otherwise none.
TapThrowsOnce == (found /\ status = "tap") => thrown = (IF met THEN 1 ELSE 0)
\* Only a release by the player throws one then.
NothingStray == ~stray
\* A hook goes away only by a press or by its terrain.
NeverWithoutReason == ~lost
=============================================================================
