---------------------------- MODULE Handover ----------------------------
EXTENDS Naturals, Sequences
CONSTANTS Sends, Epochs, Queue
CONSTANT Rings
VARIABLES
  \* Engine: what it has sent, and packets still under way in their order.
  chunkSent, tileSent, inbox, sends,
  \* Loaded chunk: 0 means absent. A job keeps the generation it was made for.
  epoch, current, dirty, job, done,
  \* What the client can draw: the mesh of the chunk and the buffers of tiles.
  mesh, buffer,
  \* Tiles that the engine wants, and those being turned into meshes.
  wanted, building,
  \* Coverage: the mark, ready tiles, and what waits for a replacement.
  mark, leaving, ready, leavingTiles,
  \* The frame: its step, whether the place is in view, and what it draws.
  step, inView, near, distant, before

engine == <<chunkSent, tileSent, inbox, sends>>
world == <<epoch, current, dirty, job, done>>
tiles == <<buffer, wanted, building>>
coverage == <<mark, leaving, ready, leavingTiles>>
picture == <<near, distant, before>>
vars == <<engine, world, mesh, tiles, coverage, step, inView, picture>>

\* One place of a column that has no other places, and the tiles of the chosen rings over it.
\* The mark of a place in a taller column only counts for its own place. There a tile
\* waits for all marks, so it goes later than here.
Init == /\ chunkSent = FALSE
        /\ tileSent \in (IF 5 \in Rings THEN {{}, Rings} ELSE {{}}) /\ inbox = <<>> /\ sends = 0
        /\ epoch = 0 /\ current = 0 /\ dirty = FALSE /\ job = 0 /\ done = 0
        /\ mesh = FALSE /\ buffer = tileSent /\ wanted = tileSent /\ building = <<>>
        /\ mark = FALSE /\ leaving = FALSE /\ ready = tileSent /\ leavingTiles = {}
        /\ step = "packets" /\ inView = TRUE
        /\ near = FALSE /\ distant = FALSE /\ before = FALSE

----------------------------------------------------------------------------
\* The engine sends and forgets in any order, at any time. It only forgets what it has
\* sent. Sending again is an edit, or a tile that was made again.
Send(packet) == /\ sends < Sends /\ Len(inbox) < Queue
                /\ inbox' = Append(inbox, packet)
                /\ sends' = sends + 1
                /\ UNCHANGED <<world, mesh, tiles, coverage, step, inView, picture>>
SendChunk == /\ Send(<<"chunk", 0>>) /\ chunkSent' = TRUE /\ UNCHANGED tileSent
ForgetChunk == /\ chunkSent /\ Send(<<"forget chunk", 0>>)
               /\ chunkSent' = FALSE /\ UNCHANGED tileSent
SendTile(r) == /\ Send(<<"tile", r>>)
               /\ tileSent' = tileSent \cup {r} /\ UNCHANGED chunkSent
ForgetTile(r) == /\ r \in tileSent /\ Send(<<"forget tile", r>>)
                 /\ tileSent' = tileSent \ {r} /\ UNCHANGED chunkSent

\* Worker threads finish at any time. The one for tiles keeps their order.
FinishMesh == /\ job # 0 /\ done = 0 /\ done' = job
              /\ UNCHANGED <<engine, epoch, current, dirty, job, mesh, tiles, coverage,
                             step, inView, picture>>

----------------------------------------------------------------------------
\* The frame thread. A frame takes its steps in this order. A step may do any part of its
\* work, because time limits stop it early.
Frame(from, to) == step = from /\ step' = to

\* Any packet may wait for a later frame.
Receive ==
  /\ step = "packets" /\ inbox # <<>>
  /\ LET kind == Head(inbox)[1]
         r == Head(inbox)[2]
     IN /\ inbox' = Tail(inbox)
        /\ CASE kind = "chunk" ->
                  /\ epoch < Epochs
                  /\ epoch' = epoch + 1 /\ current' = epoch + 1 /\ dirty' = TRUE
                  /\ UNCHANGED <<leaving, leavingTiles, wanted, building>>
             [] kind = "forget chunk" ->
                  /\ current' = 0 /\ dirty' = FALSE
                  /\ leaving' = (leaving \/ mark)
                  /\ UNCHANGED <<epoch, leavingTiles, wanted, building>>
             [] kind = "tile" ->
                  /\ wanted' = wanted \cup {r} /\ building' = Append(building, r)
                  /\ UNCHANGED <<epoch, current, dirty, leaving, leavingTiles>>
             [] kind = "forget tile" ->
                  /\ wanted' = wanted \ {r}
                  /\ leavingTiles' = leavingTiles \cup ({r} \cap wanted \cap ready)
                  /\ UNCHANGED <<epoch, current, dirty, leaving, building>>
  /\ UNCHANGED <<chunkSent, tileSent, sends, job, done, mesh, buffer, mark, ready,
                 step, inView, picture>>

