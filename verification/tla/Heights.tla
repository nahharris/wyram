---------------------------- MODULE Heights ----------------------------
EXTENDS Naturals, Sequences
CONSTANTS Sends
\* Two tiles of the finest ring that share one part of the texture of heights.
Tiles == {1, 2}
Unknown == <<0, 0>>
\* What a slot says when it shows no tile.
Cleared == 0
Outdated == 3
VARIABLES
  \* Tiles that the engine wants, and the version it sent last.
  wanted, newest, sends,
  \* Tiles being turned into meshes and heights, in order, with their versions.
  building,
  \* `ground.rs`: what the client believes, and what the texture holds.
  slot, texture,
  step,
  \* Observer: the last tile written, until the engine drops it.
  kept,
  \* Observer: the engine has never wanted both tiles at once.
  apart
vars == <<wanted, newest, sends, building, slot, texture, step, kept, apart>>

\* The texture may still hold heights of another world.
Init == /\ wanted = {} /\ newest = [t \in Tiles |-> 0] /\ sends = 0
        /\ building = <<>> /\ slot = Outdated /\ texture = <<3, 0>>
        /\ step = "packets" /\ kept = Unknown /\ apart = TRUE

\* Packets arrive in any order between two frames. Sending again is an edit, or a tile that
\* is wanted again.
Receive(t) ==
  /\ step = "packets" /\ sends < Sends
  /\ sends' = sends + 1
  /\ newest' = [newest EXCEPT ![t] = @ + 1]
  /\ building' = Append(building, <<t, newest[t] + 1>>)
  /\ wanted' = wanted \cup {t}
  /\ apart' = (apart /\ wanted \subseteq {t})
  /\ UNCHANGED <<slot, texture, step, kept>>
Forget(t) ==
  /\ step = "packets" /\ t \in wanted
  /\ wanted' = wanted \ {t}
  /\ slot' = IF slot = t THEN Outdated ELSE slot
  /\ kept' = IF kept[1] = t THEN Unknown ELSE kept
  /\ UNCHANGED <<newest, sends, building, texture, step, apart>>

\* `Distant::prepare`: clear, then write any number of finished tiles, then draw.
Clear ==
  /\ step = "packets" /\ step' = "tiles"
  /\ IF slot = Outdated
       THEN slot' = Cleared /\ texture' = Unknown
       ELSE UNCHANGED <<slot, texture>>
  /\ UNCHANGED <<wanted, newest, sends, building, kept, apart>>
Upload ==
  /\ step = "tiles" /\ building # <<>>
  /\ building' = Tail(building)
  /\ LET tile == Head(building)
     IN IF tile[1] \in wanted
          THEN slot' = tile[1] /\ texture' = tile /\ kept' = tile
          ELSE UNCHANGED <<slot, texture, kept>>
  /\ UNCHANGED <<wanted, newest, sends, step, apart>>
Draw == /\ step = "tiles" /\ step' = "drawn"
        /\ UNCHANGED <<wanted, newest, sends, building, slot, texture, kept, apart>>
Next == \/ \E t \in Tiles : Receive(t) \/ Forget(t)
        \/ Clear \/ Upload \/ Draw
        \/ /\ step = "drawn" /\ step' = "packets"
           /\ UNCHANGED <<wanted, newest, sends, building, slot, texture, kept, apart>>

Waiting(t) == \E i \in 1..Len(building) : building[i][1] = t
\* A frame sees the last tile written that has not been dropped since, or nothing.
LastWanted == step = "drawn" => texture = kept
NothingDropped == step = "drawn" /\ texture # Unknown => texture[1] \in wanted
\* An older version only stays while a newer one is being made.
Newest == step = "drawn" /\ texture # Unknown /\ ~Waiting(texture[1])
            => texture[2] = newest[texture[1]]
\* A wanted tile is there once it is made, if the engine never wants both.
Present == \A t \in wanted : step = "drawn" /\ apart /\ ~Waiting(t)
             => texture = <<t, newest[t]>>
=============================================================================
