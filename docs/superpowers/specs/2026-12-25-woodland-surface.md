# First playable Woodland

## Problem and goal

Every new Wyram world should let a player explore and build in [Woodland](../../game-design/woodland.md) across the Surface, including the ground previously occupied by Red Desert. The initial palette should identify a tree and the soil and rock beneath it. Keep the old world present in the landscape.

## Playable slices

1. **Start anywhere on land.** The packaged Wyram catalog and its Wilderness settings offer exactly one Surface biome, `wyram:woodland`. A new world starts on dry Woodland. Keep Ocean, Underworld and Skies, including their air and weather choices. The general plugin API still allows multiple land biomes.
2. **Build with the local materials.** Use the first slice’s ordinary rooted tree sites for mantle oak. Log, leaves, root and branch have independent block identities and artwork. Forest loam lies beneath grass. Granite supplies bedrock and boulders. Keep ordinary water. Use the existing shapes and shared connection tags. Each new block must be available to a builder. The package must fit the loader, including one module per block.
3. **Follow a buried landscape.** With the new land distribution, keep all three generations of Crownback, petrified groves and hollow and living giant trees. Use the first two slices to check the exposed bone and wood where the new ground covers them.
4. **Revisit an older world.** An older edited world keeps its generator description, block references and edits. Preserve the old blocks, mesa support and native algorithm. Compare an earlier mixed world with the new one using the same seed.

## Spacing

On seed 2026, the old Woodland preference of 0.15 alone gave mean nearest distances of 1,561 blocks for G2, 565 for G3 and 2,682 for petrified groves. All three exceeded the existing 10% tolerance. With a preference of 0.30 per suitable attempt, the observed means were 2,928, 1,382, 526 and 2,448 blocks for G1, G2, G3 and groves. Targets remain 3,000, 1,300, 500 and 2,400. Keep the existing spacing grids, burial, breed shares and wear. Recheck the preference when more families return.

[Restoring the former Woodland preference](https://github.com/nahharris/wyram/actions/runs/51866449225/job/160353211843) in a disposable build failed the Crownback population check. The Windows survey measures the spacing that led to that preference. The hosted audit checks the recipe the game actually ships.

## Evidence and boundaries

Check the installed catalog, dry starts for seeds 1 through 128, a sample of former desert ground and the playable [walk through the realms](../../world-generation.md#a-walk-through-the-realms). Survey real anchors, exposed cover, buried trunks and a return across chunk boundaries. Check connection and collision on placed pieces, including submerged forms. Reopen saved settings and compare generated chunks. Keep the file count bounded at 256 including metadata, with the same 16 MiB size budgets.

These are sampled checks of the shipped content. The existing slot argument assumes fixed winner inputs. Replacing a biome changes those inputs, so new worlds can have different finds. This pass adds no terrain algorithm, seasonal simulation, new crafting system, multi-species stand selection, new tree anatomy or lighting model. The remaining Woodland studies and the [other families](../../game-design/surface-atlas.md) guide subsequent builds.