\* A neighbor or a block kind changes.
Invalidate == /\ step = "packets" /\ current # 0 /\ epoch < Epochs
              /\ epoch' = epoch + 1 /\ current' = epoch + 1 /\ dirty' = TRUE
              /\ UNCHANGED <<engine, job, done, mesh, tiles, coverage, step, inView,
                             picture>>

\* The player moves before the frame looks at what is in view.
Move == /\ Frame("packets", "meshes") /\ inView' \in BOOLEAN
        /\ UNCHANGED <<engine, world, mesh, tiles, coverage, picture>>

\* A finished mesh is drawn from now on unless it is out of date.
Upload == /\ step = "meshes" /\ done # 0
          /\ job' = 0 /\ done' = 0
          /\ IF done = current
               THEN mesh' = TRUE /\ mark' = TRUE /\ leaving' = FALSE
               ELSE UNCHANGED <<mesh, mark, leaving>>
          /\ UNCHANGED <<engine, epoch, current, dirty, tiles, ready, leavingTiles, step,
                         inView, picture>>

\* A chunk of one kind of block without faces needs no job.
Empty == /\ step = "meshes" /\ dirty /\ job = 0
         /\ dirty' = FALSE /\ mesh' = TRUE /\ mark' = TRUE /\ leaving' = FALSE
         /\ UNCHANGED <<engine, epoch, current, job, done, tiles, ready, leavingTiles,
                        step, inView, picture>>

Dispatch == /\ step = "meshes" /\ dirty /\ job = 0
            /\ job' = current /\ dirty' = FALSE
            /\ UNCHANGED <<engine, epoch, current, done, mesh, tiles, coverage, step,
                           inView, picture>>

\* Clear water at the top waits for the chunk above and is dirty again when that comes.
Await == /\ step = "meshes" /\ dirty /\ job = 0 /\ dirty' = FALSE
         /\ UNCHANGED <<engine, epoch, current, job, done, mesh, tiles, coverage, step,
                        inView, picture>>

EndMeshes == /\ Frame("meshes", "tiles")
             /\ UNCHANGED <<engine, world, mesh, tiles, coverage, inView, picture>>

UploadTile == /\ step = "tiles" /\ building # <<>>
              /\ building' = Tail(building)
              /\ LET r == Head(building)
                 IN IF r \in wanted
                      THEN /\ buffer' = buffer \cup {r} /\ ready' = ready \cup {r}
                           /\ leavingTiles' = leavingTiles \ {r}
                      ELSE UNCHANGED <<buffer, ready, leavingTiles>>
              /\ UNCHANGED <<engine, world, mesh, wanted, mark, leaving, step, inView,
                             picture>>

\* `place.rs`: the rules for letting go. Chunks come first, then one tile after the other.
ChunkMayGo == ready # {} \/ ~inView
TileMayGo(r) == ready \ {r} # {} \/ mark \/ ~inView

ReleaseChunk == /\ Frame("tiles", "release")
                /\ IF leaving /\ ChunkMayGo
                     THEN mark' = FALSE /\ leaving' = FALSE /\ mesh' = FALSE
                     ELSE UNCHANGED <<mark, leaving, mesh>>
                /\ UNCHANGED <<engine, world, tiles, ready, leavingTiles, inView, picture>>

ReleaseTile(r) == /\ step = "release" /\ r \in leavingTiles /\ TileMayGo(r)
                  /\ leavingTiles' = leavingTiles \ {r}
                  /\ ready' = ready \ {r} /\ buffer' = buffer \ {r}
                  /\ UNCHANGED <<engine, world, mesh, wanted, building, mark, leaving,
                                 step, inView, picture>>

\* The graphics card gets marks and owners in the same frame, before it draws. The finest
\* ready ring owns the column, and its tile is left out where the mark is set.
Owner == CHOOSE r \in ready : \A other \in ready : r <= other
Draw == /\ Frame("release", "drawn")
        /\ \A r \in leavingTiles : ~TileMayGo(r)
        /\ near' = mesh
        /\ distant' = (~mark /\ ready # {} /\ Owner \in buffer)
        /\ before' = ((near \/ distant) /\ inView)
        /\ UNCHANGED <<engine, world, mesh, tiles, coverage, inView>>
Next == \/ SendChunk \/ ForgetChunk
        \/ \E r \in Rings : SendTile(r) \/ ForgetTile(r) \/ ReleaseTile(r)
        \/ FinishMesh \/ Receive \/ Invalidate \/ Move
        \/ Upload \/ Empty \/ Dispatch \/ Await \/ EndMeshes
        \/ UploadTile \/ ReleaseChunk \/ Draw
        \/ /\ Frame("drawn", "packets")
           /\ UNCHANGED <<engine, world, mesh, tiles, coverage, inView, picture>>

NeverTwice == ~(near /\ distant)
\* A place that was drawn and is still in view is drawn again.
NeverLost == step = "drawn" /\ before => near \/ distant
MarkMeansMesh == mark = mesh /\ ready = buffer
\* Terrain that the engine has dropped waits to go, so it cannot stay forever.
NoGhost == /\ mark => current # 0 \/ leaving
           /\ ready \subseteq wanted \cup leavingTiles
=============================================================================
