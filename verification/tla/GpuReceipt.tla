--------------------------- MODULE GpuReceipt ---------------------------
\* One nonblocking timestamp readback slot per renderer. Begin advances
\* the presentation candidate even when a prior query is in flight.
\* At Collect, the sampler must label a valid sample with its submitter.
\* Skip covers unsupported or busy frames. Failed maps produce no sample.
\* The independent witness is the latest actual submission. No progress
\* or GPU timing accuracy assumption. A fresh client starts a new history.
EXTENDS Naturals
CONSTANT Limit
VARIABLES frame, pending, submitted, origin, ready, valid
vars == <<frame, pending, submitted, origin, ready, valid>>
Init ==
    /\ frame = 0 /\ pending = 0 /\ submitted = 0
    /\ origin = 0 /\ ready = FALSE /\ valid = FALSE

Advance ==
    /\ frame < Limit
    /\ frame' = frame + 1
    /\ ready' = TRUE
    /\ UNCHANGED <<pending, submitted, origin, valid>>

Submit ==
    /\ ready /\ pending = 0
    /\ pending' = frame /\ submitted' = frame
    /\ ready' = FALSE
    /\ UNCHANGED <<frame, origin, valid>>

Collect(ok) ==
    /\ pending > 0
    /\ pending' = 0
    /\ origin' = IF ok THEN pending ELSE 0
    /\ valid' = ok
    /\ UNCHANGED <<frame, submitted, ready>>

Next == Advance \/ Submit \/ (\E ok \in BOOLEAN : Collect(ok))
        \/ (frame = Limit /\ pending = 0 /\ ~ready /\ UNCHANGED vars)
Spec == Init /\ [][Next]_vars

\* No newer submission can be pending when checking a just-collected
\* result. Preserve the observation across skipped/unsupported frames.
Attribution == pending = 0 => origin = (IF valid THEN submitted ELSE 0)
Positive == valid => origin \in 1..frame
=============================================================================

