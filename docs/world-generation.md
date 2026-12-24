# World generation foundation

This document describes implemented generation contracts. The [world vision](game-design/world-vision.md) guides environment and scale authoring, and the [game design roadmap](game-design/roadmap.md) separates generated landscapes from playable frontier depth.

Wyram uses sea level **Y=0** in a **2,048-block** world: **-1,024 through 1,023**, inclusive. Chunk coordinates span **-64 through 63** vertically. The bounds and the sea level belong to the selected game plugin, rather than the renderer. Below the land lies rock with caves down to Y=-1,016, and above the islands lies air.

A plugin chooses its own `min_y` and `height`. The height is a multiple of 16 from 64 to 2,048, and the world lies between -4,096 and 4,095. The shape of the land, its climate and its biomes follow from the sea level and don't change with the height of the world. Blocks can be placed and dug from the lowest layer to the highest one. The first palette is wilderness; desert, jungle, snow, fire and transition biomes will be authored separately.

## Pipeline and ownership

1. Resolve the saved seed and validate the plugin's `Wyram.WorldGen.Config`.
2. Sample continuous continentalness, erosion, tectonics, temperature, humidity and detail fields in world coordinates.
3. Combine continental elevation and ridged uplift with erosion-weighted plains, narrow valley cuts, buildable shelves and finer local relief into ground height; altitude cools temperature and the coast affects humidity.
4. Compute normalized biome weights in six dimensions: temperature, humidity, continentalness, erosion, elevation and tectonics. Elevation counts from the sea: 0 is 192 blocks below it, 0.375 is the sea level, and 1 is 320 blocks above. Blend elevation offsets continuously. Pick one biome per column from those weights, shifted by smooth noise so that each biome forms connected areas.
5. Add disconnected floating island density with an independent field, altitude and shaped underside.
6. Apply bounded cave or rift carvers, preserving the bottom layer and each carver's surface buffer.
7. Apply biome surface/soil/rock layers and fill exposed ocean volume through sea level with that biome's liquid source block.
8. Place seeded features anchored on the ground or islands.
9. Place seeded structures, which replace terrain, water and features. Dense voxel loops and packed writes stay native.

Elixir owns the validated public contracts, block identity resolution, world seed, save compatibility and region ownership. A single immutable native resource is shared by region actors. No callback runs per block, and no process is created per feature or voxel. Region generation and renderer transport run in bounded batches.

The tectonics and erosion inputs currently shape noise-based geology. They are not a simulated plate history or a hydraulic erosion solver. Later regional solvers can supply fields to this same pipeline without putting world state in the renderer.

## Public authoring API

Select a `worldgen Module` in game composition, or pass `worldgen:` to `Wyram.Game.Config.new!/1` in a procedural builder. Biomes own the palettes; no game palette is needed. The simple layered generator uses an explicit `palette:` instead. The Wyram plugin provides a working example in `plugins/wyram/lib/world_gen.ex`.

```elixir
alias Wyram.WorldGen.{Biome, Config, Feature}

Config.new!(%{
  min_y: -1024,
  height: 2048,
  sea_level: 0,
  biomes: [
    Biome.new!(%{
      id: "my_game:wilderness",
      climate: %{temperature: 0.55, humidity: 0.7},
      surface: Blocks.Grass.ref(),
      soil: Blocks.Dirt.ref(),
      rock: Blocks.Stone.ref(),
      water: Blocks.Water.ref(),
      features: [
        Feature.new!(%{
          kind: :tree, block: Blocks.Wood.ref(), accent: Blocks.Leaves.ref(),
          spacing: 32, density: 0.4, radius: 4, height: 14, salt: 101
        })
      ]
    })
  ]
})
```

Use a typed biome catalog in an owned plugin module:

```elixir
defmodule MyGame.Biomes do
  use Wyram.Plugin.Catalog, kind: :biome
  alias MyGame.Blocks

  defbiome Wilderness, id: "wilderness" do
    %{surface: Blocks.Grass, soil: Blocks.Dirt, rock: Blocks.Stone,
      water: Blocks.Water, climate: %{humidity: 0.7}}
  end
end
```

