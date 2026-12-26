# Survival can start before counted inventory

The [collection design](../game-design/mechanics/collect-carry-make.md) groups the mode switch and saved character with a counted pack. Introduce the switch and persistent character state independently so the HUD and hazards can develop together while collecting and crafting are still incomplete.

The first pass can be partially playable. Build the vertical hot bar centered along the left edge and the view of the item in the chosen hand alongside the HUD foundation, then add health and hazards, thirst, hunger, breath and navigation in that order. Until beds and hearths exist, return the dwarf to its original starting point on death. Dropping possessions waits for counted inventory.
