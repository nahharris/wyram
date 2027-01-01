# Run twice with the packaged Wyram plugin, seed 2026, a private data directory
# and WYRAM_WORLD=atmosphere-survey. This writes two collectors in that save.
alias Wyram.Engine.{
  Atmosphere,
  Front,
  Native,
  PluginManager,
  RegionRegistry,
  Sky,
  Weathering,
  World
}

"atmosphere-survey" = System.fetch_env!("WYRAM_WORLD")
%{seed: 2026} = g = World.generation()
ids = Weathering.palette(PluginManager.blocks())
before = Registry.count(RegionRegistry)

for {x, t} <- [{-9074, 480}, {-7776, 480}, {-6864, 480}, {999_999, 480}, {-7776, 86_400_480}] do
  p = {x, 550, -96}

  samples =
    for _ <- 1..21 do
      {us, data} = :timer.tc(fn -> Atmosphere.grid(g, p, t, nil) end)
      64 = length(data.weather_grid)
      us
    end

  a = Atmosphere.at(g, p, t, nil)
  ages = Atmosphere.history(g, x, -96)
  6 = length(ages)
  true = Enum.all?(ages, &(&1.moisture >= 0 and &1.moisture <= 1))
  true = byte_size(Jason.encode!(Sky.packet(p))) < 8192
  true = a == Atmosphere.at(g, p, t, nil)
  size = byte_size(Jason.encode!(Sky.packet(p)))

  IO.inspect({x, t, a.terrain_height, Enum.at(Enum.sort(samples), 10), size},
    label: "x, clock, ground, median grid us, packet bytes"
  )
end

^before = Registry.count(RegionRegistry)

# Find one eastbound passage. At 6 blocks/s the three leading edges arrive
# about 216 and 368 seconds after the first observation.
passage =
  Enum.find(0..12_000, fn t ->
    Enum.all?([{-9074, 0}, {-7776, 216}, {-6864, 368}], fn {x, offset} ->
      f = Front.at(g.seed, x, -96, t + offset)
      f.gust > 0.93 and elem(f.wind, 0) > 0 and f.kind != :dry
    end)
  end)

true = is_integer(passage)
IO.inspect([passage, passage + 216, passage + 368], label: "western gusts")

# Check the same passage after relief, island delay and rain shadow.
stops = Atmosphere.sites(g, for(x <- [-9074, -7776, -6864], do: {x, -96}))

arrivals =
  for {{x, _}, [column | _]} = site <- stops do
    record =
      for t <- 2800..3280 do
        w = Atmosphere.observe(g, site, column.height + 1, t, nil)
        {t, w.gust, w.water.phase, hd(w.wind), w.front}
      end

    {first, _, :none, _, :warm} =
      Enum.find(record, fn {_, gust, _, wind, kind} ->
        gust > 0.93 and wind > 0 and kind != :dry
      end)

    fall =
      Enum.find_value(record, fn {t, _, phase, _, _} ->
        if t > first and phase not in [:none, :virga], do: {t, phase}
      end)

    IO.inspect({x, first, fall}, label: "first gust and fall through second 3280")
    {first, fall}
  end

[{a, {d, :snow}}, {b, {e, :snow}}, {c, nil}] = arrivals
true = a < d and d < b and b < c and c < e
^before = Registry.count(RegionRegistry)

{x, z} =
  Enum.find(for(x <- -7800..-7550, do: {x, -96}), fn {x, z} ->
    w = Atmosphere.at(g, {x, 550, z}, 480, nil)
    is_nil(w.island) and w.terrain_height > g.atmosphere
  end)

{:ok, [h]} = Native.surface_heights(g.resource, [{x, z}])
y = h + 4
w = Atmosphere.at(g, {x, h, z}, 480, Sky.preset("rain"))
empty = ids.catcher
full = ids.full

case World.get_block(x, y, z) do
  0 ->
    {:ok, _} = World.set_block(x, y, z, empty)
    {:ok, _} = World.set_block(x, y + 2, z, empty)
    # Hold the receiving surface warm for this controlled exposure.
    warm = %{w.profile | air: 15.0, humidity: 1.0, energy: 0.0}
    wet = %{w | profile: warm, ground_temperature: 15.0}

    [%{strike: true, location: [^x, top, ^z], contact: contact}] =
      Weathering.resolve([{{x, h - 1, z}, wet, true}], ids)

    true = contact.retained > 0
    true = top == y + 2
    # A roof added between the read and commit invalidates the old strike.
    {stamps, _} = World.weather_snapshot([{x, y, z, y + 3}])
    {:ok, _} = World.set_block(x, y + 3, z, full)
    applied = World.weather_apply(stamps, [{{x, y, z}, empty, full}])
    false = World.accepted_weather?(applied, {x, y, z})
    ^empty = World.get_block(x, y, z)
    {:ok, _} = World.set_block(x, y + 3, z, 0)

    # Put identical hollows on a chunk boundary and inside its neighbour.
    # An excavated floor is below the original reference height.
    floor = y + 8
    material = Enum.min(ids.wood)

    for a <- [x, x + 4] do
      {:ok, _} = World.set_block(a, floor, z, material)

      for {dx, dz} <- [{-1, 0}, {1, 0}, {0, 1}, {0, -1}] do
        {:ok, _} = World.set_block(a + dx, floor + 1, z + dz, material)
      end

      {:ok, _} = World.set_block(a, floor + 1, z, 0)
      {:ok, _} = World.set_block(a, floor + 2, z, 0)
    end

    batch =
      for a <- [x, x + 4],
          do: {{a, floor + 2, z}, %{wet | location: [a, w.terrain_height, z]}, false}

    key = {Integer.floor_div(x, 16), Integer.floor_div(floor + 1, 16), Integer.floor_div(z, 16)}
    [{_, %{revision: old}}] = World.get_chunk_snapshots([key])
    [_, _] = Weathering.resolve(batch, ids)
    [{_, %{revision: new}}] = World.get_chunk_snapshots([key])
    true = new == old + 1
    for a <- [x, x + 4], do: true = World.get_block(a, floor + 1, z) == ids.puddle
    :ok = World.save()
    IO.puts("Saved the exposed and sheltered collectors")

  ^empty ->
    true = World.get_block(x, y + 9, z) == ids.puddle
    IO.puts("Reopened the two collectors")
end

^full = World.get_block(x, y + 2, z)
^empty = World.get_block(x, y, z)
:ok = Sky.pass(24)
^empty = World.get_block(x, y, z)
^full = World.get_block(x, y + 2, z)
IO.inspect({x, y, z}, label: "collector pair after skipping a day")