The plugin entry links it with `catalog MyGame.Biomes`. A world-generation catalog declares `defworldgen Wilderness, id: "wilderness" do %{biomes: [MyGame.Biomes.Wilderness]} end`, and the game composition selects that preset with `worldgen MyGame.WorldGen.Wilderness`. Persistent biome IDs derive from the application's name and local ID. Module aliases are typed references resolved after compilation; arbitrary calls do not execute inside declarations. Biomes can be split across included family catalogs. The compiler validates every biome, feature, and world-generation preset, including unselected content. The public data constructors remain available to explicit procedural builders.

`Biome` is the common data model for these declarations. Game builders can assemble multiple biomes and transition biomes. Unspecified climate axes default to 0.5. A transition biome is a separately named biome with its own climate center, surface palette and feature rules; placing it between other centers gives it weight through that region. `blend` controls how broadly centers overlap. Elevation offsets blend continuously, while each column takes the materials, features and structures of one biome.

`borders` is the noise field that shapes the edges between biomes. Where two biomes have similar weights, it gives winding borders and patches about as large as its `scale` (default 96 blocks); where one is clearly stronger, only that biome appears. A larger scale gives broader regions, and more octaves give rougher edges. `borders: nil` picks a biome separately for every column, which mixes the materials of neighboring biomes block by block.

`terrain: Wyram.WorldGen.Terrain.new!(%{...})` tunes the balance between buildable land and rugged detail. `roughness` (0..32, default 12) controls finer relief; `valley_depth` (0..64, default 20) cuts narrow erosion channels. `plains_strength` (0..1, default 0.8) suppresses channels and fine roughness in high-erosion regions. `shelf_height` (2..16, default 8) and `shelf_strength` (0..1, default 0.65) form broad, smoothly connected shelves. The detail field sets local scales, while erosion controls where rugged or gentler terrain occurs. Setting roughness, valley depth and shelf strength to zero restores the broad terrain profile. These are procedural shape controls, not physical erosion simulation.

Each field has scale in blocks, octave count and a salt. Six required field names are checked, so misspellings fail during plugin compilation. Carvers have their own fields, thresholds, vertical limits and surface buffers. The limits may lie beyond the world, so the default caves fit into a world of any height. The lowest layer is never opened. Islands have a footprint field, base altitude, thickness, relief and threshold; `islands: nil` disables them. Empty `carvers` disables carving. Biomes can add an elevation offset between -64 and 64 blocks.

Feature kinds are trees, boulders and crystal spires. Their block and accent materials remain logical plugin references. Placement has spacing, density, size, salt and a ground/island domain. Radius is bounded to 16 blocks and height to 64. Each grid anchor evaluates in global coordinates; adjacent chunks recompute all anchors whose footprints touch them. This supports large trees crossing chunk and region boundaries without depending on generation order. Biomes sort by ID, features sort by salt, and overlaps use that stable priority. A salt must be unique within its biome. Features fill empty cells and do not overwrite terrain or ocean sources. `support_depth` defaults to **0**, which preserves gaps and overhangs (for fallen logs and other intentionally suspended features). A positive value up to 64 extends only the base footprint downward with the feature's block material: tree trunks, rock bases or crystal bases, never canopies. Supports stop at the local terrain or island surface, preserving caves below it. Unsupported footprint columns beyond the configured depth, or beyond an island edge, are trimmed rather than left floating. The expanded vertical footprint participates in chunk overlap, so support fill is independent of chunk generation order. Wyram opts its living trees and boulders into support fill.

### Weather

`weather: Wyram.WorldGen.Weather.new!(%{...})` tells what the sky above a biome does. All values lie between 0 and 1:

| Field | Default | Meaning |
| --- | ---: | --- |
| `clouds` | 0.35 | share of the sky they cover while it is dry |
| `rain` | 0.2 | share of the time with rain |
| `storms` | 0.3 | share of the rain that comes with lightning |
| `fog` | 0.15 | share of the time with fog |

Weather comes in spells of four hours, which last four minutes, and each one takes a minute to become the next. It is a function of the seed and the time, so nothing but the time is saved. All biomes use the same draws: a spell that brings rain to a dry biome also brings it to every wetter one, and near borders the weather of the neighbors mixes. Like other settings, the weather of a saved world stays as it was; worlds saved before it existed use the defaults. It changes only how the world looks.

