# A conservative two-way walk in the populated seed. Cache only for this survey.
defmodule GeologyWalk do
  alias Wyram.Engine.{ChunkData, Native, PluginManager, World, WorldGenerator}

  def run do
    %{resource: r} = game = World.generation()
    Process.put(:game, game)
    blocks = PluginManager.blocks()
    wet = for {name, id} <- blocks, String.contains?(name, ["water", "lava", "brook"]), do: id
    roots = for {name, id} <- blocks, String.contains?(name, "root"), do: id

    pass =
      MapSet.difference(MapSet.new([0 | PluginManager.collision().noncolliding]), MapSet.new(wet))

    Process.put(:pass, pass)
    Process.put(:unsafe, MapSet.union(pass, MapSet.new(wet ++ roots)))
    {:ok, rooms} = Native.cave_rooms(r, {800, 600}, {900, 710})
    true = Enum.any?(rooms, &(&1.entrance == {894, 40, 712} and &1.place == {858, -196, 667}))
    start = {672, 12, 672}
    mouth = {894, 41, 712}
    walk(start, {672, 1, 634})
    true = at(672, 0, 633) == blocks["wyram:water"]
    # Follow sea-level water all the way to the Ocean's kelp forest.
    sea = {672, 0, 633}
    water = blocks["wyram:water"]
    swim = fn _, {x, y, z} -> y == 0 and at(x, y, z) == water and open(x, y + 1, z) end
    target = Enum.find(for(x <- 850..865, z <- 462..477, do: {x, 0, z}), &swim.(nil, &1))
    {tx, _, tz} = target
    {:ok, [c]} = Native.sample_world(r, [{tx, tz}])

    "wyram:kelp_forest" =
      Enum.at(WorldGenerator.normalize(PluginManager.worldgen()).biomes, c.land).id

    route = search(:gb_sets.singleton({0, 0, sea}), %{sea => nil}, target, swim)
    IO.inspect({target, length(route) - 1}, label: "Surface water to kelp forest")
    walk(start, mouth)
    walk(mouth, {855, -196, 667})

    {:ok, [ridge, isle, high]} =
      Native.sample_world(r, [{-54663, 5125}, {-54663, 5124}, {168, 560}])

    true = ridge.height == 577
    true = isle.height < 578 and isle.island == {577, 578}
    walk({-54663, 578, 5125}, {-54663, 579, 5124})
    true = elem(high.island, 0) - high.height > 400

    if System.get_env("WYRAM_SURVEY_STARTS") == "1" do
      config = WorldGenerator.describe(PluginManager.worldgen(), nil, blocks)
      limits = %{pass: pass, unsafe: Process.get(:unsafe)}

      for seed <- [2026, 811, 1, 2, 3, 4, 5, 6, 7, 8] do
        Task.async(fn ->
          for name <- [:pass, :unsafe], do: Process.put(name, Map.fetch!(limits, name))
          {:ok, ctx} = WorldGenerator.open(config, seed)
          Process.put(:game, ctx)
          sample(ctx)
        end)
        |> Task.await(180_000)
      end
    end
  end

  # Approximate dry components at 125-block spacing. Fully include the ocean
  # seam on all sides. The actual walks still use every populated voxel.
  defp sample(%{resource: r, seed: seed}) do
    {x, y, z} = Native.generator_spawn(r)
    grid = for i <- -80..80, j <- -80..80, do: {i * 125, j * 125}

    dry =
      for batch <- Enum.chunk_every(grid, 1024),
          {:ok, cols} = Native.sample_world(r, batch),
          {p, c} <- Enum.zip(batch, cols),
          c.height >= 0,
          into: MapSet.new(),
          do: p

    anchor = Enum.min_by(dry, fn {a, b} -> abs(a - x) + abs(b - z) end)
    land = connected([anchor], dry, MapSet.new())

    spans =
      for i <- 0..1 do
        {lo, hi} = Enum.min_max(Enum.map(land, &elem(&1, i)))
        hi - lo
      end

    kind = if Enum.max(spans) >= 8000, do: :mainland, else: :island
    {:ok, rooms} = Native.cave_rooms(r, {x - 1800, z - 1800}, {x + 1800, z + 1800})

    near =
      for %{entrance: {i, h, j}, place: p} <- rooms,
          do: {abs(i - x) + abs(j - z), {i, h + 1, j}, p}

    result =
      with {_, mouth, {a, b, c}} <- Enum.min(near, fn -> nil end),
           start when not is_nil(start) <- Enum.find(for(d <- 0..3, do: {x, y - d, z}), &stand/1),
           floor when not is_nil(floor) <-
             Enum.find(for(i <- 0..3, j <- 0..3, do: {a + i, b, c + j}), &stand/1),
           true <- stand(mouth) do
        try do
          approach = search(:gb_sets.singleton({0, 0, start}), %{start => nil}, mouth)
          descent = search(:gb_sets.singleton({0, 0, mouth}), %{mouth => nil}, floor)
          {length(approach) - 1, length(descent) - 1}
        rescue
          e in RuntimeError -> e.message
        end
      else
        _ -> :no_foothold
      end

    IO.inspect({seed, kind, spans, result}, label: "Nearest entrance")
  end

  defp connected([], _, seen), do: seen

  defp connected([{x, z} = p | rest], dry, seen) do
    if MapSet.member?(dry, p) and not MapSet.member?(seen, p) do
      connected(
        [{x + 125, z}, {x - 125, z}, {x, z + 125}, {x, z - 125} | rest],
        dry,
        MapSet.put(seen, p)
      )
    else
      connected(rest, dry, seen)
    end
  end

  defp at(x, y, z) do
    key = {Integer.floor_div(x, 16), Integer.floor_div(y, 16), Integer.floor_div(z, 16)}
    data = Process.get(key) || fetch(key)
    offset = (Integer.mod(y, 16) * 256 + Integer.mod(z, 16) * 16 + Integer.mod(x, 16)) * 2
    <<id::little-16>> = binary_part(data, offset, 2)
    id
  end

  defp fetch({cx, cy, cz} = key) do
    base = Integer.floor_div(cy, 4) * 4
    keys = for dy <- 0..3, do: {cx, base + dy, cz}

    for {k, chunk} <- WorldGenerator.chunks(Process.get(:game), keys),
        do: Process.put(k, ChunkData.full(chunk))

    Process.get(key)
  end

  defp open(x, y, z), do: MapSet.member?(Process.get(:pass), at(x, y, z))

  defp stand({x, y, z}),
    do:
      open(x, y, z) and open(x, y + 1, z) and
        not MapSet.member?(Process.get(:unsafe), at(x, y - 1, z))

  defp step({x, y, z}, {a, b, c} = p) do
    stand(p) and (b <= y or open(x, y + 2, z)) and (b >= y or open(a, b + 2, c))
  end

  defp walk(from, to) do
    if not stand(from), do: raise("No foothold at #{inspect(from)}")
    path = search(:gb_sets.singleton({0, 0, from}), %{from => nil}, to)
    for [a, b] <- Enum.chunk_every(path, 2, 1, :discard), do: true = step(a, b)
    verify(path)
    IO.inspect({from, hd(path), length(path) - 1}, label: "Both ways")

    if System.get_env("WYRAM_SURVEY_POINTS"),
      do: IO.inspect(path |> Enum.reverse() |> Enum.take_every(40), limit: :infinity)
  end

  # Sweep the installed dwarf's body along every edge at the higher of
  # the two footholds. Test the vertical part separately in both directions.
  defp verify(path) do
    alias Wyram.Character.Contact
    alias Wyram.Engine.{Characters, Collision}
    body = Characters.snapshot()
    edges = Enum.chunk_every(path, 2, 1, :discard)

    queries =
      for [{x, y, z}, {a, b, c}] <- edges, reduce: [] do
        acc ->
          h = max(y, b)
          start = {x + 0.5, h * 1.0, z + 0.5}
          stop = {a + 0.5, h * 1.0, c + 0.5}

          flat = [
            {start, {(a - x) * 1.0, 0.0, (c - z) * 1.0}},
            {stop, {(x - a) * 1.0, 0.0, (z - c) * 1.0}}
          ]

          if y == b do
            flat ++ acc
          else
            {i, _, j} = if y < b, do: start, else: stop

            [{{i, h * 1.0, j}, {0.0, -1.0, 0.0}}, {{i, h - 1.0, j}, {0.0, 1.0, 0.0}} | flat] ++
              acc
          end
      end

    for batch <- Enum.chunk_every(queries, 80) do
      {:ok, results} =
        Collision.sweep(for {pos, by} <- batch, do: {pos, by, body.radius, body.height})

      for {{pos, by}, result} <- Enum.zip(batch, results) do
        contact = Contact.new(result, by)

        unless Contact.clear?(contact) and is_nil(contact.immersion),
          do: raise("Obstruction #{inspect({pos, by, contact})}")
      end
    end
  end

  defp search(queue, parents, {u, v, w} = to, advance \\ &step/2) do
    if map_size(parents) > 100_000 or :gb_sets.is_empty(queue),
      do: raise("No route to #{inspect(to)} after #{map_size(parents)}")

    {{_, n, {x, y, z} = pos}, rest} = :gb_sets.take_smallest(queue)

    if pos == to do
      Stream.iterate(pos, &Map.get(parents, &1)) |> Enum.take_while(& &1)
    else
      {q, p} =
        for {a, c} <- [{x + 1, z}, {x - 1, z}, {x, z + 1}, {x, z - 1}],
            b <- [y, y - 1, y + 1],
            reduce: {rest, parents} do
          {q, p} ->
            next = {a, b, c}

            if not Map.has_key?(p, next) and advance.(pos, next) do
              cost = max(abs(a - u) + abs(c - w), abs(b - v) * 2) + div(n, 4)
              {:gb_sets.add({cost, n + 1, next}, q), Map.put(p, next, pos)}
            else
              {q, p}
            end
        end

      search(q, p, to, advance)
    end
  end
end

GeologyWalk.run()
