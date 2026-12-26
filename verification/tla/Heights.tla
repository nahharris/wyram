---------------------------- MODULE Heights ----------------------------
EXTENDS Naturals, Sequences
CONSTANTS Sends
\* Two tiles of the finest ring that share one part of the texture of heights. The ring may
\* be wider than the texture, so the engine may want both at once.
Tiles == {1, 2}
\* The tile of the window around the eye that belongs at this part: one of the two, or a
\* third one that the engine never sends.
Windows == {0} \cup Tiles
Unknown == <<0, 0>>
\* What a slot says when it shows no tile.
Cleared == 0
Outdated == 3
VARIABLES
  \* Tiles that the engine wants, and the version it sent last.
  wanted, newest, sends,
  \* Tiles being turned into meshes and heights, in order, with their versions.
  building,
  \* Whose window tile lies below the eye now, and as of the last frame (`Slots::first`).
  eye, window,
  \* `grounds.rs`: the heights of each tile that is made and wanted, as a version or 0.
  stored,
  \* `ground.rs`: what the client believes, and what the texture holds.
  slot, texture,
  step,
  \* Observer: the last version made of each tile, until the engine drops it.
  made
vars == <<wanted, newest, sends, building, eye, window, stored, slot, texture, step, made>>
None == [t \in Tiles |-> 0]

\* The texture may still hold heights of another world. The eye starts anywhere.
Init == /\ wanted = {} /\ newest = None /\ sends = 0
        /\ building = <<>> /\ eye \in Windows /\ window \in Windows
        /\ stored = None /\ slot = Outdated /\ texture = <<3, 0>>
        /\ step = "packets" /\ made = None

\* Packets arrive in any order between two frames. Sending again is an edit, or a tile that
\* is wanted again.
Receive(t) ==
  /\ step = "packets" /\ sends < Sends
  /\ sends' = sends + 1
  /\ newest' = [newest EXCEPT ![t] = @ + 1]
  /\ building' = Append(building, <<t, newest[t] + 1>>)
  /\ wanted' = wanted \cup {t}
  /\ UNCHANGED <<eye, window, stored, slot, texture, step, made>>
Forget(t) ==
  /\ step = "packets" /\ t \in wanted
  /\ wanted' = wanted \ {t}
  /\ stored' = [stored EXCEPT ![t] = 0]
  /\ slot' = IF slot = t THEN Outdated ELSE slot
  /\ made' = [made EXCEPT ![t] = 0]
  /\ UNCHANGED <<newest, sends, building, eye, window, texture, step>>
\* The player walks or is taken elsewhere.
Move(w) ==
  /\ step = "packets" /\ w # eye /\ eye' = w
  /\ UNCHANGED <<wanted, newest, sends, building, window, stored, slot, texture, step, made>>

\* `Distant::prepare` starts with `Grounds::frame`: the window moves to the eye, a tile that
\* it has left goes, a kept tile that it has reached is written, and what is left over is
\* cleared. Then it writes any number of finished tiles, then the frame is drawn.
Start ==
  /\ step = "packets" /\ step' = "tiles" /\ window' = eye
  /\ LET left == IF slot \in Tiles /\ slot # eye THEN Outdated ELSE slot
         reached == window # eye /\ eye \in Tiles /\ left # eye /\ stored[eye] # 0
     IN IF reached THEN slot' = eye /\ texture' = <<eye, stored[eye]>>
        ELSE IF left = Outdated THEN slot' = Cleared /\ texture' = Unknown
        ELSE slot' = left /\ UNCHANGED texture
  /\ UNCHANGED <<wanted, newest, sends, building, eye, stored, made>>
Upload ==
  /\ step = "tiles" /\ building # <<>>
  /\ building' = Tail(building)
  /\ LET tile == Head(building)
     IN IF tile[1] \in wanted
          THEN /\ stored' = [stored EXCEPT ![tile[1]] = tile[2]]
               /\ made' = [made EXCEPT ![tile[1]] = tile[2]]
               /\ IF tile[1] = window
                    THEN slot' = tile[1] /\ texture' = tile
                    ELSE UNCHANGED <<slot, texture>>
          ELSE UNCHANGED <<stored, slot, texture, made>>
  /\ UNCHANGED <<wanted, newest, sends, eye, window, step>>
Draw == /\ step = "tiles" /\ step' = "drawn"
        /\ UNCHANGED <<wanted, newest, sends, building, eye, window, stored, slot, texture, made>>
Next == \/ \E t \in Tiles : Receive(t) \/ Forget(t)
        \/ \E w \in Windows : Move(w)
        \/ Start \/ Upload \/ Draw
        \/ /\ step = "drawn" /\ step' = "packets"
           /\ UNCHANGED <<wanted, newest, sends, building, eye, window, stored, slot, texture, made>>

Waiting(t) == \E i \in 1..Len(building) : building[i][1] = t
\* A frame sees the last version made of the tile below the eye, if that tile has not been
\* dropped since, or nothing. The light reads around the eye of the same frame.
Shows == step = "drawn" =>
  texture = IF eye \in Tiles /\ made[eye] # 0 THEN <<eye, made[eye]>> ELSE Unknown
\* Only a tile inside the window is ever seen.
InWindow == step = "drawn" /\ texture # Unknown => texture[1] = eye
NothingDropped == step = "drawn" /\ texture # Unknown => texture[1] \in wanted
\* An older version only stays while a newer one is being made.
Newest == step = "drawn" /\ texture # Unknown /\ ~Waiting(texture[1])
            => texture[2] = newest[texture[1]]
\* A wanted tile below the eye is there once it is made, even if the engine wants both and
\* even if no packet has come since the window reached it.
Present == \A t \in wanted : step = "drawn" /\ eye = t /\ ~Waiting(t)
             => texture = <<t, newest[t]>>
=============================================================================