### Structures

A biome's `structures` are landmarks too large for features, up to 512 blocks across. A structure is a list of rounded parts, given in blocks relative to its anchor on the ground:

```elixir
alias Wyram.WorldGen.{Part, Structure}

%Structure{
  spacing: 512, density: 0.4, scale: {0.8, 1.3}, max_slope: 0.4, offset: -5, salt: 500,
  parts: [
    # a spine that arches over the ground
    %Part{block: Blocks.Bone, from: {0, 14, -70}, via: {0, 44, 0}, to: {0, 12, 70}, radius: {4, 5}},
    # seven pairs of ribs along it
    %Part{block: Blocks.Bone, from: {2, 27, -36}, via: {42, 30, -36}, to: {20, -4, -36},
          radius: {2.6, 1.4}, mirror: true, repeat: 7, step: {0, 0, 11}},
    # a skull, then its hollow inside
    %Part{block: Blocks.Bone, from: {0, 16, -92}, to: {0, 11, -112}, radius: {15, 8}},
    %Part{from: {0, 9, -90}, to: {0, 5, -116}, radius: {8, 5}}
  ]
}
```

A part runs from `from` to `to` with a `radius`, or a `{start, finish}` pair that tapers it. `via` bends it, `mirror` copies it to the other side, and `repeat` with `step` places it several times. Later parts replace earlier ones, and a part without a block cuts an opening in them without removing terrain.

`spacing` (64 to 4096) is the size of the grid square that holds at most one anchor, and `density` is the chance that it does. Each structure gets a random heading and a size within `scale` (0.25 to 2). `domain` is `:surface` for dry ground, `:island`, or `:seabed`. `offset` moves the structure vertically, so a negative value buries its lower parts for players to dig out. The bottom layer of the world always remains.

On land and on the seabed, a structure leans with the average slope of the ground around it, and places steeper than `max_slope` (0 to 1, default 0.5) get none. It does not follow smaller hills and dips, so extend parts below the anchor where they should reach the ground. Structures on islands stay level. A structure may extend at most 256 blocks, and no further than its spacing, from its anchor, and may have at most 1,024 segments (a bent part uses eight). A biome can have four structures with different salts. `Wyram.Engine.Native.structure_anchors/3` finds anchors in an area when testing content.

The first Wyram palette exercises ordinary trees, 48-block trees, boulders, island rocks and one colossal skeleton about 300 blocks long. The skeleton validates structures and is not settled content; the default seed places one about 160 blocks from the start, near X=731, Z=824. Crystal placement is wired as a native primitive, with crystal materials and specific biome distribution left to future content. Jungle density, different deserts, snow, volcanic materials and their transitions are also content work ahead.

## Bounds, streaming and spawning

Generation produces air outside the configured range, and ordinary block edits outside it are rejected. Native chunk keys and field samples are bounded to the game's supported horizontal coordinate limit of roughly one million blocks. Generation validates dimensions before allocating packed chunks. The native batch cap is 32 chunks. Client streaming requests batches of 16 chunks and prioritizes proximity to the observer. The default view loads up to 5,575 chunks. Including chunks kept along the way, the client holds up to 9,171 chunks, or under 72 MiB of packed voxel data (much less with [plain chunks](#plain-chunks)) before metadata, meshing and transport. See [distant terrain](distant-terrain.md).

A region makes a chunk when somebody asks for it. Every 30 seconds it forgets the unedited chunks that nobody asked for since the last check, so a flight through the whole height does not collect them. A full region of 2,048 chunks would take about 4.5 MiB. Edited chunks stay until the region unloads, which saves them first.

Height support does not by itself establish an FPS result; view distance and GPU costs need separate measurement.

Wyram opts into `spawn: :surface` on its public game config: characters are relocated to dry ground near the initial seed's origin, with surface/feature clearance and their relative X/Z offsets. The default `spawn: :configured` preserves authored character positions, including for other games with a custom generator. Spawning in a configured world with no dry ground falls back to the sea surface; fully oceanic games should supply an appropriate starting environment before relying on walking locomotion.

