------------------------------ MODULE Presses ------------------------------
\* How key presses get from the client to the abilities of the player.
\* The client numbers its packets and counts presses. The owner of the
\* characters keeps the newest packet and uses it in each step. See
\* Wyram.Engine.Characters, Wyram.Character.Input.press/2, and the states of
\* Wyram.Ability.Jump, Fly and Hook.
EXTENDS Integers, FiniteSets

CONSTANTS MaxPackets, MaxPresses, MaxEpoch, MaxClients

VARIABLES
    \* The client. down says whether Space is held. ids are the presses it
    \* counts, which only observers know by name.
    client, sent,
    \* The owner: its epoch, the newest input, what press/2 remembers, and the
    \* switches (V or F) that clients before this one counted.
    epoch, input, seen, earlier,
    \* The abilities: whether Jump saw Space held, and how many switches Fly
    \* or Hook counted.
    held, request,
    \* Observers. used is the packet of the last step. heardJumps and
    \* heardSwitches are the presses in accepted packets since the teleport.
    \* switched counts what Fly or Hook took for a new press. credit is how often
    \* Jump may still see a new press: once for every press, and once more when
    \* Space stays down while the controls are let go or during a teleport.
    \* waiting is the steps since a press that Jump has not seen yet, or -1 without
    \* one, or -2 until a new client has started, which takes longer than a step.
    used, heardJumps, heardSwitches, switched, credit, waiting

vars == <<client, sent, epoch, input, seen, earlier, held, request, used,
          heardJumps, heardSwitches, switched, credit, waiting>>

Max(a, b) == IF a > b THEN a ELSE b

NewClient(name, e) ==
    [name |-> name, epoch |-> e, number |-> 0, down |-> FALSE,
     jumps |-> {}, switches |-> {}]

Idle(e, switches) ==
    [client |-> 0, epoch |-> e, number |-> 0, down |-> FALSE, jumps |-> 0,
     switches |-> switches, cancel |-> TRUE]

Init ==
    /\ client = NewClient(1, 0)
    /\ sent = {}
    /\ epoch = 0
    /\ input = Idle(0, 0)
    /\ seen = [held |-> FALSE, count |-> 0]
    /\ earlier = 0
    /\ held = FALSE
    /\ request = 0
    /\ used = Idle(0, 0)
    /\ heardJumps = {}
    /\ heardSwitches = {}
    /\ switched = 0
    /\ credit = 0
    /\ waiting = -1

owner == <<epoch, input, seen, earlier, held, request, used, heardJumps,
           heardSwitches, switched, credit, waiting>>

Pressed == client.jumps \cup heardJumps \cup client.switches \cup heardSwitches

\* Every press has its own name. A name is free again once nobody counts it.
FreshPress == CHOOSE id \in 1..(2 * MaxClients * MaxPresses + 1) : id \notin Pressed

PressSpace ==
    /\ ~client.down
    /\ Cardinality(client.jumps) < MaxPresses
    /\ client' = [client EXCEPT !.down = TRUE, !.jumps = @ \cup {FreshPress}]
    /\ UNCHANGED <<sent, owner>>

ReleaseSpace ==
    /\ client.down
    /\ client' = [client EXCEPT !.down = FALSE]
    /\ UNCHANGED <<sent, owner>>

PressSwitch ==
    /\ Cardinality(client.switches) < MaxPresses
    /\ client' = [client EXCEPT !.switches = @ \cup {FreshPress}]
    /\ UNCHANGED <<sent, owner>>

\* A menu lets go of all controls. Presses still count.
Send(cancel) ==
    /\ client.number < MaxPackets
    /\ client' = [client EXCEPT !.number = @ + 1]
    /\ sent' = sent \cup
        {[client |-> client.name, epoch |-> client.epoch,
          number |-> client.number + 1, down |-> client.down /\ ~cancel,
          jumps |-> client.jumps, switches |-> client.switches,
          cancel |-> cancel]}
    /\ UNCHANGED owner

\* Packets stay in sent, so they arrive in any order, more than once or never.
Receive(packet) ==
    /\ waiting # -2
    /\ packet.epoch = epoch
    /\ packet.number > input.number
    /\ input' = [packet EXCEPT !.jumps = Cardinality(@),
                               !.switches = earlier + Cardinality(@)]
    /\ waiting' = IF waiting = -1 /\ ~packet.jumps \subseteq heardJumps
                  THEN 0 ELSE waiting
    /\ heardJumps' = heardJumps \cup packet.jumps
    /\ credit' = credit + Cardinality(packet.jumps \ heardJumps)
    /\ heardSwitches' = heardSwitches \cup packet.switches
    /\ UNCHANGED <<client, sent, epoch, seen, earlier, held, request, used,
                   switched>>

