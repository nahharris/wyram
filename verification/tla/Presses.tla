------------------------------ MODULE Presses ------------------------------
\* How key presses get from the client to the abilities of the player.
\* The client numbers its packets and counts presses. The owner of the
\* characters keeps the newest packet and uses it in each step. See
\* Wyram.Engine.Characters, Wyram.Character.Input.press/2, and the states of
\* Wyram.Ability.Jump, Roll, Fly and Hook. Space stands for Q too, which follows
\* the same rule on its own.
EXTENDS Integers, FiniteSets

CONSTANTS MaxPackets, MaxPresses, MaxEpoch, MaxClients

VARIABLES
    \* The client. down says whether Space is held. ids are the presses it
    \* counts, which only observers know by name.
    client, sent,
    \* The owner: its epoch, the newest input, what press/2 remembers, the
    \* presses that clients before this one counted, and whether the terrain
    \* around the player was missing in the last step. Switches are V or F.
    epoch, input, seen, earlier, missing,
    \* The abilities: whether Jump saw Space held, and how many switches Fly
    \* or Hook counted.
    held, request,
    \* Observers. used is the packet of the last step. heardJumps and
    \* heardSwitches are the presses in accepted packets since the teleport.
    \* switched counts what Fly or Hook took for a new press. credit is the
    \* number of distinct new presses this client has reported minus the
    \* rising edges that an ability has observed.
    \* waiting counts active steps with a press still pending, or -1 without
    \* one.
    used, heardJumps, heardSwitches, switched, credit, waiting

vars == <<client, sent, epoch, input, seen, earlier, missing, held, request, used,
          heardJumps, heardSwitches, switched, credit, waiting>>

Max(a, b) == IF a > b THEN a ELSE b

NewClient(name, e) ==
    [name |-> name, epoch |-> e, number |-> 0, down |-> FALSE,
     jumps |-> {}, switches |-> {}]

Idle(e, spent) ==
    [client |-> 0, epoch |-> e, number |-> 0, down |-> FALSE,
     jumps |-> spent.jumps, switches |-> spent.switches, cancel |-> TRUE]

None == [jumps |-> 0, switches |-> 0]
Unseen == [held |-> FALSE, jumps |-> 0, switches |-> 0]

\* Input.spent/1
Spent == [jumps |-> seen.jumps, switches |-> seen.switches]

Init ==
    /\ client = NewClient(1, 0)
    /\ sent = {}
    /\ epoch = 0
    /\ input = Idle(0, None)
    /\ seen = Unseen
    /\ earlier = None
    /\ missing = FALSE
    /\ held = FALSE
    /\ request = 0
    /\ used = Idle(0, None)
    /\ heardJumps = {}
    /\ heardSwitches = {}
    /\ switched = 0
    /\ credit = 0
    /\ waiting = -1

owner == <<epoch, input, seen, earlier, missing, held, request, used, heardJumps,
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
    /\ packet.epoch = epoch
    /\ packet.number > input.number
    /\ input' = [packet EXCEPT !.jumps = earlier.jumps + Cardinality(@),
                               !.switches = earlier.switches + Cardinality(@)]
    /\ waiting' = IF waiting = -1 /\ ~packet.jumps \subseteq heardJumps
                  THEN 0 ELSE waiting
    /\ heardJumps' = heardJumps \cup packet.jumps
    /\ credit' = credit + Cardinality(packet.jumps \ heardJumps)
    /\ heardSwitches' = heardSwitches \cup packet.switches
    /\ UNCHANGED <<client, sent, epoch, seen, earlier, missing, held, request,
                   used, switched>>

\* Input.press/2
Press(in) ==
    IF in.cancel THEN [jump |-> FALSE, held |-> FALSE, count |-> seen.jumps]
    ELSE IF in.jumps > seen.jumps
    THEN IF seen.held
         THEN [jump |-> FALSE, held |-> FALSE, count |-> seen.jumps]
         ELSE [jump |-> TRUE, held |-> TRUE, count |-> seen.jumps + 1]
    ELSE [jump |-> seen.held /\ in.down, held |-> seen.held /\ in.down,
          count |-> seen.jumps]

