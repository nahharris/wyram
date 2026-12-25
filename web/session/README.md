# Temporary browser world

Compile `web/session/lib` in the Popcorn project in place of the desktop
`Wyram.Engine.Paths`, `WorldSave` and `RegionSave`. Start
`Wyram.Web.SessionStore` first in the browser supervisor and name it among
the processes that end the session (`Wyram.Web.Lifetime`). Losing the store
must end play. A replacement store would make the next unloaded region
appear pristine. A game process that restarts reads the store as it left it.

Give every page a separate engine VM. Open the bundled catalog once, with
`WorldSave.new(registry, registry.worldgen.seed)` as the metadata,
`Paths.data_dir()` as the logical directory and `saved: nil`. The directory
and region paths are keys. The world process owns the generator settings,
so preparing a save needs no second copy. The clock and region snapshots
live only in this VM. Destroy it on page teardown, including on reload.

## What survives unloading

After an orderly stop, a distant read and the next region owner must see the
last edited bytes. The owner must also recover the revision and resume pending
liquids. A table owned by a region would disappear on unload. A table keyed by
seed shared between tabs would expose one player's edits to another.

The existing region owner filters out generated chunks and finishes any
background write before closing. The page store replaces one whole region
snapshot at a time. Even an unedited neighbour can have a pending cell across
a boundary. Discard its snapshot only after a clean close with no edits and
no work. An unclean snapshot leaves the usual liquid recheck to the owner.
An abrupt owner crash can still lose edits made since the last snapshot.

Run the [acceptance walk](acceptance.md) on the static release and matching
Windows package. The existing region lifecycle, liquid and sky scenarios
exercise the engine side of these decisions. The hosted proof about keeping
chunks in a running region excludes unloading, recovery and page isolation.