\* Input.press/2
Press(in) ==
    IF in.cancel THEN [jump |-> FALSE, held |-> FALSE, count |-> in.jumps]
    ELSE IF in.jumps > seen.count
    THEN IF seen.held
         THEN [jump |-> FALSE, held |-> FALSE, count |-> seen.count]
         ELSE [jump |-> TRUE, held |-> TRUE, count |-> in.jumps]
    ELSE [jump |-> in.down, held |-> in.down, count |-> seen.count]

\* The controls are also let go when no packet came for a while.
Step(stale) ==
    LET in == IF stale THEN [input EXCEPT !.down = FALSE, !.cancel = TRUE]
              ELSE input
        out == Press(in)
        new == out.jump /\ ~held
    IN  /\ seen' = [held |-> out.held, count |-> out.count]
        /\ held' = out.jump
        /\ credit' = credit + (IF held /\ in.cancel /\ input.client # 0
                                 THEN 1 ELSE 0)
                             - (IF new THEN 1 ELSE 0)
        /\ waiting' = IF waiting < 0 \/ new \/ in.cancel THEN -1
                      ELSE waiting + 1
        /\ switched' = switched + Max(0, in.switches - request)
        /\ request' = Max(request, in.switches)
        /\ used' = input
        /\ UNCHANGED <<client, sent, epoch, input, earlier, heardJumps,
                       heardSwitches>>

Teleport ==
    /\ epoch < MaxEpoch
    /\ epoch' = epoch + 1
    /\ input' = Idle(epoch + 1, 0)
    /\ used' = Idle(epoch + 1, 0)
    /\ seen' = [held |-> FALSE, count |-> 0]
    /\ earlier' = 0
    /\ held' = FALSE
    /\ request' = 0
    /\ heardJumps' = {}
    /\ heardSwitches' = {}
    /\ switched' = 0
    /\ credit' = 0
    /\ waiting' = -1
    /\ UNCHANGED <<client, sent>>

\* The client learns the epoch from a snapshot, some time later.
SeeTeleport ==
    /\ client.epoch < epoch
    /\ client' = [client EXCEPT !.epoch = epoch, !.jumps = {}, !.switches = {}]
    /\ credit' = credit + (IF client.down THEN 1 ELSE 0)
    /\ UNCHANGED <<sent, epoch, input, seen, earlier, held, request, used,
                   heardJumps, heardSwitches, switched, waiting>>

\* The client is lost, and the owner only hears of a new one. The messages of
\* the old port are ignored from then on.
Reconnect ==
    /\ client.name < MaxClients
    /\ client' = NewClient(client.name + 1, epoch)
    /\ sent' = {}
    /\ input' = Idle(epoch, input.switches)
    /\ earlier' = input.switches
    /\ seen' = [held |-> FALSE, count |-> 0]
    /\ waiting' = -2
    /\ UNCHANGED <<epoch, held, request, used, heardJumps, heardSwitches,
                   switched, credit>>

Next ==
    \/ PressSpace \/ ReleaseSpace \/ PressSwitch
    \/ \E cancel \in BOOLEAN : Send(cancel)
    \/ \E packet \in sent : Receive(packet)
    \/ \E stale \in BOOLEAN : Step(stale)
    \/ Teleport \/ SeeTeleport \/ Reconnect

Spec == Init /\ [][Next]_vars

\* No step uses a packet from before a teleport.
CurrentEpoch == used.epoch = epoch /\ input.epoch = epoch

\* No step goes back to an older packet of the same client.
InOrder == used.client = input.client => used.number <= input.number

\* Fly and Hook count every press of an accepted packet once, by the next step.
SwitchesOnce ==
    /\ switched = request
    /\ switched <= Cardinality(heardSwitches)
    /\ used = input /\ input.client # 0 => switched = Cardinality(heardSwitches)

\* Jump never sees more new presses than there were, apart from a Space that
\* stays down while the controls are let go.
JumpsOnce == credit >= 0

\* It sees a press at the latest in the second step after the packet.
JumpsSoon == waiting < 2
=============================================================================
