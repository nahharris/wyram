------------------------------ MODULE Pieces ------------------------------
\* A placed block costs one piece, and no stop of the game doubles or loses one.
\* The player and a region are saved in files of their own. The owner of the
\* characters saves the player without the piece and with a receipt, then the
\* region places the block and saves it together with the highest receipt that it
\* knows. See Wyram.Engine.Carried, Characters and Region.
EXTENDS Integers, FiniteSets

CONSTANTS
    Pieces,
    \* How often a region or the whole game stops.
    Stops,
    \* Whether the player is saved before the block exists.
    PaidFirst,
    \* Whether a region saves its receipt together with its blocks.
    ReceiptsSaved,
    \* Whether a region refuses a payment when it lost one before it.
    InOrder

\* What a player carries: the pieces in its slots, and the receipts of those that
\* no save of the region has confirmed yet.
\* What a region has: the blocks, by their receipts, and the highest receipt.
\* `disk` says the same for the files. `placing` is the receipt whose block the
\* player asks for, or 0. `told` are saves that the player has yet to hear of.
\* `gone` says that the region stopped and the player doesn't know.
VARIABLES player, region, disk, last, placing, told, gone, stops
vars == <<player, region, disk, last, placing, told, gone, stops>>

New == [slots |-> Pieces, pending |-> {}]
Empty == [blocks |-> {}, receipt |-> 0]

Init ==
    /\ player = New
    /\ region = Empty
    /\ disk = [player |-> New, region |-> Empty]
    /\ last = 0
    /\ placing = 0
    /\ told = {}
    /\ gone = FALSE
    /\ stops = 0

\* Receipts grow over restarts, because the clock does.
Pay ==
    /\ placing = 0
    /\ player.slots > 0
    /\ last' = last + 1
    /\ placing' = last + 1
    /\ player' = [slots |-> player.slots - 1, pending |-> player.pending \cup {last + 1}]
    /\ disk' = IF PaidFirst THEN [disk EXCEPT !.player = player'] ELSE disk
    /\ UNCHANGED <<region, told, gone, stops>>

Place ==
    /\ placing # 0
    /\ InOrder => \A n \in player.pending \ {placing} : n <= region.receipt
    /\ region' = [blocks |-> region.blocks \cup {placing}, receipt |-> placing]
    /\ placing' = 0
    /\ UNCHANGED <<player, disk, last, told, gone, stops>>

\* The region says no, so the player takes the piece back.
Refuse ==
    /\ placing # 0
    /\ player' = [slots |-> player.slots + 1, pending |-> player.pending \ {placing}]
    /\ placing' = 0
    /\ UNCHANGED <<region, disk, last, told, gone, stops>>

SavePlayer ==
    /\ disk' = [disk EXCEPT !.player = player]
    /\ UNCHANGED <<player, region, last, placing, told, gone, stops>>

SaveRegion ==
    /\ disk' = [disk EXCEPT !.region =
         [region EXCEPT !.receipt = IF ReceiptsSaved THEN @ ELSE disk.region.receipt]]
    /\ told' = told \cup {region.receipt}
    /\ UNCHANGED <<player, region, last, placing, gone, stops>>

Hear(receipt) ==
    /\ told' = told \ {receipt}
    /\ player' = [player EXCEPT !.pending = {n \in @ : n > receipt}]
    /\ UNCHANGED <<region, disk, last, placing, gone, stops>>

\* What the player knows once it has asked a region with this receipt. The receipt
\* that it is asking for right now can't be lost yet.
Settled(who, receipt, asking) ==
    LET lost == {n \in who.pending : n > receipt /\ n # asking}
    IN [slots |-> who.slots + Cardinality(lost), pending |-> who.pending \ lost]

\* The region stops, and another owner reads its file. Messages about saves that
\* are already on their way still arrive, and they are true.
LoseRegion ==
    /\ stops < Stops
    /\ stops' = stops + 1
    /\ region' = disk.region
    /\ gone' = TRUE
    /\ UNCHANGED <<player, disk, last, placing, told>>

\* The owner of the characters does this between two of its other actions.
Notice ==
    /\ gone
    /\ placing = 0
    /\ player' = Settled(player, region.receipt, 0)
    /\ gone' = FALSE
    /\ UNCHANGED <<region, disk, last, placing, told, stops>>

\* The player stops alone, and asks the region that went on.
LosePlayer ==
    /\ stops < Stops
    /\ stops' = stops + 1
    /\ player' = Settled(disk.player, region.receipt, 0)
    /\ placing' = 0
    /\ told' = {}
    /\ gone' = FALSE
    /\ UNCHANGED <<region, disk, last>>

StopGame ==
    /\ stops < Stops
    /\ stops' = stops + 1
    /\ region' = disk.region
    /\ player' = Settled(disk.player, disk.region.receipt, 0)
    /\ placing' = 0
    /\ told' = {}
    /\ gone' = FALSE
    /\ UNCHANGED <<disk, last>>

Next ==
    \/ Pay \/ Place \/ Refuse \/ SavePlayer \/ SaveRegion
    \/ LoseRegion \/ Notice \/ LosePlayer \/ StopGame
    \/ \E receipt \in told : Hear(receipt)

\* Every payment uses a receipt, and refusals can go on forever.
Bounded == last <= Pieces + 2

Spec == Init /\ [][Next]_vars

\* All pieces are in a slot or in the world. While the player asks for a block, or
\* hasn't noticed that its region stopped, that is so for what it will settle on.
Sum(who, where, asking) ==
    LET now == Settled(who, where.receipt, asking)
    IN now.slots + (IF asking # 0 THEN 1 ELSE 0) + Cardinality(where.blocks)

NeverDoubledOrLost == Sum(player, region, placing) = Pieces

\* Whenever the game stops, the files agree.
SurvivesAStop == Sum(disk.player, disk.region, 0) = Pieces
=============================================================================
