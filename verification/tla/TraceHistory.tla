-------------------------- MODULE TraceHistory --------------------------
\* Wyram.Engine.Trace.record reserves an ID, then publishes it with one
\* conditional ETS replacement. Other writers can wrap while it waits.
\* Readers name an exact ID. A missing or overwritten slot counts as loss.
\* Two slots, six reservations, one read from cursor zero, arbitrary
\* publication order. No fairness or liveness claim. Ignore payloads,
\* filtering and session restarts. Focus, jump and receipt keys do not
\* use ring slots. Only ClientPort acknowledges frames.
EXTENDS Naturals, FiniteSets
CONSTANTS Capacity, Limit
VARIABLES cursor, pending, slots, high, ceiling, reading, found, lost
vars == <<cursor, pending, slots, high, ceiling, reading, found, lost>>
Index(i) == i % Capacity
Init ==
    /\ cursor = 0 /\ pending = {}
    /\ slots = [k \in 0..(Capacity-1) |-> 0]
    /\ high = slots
    /\ ceiling = 0 /\ reading = 0 /\ found = {} /\ lost = 0

Reserve ==
    /\ cursor < Limit
    /\ cursor' = cursor + 1
    /\ pending' = pending \cup {cursor'}
    /\ UNCHANGED <<slots, high, ceiling, reading, found, lost>>

Publish(i) ==
    LET k == Index(i) IN
    /\ i \in pending
    /\ pending' = pending \ {i}
    /\ slots' = IF slots[k] < i THEN [slots EXCEPT ![k] = i] ELSE slots
    \* Independent maximum of every publication to each slot.
    /\ high' = [high EXCEPT ![k] = IF i > @ THEN i ELSE @]
    /\ UNCHANGED <<cursor, ceiling, reading, found, lost>>

BeginRead ==
    /\ cursor > 0 /\ reading = 0
    /\ ceiling' = cursor
    /\ lost' = IF cursor > Capacity THEN cursor - Capacity ELSE 0
    /\ reading' = lost' + 1
    /\ UNCHANGED <<cursor, pending, slots, high, found>>

ReadOne ==
    /\ reading \in 1..ceiling
    /\ reading' = reading + 1
    /\ IF slots[Index(reading)] = reading
          THEN /\ found' = found \cup {reading} /\ lost' = lost
          ELSE /\ found' = found /\ lost' = lost + 1
    /\ UNCHANGED <<cursor, pending, slots, high, ceiling>>

Next == Reserve \/ (\E i \in pending : Publish(i)) \/ BeginRead \/ ReadOne
        \/ (cursor = Limit /\ pending = {} /\ reading > ceiling /\ UNCHANGED vars)
Spec == Init /\ [][Next]_vars
NewestWins == slots = high
BoundedRead == Cardinality(found) <= Capacity /\ found \subseteq 1..ceiling
Accounted == reading = 0 \/ Cardinality(found) + lost + 1 = reading
=============================================================================