\* The controls are also let go when no packet came for a while. After a step
\* without terrain the presses wait for one more step; see Input.wait/2.
Step(stale) ==
    LET heard == IF stale THEN [input EXCEPT !.down = FALSE, !.cancel = TRUE]
                 ELSE input
        in == IF missing THEN [heard EXCEPT !.jumps = seen.jumps,
                                            !.switches = seen.switches]
              ELSE heard
        out == Press(in)
        new == out.jump /\ ~held
    IN  /\ seen' = [held |-> out.held, jumps |-> out.count,
                    switches |-> in.switches]
        /\ missing' = FALSE
        /\ held' = out.jump
        /\ credit' = credit - (IF new THEN 1 ELSE 0)
        /\ waiting' = IF credit' = 0 THEN -1
                      ELSE IF new THEN 0
                      ELSE IF in.cancel \/ missing THEN waiting ELSE waiting + 1
        /\ switched' = switched + Max(0, in.switches - request)
        /\ request' = Max(request, in.switches)
        /\ used' = IF missing THEN used ELSE input
        /\ UNCHANGED <<client, sent, epoch, input, earlier, heardJumps,
                       heardSwitches>>

\* A step without terrain leaves the abilities as they were, and the owner
\* forgets what it showed them.
Lost ==
    /\ missing' = TRUE
    /\ UNCHANGED <<client, sent, epoch, input, seen, earlier, held, request,
                   used, heardJumps, heardSwitches, switched, credit, waiting>>

Teleport ==
    /\ epoch < MaxEpoch
    /\ epoch' = epoch + 1
    /\ input' = Idle(epoch + 1, None)
    /\ used' = Idle(epoch + 1, None)
    /\ seen' = Unseen
    /\ earlier' = None
    /\ missing' = FALSE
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
    /\ UNCHANGED <<sent, owner>>

\* The client is lost, and the owner only hears of a new one, maybe before its
\* next step. The messages of the old port are ignored from then on. Its
\* presses that no step saw are over, but the abilities still see keys as held.
Reconnect ==
    /\ client.name < MaxClients
    /\ client' = NewClient(client.name + 1, epoch)
    /\ sent' = {}
    /\ input' = Idle(epoch, Spent)
    /\ earlier' = Spent
    /\ heardJumps' = {}
    /\ heardSwitches' = {}
    /\ switched' = 0
    /\ credit' = 0
    /\ waiting' = -1
    /\ UNCHANGED <<epoch, seen, missing, held, request, used>>

Next ==
    \/ PressSpace \/ ReleaseSpace \/ PressSwitch
    \/ \E cancel \in BOOLEAN : Send(cancel)
    \/ \E packet \in sent : Receive(packet)
    \/ \E stale \in BOOLEAN : Step(stale)
    \/ Lost
    \/ Teleport \/ SeeTeleport \/ Reconnect

Spec == Init /\ [][Next]_vars

\* No step uses a packet from before a teleport.
CurrentEpoch == used.epoch = epoch /\ input.epoch = epoch

\* No step goes back to an older packet of the same client.
InOrder == used.client = input.client => used.number <= input.number

\* Fly and Hook count every press of an accepted packet once, by the next step.
SwitchesOnce ==
    /\ earlier.switches + switched = request
    /\ request = seen.switches
    /\ switched <= Cardinality(heardSwitches)
    /\ used = input /\ input.client # 0 => switched = Cardinality(heardSwitches)

\* Every rising edge spends a real press. No count is silently consumed.
JumpsOnce == credit >= 0 /\ credit + seen.jumps = input.jumps

\* While presses wait, the next one appears within two steps with controls and
\* terrain.
JumpsSoon == waiting < 2
=============================================================================
