------------------------------ MODULE Mesh ------------------------------
EXTENDS Naturals
VARIABLES epoch, current, job, invalidated, badUpload
vars == <<epoch, current, job, invalidated, badUpload>>

\* One key, zero means absent. The observer remembers changes independently
\* of the generation comparison. Only the frame thread mutates the world.
Init == /\ epoch = 0 /\ current = 0 /\ job = 0
        /\ invalidated = FALSE /\ badUpload = FALSE

\* A load, accepted edit or neighborhood invalidation assigns a fresh epoch.
Invalidate == /\ epoch < 3
              /\ epoch' = epoch + 1
              /\ current' = epoch + 1
              /\ invalidated' = (job # 0)
              /\ UNCHANGED <<job, badUpload>>

Forget == /\ current # 0
          /\ current' = 0
          /\ invalidated' = (job # 0)
          /\ UNCHANGED <<epoch, job, badUpload>>

Dispatch == /\ current # 0 /\ job = 0
            /\ job' = current
            /\ UNCHANGED <<epoch, current, invalidated, badUpload>>

\* Completion may wait across arbitrarily many other frame actions.
\* In the accepting frame, validation and upload cannot interleave with edits.
Complete == /\ job # 0
            /\ badUpload' = (job = current /\ invalidated)
            /\ job' = 0 /\ invalidated' = FALSE
            /\ UNCHANGED <<epoch, current>>

Done == /\ epoch = 3 /\ current = 0 /\ job = 0 /\ UNCHANGED vars
Next == Invalidate \/ Forget \/ Dispatch \/ Complete \/ Done
NoStaleUpload == ~badUpload
=============================================================================
