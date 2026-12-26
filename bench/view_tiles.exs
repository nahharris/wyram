# Run with a fresh data directory and the packaged game. See docs/distant-terrain.md.
alias Wyram.Engine.{DistantTerrain, DistantWire, Native, PluginManager, Submerged, World}

%{seed: 2026, resource: resource} = World.generation()
liquids = Submerged.liquids(PluginManager.liquids())
directory = Path.join(System.fetch_env!("WYRAM_DATA_DIR"), "view-tiles")
File.mkdir!(directory)
descriptors = PluginManager.render_descriptors()
File.write!(Path.join(directory, "blocks.json"), Jason.encode!(descriptors))

# The world route starts at block (896.5, 768.5). Count prepared tiles too.
views =
  for count <- [3, 5], into: %{} do
    batches =
      DistantTerrain.keys({56, 48}, DistantTerrain.rings(11, count))
      |> Enum.chunk_by(&elem(&1, 0))
      |> Enum.flat_map(&Enum.chunk_every(&1, 4))
      |> Enum.map(fn [{cell, _, _} | _] = batch ->
        {cell, Enum.map(batch, fn {_, x, z} -> {x, z} end)}
      end)

    {count, batches}
  end

# Only time the serial native calls, including their return to the engine.
# Write one copy outside the timer for the client's offscreen mesh count.
started = System.monotonic_time(:millisecond)

Enum.reduce_while(1..6, nil, fn round, _ ->
  for count <- [3, 5] do
    results =
      for {cell, keys} <- Map.fetch!(views, count) do
        {us, {:ok, tiles}} =
          :timer.tc(Native, :distant_tiles, [resource, cell, keys, [], liquids])

        {us, Enum.map(tiles, fn {{x, z}, bytes} -> {{cell, x, z}, bytes} end)}
      end

    us = Enum.sum_by(results, &elem(&1, 0))
    tiles = Enum.flat_map(results, &elem(&1, 1))
    bytes = Enum.sum_by(tiles, fn {_, data} -> byte_size(data) end)
    IO.puts("round=#{round} rings=#{count} tiles=#{length(tiles)} us=#{us} packed=#{bytes}")

    if round == 1 do
      packets =
        for {_, batch} <- results do
          packet = DistantWire.encode(batch)
          [<<IO.iodata_length(packet)::32>>, packet]
        end

      File.write!(Path.join(directory, "#{count}.bin"), packets)
    end
  end

  if System.monotonic_time(:millisecond) - started >= 42_000, do: {:halt, nil}, else: {:cont, nil}
end)
