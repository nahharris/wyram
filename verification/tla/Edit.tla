------------------------------- MODULE Edit -------------------------------
\* A block that a player places never ends up inside of a body.
\* The owner of the characters reads the terrain and moves the bodies in one
\* step. It also decides the edits of players, and only between two steps. See
\* Wyram.Engine.Characters and Wyram.Engine.PlayerEdit.
EXTENDS Integers

CONSTANTS
    \* Cells that lie above each other, from 1 on.
    Cells,
    \* Whether the owner decides edits. Otherwise the port of the client does,
    \* from the bodies that it saw last.
    OwnerDecides

\* The cells that a body fills, the solid ones, those that the step in progress
\* read, and the cell that a decision outside of the owner is about, or 0.
VARIABLES body, blocks, read, stepping, asked
vars == <<body, blocks, read, stepping, asked>>

\* A body fills one cell, or two when it stands.
Bodies == {{cell} : cell \in Cells} \cup
          {{cell, cell + 1} : cell \in {c \in Cells : c + 1 \in Cells}}

Init ==
    /\ body \in Bodies
    /\ blocks \in SUBSET (Cells \ body)
    /\ read = {}
    /\ stepping = FALSE
    /\ asked = 0

\* A step reads the terrain first.
Read ==
    /\ ~stepping
    /\ stepping' = TRUE
    /\ read' = blocks
    /\ UNCHANGED <<body, blocks, asked>>

\* Then it moves the body, or lets it stand up, wherever there was room.
Move ==
    /\ stepping
    /\ \E next \in Bodies : next \cap read = {} /\ body' = next
    /\ stepping' = FALSE
    /\ read' = {}
    /\ UNCHANGED <<blocks, asked>>

Place(cell) ==
    /\ OwnerDecides
    /\ ~stepping
    /\ cell \notin body
    /\ blocks' = blocks \cup {cell}
    /\ UNCHANGED <<body, read, stepping, asked>>

Check(cell) ==
    /\ ~OwnerDecides
    /\ asked = 0
    /\ cell \notin body
    /\ asked' = cell
    /\ UNCHANGED <<body, blocks, read, stepping>>

PlaceChecked ==
    /\ asked # 0
    /\ blocks' = blocks \cup {asked}
    /\ asked' = 0
    /\ UNCHANGED <<body, read, stepping>>

\* Taking a block away can happen at any time.
Remove(cell) ==
    /\ cell \in blocks
    /\ blocks' = blocks \ {cell}
    /\ UNCHANGED <<body, read, stepping, asked>>

Next ==
    \/ Read \/ Move \/ PlaceChecked
    \/ \E cell \in Cells : Place(cell) \/ Check(cell) \/ Remove(cell)

Spec == Init /\ [][Next]_vars

NoBlockInABody == body \cap blocks = {}
=============================================================================
