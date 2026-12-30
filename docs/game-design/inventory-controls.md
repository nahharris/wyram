# Inventory controls

The cursor reserves a source visually. Only a drop asks the engine to commit.
An interrupted gesture must leave every slot intact. A right pickup of five
offers three and leaves two. A right deposit offers one. A partial move
may fill available room but must never swap an unrelated stack, discard
overflow, erase wear or create pieces. A full move can swap two compatible
slots. The engine checks quantity, stack identity, capacity and equipment
rules at commit. Creative pickup offers one, Shift offers the item limit.
Dropping on the creative picker discards the offered amount.

Middle click uses the block targeted by the break ray. Prefer a hotbar
match, then a pack match, then a creative copy. Prefer an empty slot before
replacing the selected slot. Survival never creates items. An absent or
unplaceable target has no effect.

Display names belong to the presentation catalog. Keep identifiers intact
for saves, traits, network messages and biome transitions.

## Implementation slices

1. Check conservation, capacity, odd halves and incompatible destinations in
   the inventory and character tests. Splitting by first spending and then
   putting can lose pieces on refusal. Use one atomic transfer.
2. Exercise real pointer events and selection against the HUD. Picking up
   alone cannot enqueue a write. Verify both play modes and cancellation.
3. Check labels and search against namespaced identifiers and authored names.

## Scope of verification

Slots 0–8 are the hotbar, 9–35 the pack and 36–38 equipment. Source
amounts range from 1 through the item's limit, at most 128. A picker
pickup has no server-side effect until deposited. Equipment and normal
inventory moves still use the character owner's current slots. The cursor
is local and never part of a save. A player can keep playing while the
screen is open, so a changed source may invalidate a pickup.

The inventory tests exercise overflow, invalid amounts, item data and
equipment. The HUD tests drive both buttons, the search tab, numbered
slots, a block ray through a real chunk, and a namespaced biome crossing.
Existing Kani checks cover trait eligibility and row reachability. They
do not cover pointer event ordering, split arithmetic or network timing.
No new formal result or mutation result is claimed here.

## Adding a name

Add English labels to `native/crates/wyram_client/src/names.rs` using the
full identifier. Block items share the block name. Biomes use a separate
lookup so a biome and an item can have different names. Name changes do
not migrate saves or affect tab membership. Unknown plugin identifiers
use a readable fallback with the namespace removed.
