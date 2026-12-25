# Desktop only. Start again with the real plugin loader and an edited pre-Woodland world.
Code.require_file("legacy-surface.exs", __DIR__)

alias Wyram.Engine.{Native, PluginManager, RegionSave, World, WorldGenerator, WorldSave}
alias Wyram.Test.LegacySurface

world = PluginManager.world()
blocks = PluginManager.blocks()
former = LegacySurface.restore(WorldGenerator.normalize(PluginManager.worldgen()))

case System.argv() do
  ["prepare"] ->
    directory = Path.join(Path.dirname(world.directory), "legacy")
    :ok = File.mkdir(directory)

    # A fresh registry has extra blocks, including submerged states of the oak.
    # Keep the old order and close up the gaps as in a first installation.
    old =
      blocks
      |> Enum.sort_by(&elem(&1, 1))
      |> Enum.map(&elem(&1, 0))
      |> Enum.reject(
        &String.starts_with?(&1, ~w(wyram:mantle_oak_ wyram:forest_loam wyram:granite))
      )
      |> Enum.with_index(1)
      |> Map.new()

    :ok =
      WorldSave.write(directory, %{
        seed: 2026,
        plugins: PluginManager.plugin_versions(),
        blocks: old,
        generator: WorldGenerator.describe(former, nil, old)
      })

    {:ok, edited} = Native.write_block(<<0::16>>, 1, 8, 1, Map.fetch!(old, "wyram:cactus"))

    :ok =
      RegionSave.write(RegionSave.path(directory, {0, 0}), %{
        chunks: %{{0, 19, 0} => %{data: edited, revision: 1}},
        pending: [],
        clean: true
      })

  ["reopened"] ->
    %{name: "legacy", refused: [], saved: saved, metadata: metadata} = world
    false = Map.has_key?(saved.blocks, "wyram:mantle_oak_root")
    true = Map.has_key?(blocks, "wyram:mantle_oak_root")
    true = Map.take(blocks, Map.keys(saved.blocks)) == saved.blocks
    true = World.get_block(1, 312, 1) == Map.fetch!(saved.blocks, "wyram:cactus")

    %{seed: 2026, generator: description} = metadata
    true = description == saved.generator
    true = description == WorldGenerator.describe(former, nil, blocks)
    {:ok, mixed} = WorldGenerator.open(description, 2026)
    keys = for x <- 54..58, y <- 1..3, z <- 51..55, do: {x, y, z}
    true = Map.new(World.get_chunks(keys)) == Map.new(WorldGenerator.chunks(mixed, keys))
    IO.puts("Reopened an edited mixed Surface with the original block IDs and desert terrain.")
end