Generated ocean cells are stable source blocks. They do not enqueue entire oceans in the liquid simulation; nearby edits wake liquid neighborhoods. Existing liquid movement limitations still apply.

## Plain chunks

Most chunks of a world hold only air, only water or only one kind of rock. The generator recognizes most of them from their columns, before it computes any block:

- Air lies above the ground and the sea, between or beyond islands, and away from plants.
- Rock lies at least four blocks below the top of the ground or of an island, in biomes with the same rock. No carver may reach it. The largest value of the noise in a chunk follows from its values at a few corners, see `noise::limits`.
- Water lies between the ground and the sea level.
- No structure may touch the chunk.

If any of this is not certain, every block is computed. New content that can change a block must therefore be added to `worldgen/plain.rs` as well. Distant tiles have a rule of their own, see [distant-terrain.md](distant-terrain.md#data). `mise run verify` proves that a plain chunk holds what the full computation gives, for every place and any noise within its limits, see `verification/kani/plain.rs`. Extend that proof along with the rules. The tests in `worldgen_plain.rs` compare plain chunks with the full computation. After a change to the rules, also run the long comparison:

```powershell
mise exec -- cargo test --release --manifest-path native/Cargo.toml -p wyram_core --test worldgen_plain -- --ignored
```

A plain chunk is kept and sent as its single block of two bytes, any other chunk as 8,192 bytes. `Wyram.Engine.ChunkData` and the native `ChunkData` describe both. Native calls accept either and always return full data after an edit. Saves hold full data. Code that reads places out of the data itself has to call `Wyram.Engine.ChunkData.full/1` first.

## Persistence and inspection

Each world has a directory, `worlds/<name>`, in the game data directory. `world.json` (format 3) records the seed, the complete resolved generation settings with the name of the native algorithm, the plugin versions and the numeric handle of every block name. `regions/r.<x>.<z>.bin` holds the edited chunks of one region. Nothing is written until the first edit, so an unedited world follows changes to the game's generation.

An edited world always uses its own saved settings. Changing biomes, relief or other settings, or the game's default seed, affects new worlds only; terrain around existing edits never changes. Start a new world to see new generation:

```powershell
mise run dev -- -World mountains            # a seed derived from the name
mise run dev -- -World mountains2 -Seed 41  # a chosen seed
```

`WYRAM_WORLD` and `WYRAM_SEED` do the same for other launch methods; names use letters, digits, `-` and `_`. The world without a name is `default`.

A world needs its native algorithm, every block name it uses, and its plugins at the saved version or newer. If one is missing, the game leaves that world unchanged and plays the next free name instead (`default-2`, and so on). It writes the reason to the log and shows it on screen each time it starts, for the first 15 seconds of play. This also happens to worlds of `density-2`, the generator from before worlds could be taller than 512 blocks. To play such a world, use an older version of the game. Damaged world metadata stops the game with an error, and a damaged region file is renamed and logged rather than overwritten. When native code would generate different terrain from the same settings, give the algorithm a new name in `Wyram.Engine.WorldGenerator`, and keep the old implementation only if its worlds should keep opening. A new optional setting needs no new name if worlds saved without it get a default that keeps their terrain.

The first versions kept one world in `worlds/world.json`. It cannot be opened any more. As long as there is no world `default`, the file is reported in the same way and left unchanged.

`mise exec -- mix run scripts/worldgen-atlas.exs` exports a 256 by 256 sample of actual generation fields over an 8192-block square, plus a measured generation time for full columns within two chunks. Output defaults to `.tools/worldgen-atlas.json`; pass an output path as the script argument to change it. Select Wyram in a clean `WYRAM_DATA_DIR` containing its package, and use a missing `WYRAM_CLIENT` path for a headless run. Generated outputs stay out of source control.

Tests cover the coordinate datum, finite bounds, negative coordinates, independent seed streams, normalized biome weights, chunk-order/seam consistency, connected biome areas, optional grounded feature support and overhangs across boundaries, structures across regions, sampled buildable patches and rugged relief, cave disabling, dry-land spawning, compiled block reference ownership, native batch validation, liquid behavior, and reopening saved seeds and settings.
