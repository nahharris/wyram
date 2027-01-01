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
    wet = %{w | temperature: 15.0, ground_temperature: 15.0, storm: 0.0, humidity: 1.0}
    {:hit, top} = World.weather({x, h - 1, z}, ids, wet, true)
    true = top == y + 2
    :ok = World.save()
    IO.puts("Saved the exposed and sheltered collectors")

  ^empty ->
    IO.puts("Reopened the two collectors")
end

^full = World.get_block(x, y + 2, z)
^empty = World.get_block(x, y, z)
:ok = Sky.pass(24)
^empty = World.get_block(x, y, z)
^full = World.get_block(x, y + 2, z)
IO.inspect({x, y, z}, label: "collector pair after skipping a day")
